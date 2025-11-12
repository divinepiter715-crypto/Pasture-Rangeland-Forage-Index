;; title: ndvi-oracle
;; version: 1.0.0
;; summary: Satellite NDVI anomalies with cloud-gap filling
;; description: Manages ingestion, validation, and storage of satellite-derived NDVI data with cloud-gap filling algorithms for continuous coverage.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-ndvi (err u101))
(define-constant err-invalid-location (err u102))
(define-constant err-duplicate-reading (err u103))
(define-constant err-no-data (err u104))
(define-constant err-invalid-timestamp (err u105))
(define-constant err-unauthorized (err u106))

;; NDVI value range: -10000 to 10000 (representing -1.0 to 1.0)
(define-constant min-ndvi -10000)
(define-constant max-ndvi 10000)

;; Cloud-gap filling parameters
(define-constant max-gap-days u7)
(define-constant interpolation-weight u50)

;; Data Variables
(define-data-var oracle-operators (list 10 principal) (list))
(define-data-var reading-counter uint u0)
(define-data-var baseline-period-days uint u365)

;; Data Maps

;; Store NDVI readings with location and time
(define-map ndvi-readings
  { location-id: (string-ascii 64), timestamp: uint }
  {
    ndvi-value: int,
    quality-flag: uint,
    cloud-cover: uint,
    submitted-by: principal,
    block-height: uint,
    is-interpolated: bool
  }
)

;; Store historical baseline NDVI for anomaly calculation
(define-map baseline-ndvi
  { location-id: (string-ascii 64), day-of-year: uint }
  {
    mean-ndvi: int,
    std-deviation: uint,
    sample-count: uint,
    last-updated: uint
  }
)

;; Track location metadata
(define-map location-registry
  { location-id: (string-ascii 64) }
  {
    latitude: int,
    longitude: int,
    region-name: (string-ascii 128),
    registered-at: uint,
    is-active: bool
  }
)

;; Cloud-gap filling queue
(define-map gap-fill-requests
  { location-id: (string-ascii 64), timestamp: uint }
  {
    gap-start: uint,
    gap-end: uint,
    filled: bool,
    interpolated-value: int
  }
)

;; Reading index for efficient queries
(define-map reading-index
  uint
  { location-id: (string-ascii 64), timestamp: uint }
)

;; Public Functions

;; Submit NDVI reading
(define-public (submit-ndvi-reading
  (location-id (string-ascii 64))
  (timestamp uint)
  (ndvi-value int)
  (quality-flag uint)
  (cloud-cover uint))
  (begin
    (asserts! (is-authorized-operator tx-sender) err-unauthorized)
    (asserts! (and (>= ndvi-value min-ndvi) (<= ndvi-value max-ndvi)) err-invalid-ndvi)
    (asserts! (> timestamp u0) err-invalid-timestamp)
    (asserts! (is-none (map-get? ndvi-readings { location-id: location-id, timestamp: timestamp })) err-duplicate-reading)
    
    (map-set ndvi-readings
      { location-id: location-id, timestamp: timestamp }
      {
        ndvi-value: ndvi-value,
        quality-flag: quality-flag,
        cloud-cover: cloud-cover,
        submitted-by: tx-sender,
        block-height: burn-block-height,
        is-interpolated: false
      }
    )
    
    (var-set reading-counter (+ (var-get reading-counter) u1))
    (map-set reading-index (var-get reading-counter) { location-id: location-id, timestamp: timestamp })
    (try! (update-baseline location-id timestamp ndvi-value))
    (ok true)
  )
)

;; Register new location
(define-public (register-location
  (location-id (string-ascii 64))
  (latitude int)
  (longitude int)
  (region-name (string-ascii 128)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (and (>= latitude -900000000) (<= latitude 900000000)) err-invalid-location)
    (asserts! (and (>= longitude -1800000000) (<= longitude 1800000000)) err-invalid-location)
    
    (map-set location-registry
      { location-id: location-id }
      {
        latitude: latitude,
        longitude: longitude,
        region-name: region-name,
        registered-at: burn-block-height,
        is-active: true
      }
    )
    (ok true)
  )
)

;; Add oracle operator
(define-public (add-oracle-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (let ((current-ops (var-get oracle-operators)))
      (var-set oracle-operators (unwrap-panic (as-max-len? (append current-ops operator) u10)))
      (ok true)
    )
  )
)

;; Fill cloud gaps using interpolation
(define-public (fill-cloud-gap
  (location-id (string-ascii 64))
  (gap-timestamp uint)
  (prev-timestamp uint)
  (next-timestamp uint))
  (let
    (
      (prev-reading (unwrap! (map-get? ndvi-readings { location-id: location-id, timestamp: prev-timestamp }) err-no-data))
      (next-reading (unwrap! (map-get? ndvi-readings { location-id: location-id, timestamp: next-timestamp }) err-no-data))
      (prev-ndvi (get ndvi-value prev-reading))
      (next-ndvi (get ndvi-value next-reading))
      (interpolated-ndvi (/ (+ prev-ndvi next-ndvi) 2))
    )
    (asserts! (is-authorized-operator tx-sender) err-unauthorized)
    (asserts! (<= (- next-timestamp prev-timestamp) (* max-gap-days u86400)) err-invalid-timestamp)
    
    (map-set ndvi-readings
      { location-id: location-id, timestamp: gap-timestamp }
      {
        ndvi-value: interpolated-ndvi,
        quality-flag: u2,
        cloud-cover: u100,
        submitted-by: tx-sender,
        block-height: burn-block-height,
        is-interpolated: true
      }
    )
    
    (ok interpolated-ndvi)
  )
)

;; Read-only Functions

(define-read-only (get-ndvi-reading (location-id (string-ascii 64)) (timestamp uint))
  (map-get? ndvi-readings { location-id: location-id, timestamp: timestamp })
)

(define-read-only (get-baseline-ndvi (location-id (string-ascii 64)) (day-of-year uint))
  (map-get? baseline-ndvi { location-id: location-id, day-of-year: day-of-year })
)

(define-read-only (calculate-ndvi-anomaly (location-id (string-ascii 64)) (timestamp uint) (day-of-year uint))
  (let
    (
      (current-reading (unwrap! (map-get? ndvi-readings { location-id: location-id, timestamp: timestamp }) err-no-data))
      (baseline (unwrap! (map-get? baseline-ndvi { location-id: location-id, day-of-year: day-of-year }) err-no-data))
      (current-ndvi (get ndvi-value current-reading))
      (baseline-mean (get mean-ndvi baseline))
      (anomaly (- current-ndvi baseline-mean))
    )
    (ok { anomaly: anomaly, current-ndvi: current-ndvi, baseline-ndvi: baseline-mean })
  )
)

(define-read-only (get-location-info (location-id (string-ascii 64)))
  (map-get? location-registry { location-id: location-id })
)

(define-read-only (is-authorized-operator (operator principal))
  (or
    (is-eq operator contract-owner)
    (is-some (index-of (var-get oracle-operators) operator))
  )
)

(define-read-only (get-reading-count)
  (ok (var-get reading-counter))
)

;; Private Functions

(define-private (update-baseline (location-id (string-ascii 64)) (timestamp uint) (ndvi-value int))
  (let
    (
      (day-of-year (mod (/ timestamp u86400) u365))
      (existing-baseline (map-get? baseline-ndvi { location-id: location-id, day-of-year: day-of-year }))
    )
    (match existing-baseline
      baseline
        (let
          (
            (current-mean (get mean-ndvi baseline))
            (current-count (get sample-count baseline))
            (new-count (+ current-count u1))
            (new-mean (/ (+ (* current-mean (to-int current-count)) ndvi-value) (to-int new-count)))
          )
          (map-set baseline-ndvi
            { location-id: location-id, day-of-year: day-of-year }
            {
              mean-ndvi: new-mean,
              std-deviation: u0,
              sample-count: new-count,
              last-updated: burn-block-height
            }
          )
          (ok true)
        )
      (begin
        (map-set baseline-ndvi
          { location-id: location-id, day-of-year: day-of-year }
          {
            mean-ndvi: ndvi-value,
            std-deviation: u0,
            sample-count: u1,
            last-updated: burn-block-height
          }
        )
        (ok true)
      )
    )
  )
)
