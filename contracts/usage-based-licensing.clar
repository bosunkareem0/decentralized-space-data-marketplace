;; Usage-Based Licensing Contract
;; Automate data licensing and payments, track usage analytics, calculate royalties
;; for data providers, manage subscription models, and enforce usage restrictions

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-INVALID-LICENSE-ID (err u201))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u202))
(define-constant ERR-LICENSE-EXPIRED (err u203))
(define-constant ERR-USAGE-EXCEEDED (err u204))
(define-constant ERR-INVALID-DATA-ID (err u205))
(define-constant ERR-SUBSCRIPTION-NOT-FOUND (err u206))
(define-constant ERR-INVALID-USAGE-TYPE (err u207))
(define-constant ERR-PAYMENT-FAILED (err u208))

;; Data structures
(define-map active-licenses
  { license-id: uint }
  {
    data-id: uint,
    licensee: principal,
    provider: principal,
    license-type: (string-ascii 50),
    start-date: uint,
    expiration-date: uint,
    usage-limit: uint,
    current-usage: uint,
    payment-amount: uint,
    status: (string-ascii 20),
    commercial-use: bool,
    geographic-restriction: (string-ascii 200),
    purpose: (string-ascii 200)
  }
)

(define-map usage-analytics
  { license-id: uint, usage-id: uint }
  {
    usage-type: (string-ascii 50),
    usage-date: uint,
    data-processed: uint,
    processing-time: uint,
    user-location: (string-ascii 100),
    application-type: (string-ascii 100),
    quality-feedback: uint,
    compliance-verified: bool
  }
)

(define-map subscription-plans
  { plan-id: uint }
  {
    plan-name: (string-ascii 100),
    provider: principal,
    monthly-price: uint,
    data-allowance: uint,
    feature-set: (string-ascii 300),
    support-level: (string-ascii 50),
    commercial-rights: bool,
    priority-access: bool,
    creation-date: uint,
    is-active: bool
  }
)

(define-map user-subscriptions
  { subscriber: principal, plan-id: uint }
  {
    subscription-start: uint,
    subscription-end: uint,
    monthly-usage: uint,
    total-payments: uint,
    last-payment: uint,
    auto-renewal: bool,
    status: (string-ascii 20)
  }
)

(define-map royalty-distributions
  { provider: principal, period: uint }
  {
    total-revenue: uint,
    license-count: uint,
    usage-volume: uint,
    platform-fee: uint,
    net-royalty: uint,
    payment-status: (string-ascii 20),
    payment-date: uint
  }
)

(define-map pricing-tiers
  { data-id: uint, tier: uint }
  {
    min-usage: uint,
    max-usage: uint,
    price-per-unit: uint,
    bulk-discount: uint,
    enterprise-pricing: bool
  }
)

(define-map compliance-monitoring
  { license-id: uint }
  {
    compliance-score: uint,
    violations-detected: uint,
    last-audit-date: uint,
    restriction-violations: (string-ascii 300),
    remediation-status: (string-ascii 100),
    warning-issued: bool
  }
)

;; Data variables
(define-data-var next-license-id uint u1)
(define-data-var next-usage-id uint u1)
(define-data-var next-plan-id uint u1)
(define-data-var platform-fee-rate uint u250) ;; 2.5%
(define-data-var min-license-duration uint u1440) ;; ~1 day
(define-data-var max-license-duration uint u525600) ;; ~1 year

;; Private functions
(define-private (calculate-license-price (data-id uint) (usage-limit uint) (duration uint))
  (let (
    (base-price u1000) ;; Simplified - would get from data registry
    (duration-multiplier (/ duration u1440)) ;; Per day
    (usage-multiplier (if (> usage-limit u1000) u2 u1))
  )
    (* (* base-price duration-multiplier) usage-multiplier)
  )
)

(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-rate)) u10000)
)

(define-private (is-license-valid (license-id uint))
  (match (map-get? active-licenses { license-id: license-id })
    license
    (and
      (is-eq (get status license) "active")
      (> (get expiration-date license) block-height)
      (< (get current-usage license) (get usage-limit license))
    )
    false
  )
)

(define-private (update-usage-analytics (license-id uint) (usage-type (string-ascii 50)) (data-processed uint))
  (let (
    (usage-id (var-get next-usage-id))
  )
    (map-set usage-analytics
      { license-id: license-id, usage-id: usage-id }
      {
        usage-type: usage-type,
        usage-date: block-height,
        data-processed: data-processed,
        processing-time: u0,
        user-location: "unknown",
        application-type: "general",
        quality-feedback: u0,
        compliance-verified: true
      }
    )
    (var-set next-usage-id (+ usage-id u1))
    (ok usage-id)
  )
)

;; Public functions
(define-public (create-instant-license
  (data-id uint)
  (license-type (string-ascii 50))
  (usage-limit uint)
  (duration uint)
  (commercial-use bool)
  (purpose (string-ascii 200))
)
  (let (
    (license-id (var-get next-license-id))
    (licensee tx-sender)
    (license-price (calculate-license-price data-id usage-limit duration))
    (platform-fee (calculate-platform-fee license-price))
  )
    ;; Validate inputs
    (asserts! (> data-id u0) ERR-INVALID-DATA-ID)
    (asserts! (and (>= duration (var-get min-license-duration))
                  (<= duration (var-get max-license-duration))) ERR-INVALID-LICENSE-ID)
    (asserts! (> usage-limit u0) ERR-INVALID-USAGE-TYPE)
    
    ;; Create license
    (map-set active-licenses
      { license-id: license-id }
      {
        data-id: data-id,
        licensee: licensee,
        provider: 'SP000000000000000000002Q6VF78, ;; Would get from data registry
        license-type: license-type,
        start-date: block-height,
        expiration-date: (+ block-height duration),
        usage-limit: usage-limit,
        current-usage: u0,
        payment-amount: license-price,
        status: "active",
        commercial-use: commercial-use,
        geographic-restriction: "",
        purpose: purpose
      }
    )
    
    ;; Initialize compliance monitoring
    (map-set compliance-monitoring
      { license-id: license-id }
      {
        compliance-score: u100,
        violations-detected: u0,
        last-audit-date: block-height,
        restriction-violations: "",
        remediation-status: "compliant",
        warning-issued: false
      }
    )
    
    ;; Increment license ID
    (var-set next-license-id (+ license-id u1))
    (ok license-id)
  )
)

(define-public (record-data-usage
  (license-id uint)
  (usage-type (string-ascii 50))
  (data-processed uint)
  (application-type (string-ascii 100))
)
  (let (
    (license (unwrap! (map-get? active-licenses { license-id: license-id }) ERR-INVALID-LICENSE-ID))
  )
    ;; Validate license and usage
    (asserts! (is-eq tx-sender (get licensee license)) ERR-UNAUTHORIZED)
    (asserts! (is-license-valid license-id) ERR-LICENSE-EXPIRED)
    (asserts! (< (+ (get current-usage license) data-processed) (get usage-limit license)) ERR-USAGE-EXCEEDED)
    
    ;; Update license usage
    (map-set active-licenses
      { license-id: license-id }
      (merge license { current-usage: (+ (get current-usage license) data-processed) })
    )
    
    ;; Record usage analytics
    (update-usage-analytics license-id usage-type data-processed)
  )
)

(define-public (create-subscription-plan
  (plan-name (string-ascii 100))
  (monthly-price uint)
  (data-allowance uint)
  (feature-set (string-ascii 300))
  (commercial-rights bool)
)
  (let (
    (plan-id (var-get next-plan-id))
    (provider tx-sender)
  )
    (asserts! (> (len plan-name) u0) ERR-INVALID-LICENSE-ID)
    (asserts! (> monthly-price u0) ERR-INSUFFICIENT-PAYMENT)
    (asserts! (> data-allowance u0) ERR-INVALID-USAGE-TYPE)
    
    (map-set subscription-plans
      { plan-id: plan-id }
      {
        plan-name: plan-name,
        provider: provider,
        monthly-price: monthly-price,
        data-allowance: data-allowance,
        feature-set: feature-set,
        support-level: "standard",
        commercial-rights: commercial-rights,
        priority-access: false,
        creation-date: block-height,
        is-active: true
      }
    )
    
    (var-set next-plan-id (+ plan-id u1))
    (ok plan-id)
  )
)

(define-public (subscribe-to-plan (plan-id uint) (duration-months uint))
  (let (
    (plan (unwrap! (map-get? subscription-plans { plan-id: plan-id }) ERR-SUBSCRIPTION-NOT-FOUND))
    (subscriber tx-sender)
    (total-cost (* (get monthly-price plan) duration-months))
  )
    (asserts! (get is-active plan) ERR-SUBSCRIPTION-NOT-FOUND)
    (asserts! (and (> duration-months u0) (<= duration-months u12)) ERR-INVALID-LICENSE-ID)
    
    ;; Create subscription
    (map-set user-subscriptions
      { subscriber: subscriber, plan-id: plan-id }
      {
        subscription-start: block-height,
        subscription-end: (+ block-height (* duration-months u43800)), ;; ~30 days per month
        monthly-usage: u0,
        total-payments: total-cost,
        last-payment: block-height,
        auto-renewal: false,
        status: "active"
      }
    )
    (ok true)
  )
)

(define-public (process-subscription-usage
  (plan-id uint)
  (usage-amount uint)
  (usage-type (string-ascii 50))
)
  (let (
    (subscription (unwrap! (map-get? user-subscriptions { subscriber: tx-sender, plan-id: plan-id })
                          ERR-SUBSCRIPTION-NOT-FOUND))
    (plan (unwrap! (map-get? subscription-plans { plan-id: plan-id }) ERR-SUBSCRIPTION-NOT-FOUND))
  )
    (asserts! (is-eq (get status subscription) "active") ERR-SUBSCRIPTION-NOT-FOUND)
    (asserts! (> (get subscription-end subscription) block-height) ERR-LICENSE-EXPIRED)
    (asserts! (< (+ (get monthly-usage subscription) usage-amount)
                (get data-allowance plan)) ERR-USAGE-EXCEEDED)
    
    ;; Update subscription usage
    (map-set user-subscriptions
      { subscriber: tx-sender, plan-id: plan-id }
      (merge subscription { monthly-usage: (+ (get monthly-usage subscription) usage-amount) })
    )
    (ok true)
  )
)

(define-public (calculate-royalty-distribution
  (provider principal)
  (period uint)
)
  (let (
    (total-revenue u10000) ;; Simplified - would calculate from actual data
    (license-count u50)
    (usage-volume u1000000)
    (platform-fee (calculate-platform-fee total-revenue))
    (net-royalty (- total-revenue platform-fee))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    
    (map-set royalty-distributions
      { provider: provider, period: period }
      {
        total-revenue: total-revenue,
        license-count: license-count,
        usage-volume: usage-volume,
        platform-fee: platform-fee,
        net-royalty: net-royalty,
        payment-status: "pending",
        payment-date: u0
      }
    )
    (ok net-royalty)
  )
)

(define-public (enforce-compliance-check (license-id uint))
  (let (
    (license (unwrap! (map-get? active-licenses { license-id: license-id }) ERR-INVALID-LICENSE-ID))
    (compliance (unwrap! (map-get? compliance-monitoring { license-id: license-id })
                        ERR-INVALID-LICENSE-ID))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    
    ;; Simplified compliance check
    (let (
      (usage-ratio (if (> (get usage-limit license) u0)
                     (/ (* (get current-usage license) u100) (get usage-limit license))
                     u0))
      (new-score (if (> usage-ratio u90) u50 u100))
    )
      (map-set compliance-monitoring
        { license-id: license-id }
        (merge compliance {
          compliance-score: new-score,
          last-audit-date: block-height,
          warning-issued: (< new-score u80)
        })
      )
      (ok new-score)
    )
  )
)

(define-public (revoke-license (license-id uint) (reason (string-ascii 200)))
  (let (
    (license (unwrap! (map-get? active-licenses { license-id: license-id }) ERR-INVALID-LICENSE-ID))
  )
    (asserts! (or (is-eq tx-sender CONTRACT-OWNER)
                 (is-eq tx-sender (get provider license))) ERR-UNAUTHORIZED)
    
    (map-set active-licenses
      { license-id: license-id }
      (merge license { status: "revoked" })
    )
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-license-details (license-id uint))
  (map-get? active-licenses { license-id: license-id })
)

(define-read-only (get-usage-analytics (license-id uint) (usage-id uint))
  (map-get? usage-analytics { license-id: license-id, usage-id: usage-id })
)

(define-read-only (get-subscription-plan (plan-id uint))
  (map-get? subscription-plans { plan-id: plan-id })
)

(define-read-only (get-user-subscription (subscriber principal) (plan-id uint))
  (map-get? user-subscriptions { subscriber: subscriber, plan-id: plan-id })
)

(define-read-only (get-royalty-info (provider principal) (period uint))
  (map-get? royalty-distributions { provider: provider, period: period })
)

(define-read-only (get-compliance-status (license-id uint))
  (map-get? compliance-monitoring { license-id: license-id })
)

(define-read-only (calculate-usage-cost (data-id uint) (usage-amount uint))
  (let (
    (base-rate u10) ;; Per unit cost
    (volume-discount (if (> usage-amount u1000) u20 u0))
  )
    (- (* usage-amount base-rate) (/ (* (* usage-amount base-rate) volume-discount) u100))
  )
)

(define-read-only (get-license-summary (license-id uint))
  (match (map-get? active-licenses { license-id: license-id })
    license
    (let (
      (compliance (map-get? compliance-monitoring { license-id: license-id }))
    )
      {
        license-id: license-id,
        licensee: (get licensee license),
        data-id: (get data-id license),
        status: (get status license),
        usage-remaining: (- (get usage-limit license) (get current-usage license)),
        days-remaining: (if (> (get expiration-date license) block-height)
                          (/ (- (get expiration-date license) block-height) u1440)
                          u0),
        commercial-use: (get commercial-use license),
        compliance-score: (match compliance c (get compliance-score c) u0),
        payment-amount: (get payment-amount license)
      }
    )
    {
      license-id: license-id,
      licensee: 'SP000000000000000000002Q6VF78,
      data-id: u0,
      status: "not-found",
      usage-remaining: u0,
      days-remaining: u0,
      commercial-use: false,
      compliance-score: u0,
      payment-amount: u0
    }
  )
)


;; title: usage-based-licensing
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

