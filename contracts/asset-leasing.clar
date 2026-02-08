;; LeaseFi - On-Chain Asset Leasing Smart Contract
;; This contract manages equipment leasing with token collateral

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-asset-not-available (err u103))
(define-constant err-insufficient-collateral (err u104))
(define-constant err-lease-not-active (err u105))
(define-constant err-lease-not-ended (err u106))
(define-constant err-invalid-duration (err u107))
(define-constant err-invalid-price (err u108))
(define-constant err-payment-failed (err u109))
(define-constant err-already-exists (err u110))
(define-constant err-lease-expired (err u111))
(define-constant err-insufficient-payment (err u112))

;; Data Variables
(define-data-var next-asset-id uint u1)
(define-data-var next-lease-id uint u1)
(define-data-var platform-fee uint u250) ;; 2.5% platform fee

;; Asset Status Types
(define-constant asset-status-available u0)
(define-constant asset-status-leased u1)
(define-constant asset-status-maintenance u2)

;; Lease Status Types
(define-constant lease-status-active u0)
(define-constant lease-status-ended u1)
(define-constant lease-status-violated u2)
(define-constant lease-status-disputed u3)

;; Asset Data Structure
(define-map assets
  { asset-id: uint }
  {
    owner: principal,
    name: (string-ascii 64),
    description: (string-ascii 256),
    category: (string-ascii 32),
    price-per-hour: uint,
    collateral-ratio: uint, ;; basis points (e.g., 12000 = 120%)
    status: uint,
    location: (string-ascii 128),
    created-at: uint,
    total-leases: uint,
    total-revenue: uint
  }
)

;; Lease Data Structure
(define-map leases
  { lease-id: uint }
  {
    asset-id: uint,
    lessee: principal,
    lessor: principal,
    start-time: uint,
    end-time: uint,
    price-per-hour: uint,
    total-cost: uint,
    collateral-amount: uint,
    status: uint,
    payments-made: uint,
    created-at: uint
  }
)

;; Collateral Tracking
(define-map collateral-locked
  { lease-id: uint }
  { amount: uint, locked-at: uint }
)

;; Payment History
(define-map payment-history
  { lease-id: uint, payment-id: uint }
  {
    amount: uint,
    timestamp: uint,
    payment-type: (string-ascii 16) ;; "rental", "collateral", "refund"
  }
)

;; Asset Reviews
(define-map asset-reviews
  { asset-id: uint, reviewer: principal }
  {
    rating: uint, ;; 1-5 stars
    comment: (string-ascii 256),
    lease-id: uint,
    timestamp: uint
  }
)

;; User Statistics
(define-map user-stats
  { user: principal }
  {
    assets-owned: uint,
    leases-created: uint,
    leases-completed: uint,
    total-spent: uint,
    total-earned: uint,
    reputation-score: uint
  }
)

;; Asset owner tracking
(define-map asset-owners
  { owner: principal, asset-id: uint }
  { active: bool }
)

;; Active lease tracking
(define-map active-leases
  { asset-id: uint }
  { lease-id: uint }
)

;; Read-only functions

(define-read-only (get-asset-info (asset-id uint))
  (map-get? assets { asset-id: asset-id })
)

(define-read-only (get-lease-info (lease-id uint))
  (map-get? leases { lease-id: lease-id })
)

(define-read-only (get-collateral-amount (lease-id uint))
  (map-get? collateral-locked { lease-id: lease-id })
)

(define-read-only (is-lease-active (lease-id uint))
  (match (map-get? leases { lease-id: lease-id })
    lease-data (is-eq (get status lease-data) lease-status-active)
    false
  )
)

(define-read-only (get-asset-availability (asset-id uint))
  (match (map-get? assets { asset-id: asset-id })
    asset-data (is-eq (get status asset-data) asset-status-available)
    false
  )
)

(define-read-only (calculate-lease-cost (asset-id uint) (duration-hours uint))
  (match (map-get? assets { asset-id: asset-id })
    asset-data 
    (let ((price-per-hour (get price-per-hour asset-data)))
      (ok (* price-per-hour duration-hours)))
    err-not-found
  )
)

(define-read-only (calculate-collateral (asset-id uint) (duration-hours uint))
  (match (map-get? assets { asset-id: asset-id })
    asset-data
    (let 
      (
        (price-per-hour (get price-per-hour asset-data))
        (collateral-ratio (get collateral-ratio asset-data))
        (total-cost (* price-per-hour duration-hours))
      )
      (ok (/ (* total-cost collateral-ratio) u10000))
    )
    err-not-found
  )
)

(define-read-only (get-user-stats (user principal))
  (default-to 
    {
      assets-owned: u0,
      leases-created: u0,
      leases-completed: u0,
      total-spent: u0,
      total-earned: u0,
      reputation-score: u500 ;; starting reputation
    }
    (map-get? user-stats { user: user })
  )
)

(define-read-only (get-platform-fee)
  (var-get platform-fee)
)

(define-read-only (get-next-asset-id)
  (var-get next-asset-id)
)

(define-read-only (get-next-lease-id)
  (var-get next-lease-id)
)

;; Public functions

(define-public (register-asset 
    (name (string-ascii 64))
    (description (string-ascii 256))
    (category (string-ascii 32))
    (price-per-hour uint)
    (collateral-ratio uint)
    (location (string-ascii 128))
  )
  (let 
    (
      (asset-id (var-get next-asset-id))
      (current-block burn-block-height)
    )
    (asserts! (> price-per-hour u0) err-invalid-price)
    (asserts! (and (>= collateral-ratio u10000) (<= collateral-ratio u20000)) err-invalid-price)
    
    ;; Create asset record
    (map-set assets
      { asset-id: asset-id }
      {
        owner: tx-sender,
        name: name,
        description: description,
        category: category,
        price-per-hour: price-per-hour,
        collateral-ratio: collateral-ratio,
        status: asset-status-available,
        location: location,
        created-at: current-block,
        total-leases: u0,
        total-revenue: u0
      }
    )
    
    ;; Track asset ownership
    (map-set asset-owners
      { owner: tx-sender, asset-id: asset-id }
      { active: true }
    )
    
    ;; Update user stats
    (update-user-assets-owned tx-sender u1)
    
    ;; Increment asset ID counter
    (var-set next-asset-id (+ asset-id u1))
    
    (ok asset-id)
  )
)

(define-public (create-lease (asset-id uint) (duration-hours uint))
  (let
    (
      (asset-data (unwrap! (map-get? assets { asset-id: asset-id }) err-not-found))
      (lease-id (var-get next-lease-id))
      (current-block burn-block-height)
      (start-time current-block)
      (end-time (+ start-time duration-hours))
      (price-per-hour (get price-per-hour asset-data))
      (total-cost (* price-per-hour duration-hours))
      (collateral-ratio (get collateral-ratio asset-data))
      (collateral-amount (/ (* total-cost collateral-ratio) u10000))
      (platform-fee-amount (/ (* total-cost (var-get platform-fee)) u10000))
      (lessor (get owner asset-data))
    )
    (asserts! (> duration-hours u0) err-invalid-duration)
    (asserts! (is-eq (get status asset-data) asset-status-available) err-asset-not-available)
    (asserts! (not (is-eq tx-sender lessor)) err-unauthorized)
    
    ;; Lock collateral from lessee
    (try! (stx-transfer? collateral-amount tx-sender (as-contract tx-sender)))
    
    ;; Create lease record
    (map-set leases
      { lease-id: lease-id }
      {
        asset-id: asset-id,
        lessee: tx-sender,
        lessor: lessor,
        start-time: start-time,
        end-time: end-time,
        price-per-hour: price-per-hour,
        total-cost: total-cost,
        collateral-amount: collateral-amount,
        status: lease-status-active,
        payments-made: u0,
        created-at: current-block
      }
    )
    
    ;; Record collateral lock
    (map-set collateral-locked
      { lease-id: lease-id }
      { amount: collateral-amount, locked-at: current-block }
    )
    
    ;; Update asset status
    (map-set assets
      { asset-id: asset-id }
      (merge asset-data { status: asset-status-leased })
    )
    
    ;; Track active lease
    (map-set active-leases
      { asset-id: asset-id }
      { lease-id: lease-id }
    )
    
    ;; Update counters
    (var-set next-lease-id (+ lease-id u1))
    (update-asset-lease-count asset-id)
    (update-user-lease-count tx-sender u1)
    
    (ok lease-id)
  )
)

(define-public (make-payment (lease-id uint) (payment-amount uint))
  (let
    (
      (lease-data (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found))
      (current-block burn-block-height)
      (platform-fee-amount (/ (* payment-amount (var-get platform-fee)) u10000))
      (lessor-amount (- payment-amount platform-fee-amount))
    )
    (asserts! (is-eq tx-sender (get lessee lease-data)) err-unauthorized)
    (asserts! (is-eq (get status lease-data) lease-status-active) err-lease-not-active)
    (asserts! (> payment-amount u0) err-insufficient-payment)
    
    ;; Transfer payment to lessor
    (try! (stx-transfer? lessor-amount tx-sender (get lessor lease-data)))
    
    ;; Transfer platform fee to contract
    (try! (stx-transfer? platform-fee-amount tx-sender contract-owner))
    
    ;; Update lease payments
    (map-set leases
      { lease-id: lease-id }
      (merge lease-data { payments-made: (+ (get payments-made lease-data) payment-amount) })
    )
    
    ;; Record payment history
    (record-payment lease-id payment-amount "rental")
    
    ;; Update user stats
    (update-user-spending tx-sender payment-amount)
    (update-user-earnings (get lessor lease-data) lessor-amount)
    
    (ok true)
  )
)

(define-public (end-lease (lease-id uint))
  (let
    (
      (lease-data (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found))
      (asset-id (get asset-id lease-data))
      (asset-data (unwrap! (map-get? assets { asset-id: asset-id }) err-not-found))
      (collateral-info (unwrap! (map-get? collateral-locked { lease-id: lease-id }) err-not-found))
      (collateral-amount (get amount collateral-info))
      (current-block burn-block-height)
      (total-cost (get total-cost lease-data))
      (payments-made (get payments-made lease-data))
    )
    (asserts! 
      (or 
        (is-eq tx-sender (get lessee lease-data))
        (is-eq tx-sender (get lessor lease-data))
      ) 
      err-unauthorized
    )
    (asserts! (is-eq (get status lease-data) lease-status-active) err-lease-not-active)
    
    ;; Check if lease period ended or sufficient payment made
    (asserts! 
      (or 
        (>= current-block (get end-time lease-data))
        (>= payments-made total-cost)
      ) 
      err-lease-not-ended
    )
    
    ;; Return collateral to lessee
    (try! (as-contract (stx-transfer? collateral-amount tx-sender (get lessee lease-data))))
    
    ;; Update lease status
    (map-set leases
      { lease-id: lease-id }
      (merge lease-data { status: lease-status-ended })
    )
    
    ;; Update asset status back to available
    (map-set assets
      { asset-id: asset-id }
      (merge asset-data 
        { 
          status: asset-status-available,
          total-revenue: (+ (get total-revenue asset-data) payments-made)
        }
      )
    )
    
    ;; Remove active lease tracking
    (map-delete active-leases { asset-id: asset-id })
    
    ;; Remove collateral tracking
    (map-delete collateral-locked { lease-id: lease-id })
    
    ;; Update user stats
    (update-user-completed-leases (get lessee lease-data))
    
    (ok true)
  )
)

(define-public (claim-collateral (lease-id uint))
  (let
    (
      (lease-data (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found))
      (collateral-info (unwrap! (map-get? collateral-locked { lease-id: lease-id }) err-not-found))
      (collateral-amount (get amount collateral-info))
      (current-block burn-block-height)
    )
    (asserts! (is-eq tx-sender (get lessor lease-data)) err-unauthorized)
    (asserts! (is-eq (get status lease-data) lease-status-active) err-lease-not-active)
    (asserts! (> current-block (get end-time lease-data)) err-lease-not-ended)
    (asserts! (< (get payments-made lease-data) (get total-cost lease-data)) err-payment-failed)
    
    ;; Transfer collateral to lessor
    (try! (as-contract (stx-transfer? collateral-amount tx-sender (get lessor lease-data))))
    
    ;; Update lease status to violated
    (map-set leases
      { lease-id: lease-id }
      (merge lease-data { status: lease-status-violated })
    )
    
    ;; Update asset status back to available
    (let ((asset-id (get asset-id lease-data)))
      (match (map-get? assets { asset-id: asset-id })
        asset-data
        (map-set assets
          { asset-id: asset-id }
          (merge asset-data { status: asset-status-available })
        )
        false
      )
    )
    
    ;; Remove active lease tracking
    (map-delete active-leases { asset-id: (get asset-id lease-data) })
    
    ;; Remove collateral tracking
    (map-delete collateral-locked { lease-id: lease-id })
    
    ;; Record payment
    (record-payment lease-id collateral-amount "collateral")
    
    ;; Update earnings
    (update-user-earnings tx-sender collateral-amount)
    
    (ok true)
  )
)

(define-public (update-asset-status (asset-id uint) (new-status uint))
  (let
    ((asset-data (unwrap! (map-get? assets { asset-id: asset-id }) err-not-found)))
    (asserts! (is-eq tx-sender (get owner asset-data)) err-unauthorized)
    (asserts! (<= new-status asset-status-maintenance) err-not-found)
    
    (map-set assets
      { asset-id: asset-id }
      (merge asset-data { status: new-status })
    )
    
    (ok true)
  )
)

;; Private helper functions

(define-private (update-user-assets-owned (user principal) (increment uint))
  (let ((current-stats (get-user-stats user)))
    (map-set user-stats
      { user: user }
      (merge current-stats { assets-owned: (+ (get assets-owned current-stats) increment) })
    )
  )
)

(define-private (update-user-lease-count (user principal) (increment uint))
  (let ((current-stats (get-user-stats user)))
    (map-set user-stats
      { user: user }
      (merge current-stats { leases-created: (+ (get leases-created current-stats) increment) })
    )
  )
)

(define-private (update-user-completed-leases (user principal))
  (let ((current-stats (get-user-stats user)))
    (map-set user-stats
      { user: user }
      (merge current-stats { leases-completed: (+ (get leases-completed current-stats) u1) })
    )
  )
)

(define-private (update-user-spending (user principal) (amount uint))
  (let ((current-stats (get-user-stats user)))
    (map-set user-stats
      { user: user }
      (merge current-stats { total-spent: (+ (get total-spent current-stats) amount) })
    )
  )
)

(define-private (update-user-earnings (user principal) (amount uint))
  (let ((current-stats (get-user-stats user)))
    (map-set user-stats
      { user: user }
      (merge current-stats { total-earned: (+ (get total-earned current-stats) amount) })
    )
  )
)

(define-private (update-asset-lease-count (asset-id uint))
  (match (map-get? assets { asset-id: asset-id })
    asset-data
    (map-set assets
      { asset-id: asset-id }
      (merge asset-data { total-leases: (+ (get total-leases asset-data) u1) })
    )
    false
  )
)

(define-private (record-payment (lease-id uint) (amount uint) (payment-type (string-ascii 16)))
  (let
    ((payment-id (+ burn-block-height lease-id))) ;; Simple payment ID generation
    (map-set payment-history
      { lease-id: lease-id, payment-id: payment-id }
      {
        amount: amount,
        timestamp: burn-block-height,
        payment-type: payment-type
      }
    )
    payment-id
  )
)

;; Administrative functions (owner only)

(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u1000) err-invalid-price) ;; Max 10% fee
    (var-set platform-fee new-fee)
    (ok true)
  )
)

(define-public (emergency-pause-asset (asset-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? assets { asset-id: asset-id })
      asset-data
      (begin
        (map-set assets
          { asset-id: asset-id }
          (merge asset-data { status: asset-status-maintenance })
        )
        (ok true)
      )
      err-not-found
    )
  )
)

;; title: asset-leasing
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

