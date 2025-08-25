;; Educational Content Licensing System - Content Creator Management
;; Handles creator verification, content ownership, and licensing terms

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-CREATOR-NOT-FOUND (err u101))
(define-constant ERR-CREATOR-ALREADY-EXISTS (err u102))
(define-constant ERR-CONTENT-NOT-FOUND (err u103))
(define-constant ERR-CONTENT-ALREADY-EXISTS (err u104))
(define-constant ERR-INVALID-INPUT (err u105))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u106))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Data variables
(define-data-var next-creator-id uint u1)
(define-data-var next-content-id uint u1)

;; Creator profile structure
(define-map creators
  { creator-id: uint }
  {
    principal: principal,
    name: (string-ascii 100),
    bio: (string-ascii 500),
    verification-status: (string-ascii 20),
    registration-date: uint,
    total-content: uint,
    total-earnings: uint,
    reputation-score: uint
  }
)

;; Creator principal to ID mapping
(define-map creator-principals
  { principal: principal }
  { creator-id: uint }
)

;; Content item structure
(define-map content-items
  { content-id: uint }
  {
    creator-id: uint,
    title: (string-ascii 200),
    description: (string-ascii 1000),
    content-type: (string-ascii 50),
    license-type: (string-ascii 50),
    price-per-use: uint,
    creation-date: uint,
    last-updated: uint,
    total-uses: uint,
    total-revenue: uint,
    status: (string-ascii 20)
  }
)

;; Content licensing terms
(define-map licensing-terms
  { content-id: uint }
  {
    commercial-use: bool,
    modification-allowed: bool,
    attribution-required: bool,
    share-alike: bool,
    duration-days: uint,
    territory: (string-ascii 100),
    exclusivity: bool
  }
)

;; Register a new content creator
(define-public (register-creator (name (string-ascii 100)) (bio (string-ascii 500)))
  (let
    (
      (creator-id (var-get next-creator-id))
      (caller tx-sender)
    )
    ;; Check if creator already exists
    (asserts! (is-none (map-get? creator-principals { principal: caller })) ERR-CREATOR-ALREADY-EXISTS)

    ;; Validate input
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)

    ;; Create creator profile
    (map-set creators
      { creator-id: creator-id }
      {
        principal: caller,
        name: name,
        bio: bio,
        verification-status: "pending",
        registration-date: block-height,
        total-content: u0,
        total-earnings: u0,
        reputation-score: u50
      }
    )

    ;; Map principal to creator ID
    (map-set creator-principals
      { principal: caller }
      { creator-id: creator-id }
    )

    ;; Increment next creator ID
    (var-set next-creator-id (+ creator-id u1))

    (ok creator-id)
  )
)

;; Verify a creator (admin only)
(define-public (verify-creator (creator-id uint) (status (string-ascii 20)))
  (begin
    ;; Only contract owner can verify
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; Check if creator exists
    (match (map-get? creators { creator-id: creator-id })
      creator-data
      (begin
        (map-set creators
          { creator-id: creator-id }
          (merge creator-data { verification-status: status })
        )
        (ok true)
      )
      ERR-CREATOR-NOT-FOUND
    )
  )
)

;; Submit new content for licensing
(define-public (submit-content
  (title (string-ascii 200))
  (description (string-ascii 1000))
  (content-type (string-ascii 50))
  (license-type (string-ascii 50))
  (price-per-use uint)
)
  (let
    (
      (content-id (var-get next-content-id))
      (caller tx-sender)
    )
    ;; Get creator ID
    (match (map-get? creator-principals { principal: caller })
      creator-info
      (let
        (
          (creator-id (get creator-id creator-info))
        )
        ;; Validate input
        (asserts! (> (len title) u0) ERR-INVALID-INPUT)
        (asserts! (> (len description) u0) ERR-INVALID-INPUT)
        (asserts! (>= price-per-use u0) ERR-INVALID-INPUT)

        ;; Create content item
        (map-set content-items
          { content-id: content-id }
          {
            creator-id: creator-id,
            title: title,
            description: description,
            content-type: content-type,
            license-type: license-type,
            price-per-use: price-per-use,
            creation-date: block-height,
            last-updated: block-height,
            total-uses: u0,
            total-revenue: u0,
            status: "pending"
          }
        )

        ;; Update creator's total content count
        (match (map-get? creators { creator-id: creator-id })
          creator-data
          (map-set creators
            { creator-id: creator-id }
            (merge creator-data { total-content: (+ (get total-content creator-data) u1) })
          )
          false
        )

        ;; Increment next content ID
        (var-set next-content-id (+ content-id u1))

        (ok content-id)
      )
      ERR-CREATOR-NOT-FOUND
    )
  )
)

;; Set licensing terms for content
(define-public (set-licensing-terms
  (content-id uint)
  (commercial-use bool)
  (modification-allowed bool)
  (attribution-required bool)
  (share-alike bool)
  (duration-days uint)
  (territory (string-ascii 100))
  (exclusivity bool)
)
  (let
    (
      (caller tx-sender)
    )
    ;; Check if content exists and caller owns it
    (match (map-get? content-items { content-id: content-id })
      content-data
      (match (map-get? creator-principals { principal: caller })
        creator-info
        (let
          (
            (creator-id (get creator-id creator-info))
          )
          ;; Verify ownership
          (asserts! (is-eq (get creator-id content-data) creator-id) ERR-NOT-AUTHORIZED)

          ;; Set licensing terms
          (map-set licensing-terms
            { content-id: content-id }
            {
              commercial-use: commercial-use,
              modification-allowed: modification-allowed,
              attribution-required: attribution-required,
              share-alike: share-alike,
              duration-days: duration-days,
              territory: territory,
              exclusivity: exclusivity
            }
          )

          (ok true)
        )
        ERR-CREATOR-NOT-FOUND
      )
      ERR-CONTENT-NOT-FOUND
    )
  )
)

;; Update content status (for quality assurance integration)
(define-public (update-content-status (content-id uint) (new-status (string-ascii 20)))
  (begin
    ;; Only contract owner can update status
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; Check if content exists
    (match (map-get? content-items { content-id: content-id })
      content-data
      (begin
        (map-set content-items
          { content-id: content-id }
          (merge content-data {
            status: new-status,
            last-updated: block-height
          })
        )
        (ok true)
      )
      ERR-CONTENT-NOT-FOUND
    )
  )
)

;; Update creator earnings (for usage tracker integration)
(define-public (update-creator-earnings (creator-id uint) (amount uint))
  (begin
    ;; Only contract owner can update earnings
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; Check if creator exists
    (match (map-get? creators { creator-id: creator-id })
      creator-data
      (begin
        (map-set creators
          { creator-id: creator-id }
          (merge creator-data {
            total-earnings: (+ (get total-earnings creator-data) amount)
          })
        )
        (ok true)
      )
      ERR-CREATOR-NOT-FOUND
    )
  )
)

;; Read-only functions

;; Get creator profile by ID
(define-read-only (get-creator (creator-id uint))
  (map-get? creators { creator-id: creator-id })
)

;; Get creator ID by principal
(define-read-only (get-creator-id (principal principal))
  (map-get? creator-principals { principal: principal })
)

;; Get content item details
(define-read-only (get-content (content-id uint))
  (map-get? content-items { content-id: content-id })
)

;; Get licensing terms for content
(define-read-only (get-licensing-terms (content-id uint))
  (map-get? licensing-terms { content-id: content-id })
)

;; Get next creator ID
(define-read-only (get-next-creator-id)
  (var-get next-creator-id)
)

;; Get next content ID
(define-read-only (get-next-content-id)
  (var-get next-content-id)
)

;; Check if creator is verified
(define-read-only (is-creator-verified (creator-id uint))
  (match (map-get? creators { creator-id: creator-id })
    creator-data
    (is-eq (get verification-status creator-data) "verified")
    false
  )
)

;; Check content ownership
(define-read-only (is-content-owner (content-id uint) (principal principal))
  (match (map-get? content-items { content-id: content-id })
    content-data
    (match (map-get? creator-principals { principal: principal })
      creator-info
      (is-eq (get creator-id content-data) (get creator-id creator-info))
      false
    )
    false
  )
)
