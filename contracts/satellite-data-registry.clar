;; Satellite Data Registry Contract
;; Catalog satellite imagery and sensor data, manage data quality metadata,
;; handle licensing agreements, track data provenance, and ensure data authenticity

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-INVALID-DATA-ID (err u101))
(define-constant ERR-DATA-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-METADATA (err u103))
(define-constant ERR-INVALID-QUALITY-SCORE (err u104))
(define-constant ERR-PROVIDER-NOT-FOUND (err u105))
(define-constant ERR-INVALID-COORDINATES (err u106))
(define-constant ERR-INVALID-TIMESTAMP (err u107))
(define-constant ERR-CERTIFICATION-FAILED (err u108))

;; Data structures
(define-map data-assets
  { data-id: uint }
  {
    provider: principal,
    asset-name: (string-ascii 100),
    asset-type: (string-ascii 50),
    satellite-source: (string-ascii 50),
    capture-date: uint,
    spatial-resolution: uint,
    spectral-bands: (string-ascii 200),
    coverage-area: (string-ascii 200),
    file-format: (string-ascii 20),
    file-size: uint,
    quality-score: uint,
    certification-level: uint,
    registration-date: uint,
    is-active: bool
  }
)

(define-map data-metadata
  { data-id: uint }
  {
    geolocation: (string-ascii 200),
    acquisition-parameters: (string-ascii 500),
    processing-level: (string-ascii 50),
    cloud-coverage: uint,
    sun-elevation: uint,
    sensor-type: (string-ascii 100),
    calibration-status: (string-ascii 50),
    accuracy-assessment: (string-ascii 200)
  }
)

(define-map licensing-templates
  { template-id: uint }
  {
    template-name: (string-ascii 100),
    license-type: (string-ascii 50),
    usage-restrictions: (string-ascii 500),
    geographic-restrictions: (string-ascii 200),
    time-restrictions: uint,
    commercial-use: bool,
    redistribution-allowed: bool,
    attribution-required: bool,
    creator: principal,
    creation-date: uint
  }
)

(define-map data-licensing
  { data-id: uint }
  {
    template-id: uint,
    base-price: uint,
    currency-type: (string-ascii 10),
    pricing-model: (string-ascii 50),
    bulk-discount: uint,
    educational-discount: uint,
    government-discount: uint,
    subscription-available: bool
  }
)

(define-map provenance-chain
  { data-id: uint, chain-index: uint }
  {
    previous-owner: (optional principal),
    current-owner: principal,
    transfer-date: uint,
    operation-type: (string-ascii 50),
    verification-hash: (string-ascii 64),
    notes: (string-ascii 200)
  }
)

(define-map data-providers
  { provider: principal }
  {
    organization-name: (string-ascii 100),
    registration-date: uint,
    verification-status: (string-ascii 20),
    total-assets: uint,
    reputation-score: uint,
    contact-info: (string-ascii 200),
    certifications: (string-ascii 300),
    specializations: (string-ascii 200)
  }
)

(define-map quality-assessments
  { data-id: uint }
  {
    spatial-accuracy: uint,
    temporal-accuracy: uint,
    spectral-accuracy: uint,
    completeness: uint,
    consistency: uint,
    lineage: (string-ascii 200),
    assessment-date: uint,
    assessor: principal,
    certification-body: (string-ascii 100)
  }
)

;; Data variables
(define-data-var next-data-id uint u1)
(define-data-var next-template-id uint u1)
(define-data-var min-quality-score uint u60)
(define-data-var max-file-size uint u10000000000) ;; 10GB in bytes
(define-data-var platform-fee-rate uint u250) ;; 2.5%

;; Private functions
(define-private (is-valid-coordinates (coordinates (string-ascii 200)))
  ;; Simplified validation - in practice would parse and validate coordinate format
  (and (> (len coordinates) u10) (< (len coordinates) u200))
)

(define-private (is-valid-timestamp (timestamp uint))
  (and (> timestamp u0) (<= timestamp block-height))
)

(define-private (calculate-reputation-score (provider principal))
  (let (
    (provider-data (unwrap! (map-get? data-providers { provider: provider }) u0))
    (total-assets (get total-assets provider-data))
    (base-score (get reputation-score provider-data))
  )
    (if (> total-assets u10)
      (+ base-score u50)
      base-score
    )
  )
)

(define-private (verify-data-integrity (data-id uint) (verification-hash (string-ascii 64)))
  ;; Simplified integrity check - in practice would use cryptographic verification
  (and (> (len verification-hash) u40) (< (len verification-hash) u65))
)

;; Public functions
(define-public (register-data-provider 
  (organization-name (string-ascii 100))
  (contact-info (string-ascii 200))
  (specializations (string-ascii 200))
)
  (let (
    (provider tx-sender)
  )
    (asserts! (> (len organization-name) u0) ERR-INVALID-METADATA)
    (asserts! (is-none (map-get? data-providers { provider: provider })) ERR-DATA-ALREADY-EXISTS)
    
    (map-set data-providers
      { provider: provider }
      {
        organization-name: organization-name,
        registration-date: block-height,
        verification-status: "pending",
        total-assets: u0,
        reputation-score: u100,
        contact-info: contact-info,
        certifications: "",
        specializations: specializations
      }
    )
    (ok provider)
  )
)

(define-public (register-data-asset
  (asset-name (string-ascii 100))
  (asset-type (string-ascii 50))
  (satellite-source (string-ascii 50))
  (capture-date uint)
  (spatial-resolution uint)
  (spectral-bands (string-ascii 200))
  (coverage-area (string-ascii 200))
  (file-format (string-ascii 20))
  (file-size uint)
)
  (let (
    (data-id (var-get next-data-id))
    (provider tx-sender)
  )
    ;; Validate inputs
    (asserts! (> (len asset-name) u0) ERR-INVALID-METADATA)
    (asserts! (is-valid-timestamp capture-date) ERR-INVALID-TIMESTAMP)
    (asserts! (is-valid-coordinates coverage-area) ERR-INVALID-COORDINATES)
    (asserts! (<= file-size (var-get max-file-size)) ERR-INVALID-METADATA)
    (asserts! (is-some (map-get? data-providers { provider: provider })) ERR-PROVIDER-NOT-FOUND)
    
    ;; Register data asset
    (map-set data-assets
      { data-id: data-id }
      {
        provider: provider,
        asset-name: asset-name,
        asset-type: asset-type,
        satellite-source: satellite-source,
        capture-date: capture-date,
        spatial-resolution: spatial-resolution,
        spectral-bands: spectral-bands,
        coverage-area: coverage-area,
        file-format: file-format,
        file-size: file-size,
        quality-score: u0,
        certification-level: u0,
        registration-date: block-height,
        is-active: true
      }
    )
    
    ;; Initialize provenance chain
    (map-set provenance-chain
      { data-id: data-id, chain-index: u0 }
      {
        previous-owner: none,
        current-owner: provider,
        transfer-date: block-height,
        operation-type: "registration",
        verification-hash: "",
        notes: "Initial data asset registration"
      }
    )
    
    ;; Update provider statistics
    (let (
      (provider-data (unwrap! (map-get? data-providers { provider: provider }) ERR-PROVIDER-NOT-FOUND))
    )
      (map-set data-providers
        { provider: provider }
        (merge provider-data { total-assets: (+ (get total-assets provider-data) u1) })
      )
    )
    
    ;; Increment data ID
    (var-set next-data-id (+ data-id u1))
    (ok data-id)
  )
)

(define-public (add-metadata
  (data-id uint)
  (geolocation (string-ascii 200))
  (acquisition-parameters (string-ascii 500))
  (processing-level (string-ascii 50))
  (cloud-coverage uint)
  (sun-elevation uint)
  (sensor-type (string-ascii 100))
)
  (let (
    (asset (unwrap! (map-get? data-assets { data-id: data-id }) ERR-INVALID-DATA-ID))
  )
    (asserts! (is-eq tx-sender (get provider asset)) ERR-UNAUTHORIZED)
    (asserts! (<= cloud-coverage u100) ERR-INVALID-METADATA)
    (asserts! (<= sun-elevation u90) ERR-INVALID-METADATA)
    
    (map-set data-metadata
      { data-id: data-id }
      {
        geolocation: geolocation,
        acquisition-parameters: acquisition-parameters,
        processing-level: processing-level,
        cloud-coverage: cloud-coverage,
        sun-elevation: sun-elevation,
        sensor-type: sensor-type,
        calibration-status: "calibrated",
        accuracy-assessment: "pending"
      }
    )
    (ok true)
  )
)

(define-public (create-licensing-template
  (template-name (string-ascii 100))
  (license-type (string-ascii 50))
  (usage-restrictions (string-ascii 500))
  (commercial-use bool)
  (redistribution-allowed bool)
  (attribution-required bool)
)
  (let (
    (template-id (var-get next-template-id))
    (creator tx-sender)
  )
    (asserts! (> (len template-name) u0) ERR-INVALID-METADATA)
    
    (map-set licensing-templates
      { template-id: template-id }
      {
        template-name: template-name,
        license-type: license-type,
        usage-restrictions: usage-restrictions,
        geographic-restrictions: "",
        time-restrictions: u0,
        commercial-use: commercial-use,
        redistribution-allowed: redistribution-allowed,
        attribution-required: attribution-required,
        creator: creator,
        creation-date: block-height
      }
    )
    
    (var-set next-template-id (+ template-id u1))
    (ok template-id)
  )
)

(define-public (set-data-licensing
  (data-id uint)
  (template-id uint)
  (base-price uint)
  (pricing-model (string-ascii 50))
  (bulk-discount uint)
)
  (let (
    (asset (unwrap! (map-get? data-assets { data-id: data-id }) ERR-INVALID-DATA-ID))
    (template (unwrap! (map-get? licensing-templates { template-id: template-id }) ERR-INVALID-METADATA))
  )
    (asserts! (is-eq tx-sender (get provider asset)) ERR-UNAUTHORIZED)
    (asserts! (> base-price u0) ERR-INVALID-METADATA)
    (asserts! (<= bulk-discount u50) ERR-INVALID-METADATA)
    
    (map-set data-licensing
      { data-id: data-id }
      {
        template-id: template-id,
        base-price: base-price,
        currency-type: "STX",
        pricing-model: pricing-model,
        bulk-discount: bulk-discount,
        educational-discount: u20,
        government-discount: u15,
        subscription-available: false
      }
    )
    (ok true)
  )
)

(define-public (certify-data-quality
  (data-id uint)
  (spatial-accuracy uint)
  (temporal-accuracy uint)
  (spectral-accuracy uint)
  (completeness uint)
  (consistency uint)
  (certification-body (string-ascii 100))
)
  (let (
    (asset (unwrap! (map-get? data-assets { data-id: data-id }) ERR-INVALID-DATA-ID))
  )
    ;; Only contract owner or certified assessors can certify
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (and (<= spatial-accuracy u100) (<= temporal-accuracy u100)
                  (<= spectral-accuracy u100) (<= completeness u100)
                  (<= consistency u100)) ERR-INVALID-QUALITY-SCORE)
    
    ;; Calculate overall quality score
    (let (
      (overall-score (/ (+ spatial-accuracy temporal-accuracy spectral-accuracy
                          completeness consistency) u5))
    )
      ;; Record quality assessment
      (map-set quality-assessments
        { data-id: data-id }
        {
          spatial-accuracy: spatial-accuracy,
          temporal-accuracy: temporal-accuracy,
          spectral-accuracy: spectral-accuracy,
          completeness: completeness,
          consistency: consistency,
          lineage: "verified",
          assessment-date: block-height,
          assessor: tx-sender,
          certification-body: certification-body
        }
      )
      
      ;; Update asset with quality score
      (map-set data-assets
        { data-id: data-id }
        (merge asset {
          quality-score: overall-score,
          certification-level: (if (>= overall-score (var-get min-quality-score)) u2 u1)
        })
      )
      
      ;; Add to provenance chain
      (let (
        (chain-length (get-chain-length data-id))
      )
        (map-set provenance-chain
          { data-id: data-id, chain-index: chain-length }
          {
            previous-owner: none,
            current-owner: tx-sender,
            transfer-date: block-height,
            operation-type: "quality-certification",
            verification-hash: "",
            notes: "Quality assessment completed"
          }
        )
      )
      
      (ok overall-score)
    )
  )
)

(define-public (update-provider-verification (provider principal) (status (string-ascii 20)))
  (let (
    (provider-data (unwrap! (map-get? data-providers { provider: provider }) ERR-PROVIDER-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    
    (map-set data-providers
      { provider: provider }
      (merge provider-data { verification-status: status })
    )
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-data-asset (data-id uint))
  (map-get? data-assets { data-id: data-id })
)

(define-read-only (get-data-metadata (data-id uint))
  (map-get? data-metadata { data-id: data-id })
)

(define-read-only (get-licensing-info (data-id uint))
  (map-get? data-licensing { data-id: data-id })
)

(define-read-only (get-licensing-template (template-id uint))
  (map-get? licensing-templates { template-id: template-id })
)

(define-read-only (get-data-provider (provider principal))
  (map-get? data-providers { provider: provider })
)

(define-read-only (get-quality-assessment (data-id uint))
  (map-get? quality-assessments { data-id: data-id })
)

(define-read-only (get-provenance-entry (data-id uint) (chain-index uint))
  (map-get? provenance-chain { data-id: data-id, chain-index: chain-index })
)

(define-read-only (get-chain-length (data-id uint))
  ;; Simplified - would iterate through chain to find actual length
  u1
)

(define-read-only (search-data-by-type (asset-type (string-ascii 50)))
  ;; Simplified search - would implement more sophisticated search functionality
  (ok "search-results")
)

(define-read-only (get-data-summary (data-id uint))
  (match (map-get? data-assets { data-id: data-id })
    asset
    (let (
      (licensing (map-get? data-licensing { data-id: data-id }))
      (metadata (map-get? data-metadata { data-id: data-id }))
      (quality (map-get? quality-assessments { data-id: data-id }))
    )
      {
        data-id: data-id,
        asset-name: (get asset-name asset),
        provider: (get provider asset),
        asset-type: (get asset-type asset),
        quality-score: (get quality-score asset),
        certification-level: (get certification-level asset),
        spatial-resolution: (get spatial-resolution asset),
        capture-date: (get capture-date asset),
        is-active: (get is-active asset),
        has-licensing: (is-some licensing),
        has-metadata: (is-some metadata),
        has-quality-cert: (is-some quality)
      }
    )
    {
      data-id: data-id,
      asset-name: "not-found",
      provider: 'SP000000000000000000002Q6VF78,
      asset-type: "",
      quality-score: u0,
      certification-level: u0,
      spatial-resolution: u0,
      capture-date: u0,
      is-active: false,
      has-licensing: false,
      has-metadata: false,
      has-quality-cert: false
    }
  )
)


;; title: satellite-data-registry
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

