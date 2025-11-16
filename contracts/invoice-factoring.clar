;; Invoice Factoring System Smart Contract
;; Enables SMEs to sell invoices to liquidity pools for immediate payment

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-insufficient-liquidity (err u105))
(define-constant err-already-exists (err u106))
(define-constant err-invalid-date (err u107))
(define-constant err-already-funded (err u108))
(define-constant err-not-approved (err u109))
(define-constant err-already-repaid (err u110))
(define-constant err-insufficient-funds (err u111))
(define-constant err-invalid-withdrawal (err u112))
(define-constant err-zero-amount (err u113))

;; Invoice status constants
(define-constant status-pending u1)
(define-constant status-approved u2)
(define-constant status-rejected u3)
(define-constant status-funded u4)
(define-constant status-repaid u5)
(define-constant status-defaulted u6)

;; Fee and rate constants (in basis points, 1 bp = 0.01%)
(define-constant base-discount-rate u500) ;; 5%
(define-constant risk-premium u300) ;; 3%
(define-constant platform-fee-rate u100) ;; 1%
(define-constant max-discount-rate u2000) ;; 20%
(define-constant days-per-year u365)
(define-constant basis-points u10000)

;; Data Variables
(define-data-var invoice-nonce uint u0)
(define-data-var total-pool-liquidity uint u0)
(define-data-var total-pool-shares uint u0)
(define-data-var total-fees-collected uint u0)
(define-data-var total-invoices-factored uint u0)
(define-data-var total-invoices-repaid uint u0)

;; Data Maps
(define-map invoices
  { invoice-id: uint }
  {
    seller: principal,
    debtor: (string-ascii 100),
    invoice-amount: uint,
    due-date: uint,
    factored-amount: uint,
    discount-rate: uint,
    status: uint,
    created-at: uint,
    funded-at: uint,
    repaid-at: uint,
    debtor-company: (string-ascii 100),
    invoice-number: (string-ascii 50)
  }
)

(define-map liquidity-providers
  { provider: principal }
  {
    total-deposited: uint,
    shares: uint,
    total-earned: uint,
    deposit-count: uint,
    last-deposit-time: uint
  }
)

(define-map invoice-funders
  { invoice-id: uint }
  { funder: principal, funded-amount: uint }
)

;; Read-only functions

(define-read-only (get-invoice-details (invoice-id uint))
  (map-get? invoices { invoice-id: invoice-id })
)

(define-read-only (get-pool-stats)
  (ok {
    total-liquidity: (var-get total-pool-liquidity),
    total-shares: (var-get total-pool-shares),
    total-fees: (var-get total-fees-collected),
    invoices-factored: (var-get total-invoices-factored),
    invoices-repaid: (var-get total-invoices-repaid)
  })
)

(define-read-only (get-user-liquidity (provider principal))
  (map-get? liquidity-providers { provider: provider })
)

(define-read-only (get-invoice-status (invoice-id uint))
  (match (map-get? invoices { invoice-id: invoice-id })
    invoice (ok (get status invoice))
    err-not-found
  )
)

(define-read-only (get-current-invoice-nonce)
  (ok (var-get invoice-nonce))
)

(define-read-only (calculate-discount-rate (invoice-amount uint) (days-until-due uint))
  (let
    (
      (time-factor (/ (* days-until-due base-discount-rate) days-per-year))
      (total-rate (+ time-factor risk-premium))
      (capped-rate (if (> total-rate max-discount-rate) max-discount-rate total-rate))
    )
    (ok capped-rate)
  )
)

(define-read-only (calculate-factored-amount (invoice-amount uint) (discount-rate uint))
  (let
    (
      (discount (/ (* invoice-amount discount-rate) basis-points))
      (factored (- invoice-amount discount))
    )
    (ok factored)
  )
)

(define-read-only (calculate-share-value)
  (let
    (
      (total-shares (var-get total-pool-shares))
      (total-liquidity (var-get total-pool-liquidity))
    )
    (if (is-eq total-shares u0)
      (ok u1000000) ;; Initial share value
      (ok (/ (* total-liquidity u1000000) total-shares))
    )
  )
)

(define-read-only (get-invoice-funder (invoice-id uint))
  (map-get? invoice-funders { invoice-id: invoice-id })
)

;; Private functions

(define-private (calculate-platform-fee (amount uint))
  (/ (* amount platform-fee-rate) basis-points)
)

(define-private (update-provider-stats (provider principal) (amount uint) (shares uint))
  (match (map-get? liquidity-providers { provider: provider })
    existing-provider
      (map-set liquidity-providers
        { provider: provider }
        {
          total-deposited: (+ (get total-deposited existing-provider) amount),
          shares: (+ (get shares existing-provider) shares),
          total-earned: (get total-earned existing-provider),
          deposit-count: (+ (get deposit-count existing-provider) u1),
          last-deposit-time: burn-block-height
        }
      )
    (map-set liquidity-providers
      { provider: provider }
      {
        total-deposited: amount,
        shares: shares,
        total-earned: u0,
        deposit-count: u1,
        last-deposit-time: burn-block-height
      }
    )
  )
)

(define-private (distribute-earnings (provider principal) (earnings uint))
  (match (map-get? liquidity-providers { provider: provider })
    existing-provider
      (begin
        (map-set liquidity-providers
          { provider: provider }
          (merge existing-provider { total-earned: (+ (get total-earned existing-provider) earnings) })
        )
        (ok true)
      )
    err-not-found
  )
)

;; Public functions

(define-public (register-invoice 
  (invoice-amount uint)
  (due-date uint)
  (debtor-name (string-ascii 100))
  (debtor-company (string-ascii 100))
  (invoice-number (string-ascii 50))
)
  (let
    (
      (invoice-id (+ (var-get invoice-nonce) u1))
      (current-time burn-block-height)
    )
    (asserts! (> invoice-amount u0) err-invalid-amount)
    (asserts! (> due-date current-time) err-invalid-date)
    
    (map-set invoices
      { invoice-id: invoice-id }
      {
        seller: tx-sender,
        debtor: debtor-name,
        invoice-amount: invoice-amount,
        due-date: due-date,
        factored-amount: u0,
        discount-rate: u0,
        status: status-pending,
        created-at: current-time,
        funded-at: u0,
        repaid-at: u0,
        debtor-company: debtor-company,
        invoice-number: invoice-number
      }
    )
    
    (var-set invoice-nonce invoice-id)
    (ok invoice-id)
  )
)

(define-public (approve-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status invoice) status-pending) err-invalid-status)
    
    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice { status: status-approved })
    )
    (ok true)
  )
)

(define-public (reject-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status invoice) status-pending) err-invalid-status)
    
    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice { status: status-rejected })
    )
    (ok true)
  )
)

(define-public (factor-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
      (invoice-amount (get invoice-amount invoice))
      (due-date (get due-date invoice))
      (days-until-due (- due-date burn-block-height))
      (discount-rate (unwrap! (calculate-discount-rate invoice-amount days-until-due) err-invalid-amount))
      (factored-amount (unwrap! (calculate-factored-amount invoice-amount discount-rate) err-invalid-amount))
      (current-liquidity (var-get total-pool-liquidity))
      (seller (get seller invoice))
    )
    (asserts! (is-eq (get status invoice) status-approved) err-not-approved)
    (asserts! (>= current-liquidity factored-amount) err-insufficient-liquidity)
    
    ;; Transfer factored amount to seller
    (try! (stx-transfer? factored-amount (as-contract tx-sender) seller))
    
    ;; Update invoice
    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice {
        status: status-funded,
        factored-amount: factored-amount,
        discount-rate: discount-rate,
        funded-at: burn-block-height
      })
    )
    
    ;; Record funder
    (map-set invoice-funders
      { invoice-id: invoice-id }
      { funder: (as-contract tx-sender), funded-amount: factored-amount }
    )
    
    ;; Update pool liquidity
    (var-set total-pool-liquidity (- current-liquidity factored-amount))
    (var-set total-invoices-factored (+ (var-get total-invoices-factored) u1))
    
    (ok factored-amount)
  )
)

(define-public (repay-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
      (invoice-amount (get invoice-amount invoice))
      (seller (get seller invoice))
      (factored-amount (get factored-amount invoice))
      (fee-amount (- invoice-amount factored-amount))
    )
    (asserts! (is-eq tx-sender seller) err-unauthorized)
    (asserts! (is-eq (get status invoice) status-funded) err-invalid-status)
    
    ;; Transfer repayment to contract
    (try! (stx-transfer? invoice-amount tx-sender (as-contract tx-sender)))
    
    ;; Update invoice
    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice {
        status: status-repaid,
        repaid-at: burn-block-height
      })
    )
    
    ;; Update pool stats
    (var-set total-pool-liquidity (+ (var-get total-pool-liquidity) invoice-amount))
    (var-set total-fees-collected (+ (var-get total-fees-collected) fee-amount))
    (var-set total-invoices-repaid (+ (var-get total-invoices-repaid) u1))
    
    (ok true)
  )
)

(define-public (mark-invoice-default (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
      (due-date (get due-date invoice))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status invoice) status-funded) err-invalid-status)
    (asserts! (> burn-block-height due-date) err-invalid-date)
    
    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice { status: status-defaulted })
    )
    (ok true)
  )
)

(define-public (add-liquidity (amount uint))
  (let
    (
      (share-value (unwrap! (calculate-share-value) err-invalid-amount))
      (shares-to-mint (/ (* amount u1000000) share-value))
    )
    (asserts! (> amount u0) err-zero-amount)
    
    ;; Transfer tokens to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update provider stats
    (update-provider-stats tx-sender amount shares-to-mint)
    
    ;; Update pool totals
    (var-set total-pool-liquidity (+ (var-get total-pool-liquidity) amount))
    (var-set total-pool-shares (+ (var-get total-pool-shares) shares-to-mint))
    
    (ok shares-to-mint)
  )
)

(define-public (remove-liquidity (shares uint))
  (let
    (
      (provider-data (unwrap! (map-get? liquidity-providers { provider: tx-sender }) err-not-found))
      (provider-shares (get shares provider-data))
      (share-value (unwrap! (calculate-share-value) err-invalid-amount))
      (withdrawal-amount (/ (* shares share-value) u1000000))
      (current-liquidity (var-get total-pool-liquidity))
    )
    (asserts! (> shares u0) err-zero-amount)
    (asserts! (<= shares provider-shares) err-insufficient-funds)
    (asserts! (<= withdrawal-amount current-liquidity) err-insufficient-liquidity)
    
    ;; Transfer tokens to provider
    (try! (as-contract (stx-transfer? withdrawal-amount tx-sender tx-sender)))
    
    ;; Update provider stats
    (map-set liquidity-providers
      { provider: tx-sender }
      (merge provider-data {
        shares: (- provider-shares shares)
      })
    )
    
    ;; Update pool totals
    (var-set total-pool-liquidity (- current-liquidity withdrawal-amount))
    (var-set total-pool-shares (- (var-get total-pool-shares) shares))
    
    (ok withdrawal-amount)
  )
)

(define-public (distribute-fee-to-provider (provider principal) (fee-share uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> fee-share u0) err-zero-amount)
    (try! (distribute-earnings provider fee-share))
    (ok true)
  )
)

;; title: invoice-factoring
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

