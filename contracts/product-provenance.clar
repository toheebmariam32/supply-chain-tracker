;; Product Provenance Tracker
;; End-to-end supply chain tracking with authenticity verification

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u5001))
(define-constant ERR_PRODUCT_NOT_FOUND (err u5002))
(define-constant ERR_STAKEHOLDER_NOT_FOUND (err u5003))
(define-constant ERR_INVALID_PARAMETERS (err u5004))
(define-constant ERR_CUSTODY_TRANSFER_FAILED (err u5005))
(define-constant ERR_VERIFICATION_FAILED (err u5006))
(define-constant ERR_PRODUCT_ALREADY_EXISTS (err u5007))
(define-constant ERR_INVALID_STATUS (err u5008))
(define-constant ERR_ACCESS_DENIED (err u5009))
(define-constant ERR_LOCATION_UPDATE_FAILED (err u5010))

;; Platform constants
(define-constant MAX_STAKEHOLDERS u100)
(define-constant MAX_LOCATION_HISTORY u500)
(define-constant MAX_PRODUCT_ID_LENGTH u64)
(define-constant MAX_LOCATION_LENGTH u128)
(define-constant VERIFICATION_WINDOW u1440) ;; 10 days in blocks

;; Stakeholder types
(define-constant STAKEHOLDER_MANUFACTURER u1)
(define-constant STAKEHOLDER_DISTRIBUTOR u2)
(define-constant STAKEHOLDER_RETAILER u3)
(define-constant STAKEHOLDER_LOGISTICS u4)
(define-constant STAKEHOLDER_CUSTOMS u5)
(define-constant STAKEHOLDER_CONSUMER u6)

;; Product status
(define-constant STATUS_MANUFACTURED u1)
(define-constant STATUS_IN_TRANSIT u2)
(define-constant STATUS_IN_WAREHOUSE u3)
(define-constant STATUS_AT_RETAILER u4)
(define-constant STATUS_SOLD u5)
(define-constant STATUS_RECALLED u6)
(define-constant STATUS_DESTROYED u7)

;; Transfer reasons
(define-constant TRANSFER_SALE u1)
(define-constant TRANSFER_SHIPMENT u2)
(define-constant TRANSFER_RETURN u3)
(define-constant TRANSFER_RECALL u4)
(define-constant TRANSFER_CUSTOMS u5)

;; Data Variables
(define-data-var product-counter uint u0)
(define-data-var stakeholder-counter uint u0)
(define-data-var location-update-counter uint u0)
(define-data-var verification-counter uint u0)
(define-data-var system-paused bool false)

;; Supply chain stakeholders
(define-map stakeholders
  { stakeholder-id: uint }
  {
    address: principal,
    stakeholder-type: uint,
    name: (string-ascii 128),
    verification-status: bool,
    registration-date: uint,
    country-code: (string-ascii 3),
    license-number: (optional (string-ascii 64)),
    reputation-score: uint
  }
)

;; Product registry
(define-map products
  { product-id: (string-ascii 64) }
  {
    manufacturer-id: uint,
    current-owner-id: uint,
    product-name: (string-ascii 128),
    product-category: (string-ascii 64),
    batch-number: (string-ascii 32),
    manufacturing-date: uint,
    expiry-date: (optional uint),
    product-hash: (buff 32),
    current-status: uint,
    current-location: (string-ascii 128),
    total-transfers: uint,
    last-update: uint
  }
)

;; Location history tracking
(define-map location-history
  { product-id: (string-ascii 64), sequence: uint }
  {
    location: (string-ascii 128),
    timestamp: uint,
    stakeholder-id: uint,
    coordinates: (optional { latitude: int, longitude: int }),
    temperature: (optional int),
    humidity: (optional int),
    notes: (string-ascii 256)
  }
)

;; Custody transfer records
(define-map custody-transfers
  { product-id: (string-ascii 64), transfer-id: uint }
  {
    from-stakeholder: uint,
    to-stakeholder: uint,
    transfer-date: uint,
    transfer-reason: uint,
    transfer-hash: (buff 32),
    shipping-details: (optional (string-ascii 256)),
    verification-required: bool,
    verified: bool
  }
)

;; Product authentication
(define-map product-authentications
  { product-id: (string-ascii 64) }
  {
    authenticity-hash: (buff 32),
    verification-code: (string-ascii 32),
    qr-code-data: (string-ascii 512),
    digital-signature: (buff 64),
    last-verified: uint,
    verification-count: uint
  }
)

;; Stakeholder permissions
(define-map stakeholder-permissions
  { stakeholder-id: uint, product-id: (string-ascii 64) }
  {
    can-update-location: bool,
    can-transfer-custody: bool,
    can-view-history: bool,
    can-verify-authenticity: bool,
    permission-granted: uint,
    permission-expires: (optional uint)
  }
)

;; Product recall information
(define-map product-recalls
  { product-id: (string-ascii 64) }
  {
    recall-reason: (string-ascii 256),
    recall-date: uint,
    recall-authority: uint,
    affected-batch: (string-ascii 32),
    recall-status: uint,
    consumer-notification: bool
  }
)

;; Read-only functions

(define-read-only (get-stakeholder (stakeholder-id uint))
  (map-get? stakeholders { stakeholder-id: stakeholder-id })
)

(define-read-only (get-product (product-id (string-ascii 64)))
  (map-get? products { product-id: product-id })
)

(define-read-only (get-product-location-history (product-id (string-ascii 64)) (sequence uint))
  (map-get? location-history { product-id: product-id, sequence: sequence })
)

(define-read-only (get-custody-transfer (product-id (string-ascii 64)) (transfer-id uint))
  (map-get? custody-transfers { product-id: product-id, transfer-id: transfer-id })
)

(define-read-only (get-product-authentication (product-id (string-ascii 64)))
  (map-get? product-authentications { product-id: product-id })
)

(define-read-only (verify-product-authenticity (product-id (string-ascii 64)) (verification-code (string-ascii 32)))
  (match (get-product-authentication product-id)
    auth-data
    (ok (is-eq (get verification-code auth-data) verification-code))
    (err u0)
  )
)

(define-read-only (get-stakeholder-permissions (stakeholder-id uint) (product-id (string-ascii 64)))
  (map-get? stakeholder-permissions { stakeholder-id: stakeholder-id, product-id: product-id })
)

(define-read-only (get-product-recall (product-id (string-ascii 64)))
  (map-get? product-recalls { product-id: product-id })
)

(define-read-only (get-supply-chain-stats)
  {
    total-products: (var-get product-counter),
    total-stakeholders: (var-get stakeholder-counter),
    total-location-updates: (var-get location-update-counter),
    total-verifications: (var-get verification-counter),
    system-paused: (var-get system-paused)
  }
)

;; Public functions

(define-public (register-stakeholder 
  (stakeholder-type uint) 
  (name (string-ascii 128)) 
  (country-code (string-ascii 3))
  (license-number (optional (string-ascii 64))))
  (let (
    (stakeholder-id (+ (var-get stakeholder-counter) u1))
  )
    (asserts! (not (var-get system-paused)) ERR_NOT_AUTHORIZED)
    (asserts! (<= stakeholder-type STAKEHOLDER_CONSUMER) ERR_INVALID_PARAMETERS)
    (asserts! (>= stakeholder-type STAKEHOLDER_MANUFACTURER) ERR_INVALID_PARAMETERS)
    (asserts! (>= (len name) u3) ERR_INVALID_PARAMETERS)
    
    ;; Register stakeholder
    (map-set stakeholders
      { stakeholder-id: stakeholder-id }
      {
        address: tx-sender,
        stakeholder-type: stakeholder-type,
        name: name,
        verification-status: false,
        registration-date: burn-block-height,
        country-code: country-code,
        license-number: license-number,
        reputation-score: u100
      }
    )
    
    (var-set stakeholder-counter stakeholder-id)
    (ok stakeholder-id)
  )
)

(define-public (register-product 
  (product-id (string-ascii 64))
  (product-name (string-ascii 128))
  (product-category (string-ascii 64))
  (batch-number (string-ascii 32))
  (expiry-date (optional uint))
  (product-hash (buff 32))
  (initial-location (string-ascii 128))
  (manufacturer-id uint))
  (let (
    (manufacturer-data (unwrap! (get-stakeholder manufacturer-id) ERR_STAKEHOLDER_NOT_FOUND))
    (verification-code (unwrap-panic (as-max-len? (unwrap-panic (to-consensus-buff? burn-block-height)) u32)))
  )
    (asserts! (not (var-get system-paused)) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq tx-sender (get address manufacturer-data)) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq (get stakeholder-type manufacturer-data) STAKEHOLDER_MANUFACTURER) ERR_NOT_AUTHORIZED)
    (asserts! (get verification-status manufacturer-data) ERR_ACCESS_DENIED)
    (asserts! (is-none (get-product product-id)) ERR_PRODUCT_ALREADY_EXISTS)
    (asserts! (>= (len product-id) u3) ERR_INVALID_PARAMETERS)
    
    ;; Register product
    (map-set products
      { product-id: product-id }
      {
        manufacturer-id: manufacturer-id,
        current-owner-id: manufacturer-id,
        product-name: product-name,
        product-category: product-category,
        batch-number: batch-number,
        manufacturing-date: burn-block-height,
        expiry-date: expiry-date,
        product-hash: product-hash,
        current-status: STATUS_MANUFACTURED,
        current-location: initial-location,
        total-transfers: u0,
        last-update: burn-block-height
      }
    )
    
    ;; Set up authentication
    (map-set product-authentications
      { product-id: product-id }
      {
        authenticity-hash: product-hash,
        verification-code: (unwrap-panic (as-max-len? verification-code u32)),
        qr-code-data: product-id, ;; Simplified QR code
        digital-signature: (unwrap-panic (as-max-len? (sha512 (concat product-hash verification-code)) u64)),
        last-verified: burn-block-height,
        verification-count: u0
      }
    )
    
    ;; Initial location entry
    (map-set location-history
      { product-id: product-id, sequence: u1 }
      {
        location: initial-location,
        timestamp: burn-block-height,
        stakeholder-id: manufacturer-id,
        coordinates: none,
        temperature: none,
        humidity: none,
        notes: "Product manufactured"
      }
    )
    
    ;; Grant manufacturer permissions
    (map-set stakeholder-permissions
      { stakeholder-id: manufacturer-id, product-id: product-id }
      {
        can-update-location: true,
        can-transfer-custody: true,
        can-view-history: true,
        can-verify-authenticity: true,
        permission-granted: burn-block-height,
        permission-expires: none
      }
    )
    
    (var-set product-counter (+ (var-get product-counter) u1))
    (var-set location-update-counter (+ (var-get location-update-counter) u1))
    
    (ok product-id)
  )
)

(define-public (update-product-location 
  (product-id (string-ascii 64))
  (new-location (string-ascii 128))
  (coordinates (optional { latitude: int, longitude: int }))
  (temperature (optional int))
  (humidity (optional int))
  (notes (string-ascii 256))
  (stakeholder-id uint))
  (let (
    (product-data (unwrap! (get-product product-id) ERR_PRODUCT_NOT_FOUND))
    (stakeholder-data (unwrap! (get-stakeholder stakeholder-id) ERR_STAKEHOLDER_NOT_FOUND))
    (permissions (get-stakeholder-permissions stakeholder-id product-id))
    (next-sequence (+ (get total-transfers product-data) u1))
  )
    (asserts! (not (var-get system-paused)) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq tx-sender (get address stakeholder-data)) ERR_NOT_AUTHORIZED)
    (asserts! (is-some permissions) ERR_ACCESS_DENIED)
    (asserts! (get can-update-location (unwrap-panic permissions)) ERR_ACCESS_DENIED)
    
    ;; Update product location
    (map-set products
      { product-id: product-id }
      (merge product-data {
        current-location: new-location,
        last-update: burn-block-height
      })
    )
    
    ;; Add location history entry
    (map-set location-history
      { product-id: product-id, sequence: next-sequence }
      {
        location: new-location,
        timestamp: burn-block-height,
        stakeholder-id: stakeholder-id,
        coordinates: coordinates,
        temperature: temperature,
        humidity: humidity,
        notes: notes
      }
    )
    
    (var-set location-update-counter (+ (var-get location-update-counter) u1))
    (ok next-sequence)
  )
)

(define-public (transfer-product-custody 
  (product-id (string-ascii 64))
  (to-stakeholder-id uint)
  (transfer-reason uint)
  (shipping-details (optional (string-ascii 256)))
  (verification-required bool))
  (let (
    (product-data (unwrap! (get-product product-id) ERR_PRODUCT_NOT_FOUND))
    (from-stakeholder-id (get current-owner-id product-data))
    (from-stakeholder (unwrap! (get-stakeholder from-stakeholder-id) ERR_STAKEHOLDER_NOT_FOUND))
    (to-stakeholder (unwrap! (get-stakeholder to-stakeholder-id) ERR_STAKEHOLDER_NOT_FOUND))
    (permissions (get-stakeholder-permissions from-stakeholder-id product-id))
    (transfer-id (+ (get total-transfers product-data) u1))
    (transfer-hash (sha256 (concat (unwrap-panic (to-consensus-buff? product-id)) (unwrap-panic (to-consensus-buff? burn-block-height)))))
  )
    (asserts! (not (var-get system-paused)) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq tx-sender (get address from-stakeholder)) ERR_NOT_AUTHORIZED)
    (asserts! (is-some permissions) ERR_ACCESS_DENIED)
    (asserts! (get can-transfer-custody (unwrap-panic permissions)) ERR_ACCESS_DENIED)
    (asserts! (<= transfer-reason TRANSFER_CUSTOMS) ERR_INVALID_PARAMETERS)
    (asserts! (>= transfer-reason TRANSFER_SALE) ERR_INVALID_PARAMETERS)
    
    ;; Record custody transfer
    (map-set custody-transfers
      { product-id: product-id, transfer-id: transfer-id }
      {
        from-stakeholder: from-stakeholder-id,
        to-stakeholder: to-stakeholder-id,
        transfer-date: burn-block-height,
        transfer-reason: transfer-reason,
        transfer-hash: transfer-hash,
        shipping-details: shipping-details,
        verification-required: verification-required,
        verified: (not verification-required)
      }
    )
    
    ;; Update product ownership
    (map-set products
      { product-id: product-id }
      (merge product-data {
        current-owner-id: to-stakeholder-id,
        total-transfers: transfer-id,
        current-status: STATUS_IN_TRANSIT,
        last-update: burn-block-height
      })
    )
    
    ;; Grant permissions to new owner
    (map-set stakeholder-permissions
      { stakeholder-id: to-stakeholder-id, product-id: product-id }
      {
        can-update-location: true,
        can-transfer-custody: true,
        can-view-history: true,
        can-verify-authenticity: true,
        permission-granted: burn-block-height,
        permission-expires: none
      }
    )
    
    (ok transfer-id)
  )
)

(define-public (verify-product-by-consumer (product-id (string-ascii 64)) (verification-code (string-ascii 32)))
  (let (
    (auth-data (unwrap! (get-product-authentication product-id) ERR_PRODUCT_NOT_FOUND))
    (is-valid (is-eq (get verification-code auth-data) verification-code))
  )
    (asserts! (not (var-get system-paused)) ERR_NOT_AUTHORIZED)
    
    ;; Update verification count
    (map-set product-authentications
      { product-id: product-id }
      (merge auth-data {
        verification-count: (+ (get verification-count auth-data) u1),
        last-verified: burn-block-height
      })
    )
    
    (var-set verification-counter (+ (var-get verification-counter) u1))
    
    (if is-valid
      (ok { authentic: true, product-info: (get-product product-id) })
      (err ERR_VERIFICATION_FAILED)
    )
  )
)

(define-public (recall-product 
  (product-id (string-ascii 64))
  (recall-reason (string-ascii 256))
  (affected-batch (string-ascii 32))
  (authority-id uint))
  (let (
    (product-data (unwrap! (get-product product-id) ERR_PRODUCT_NOT_FOUND))
    (authority-data (unwrap! (get-stakeholder authority-id) ERR_STAKEHOLDER_NOT_FOUND))
  )
    (asserts! (not (var-get system-paused)) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq tx-sender (get address authority-data)) ERR_NOT_AUTHORIZED)
    (asserts! (or (is-eq authority-id (get manufacturer-id product-data)) (is-eq tx-sender CONTRACT_OWNER)) ERR_NOT_AUTHORIZED)
    
    ;; Record recall
    (map-set product-recalls
      { product-id: product-id }
      {
        recall-reason: recall-reason,
        recall-date: burn-block-height,
        recall-authority: authority-id,
        affected-batch: affected-batch,
        recall-status: u1, ;; Active recall
        consumer-notification: true
      }
    )
    
    ;; Update product status
    (map-set products
      { product-id: product-id }
      (merge product-data {
        current-status: STATUS_RECALLED,
        last-update: burn-block-height
      })
    )
    
    (ok product-id)
  )
)

(define-public (verify-stakeholder (stakeholder-id uint))
  (let (
    (stakeholder-data (unwrap! (get-stakeholder stakeholder-id) ERR_STAKEHOLDER_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    
    (map-set stakeholders
      { stakeholder-id: stakeholder-id }
      (merge stakeholder-data { verification-status: true })
    )
    
    (ok stakeholder-id)
  )
)

(define-public (emergency-pause)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (var-set system-paused true)
    (ok true)
  )
)

(define-public (resume-system)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (var-set system-paused false)
    (ok true)
  )
)

;; title: product-provenance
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

