;; title: EsportsBeta
;; version: 1.0.0
;; summary: Competitive gaming and esports industry revenue synthetic protocol
;; description: A protocol for creating synthetic exposure to esports tournament revenues,
;; allowing users to take positions on the performance of competitive gaming events

;; traits
;;

;; token definitions
;; Synthetic token representing esports revenue exposure
(define-fungible-token esports-synth-token)

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-invalid-amount (err u102))
(define-constant err-insufficient-balance (err u103))
(define-constant err-tournament-not-found (err u104))
(define-constant err-tournament-already-exists (err u105))
(define-constant err-tournament-finalized (err u106))
(define-constant err-tournament-active (err u107))
(define-constant err-position-not-found (err u108))
(define-constant err-invalid-price (err u109))
(define-constant err-settlement-failed (err u110))

;; Minimum collateral ratio (150%)
(define-constant min-collateral-ratio u150)

;; data vars
;;
(define-data-var tournament-nonce uint u0)
(define-data-var protocol-fee-percentage uint u25) ;; 0.25% = 25 basis points
(define-data-var total-protocol-fees uint u0)
(define-data-var oracle-address principal contract-owner)

;; data maps
;;

;; Tournament data structure
(define-map tournaments
  uint
  {
    name: (string-ascii 50),
    game-title: (string-ascii 30),
    organizer: principal,
    target-revenue: uint,
    actual-revenue: uint,
    start-block: uint,
    end-block: uint,
    is-finalized: bool,
    total-long-positions: uint,
    total-short-positions: uint
  }
)

;; User positions in tournaments
(define-map user-positions
  { tournament-id: uint, user: principal }
  {
    position-type: (string-ascii 5), ;; "long" or "short"
    amount: uint,
    entry-price: uint,
    collateral: uint,
    is-settled: bool
  }
)

;; Tournament revenue snapshots for price feeds
(define-map revenue-snapshots
  { tournament-id: uint, block-height: uint }
  { revenue: uint, timestamp: uint }
)

;; Authorized oracle operators
(define-map oracle-operators principal bool)

;; public functions
;;

;; Initialize the contract - set the deployer as oracle
(define-public (initialize)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set oracle-operators contract-owner true))
  )
)

;; Create a new esports tournament for synthetic trading
(define-public (create-tournament
  (name (string-ascii 50))
  (game-title (string-ascii 30))
  (target-revenue uint)
  (duration-blocks uint))
  (let
    (
      (tournament-id (+ (var-get tournament-nonce) u1))
      (start-block stacks-block-height)
      (end-block (+ stacks-block-height duration-blocks))
    )
    (asserts! (> target-revenue u0) err-invalid-amount)
    (asserts! (> duration-blocks u0) err-invalid-amount)

    (map-set tournaments tournament-id
      {
        name: name,
        game-title: game-title,
        organizer: tx-sender,
        target-revenue: target-revenue,
        actual-revenue: u0,
        start-block: start-block,
        end-block: end-block,
        is-finalized: false,
        total-long-positions: u0,
        total-short-positions: u0
      }
    )
    (var-set tournament-nonce tournament-id)
    (ok tournament-id)
  )
)

;; Open a long position (betting revenue will exceed target)
(define-public (open-long-position
  (tournament-id uint)
  (amount uint)
  (collateral-amount uint))
  (let
    (
      (tournament (unwrap! (map-get? tournaments tournament-id) err-tournament-not-found))
      (current-price (get-current-price tournament-id))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= collateral-amount (calculate-required-collateral amount current-price)) err-invalid-amount)
    (asserts! (not (get is-finalized tournament)) err-tournament-finalized)
    (asserts! (<= stacks-block-height (get end-block tournament)) err-tournament-finalized)

    ;; Transfer collateral from user
    (try! (stx-transfer? collateral-amount tx-sender (as-contract tx-sender)))

    ;; Create or update position
    (map-set user-positions
      { tournament-id: tournament-id, user: tx-sender }
      {
        position-type: "long",
        amount: amount,
        entry-price: current-price,
        collateral: collateral-amount,
        is-settled: false
      }
    )

    ;; Update tournament totals
    (map-set tournaments tournament-id
      (merge tournament { total-long-positions: (+ (get total-long-positions tournament) amount) })
    )

    (ok true)
  )
)

;; Open a short position (betting revenue will fall short of target)
(define-public (open-short-position
  (tournament-id uint)
  (amount uint)
  (collateral-amount uint))
  (let
    (
      (tournament (unwrap! (map-get? tournaments tournament-id) err-tournament-not-found))
      (current-price (get-current-price tournament-id))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= collateral-amount (calculate-required-collateral amount current-price)) err-invalid-amount)
    (asserts! (not (get is-finalized tournament)) err-tournament-finalized)
    (asserts! (<= stacks-block-height (get end-block tournament)) err-tournament-finalized)

    ;; Transfer collateral from user
    (try! (stx-transfer? collateral-amount tx-sender (as-contract tx-sender)))

    ;; Create or update position
    (map-set user-positions
      { tournament-id: tournament-id, user: tx-sender }
      {
        position-type: "short",
        amount: amount,
        entry-price: current-price,
        collateral: collateral-amount,
        is-settled: false
      }
    )

    ;; Update tournament totals
    (map-set tournaments tournament-id
      (merge tournament { total-short-positions: (+ (get total-short-positions tournament) amount) })
    )

    (ok true)
  )
)

;; Update tournament revenue (oracle function)
(define-public (update-tournament-revenue
  (tournament-id uint)
  (revenue uint))
  (let
    (
      (tournament (unwrap! (map-get? tournaments tournament-id) err-tournament-not-found))
    )
    (asserts! (is-oracle-authorized tx-sender) err-not-authorized)
    (asserts! (not (get is-finalized tournament)) err-tournament-finalized)

    ;; Update tournament revenue
    (map-set tournaments tournament-id
      (merge tournament { actual-revenue: revenue })
    )

    ;; Record snapshot
    (map-set revenue-snapshots
      { tournament-id: tournament-id, block-height: stacks-block-height }
      { revenue: revenue, timestamp: stacks-block-height }
    )

    (ok true)
  )
)

;; Finalize tournament and enable settlements
(define-public (finalize-tournament (tournament-id uint))
  (let
    (
      (tournament (unwrap! (map-get? tournaments tournament-id) err-tournament-not-found))
    )
    (asserts! (is-oracle-authorized tx-sender) err-not-authorized)
    (asserts! (>= stacks-block-height (get end-block tournament)) err-tournament-active)
    (asserts! (not (get is-finalized tournament)) err-tournament-finalized)

    (map-set tournaments tournament-id
      (merge tournament { is-finalized: true })
    )

    (ok true)
  )
)

;; Settle user position after tournament finalization
(define-public (settle-position (tournament-id uint))
  (let
    (
      (tournament (unwrap! (map-get? tournaments tournament-id) err-tournament-not-found))
      (position (unwrap! (map-get? user-positions { tournament-id: tournament-id, user: tx-sender }) err-position-not-found))
      (payout (calculate-payout tournament-id tx-sender))
    )
    (asserts! (get is-finalized tournament) err-tournament-active)
    (asserts! (not (get is-settled position)) err-settlement-failed)

    ;; Mark position as settled
    (map-set user-positions
      { tournament-id: tournament-id, user: tx-sender }
      (merge position { is-settled: true })
    )

    ;; Transfer payout if any
    (if (> payout u0)
      (try! (as-contract (stx-transfer? payout tx-sender tx-sender)))
      true
    )

    (ok payout)
  )
)

;; Add oracle operator
(define-public (add-oracle-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set oracle-operators operator true))
  )
)

;; Remove oracle operator
(define-public (remove-oracle-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-delete oracle-operators operator))
  )
)

;; Update protocol fee
(define-public (set-protocol-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u100) err-invalid-amount) ;; Max 1%
    (ok (var-set protocol-fee-percentage new-fee))
  )
)

;; Withdraw protocol fees
(define-public (withdraw-protocol-fees)
  (let
    (
      (fees (var-get total-protocol-fees))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> fees u0) err-invalid-amount)

    (var-set total-protocol-fees u0)
    (try! (as-contract (stx-transfer? fees tx-sender contract-owner)))
    (ok fees)
  )
)

;; read only functions
;;

;; Get tournament details
(define-read-only (get-tournament (tournament-id uint))
  (ok (map-get? tournaments tournament-id))
)

;; Get user position
(define-read-only (get-user-position (tournament-id uint) (user principal))
  (ok (map-get? user-positions { tournament-id: tournament-id, user: user }))
)

;; Get current tournament price (based on revenue vs target)
(define-read-only (get-current-price (tournament-id uint))
  (match (map-get? tournaments tournament-id)
    tournament
      (let
        (
          (actual (get actual-revenue tournament))
          (target (get target-revenue tournament))
        )
        (if (is-eq target u0)
          u100 ;; Default price of 100 if no target set
          ;; Price = (actual / target) * 100
          (/ (* actual u100) target)
        )
      )
    u100 ;; Default if tournament not found
  )
)

;; Check if address is authorized oracle
(define-read-only (is-oracle-authorized (operator principal))
  (default-to false (map-get? oracle-operators operator))
)

;; Get protocol statistics
(define-read-only (get-protocol-stats)
  (ok {
    tournament-count: (var-get tournament-nonce),
    protocol-fees: (var-get total-protocol-fees),
    fee-percentage: (var-get protocol-fee-percentage)
  })
)

;; private functions
;;

;; Calculate required collateral for position
(define-private (calculate-required-collateral (amount uint) (price uint))
  (/ (* (* amount price) min-collateral-ratio) u10000)
)

;; Calculate payout for settled position
(define-private (calculate-payout (tournament-id uint) (user principal))
  (match (map-get? tournaments tournament-id)
    tournament
      (match (map-get? user-positions { tournament-id: tournament-id, user: user })
        position
          (let
            (
              (actual-revenue (get actual-revenue tournament))
              (target-revenue (get target-revenue tournament))
              (position-amount (get amount position))
              (collateral (get collateral position))
              (entry-price (get entry-price position))
              (final-price (get-current-price tournament-id))
              (is-long (is-eq (get position-type position) "long"))
            )
            ;; Calculate P&L based on price movement
            (if is-long
              ;; Long position: profit if price goes up
              (if (> final-price entry-price)
                (+ collateral (/ (* position-amount (- final-price entry-price)) u100))
                (if (< final-price entry-price)
                  (let
                    (
                      (loss (/ (* position-amount (- entry-price final-price)) u100))
                    )
                    (if (> collateral loss)
                      (- collateral loss)
                      u0
                    )
                  )
                  collateral
                )
              )
              ;; Short position: profit if price goes down
              (if (< final-price entry-price)
                (+ collateral (/ (* position-amount (- entry-price final-price)) u100))
                (if (> final-price entry-price)
                  (let
                    (
                      (loss (/ (* position-amount (- final-price entry-price)) u100))
                    )
                    (if (> collateral loss)
                      (- collateral loss)
                      u0
                    )
                  )
                  collateral
                )
              )
            )
          )
        u0
      )
    u0
  )
)
