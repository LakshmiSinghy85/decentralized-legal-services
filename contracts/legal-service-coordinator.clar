;; Legal Service Coordinator Smart Contract
;; Decentralized legal services marketplace

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-invalid-status (err u105))
(define-constant err-insufficient-payment (err u106))

;; Practice areas
(define-constant practice-criminal u1)
(define-constant practice-civil u2)
(define-constant practice-family u3)
(define-constant practice-corporate u4)
(define-constant practice-immigration u5)
(define-constant practice-tax u6)

;; Case status
(define-constant status-pending u1)
(define-constant status-active u2)
(define-constant status-resolved u3)
(define-constant status-closed u4)

;; Data Variables
(define-data-var attorney-count uint u0)
(define-data-var client-count uint u0)
(define-data-var case-count uint u0)
(define-data-var document-count uint u0)
(define-data-var dispute-count uint u0)
(define-data-var review-count uint u0)

;; Data Maps

;; Attorneys registry
(define-map attorneys
  { attorney-id: uint }
  {
    wallet: principal,
    name: (string-ascii 100),
    bar-license: (string-ascii 100),
    jurisdiction: (string-ascii 100),
    practice-areas: (list 10 uint),
    years-experience: uint,
    hourly-rate: uint,
    total-cases: uint,
    won-cases: uint,
    average-rating: uint,
    total-reviews: uint,
    is-verified: bool,
    is-available: bool,
    registered-at: uint
  }
)

(define-map attorney-lookup
  { wallet: principal }
  { attorney-id: uint }
)

;; Clients registry
(define-map clients
  { client-id: uint }
  {
    wallet: principal,
    name: (string-ascii 100),
    total-cases: uint,
    registered-at: uint
  }
)

(define-map client-lookup
  { wallet: principal }
  { client-id: uint }
)

;; Cases
(define-map cases
  { case-id: uint }
  {
    client-id: uint,
    attorney-id: (optional uint),
    case-type: uint,
    title: (string-ascii 200),
    description: (string-ascii 500),
    jurisdiction: (string-ascii 100),
    fee-amount: uint,
    fee-paid: bool,
    status: uint,
    created-at: uint,
    updated-at: uint
  }
)

;; Documents
(define-map documents
  { document-id: uint }
  {
    case-id: uint,
    uploaded-by: principal,
    document-type: (string-ascii 50),
    document-hash: (string-ascii 64),
    description: (string-ascii 300),
    uploaded-at: uint
  }
)

(define-map case-documents
  { case-id: uint, index: uint }
  { document-id: uint }
)

(define-map case-document-count
  { case-id: uint }
  { count: uint }
)

;; Disputes
(define-map disputes
  { dispute-id: uint }
  {
    case-id: uint,
    filed-by: principal,
    dispute-type: (string-ascii 100),
    description: (string-ascii 500),
    status: uint,
    resolution: (optional (string-ascii 500)),
    filed-at: uint,
    resolved-at: (optional uint)
  }
)

;; Reviews
(define-map reviews
  { review-id: uint }
  {
    case-id: uint,
    attorney-id: uint,
    client-id: uint,
    rating: uint,
    comment: (string-ascii 500),
    created-at: uint
  }
)

;; Private Functions

(define-private (calculate-new-rating (current-avg uint) (total-reviews uint) (new-rating uint))
  (/ (+ (* current-avg total-reviews) new-rating) (+ total-reviews u1))
)

;; Public Functions

;; Register attorney
(define-public (register-attorney
    (name (string-ascii 100))
    (bar-license (string-ascii 100))
    (jurisdiction (string-ascii 100))
    (practice-areas (list 10 uint))
    (years-experience uint)
    (hourly-rate uint))
  (let
    (
      (new-attorney-id (+ (var-get attorney-count) u1))
    )
    (asserts! (is-none (map-get? attorney-lookup { wallet: tx-sender })) err-already-exists)
    (asserts! (> (len name) u0) err-invalid-input)
    (asserts! (> (len bar-license) u0) err-invalid-input)
    (map-set attorneys
      { attorney-id: new-attorney-id }
      {
        wallet: tx-sender,
        name: name,
        bar-license: bar-license,
        jurisdiction: jurisdiction,
        practice-areas: practice-areas,
        years-experience: years-experience,
        hourly-rate: hourly-rate,
        total-cases: u0,
        won-cases: u0,
        average-rating: u0,
        total-reviews: u0,
        is-verified: false,
        is-available: true,
        registered-at: burn-block-height
      }
    )
    (map-set attorney-lookup
      { wallet: tx-sender }
      { attorney-id: new-attorney-id }
    )
    (var-set attorney-count new-attorney-id)
    (ok new-attorney-id)
  )
)

;; Register client
(define-public (register-client (name (string-ascii 100)))
  (let
    (
      (new-client-id (+ (var-get client-count) u1))
    )
    (asserts! (is-none (map-get? client-lookup { wallet: tx-sender })) err-already-exists)
    (asserts! (> (len name) u0) err-invalid-input)
    (map-set clients
      { client-id: new-client-id }
      {
        wallet: tx-sender,
        name: name,
        total-cases: u0,
        registered-at: burn-block-height
      }
    )
    (map-set client-lookup
      { wallet: tx-sender }
      { client-id: new-client-id }
    )
    (var-set client-count new-client-id)
    (ok new-client-id)
  )
)

;; Create case
(define-public (create-case
    (case-type uint)
    (title (string-ascii 200))
    (description (string-ascii 500))
    (jurisdiction (string-ascii 100))
    (fee-amount uint))
  (let
    (
      (client-data (unwrap! (map-get? client-lookup { wallet: tx-sender }) err-not-found))
      (client (unwrap! (map-get? clients { client-id: (get client-id client-data) }) err-not-found))
      (new-case-id (+ (var-get case-count) u1))
    )
    (asserts! (<= case-type practice-tax) err-invalid-input)
    (map-set cases
      { case-id: new-case-id }
      {
        client-id: (get client-id client-data),
        attorney-id: none,
        case-type: case-type,
        title: title,
        description: description,
        jurisdiction: jurisdiction,
        fee-amount: fee-amount,
        fee-paid: false,
        status: status-pending,
        created-at: burn-block-height,
        updated-at: burn-block-height
      }
    )
    (map-set clients
      { client-id: (get client-id client-data) }
      (merge client { total-cases: (+ (get total-cases client) u1) })
    )
    (var-set case-count new-case-id)
    (ok new-case-id)
  )
)

;; Assign attorney to case
(define-public (assign-attorney (case-id uint) (attorney-id uint))
  (let
    (
      (case-data (unwrap! (map-get? cases { case-id: case-id }) err-not-found))
      (attorney (unwrap! (map-get? attorneys { attorney-id: attorney-id }) err-not-found))
    )
    (asserts! (is-eq (get wallet attorney) tx-sender) err-unauthorized)
    (asserts! (is-none (get attorney-id case-data)) err-already-exists)
    (asserts! (get is-available attorney) err-invalid-status)
    (map-set cases
      { case-id: case-id }
      (merge case-data {
        attorney-id: (some attorney-id),
        status: status-active,
        updated-at: burn-block-height
      })
    )
    (map-set attorneys
      { attorney-id: attorney-id }
      (merge attorney { total-cases: (+ (get total-cases attorney) u1) })
    )
    (ok true)
  )
)

;; Submit document
(define-public (submit-document
    (case-id uint)
    (document-type (string-ascii 50))
    (document-hash (string-ascii 64))
    (description (string-ascii 300)))
  (let
    (
      (case-data (unwrap! (map-get? cases { case-id: case-id }) err-not-found))
      (new-document-id (+ (var-get document-count) u1))
      (doc-count (default-to { count: u0 } (map-get? case-document-count { case-id: case-id })))
    )
    (map-set documents
      { document-id: new-document-id }
      {
        case-id: case-id,
        uploaded-by: tx-sender,
        document-type: document-type,
        document-hash: document-hash,
        description: description,
        uploaded-at: burn-block-height
      }
    )
    (map-set case-documents
      { case-id: case-id, index: (get count doc-count) }
      { document-id: new-document-id }
    )
    (map-set case-document-count
      { case-id: case-id }
      { count: (+ (get count doc-count) u1) }
    )
    (var-set document-count new-document-id)
    (ok new-document-id)
  )
)

;; Process payment
(define-public (process-payment (case-id uint))
  (let
    (
      (case-data (unwrap! (map-get? cases { case-id: case-id }) err-not-found))
      (client-data (unwrap! (map-get? clients { client-id: (get client-id case-data) }) err-not-found))
    )
    (asserts! (is-eq (get wallet client-data) tx-sender) err-unauthorized)
    (asserts! (not (get fee-paid case-data)) err-already-exists)
    (map-set cases
      { case-id: case-id }
      (merge case-data {
        fee-paid: true,
        updated-at: burn-block-height
      })
    )
    (ok true)
  )
)

;; File dispute
(define-public (file-dispute
    (case-id uint)
    (dispute-type (string-ascii 100))
    (description (string-ascii 500)))
  (let
    (
      (case-data (unwrap! (map-get? cases { case-id: case-id }) err-not-found))
      (new-dispute-id (+ (var-get dispute-count) u1))
    )
    (map-set disputes
      { dispute-id: new-dispute-id }
      {
        case-id: case-id,
        filed-by: tx-sender,
        dispute-type: dispute-type,
        description: description,
        status: status-pending,
        resolution: none,
        filed-at: burn-block-height,
        resolved-at: none
      }
    )
    (var-set dispute-count new-dispute-id)
    (ok new-dispute-id)
  )
)

;; Submit review
(define-public (submit-review
    (case-id uint)
    (attorney-id uint)
    (rating uint)
    (comment (string-ascii 500)))
  (let
    (
      (case-data (unwrap! (map-get? cases { case-id: case-id }) err-not-found))
      (client-data (unwrap! (map-get? client-lookup { wallet: tx-sender }) err-not-found))
      (attorney (unwrap! (map-get? attorneys { attorney-id: attorney-id }) err-not-found))
      (new-review-id (+ (var-get review-count) u1))
      (new-avg (calculate-new-rating
        (get average-rating attorney)
        (get total-reviews attorney)
        rating
      ))
    )
    (asserts! (is-eq (get client-id case-data) (get client-id client-data)) err-unauthorized)
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-input)
    (map-set reviews
      { review-id: new-review-id }
      {
        case-id: case-id,
        attorney-id: attorney-id,
        client-id: (get client-id client-data),
        rating: rating,
        comment: comment,
        created-at: burn-block-height
      }
    )
    (map-set attorneys
      { attorney-id: attorney-id }
      (merge attorney {
        average-rating: new-avg,
        total-reviews: (+ (get total-reviews attorney) u1)
      })
    )
    (var-set review-count new-review-id)
    (ok new-review-id)
  )
)

;; Update case status
(define-public (update-case-status (case-id uint) (new-status uint))
  (let
    (
      (case-data (unwrap! (map-get? cases { case-id: case-id }) err-not-found))
      (attorney-data (match (get attorney-id case-data)
        aid (some (unwrap! (map-get? attorneys { attorney-id: aid }) err-not-found))
        none
      ))
    )
    (asserts! (match attorney-data
      atty (is-eq (get wallet atty) tx-sender)
      false
    ) err-unauthorized)
    (asserts! (<= new-status status-closed) err-invalid-input)
    (map-set cases
      { case-id: case-id }
      (merge case-data {
        status: new-status,
        updated-at: burn-block-height
      })
    )
    (if (is-eq new-status status-resolved)
      (match attorney-data
        atty (map-set attorneys
          { attorney-id: (unwrap-panic (get attorney-id case-data)) }
          (merge atty { won-cases: (+ (get won-cases atty) u1) })
        )
        true
      )
      true
    )
    (ok true)
  )
)

;; Update attorney availability
(define-public (update-attorney-availability (is-available bool))
  (let
    (
      (attorney-data (unwrap! (map-get? attorney-lookup { wallet: tx-sender }) err-not-found))
      (attorney (unwrap! (map-get? attorneys { attorney-id: (get attorney-id attorney-data) }) err-not-found))
    )
    (map-set attorneys
      { attorney-id: (get attorney-id attorney-data) }
      (merge attorney { is-available: is-available })
    )
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-attorney-info (attorney-id uint))
  (map-get? attorneys { attorney-id: attorney-id })
)

(define-read-only (get-client-info (client-id uint))
  (map-get? clients { client-id: client-id })
)

(define-read-only (get-case-info (case-id uint))
  (map-get? cases { case-id: case-id })
)

(define-read-only (get-document-info (document-id uint))
  (map-get? documents { document-id: document-id })
)

(define-read-only (get-dispute-info (dispute-id uint))
  (map-get? disputes { dispute-id: dispute-id })
)

(define-read-only (get-review-info (review-id uint))
  (map-get? reviews { review-id: review-id })
)

(define-read-only (get-attorney-count)
  (var-get attorney-count)
)

(define-read-only (get-case-count)
  (var-get case-count)
)

(define-read-only (get-attorney-by-wallet (wallet principal))
  (map-get? attorney-lookup { wallet: wallet })
)

(define-read-only (get-client-by-wallet (wallet principal))
  (map-get? client-lookup { wallet: wallet })
)
