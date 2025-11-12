;; title: forage-deficit-payouts
;; version: 1.0.0
;; summary: Payouts by NDVI percentile and duration
;; description: Implements parametric insurance logic, calculating and executing payouts when NDVI readings indicate sustained forage deficits.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-invalid-policy (err u301))
(define-constant err-policy-not-found (err u302))
(define-constant err-policy-expired (err u303))
(define-constant err-insufficient-funds (err u304))
(define-constant err-claim-already-paid (err u305))
(define-constant err-threshold-not-met (err u306))
(define-constant err-unauthorized (err u307))
(define-constant err-invalid-amount (err u308))

;; Policy status constants
(define-constant status-pending u0)
(define-constant status-active u1)
(define-constant status-triggered u2)
(define-constant status-paid u3)
(define-constant status-expired u4)
(define-constant status-cancelled u5)

;; Payout tiers by NDVI percentile
(define-constant tier-1-percentile u10)
(define-constant tier-2-percentile u5)
(define-constant tier-3-percentile u2)

(define-constant tier-1-payout-rate u25)
(define-constant tier-2-payout-rate u50)
(define-constant tier-3-payout-rate u100)

;; Duration requirements (in days)
(define-constant min-deficit-duration u7)
(define-constant tier-2-duration u14)
(define-constant tier-3-duration u21)

;; Data Variables
(define-data-var policy-counter uint u0)
(define-data-var total-coverage-amount uint u0)
(define-data-var total-payouts-made uint u0)
(define-data-var claims-processors (list 10 principal) (list))

;; Data Maps

(define-map policies
  { policy-id: uint }
  {
    policy-holder: principal,
    region-id: (string-ascii 64),
    location-id: (string-ascii 64),
    coverage-amount: uint,
    premium-paid: uint,
    start-date: uint,
    end-date: uint,
    ndvi-threshold: int,
    percentile-trigger: uint,
    status: uint,
    created-at: uint
  }
)

(define-map deficit-tracking
  { policy-id: uint, tracking-date: uint }
  {
    ndvi-reading: int,
    deficit-amount: int,
    is-below-threshold: bool,
    consecutive-days: uint,
    percentile-rank: uint
  }
)

(define-map claims
  { policy-id: uint, claim-id: uint }
  {
    deficit-start-date: uint,
    deficit-end-date: uint,
    total-deficit-days: uint,
    average-deficit: int,
    payout-tier: uint,
    payout-amount: uint,
    claimed-at: uint,
    paid-at: uint,
    status: uint
  }
)

(define-map premium-pool
  { region-id: (string-ascii 64) }
  {
    total-premiums: uint,
    total-payouts: uint,
    active-policies: uint,
    loss-ratio: uint
  }
)

(define-map policyholder-policies
  { holder: principal, index: uint }
  { policy-id: uint }
)

;; Public Functions

(define-public (create-policy
  (region-id (string-ascii 64))
  (location-id (string-ascii 64))
  (coverage-amount uint)
  (premium-amount uint)
  (duration-days uint)
  (ndvi-threshold int)
  (percentile-trigger uint))
  (let
    (
      (policy-id (+ (var-get policy-counter) u1))
      (start-date burn-block-height)
      (end-date (+ burn-block-height duration-days))
    )
    (asserts! (> coverage-amount u0) err-invalid-amount)
    (asserts! (> premium-amount u0) err-invalid-amount)
    (asserts! (> duration-days u0) err-invalid-policy)
    (asserts! (<= percentile-trigger u100) err-invalid-policy)
    
    (try! (stx-transfer? premium-amount tx-sender (as-contract tx-sender)))
    
    (map-set policies
      { policy-id: policy-id }
      {
        policy-holder: tx-sender,
        region-id: region-id,
        location-id: location-id,
        coverage-amount: coverage-amount,
        premium-paid: premium-amount,
        start-date: start-date,
        end-date: end-date,
        ndvi-threshold: ndvi-threshold,
        percentile-trigger: percentile-trigger,
        status: status-active,
        created-at: burn-block-height
      }
    )
    
    (var-set policy-counter policy-id)
    (var-set total-coverage-amount (+ (var-get total-coverage-amount) coverage-amount))
    (update-premium-pool region-id premium-amount u0 u1)
    
    (ok policy-id)
  )
)

(define-public (record-deficit
  (policy-id uint)
  (tracking-date uint)
  (ndvi-reading int)
  (percentile-rank uint))
  (let
    (
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-policy-not-found))
      (threshold (get ndvi-threshold policy))
      (is-below (< ndvi-reading threshold))
      (deficit (if is-below (- threshold ndvi-reading) 0))
      (prev-tracking (map-get? deficit-tracking { policy-id: policy-id, tracking-date: (- tracking-date u1) }))
      (consecutive (if (and is-below (is-some prev-tracking))
                     (+ (default-to u0 (get consecutive-days (unwrap-panic prev-tracking))) u1)
                     (if is-below u1 u0)))
    )
    (asserts! (is-authorized-processor tx-sender) err-unauthorized)
    (asserts! (is-eq (get status policy) status-active) err-policy-expired)
    
    (map-set deficit-tracking
      { policy-id: policy-id, tracking-date: tracking-date }
      {
        ndvi-reading: ndvi-reading,
        deficit-amount: deficit,
        is-below-threshold: is-below,
        consecutive-days: consecutive,
        percentile-rank: percentile-rank
      }
    )
    
    (if (>= consecutive min-deficit-duration)
      (try! (trigger-policy policy-id))
      (ok false)
    )
  )
)

(define-public (trigger-policy (policy-id uint))
  (let
    (
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-policy-not-found))
    )
    (map-set policies
      { policy-id: policy-id }
      (merge policy { status: status-triggered })
    )
    (ok true)
  )
)

(define-public (process-claim
  (policy-id uint)
  (claim-id uint)
  (deficit-start-date uint)
  (deficit-end-date uint)
  (average-deficit int))
  (let
    (
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-policy-not-found))
      (deficit-days (- deficit-end-date deficit-start-date))
      (payout-tier (calculate-payout-tier deficit-days))
      (payout-amount (calculate-payout-amount (get coverage-amount policy) payout-tier))
    )
    (asserts! (is-authorized-processor tx-sender) err-unauthorized)
    (asserts! (is-eq (get status policy) status-triggered) err-threshold-not-met)
    (asserts! (>= (stx-get-balance (as-contract tx-sender)) payout-amount) err-insufficient-funds)
    
    (map-set claims
      { policy-id: policy-id, claim-id: claim-id }
      {
        deficit-start-date: deficit-start-date,
        deficit-end-date: deficit-end-date,
        total-deficit-days: deficit-days,
        average-deficit: average-deficit,
        payout-tier: payout-tier,
        payout-amount: payout-amount,
        claimed-at: burn-block-height,
        paid-at: u0,
        status: status-pending
      }
    )
    
    (try! (as-contract (stx-transfer? payout-amount tx-sender (get policy-holder policy))))
    
    (map-set claims
      { policy-id: policy-id, claim-id: claim-id }
      (merge (unwrap-panic (map-get? claims { policy-id: policy-id, claim-id: claim-id }))
             { paid-at: burn-block-height, status: status-paid })
    )
    
    (map-set policies
      { policy-id: policy-id }
      (merge policy { status: status-paid })
    )
    
    (var-set total-payouts-made (+ (var-get total-payouts-made) payout-amount))
    (update-premium-pool (get region-id policy) u0 payout-amount u0)
    
    (ok payout-amount)
  )
)

(define-public (add-claims-processor (processor principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (let ((current-processors (var-get claims-processors)))
      (var-set claims-processors (unwrap-panic (as-max-len? (append current-processors processor) u10)))
      (ok true)
    )
  )
)

;; Read-only Functions

(define-read-only (get-policy (policy-id uint))
  (map-get? policies { policy-id: policy-id })
)

(define-read-only (get-deficit-tracking (policy-id uint) (tracking-date uint))
  (map-get? deficit-tracking { policy-id: policy-id, tracking-date: tracking-date })
)

(define-read-only (get-claim (policy-id uint) (claim-id uint))
  (map-get? claims { policy-id: policy-id, claim-id: claim-id })
)

(define-read-only (get-premium-pool (region-id (string-ascii 64)))
  (map-get? premium-pool { region-id: region-id })
)

(define-read-only (get-total-stats)
  (ok {
    total-policies: (var-get policy-counter),
    total-coverage: (var-get total-coverage-amount),
    total-payouts: (var-get total-payouts-made)
  })
)

(define-read-only (is-authorized-processor (processor principal))
  (or
    (is-eq processor contract-owner)
    (is-some (index-of (var-get claims-processors) processor))
  )
)

;; Private Functions

(define-private (calculate-payout-tier (deficit-days uint))
  (if (>= deficit-days tier-3-duration)
    u3
    (if (>= deficit-days tier-2-duration)
      u2
      u1
    )
  )
)

(define-private (calculate-payout-amount (coverage-amount uint) (tier uint))
  (if (is-eq tier u3)
    (/ (* coverage-amount tier-3-payout-rate) u100)
    (if (is-eq tier u2)
      (/ (* coverage-amount tier-2-payout-rate) u100)
      (/ (* coverage-amount tier-1-payout-rate) u100)
    )
  )
)

(define-private (update-premium-pool (region-id (string-ascii 64)) (premium-delta uint) (payout-delta uint) (policy-delta uint))
  (let
    (
      (current-pool (default-to
        { total-premiums: u0, total-payouts: u0, active-policies: u0, loss-ratio: u0 }
        (map-get? premium-pool { region-id: region-id })
      ))
      (new-premiums (+ (get total-premiums current-pool) premium-delta))
      (new-payouts (+ (get total-payouts current-pool) payout-delta))
      (new-active (+ (get active-policies current-pool) policy-delta))
      (new-loss-ratio (if (> new-premiums u0) (/ (* new-payouts u100) new-premiums) u0))
    )
    (map-set premium-pool
      { region-id: region-id }
      {
        total-premiums: new-premiums,
        total-payouts: new-payouts,
        active-policies: new-active,
        loss-ratio: new-loss-ratio
      }
    )
    (ok true)
  )
)
