;; title: weekend-on-call-curse-activation
;; version: 1.0.0
;; summary: Analyzes correlation between Friday deployments and weekend incidents
;; description: Tracks weekend incidents, correlates with Friday deployments, and calculates curse probability

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-incident-not-found (err u201))
(define-constant err-invalid-severity (err u202))
(define-constant err-invalid-deployment-ref (err u203))
(define-constant err-already-resolved (err u204))
(define-constant err-invalid-timestamp (err u205))

;; Day constants
(define-constant friday u4)
(define-constant saturday u5)
(define-constant sunday u6)

;; Severity levels (1-5)
(define-constant min-severity u1)
(define-constant max-severity u5)

;; Curse thresholds
(define-constant curse-threshold u70)
(define-constant high-risk-threshold u50)

;; Data Variables
(define-data-var incident-counter uint u0)
(define-data-var total-incidents uint u0)
(define-data-var weekend-incidents uint u0)
(define-data-var friday-linked-incidents uint u0)
(define-data-var total-resolution-time uint u0)

;; Data Maps
(define-map incidents
  { incident-id: uint }
  {
    reporter: principal,
    linked-deployment: uint,
    occurred-at: uint,
    day-of-week: uint,
    severity: uint,
    time-to-resolution: uint,
    was-friday-deploy: bool,
    description: (string-ascii 100),
    is-resolved: bool
  }
)

(define-map deployment-incident-correlation
  { deployment-id: uint }
  {
    incident-count: uint,
    total-severity: uint,
    first-incident-time: uint,
    last-incident-time: uint,
    curse-score: uint
  }
)

(define-map reporter-stats
  { reporter: principal }
  {
    total-reports: uint,
    weekend-reports: uint,
    average-severity: uint,
    total-downtime: uint
  }
)

(define-map curse-activation-history
  { week-number: uint }
  {
    friday-deploys: uint,
    weekend-incidents: uint,
    curse-probability: uint,
    total-downtime: uint
  }
)

;; Private Functions

(define-private (is-weekend (day uint))
  (or (is-eq day saturday) (is-eq day sunday))
)

(define-private (calculate-curse-probability (friday-deploy bool) (severity uint) (time-since-deploy uint))
  (let
    (
      (base-probability (if friday-deploy u50 u10))
      (severity-multiplier severity)
      (time-factor (if (<= time-since-deploy u72) u20 u0))
    )
    (+ base-probability (* severity-multiplier u5) time-factor)
  )
)

(define-private (calculate-time-to-incident (deploy-time uint) (incident-time uint))
  (if (>= incident-time deploy-time)
    (- incident-time deploy-time)
    u0
  )
)

(define-private (update-reporter-stats-internal (reporter principal) (is-weekend-report bool) (severity uint) (resolution-time uint))
  (let
    (
      (current-stats (default-to
        { total-reports: u0, weekend-reports: u0, average-severity: u0, total-downtime: u0 }
        (map-get? reporter-stats { reporter: reporter })
      ))
      (new-total (+ (get total-reports current-stats) u1))
      (new-weekend (if is-weekend-report (+ (get weekend-reports current-stats) u1) (get weekend-reports current-stats)))
      (new-avg-severity (/ (+ (* (get average-severity current-stats) (get total-reports current-stats)) severity) new-total))
      (new-downtime (+ (get total-downtime current-stats) resolution-time))
    )
    (map-set reporter-stats
      { reporter: reporter }
      {
        total-reports: new-total,
        weekend-reports: new-weekend,
        average-severity: new-avg-severity,
        total-downtime: new-downtime
      }
    )
  )
)

(define-private (update-deployment-correlation (deployment-id uint) (severity uint) (incident-time uint) (curse-score uint))
  (let
    (
      (current-corr (default-to
        { incident-count: u0, total-severity: u0, first-incident-time: u0, last-incident-time: u0, curse-score: u0 }
        (map-get? deployment-incident-correlation { deployment-id: deployment-id })
      ))
      (is-first (is-eq (get incident-count current-corr) u0))
      (new-count (+ (get incident-count current-corr) u1))
      (new-total-severity (+ (get total-severity current-corr) severity))
      (new-first-time (if is-first incident-time (get first-incident-time current-corr)))
    )
    (map-set deployment-incident-correlation
      { deployment-id: deployment-id }
      {
        incident-count: new-count,
        total-severity: new-total-severity,
        first-incident-time: new-first-time,
        last-incident-time: incident-time,
        curse-score: curse-score
      }
    )
  )
)

;; Public Functions

(define-public (report-incident (linked-deployment uint) (day uint) (severity uint) (was-friday-deploy bool) (description (string-ascii 100)))
  (let
    (
      (incident-id (var-get incident-counter))
      (current-time stacks-block-height)
    )
    (asserts! (and (>= severity min-severity) (<= severity max-severity)) err-invalid-severity)
    (asserts! (<= day u6) err-invalid-deployment-ref)
    
    (let
      (
        (curse-prob (calculate-curse-probability was-friday-deploy severity u24))
      )
      (map-set incidents
        { incident-id: incident-id }
        {
          reporter: tx-sender,
          linked-deployment: linked-deployment,
          occurred-at: current-time,
          day-of-week: day,
          severity: severity,
          time-to-resolution: u0,
          was-friday-deploy: was-friday-deploy,
          description: description,
          is-resolved: false
        }
      )
      
      (var-set incident-counter (+ incident-id u1))
      (var-set total-incidents (+ (var-get total-incidents) u1))
      
      (if (is-weekend day)
        (var-set weekend-incidents (+ (var-get weekend-incidents) u1))
        true
      )
      
      (if was-friday-deploy
        (var-set friday-linked-incidents (+ (var-get friday-linked-incidents) u1))
        true
      )
      
      (update-deployment-correlation linked-deployment severity current-time curse-prob)
      
      (ok incident-id)
    )
  )
)

(define-public (resolve-incident (incident-id uint) (resolution-time uint))
  (let
    (
      (incident (unwrap! (map-get? incidents { incident-id: incident-id }) err-incident-not-found))
    )
    (asserts! (is-eq (get reporter incident) tx-sender) err-owner-only)
    (asserts! (not (get is-resolved incident)) err-already-resolved)
    (asserts! (> resolution-time u0) err-invalid-timestamp)
    
    (map-set incidents
      { incident-id: incident-id }
      (merge incident { time-to-resolution: resolution-time, is-resolved: true })
    )
    
    (var-set total-resolution-time (+ (var-get total-resolution-time) resolution-time))
    
    (update-reporter-stats-internal 
      tx-sender 
      (is-weekend (get day-of-week incident)) 
      (get severity incident) 
      resolution-time
    )
    
    (ok true)
  )
)

(define-public (record-weekly-curse (week-number uint) (friday-deploys uint) (weekend-incidents-count uint) (total-downtime uint))
  (let
    (
      (curse-prob (if (> friday-deploys u0)
        (/ (* weekend-incidents-count u100) friday-deploys)
        u0
      ))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set curse-activation-history
      { week-number: week-number }
      {
        friday-deploys: friday-deploys,
        weekend-incidents: weekend-incidents-count,
        curse-probability: curse-prob,
        total-downtime: total-downtime
      }
    )
    
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-incident (incident-id uint))
  (ok (map-get? incidents { incident-id: incident-id }))
)

(define-read-only (get-deployment-correlation (deployment-id uint))
  (ok (map-get? deployment-incident-correlation { deployment-id: deployment-id }))
)

(define-read-only (get-reporter-stats (reporter principal))
  (ok (map-get? reporter-stats { reporter: reporter }))
)

(define-read-only (get-weekly-curse (week-number uint))
  (ok (map-get? curse-activation-history { week-number: week-number }))
)

(define-read-only (calculate-curse-score (friday-deploy bool) (severity uint) (hours-since-deploy uint))
  (begin
    (asserts! (and (>= severity min-severity) (<= severity max-severity)) err-invalid-severity)
    (ok (calculate-curse-probability friday-deploy severity hours-since-deploy))
  )
)

(define-read-only (get-global-incident-stats)
  (ok {
    total-incidents: (var-get total-incidents),
    weekend-incidents: (var-get weekend-incidents),
    friday-linked-incidents: (var-get friday-linked-incidents),
    average-resolution-time: (if (> (var-get total-incidents) u0)
      (/ (var-get total-resolution-time) (var-get total-incidents))
      u0
    ),
    curse-activation-rate: (if (> (var-get weekend-incidents) u0)
      (/ (* (var-get friday-linked-incidents) u100) (var-get weekend-incidents))
      u0
    )
  })
)

(define-read-only (is-curse-activated (curse-probability uint))
  (ok (>= curse-probability curse-threshold))
)

(define-read-only (get-risk-level (curse-probability uint))
  (ok 
    (if (>= curse-probability curse-threshold)
      "critical"
      (if (>= curse-probability high-risk-threshold)
        "high"
        "moderate"
      )
    )
  )
)

(define-read-only (get-incident-counter)
  (ok (var-get incident-counter))
)

