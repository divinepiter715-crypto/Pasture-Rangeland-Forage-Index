;; title: grazing-calendars
;; version: 1.0.0
;; summary: Seasonal windows for regional forage demand
;; description: Maintains regional grazing calendars that define critical forage periods throughout the year, accounting for seasonal variations and livestock demand.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-invalid-region (err u201))
(define-constant err-invalid-period (err u202))
(define-constant err-invalid-coefficient (err u203))
(define-constant err-region-not-found (err u204))
(define-constant err-period-overlap (err u205))
(define-constant err-unauthorized (err u206))
(define-constant err-invalid-month (err u207))

;; Calendar constants
(define-constant months-in-year u12)
(define-constant days-in-year u365)
(define-constant max-coefficient u10000)

;; Season definitions (day ranges)
(define-constant spring-start u60)
(define-constant summer-start u152)
(define-constant fall-start u244)
(define-constant winter-start u335)

;; Data Variables
(define-data-var calendar-managers (list 10 principal) (list))
(define-data-var region-counter uint u0)
(define-data-var active-regions-count uint u0)

;; Data Maps

(define-map regions
  { region-id: (string-ascii 64) }
  {
    region-name: (string-ascii 128),
    country-code: (string-ascii 3),
    climate-zone: (string-ascii 32),
    livestock-type: (string-ascii 32),
    registered-at: uint,
    is-active: bool,
    manager: principal
  }
)

(define-map monthly-demand
  { region-id: (string-ascii 64), month: uint }
  {
    demand-coefficient: uint,
    baseline-ndvi-required: int,
    critical-threshold: int,
    livestock-count: uint,
    last-updated: uint
  }
)

(define-map grazing-seasons
  { region-id: (string-ascii 64), season-name: (string-ascii 32) }
  {
    start-day: uint,
    end-day: uint,
    peak-demand-day: uint,
    forage-importance: uint,
    migration-period: bool,
    notes: (string-ascii 256)
  }
)

(define-map critical-periods
  { region-id: (string-ascii 64), period-id: uint }
  {
    start-day: uint,
    end-day: uint,
    severity-multiplier: uint,
    reason: (string-ascii 128),
    coverage-adjustment: int
  }
)

(define-map forage-history
  { region-id: (string-ascii 64), year: uint, month: uint }
  {
    actual-forage-index: int,
    livestock-losses: uint,
    precipitation-mm: uint,
    notes: (string-ascii 256)
  }
)

;; Public Functions

(define-public (register-region
  (region-id (string-ascii 64))
  (region-name (string-ascii 128))
  (country-code (string-ascii 3))
  (climate-zone (string-ascii 32))
  (livestock-type (string-ascii 32)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? regions { region-id: region-id })) err-invalid-region)
    
    (map-set regions
      { region-id: region-id }
      {
        region-name: region-name,
        country-code: country-code,
        climate-zone: climate-zone,
        livestock-type: livestock-type,
        registered-at: burn-block-height,
        is-active: true,
        manager: tx-sender
      }
    )
    
    (var-set region-counter (+ (var-get region-counter) u1))
    (var-set active-regions-count (+ (var-get active-regions-count) u1))
    (ok true)
  )
)

(define-public (set-monthly-demand
  (region-id (string-ascii 64))
  (month uint)
  (demand-coefficient uint)
  (baseline-ndvi-required int)
  (critical-threshold int)
  (livestock-count uint))
  (begin
    (asserts! (is-authorized-manager region-id tx-sender) err-unauthorized)
    (asserts! (and (>= month u1) (<= month months-in-year)) err-invalid-month)
    (asserts! (<= demand-coefficient max-coefficient) err-invalid-coefficient)
    
    (map-set monthly-demand
      { region-id: region-id, month: month }
      {
        demand-coefficient: demand-coefficient,
        baseline-ndvi-required: baseline-ndvi-required,
        critical-threshold: critical-threshold,
        livestock-count: livestock-count,
        last-updated: burn-block-height
      }
    )
    (ok true)
  )
)

(define-public (define-grazing-season
  (region-id (string-ascii 64))
  (season-name (string-ascii 32))
  (start-day uint)
  (end-day uint)
  (peak-demand-day uint)
  (forage-importance uint)
  (migration-period bool)
  (notes (string-ascii 256)))
  (begin
    (asserts! (is-authorized-manager region-id tx-sender) err-unauthorized)
    (asserts! (and (<= start-day days-in-year) (<= end-day days-in-year)) err-invalid-period)
    (asserts! (<= peak-demand-day days-in-year) err-invalid-period)
    (asserts! (<= forage-importance u100) err-invalid-coefficient)
    
    (map-set grazing-seasons
      { region-id: region-id, season-name: season-name }
      {
        start-day: start-day,
        end-day: end-day,
        peak-demand-day: peak-demand-day,
        forage-importance: forage-importance,
        migration-period: migration-period,
        notes: notes
      }
    )
    (ok true)
  )
)

(define-public (define-critical-period
  (region-id (string-ascii 64))
  (period-id uint)
  (start-day uint)
  (end-day uint)
  (severity-multiplier uint)
  (reason (string-ascii 128))
  (coverage-adjustment int))
  (begin
    (asserts! (is-authorized-manager region-id tx-sender) err-unauthorized)
    (asserts! (and (<= start-day days-in-year) (<= end-day days-in-year) (< start-day end-day)) err-invalid-period)
    
    (map-set critical-periods
      { region-id: region-id, period-id: period-id }
      {
        start-day: start-day,
        end-day: end-day,
        severity-multiplier: severity-multiplier,
        reason: reason,
        coverage-adjustment: coverage-adjustment
      }
    )
    (ok true)
  )
)

(define-public (record-forage-history
  (region-id (string-ascii 64))
  (year uint)
  (month uint)
  (actual-forage-index int)
  (livestock-losses uint)
  (precipitation-mm uint)
  (notes (string-ascii 256)))
  (begin
    (asserts! (is-authorized-manager region-id tx-sender) err-unauthorized)
    (asserts! (and (>= month u1) (<= month months-in-year)) err-invalid-month)
    
    (map-set forage-history
      { region-id: region-id, year: year, month: month }
      {
        actual-forage-index: actual-forage-index,
        livestock-losses: livestock-losses,
        precipitation-mm: precipitation-mm,
        notes: notes
      }
    )
    (ok true)
  )
)

(define-public (add-calendar-manager (manager principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (let ((current-managers (var-get calendar-managers)))
      (var-set calendar-managers (unwrap-panic (as-max-len? (append current-managers manager) u10)))
      (ok true)
    )
  )
)

(define-public (toggle-region-status (region-id (string-ascii 64)))
  (let
    ((region-data (unwrap! (map-get? regions { region-id: region-id }) err-region-not-found)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set regions
      { region-id: region-id }
      (merge region-data { is-active: (not (get is-active region-data)) })
    )
    
    (if (get is-active region-data)
      (var-set active-regions-count (- (var-get active-regions-count) u1))
      (var-set active-regions-count (+ (var-get active-regions-count) u1))
    )
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-region-info (region-id (string-ascii 64)))
  (map-get? regions { region-id: region-id })
)

(define-read-only (get-monthly-demand (region-id (string-ascii 64)) (month uint))
  (map-get? monthly-demand { region-id: region-id, month: month })
)

(define-read-only (get-grazing-season (region-id (string-ascii 64)) (season-name (string-ascii 32)))
  (map-get? grazing-seasons { region-id: region-id, season-name: season-name })
)

(define-read-only (get-critical-period (region-id (string-ascii 64)) (period-id uint))
  (map-get? critical-periods { region-id: region-id, period-id: period-id })
)

(define-read-only (get-forage-history (region-id (string-ascii 64)) (year uint) (month uint))
  (map-get? forage-history { region-id: region-id, year: year, month: month })
)

(define-read-only (calculate-daily-demand (region-id (string-ascii 64)) (day-of-year uint))
  (let
    (
      (month (+ (/ day-of-year u30) u1))
      (demand-data (map-get? monthly-demand { region-id: region-id, month: month }))
    )
    (match demand-data
      data (ok (get demand-coefficient data))
      (err err-region-not-found)
    )
  )
)

(define-read-only (is-critical-period (region-id (string-ascii 64)) (period-id uint) (day-of-year uint))
  (match (map-get? critical-periods { region-id: region-id, period-id: period-id })
    period
      (ok (and (>= day-of-year (get start-day period)) (<= day-of-year (get end-day period))))
    (err err-region-not-found)
  )
)

(define-read-only (get-active-regions-count)
  (ok (var-get active-regions-count))
)

(define-read-only (is-authorized-manager (region-id (string-ascii 64)) (caller principal))
  (match (map-get? regions { region-id: region-id })
    region
      (or
        (is-eq caller contract-owner)
        (is-eq caller (get manager region))
        (is-some (index-of (var-get calendar-managers) caller))
      )
    false
  )
)

;; Private Functions

(define-private (get-season-by-day (day-of-year uint))
  (if (< day-of-year spring-start)
    "winter"
    (if (< day-of-year summer-start)
      "spring"
      (if (< day-of-year fall-start)
        "summer"
        (if (< day-of-year winter-start)
          "fall"
          "winter"
        )
      )
    )
  )
)
