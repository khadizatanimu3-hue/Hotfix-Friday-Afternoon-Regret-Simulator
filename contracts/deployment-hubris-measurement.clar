;; title: deployment-hubris-measurement
;; version: 1.0.0
;; summary: Measures confidence level in deployments, particularly "just a one-liner" changes
;; description: Tracks deployment confidence scores, timing, outcomes, and calculates hubris index

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-deployment (err u101))
(define-constant err-deployment-not-found (err u102))
(define-constant err-invalid-confidence (err u103))
(define-constant err-invalid-day (err u104))
(define-constant err-invalid-hour (err u105))
(define-constant err-already-finalized (err u106))

;; Friday is day 4 (0=Monday, 4=Friday)
(define-constant friday-day u4)
(define-constant dangerous-hour-start u16)
(define-constant dangerous-hour-end u18)

;; Maximum confidence level
(define-constant max-confidence u100)

;; Data Variables
(define-data-var deployment-counter uint u0)
(define-data-var total-deployments uint u0)
(define-data-var total-incidents uint u0)
(define-data-var friday-afternoon-deployments uint u0)
(define-data-var successful-deployments uint u0)

;; Data Maps
(define-map deployments
  { deployment-id: uint }
  {
    deployer: principal,
    confidence-level: uint,
    day-of-week: uint,
    hour: uint,
    is-tested: bool,
    outcome: (string-ascii 20),
    timestamp: uint,
    is-finalized: bool
  }
)

(define-map deployer-stats
  { deployer: principal }
  {
    total-deploys: uint,
    successful-deploys: uint,
    failed-deploys: uint,
    average-confidence: uint,
    hubris-score: uint
  }
)

(define-map hubris-index
  { deployment-id: uint }
  {
    calculated-risk: uint,
    actual-outcome-score: uint,
    hubris-delta: int
  }
)

;; Private Functions

(define-private (is-friday-afternoon (day uint) (hour uint))
  (and 
    (is-eq day friday-day)
    (and 
      (>= hour dangerous-hour-start)
      (<= hour dangerous-hour-end)
    )
  )
)

(define-private (calculate-risk-score (confidence uint) (day uint) (hour uint) (is-tested bool))
  (let
    (
      (base-risk (- max-confidence confidence))
      (timing-multiplier (if (is-friday-afternoon day hour) u2 u1))
      (testing-factor (if is-tested u0 u30))
    )
    (+ (* base-risk timing-multiplier) testing-factor)
  )
)

(define-private (update-deployer-stats-internal (deployer principal) (success bool) (confidence uint))
  (let
    (
      (current-stats (default-to
        { total-deploys: u0, successful-deploys: u0, failed-deploys: u0, average-confidence: u0, hubris-score: u0 }
        (map-get? deployer-stats { deployer: deployer })
      ))
      (new-total (+ (get total-deploys current-stats) u1))
      (new-successful (if success (+ (get successful-deploys current-stats) u1) (get successful-deploys current-stats)))
      (new-failed (if success (get failed-deploys current-stats) (+ (get failed-deploys current-stats) u1)))
      (new-avg-confidence (/ (+ (* (get average-confidence current-stats) (get total-deploys current-stats)) confidence) new-total))
      (success-rate (if (> new-total u0) (/ (* new-successful u100) new-total) u0))
      (new-hubris (if (> confidence success-rate) (- confidence success-rate) u0))
    )
    (map-set deployer-stats
      { deployer: deployer }
      {
        total-deploys: new-total,
        successful-deploys: new-successful,
        failed-deploys: new-failed,
        average-confidence: new-avg-confidence,
        hubris-score: new-hubris
      }
    )
  )
)

;; Public Functions

(define-public (record-deployment (confidence uint) (day uint) (hour uint) (is-tested bool))
  (let
    (
      (deployment-id (var-get deployment-counter))
      (current-time stacks-block-height)
    )
    (asserts! (<= confidence max-confidence) err-invalid-confidence)
    (asserts! (<= day u6) err-invalid-day)
    (asserts! (<= hour u23) err-invalid-hour)
    
    (map-set deployments
      { deployment-id: deployment-id }
      {
        deployer: tx-sender,
        confidence-level: confidence,
        day-of-week: day,
        hour: hour,
        is-tested: is-tested,
        outcome: "pending",
        timestamp: current-time,
        is-finalized: false
      }
    )
    
    (var-set deployment-counter (+ deployment-id u1))
    (var-set total-deployments (+ (var-get total-deployments) u1))
    
    (if (is-friday-afternoon day hour)
      (var-set friday-afternoon-deployments (+ (var-get friday-afternoon-deployments) u1))
      true
    )
    
    (ok deployment-id)
  )
)

(define-public (finalize-deployment (deployment-id uint) (outcome (string-ascii 20)))
  (let
    (
      (deployment (unwrap! (map-get? deployments { deployment-id: deployment-id }) err-deployment-not-found))
    )
    (asserts! (is-eq (get deployer deployment) tx-sender) err-owner-only)
    (asserts! (not (get is-finalized deployment)) err-already-finalized)
    
    (let
      (
        (is-success (is-eq outcome "success"))
        (calculated-risk (calculate-risk-score 
          (get confidence-level deployment)
          (get day-of-week deployment)
          (get hour deployment)
          (get is-tested deployment)
        ))
        (outcome-score (if is-success u0 u100))
        (hubris-delta (- (to-int outcome-score) (to-int calculated-risk)))
      )
      (map-set deployments
        { deployment-id: deployment-id }
        (merge deployment { outcome: outcome, is-finalized: true })
      )
      
      (map-set hubris-index
        { deployment-id: deployment-id }
        {
          calculated-risk: calculated-risk,
          actual-outcome-score: outcome-score,
          hubris-delta: hubris-delta
        }
      )
      
      (if is-success
        (var-set successful-deployments (+ (var-get successful-deployments) u1))
        (var-set total-incidents (+ (var-get total-incidents) u1))
      )
      
      (update-deployer-stats-internal tx-sender is-success (get confidence-level deployment))
      
      (ok true)
    )
  )
)

;; Read-Only Functions

(define-read-only (get-deployment (deployment-id uint))
  (ok (map-get? deployments { deployment-id: deployment-id }))
)

(define-read-only (get-hubris-index (deployment-id uint))
  (ok (map-get? hubris-index { deployment-id: deployment-id }))
)

(define-read-only (get-deployer-stats (deployer principal))
  (ok (map-get? deployer-stats { deployer: deployer }))
)

(define-read-only (calculate-deployment-risk (confidence uint) (day uint) (hour uint) (is-tested bool))
  (begin
    (asserts! (<= confidence max-confidence) err-invalid-confidence)
    (asserts! (<= day u6) err-invalid-day)
    (asserts! (<= hour u23) err-invalid-hour)
    (ok (calculate-risk-score confidence day hour is-tested))
  )
)

(define-read-only (is-dangerous-time (day uint) (hour uint))
  (ok (is-friday-afternoon day hour))
)

(define-read-only (get-global-stats)
  (ok {
    total-deployments: (var-get total-deployments),
    successful-deployments: (var-get successful-deployments),
    total-incidents: (var-get total-incidents),
    friday-afternoon-deployments: (var-get friday-afternoon-deployments),
    success-rate: (if (> (var-get total-deployments) u0)
      (/ (* (var-get successful-deployments) u100) (var-get total-deployments))
      u0
    )
  })
)

(define-read-only (get-deployment-counter)
  (ok (var-get deployment-counter))
)

