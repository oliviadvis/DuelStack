;; title: DuelStack
;; version: 1.0.0
;; summary: A 1v1 gambling duel protocol with multiple game types and unified MMR
;; description: DuelStack allows players to create and join duels across different game types,
;;              with integrated matchmaking rating (MMR) system and automated prize distribution

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_DUEL_NOT_FOUND (err u101))
(define-constant ERR_DUEL_ALREADY_STARTED (err u102))
(define-constant ERR_DUEL_NOT_STARTED (err u103))
(define-constant ERR_INSUFFICIENT_FUNDS (err u104))
(define-constant ERR_ALREADY_JOINED (err u105))
(define-constant ERR_INVALID_GAME_TYPE (err u106))
(define-constant ERR_DUEL_FULL (err u107))
(define-constant ERR_DUEL_ALREADY_COMPLETED (err u108))
(define-constant ERR_INVALID_WINNER (err u109))
(define-constant ERR_MINIMUM_BET (err u110))
(define-constant ERR_CANNOT_JOIN_OWN_DUEL (err u111))

;; Game type constants
(define-constant GAME_TYPE_CHESS u1)
(define-constant GAME_TYPE_POKER u2)
(define-constant GAME_TYPE_DICE u3)
(define-constant GAME_TYPE_COINFLIP u4)

;; MMR constants
(define-constant INITIAL_MMR u1000)
(define-constant K_FACTOR u32) ;; ELO K-factor for rating adjustments
(define-constant MINIMUM_BET_AMOUNT u1000000) ;; 1 STX in microSTX

;; data vars
(define-data-var duel-nonce uint u0)
(define-data-var protocol-fee-percentage uint u2) ;; 2% protocol fee
(define-data-var total-fees-collected uint u0)

;; data maps
;; Stores duel information
(define-map duels
    uint
    {
        creator: principal,
        opponent: (optional principal),
        bet-amount: uint,
        game-type: uint,
        status: (string-ascii 20), ;; "open", "active", "completed"
        winner: (optional principal),
        created-at: uint,
        completed-at: (optional uint)
    }
)

;; Stores player MMR per game type
(define-map player-mmr
    { player: principal, game-type: uint }
    { mmr: uint, games-played: uint, wins: uint, losses: uint }
)

;; Stores player duel history
(define-map player-duels
    principal
    { total-duels: uint, active-duels: uint }
)

;; Stores duel stakes (held in escrow)
(define-map duel-escrow
    uint
    { total-staked: uint }
)

;; private functions

;; Initialize player MMR if not exists
(define-private (initialize-player-mmr (player principal) (game-type uint))
    (let ((existing (map-get? player-mmr { player: player, game-type: game-type })))
        (if (is-none existing)
            (map-set player-mmr
                { player: player, game-type: game-type }
                { mmr: INITIAL_MMR, games-played: u0, wins: u0, losses: u0 }
            )
            true
        )
    )
)

;; Calculate expected score for MMR calculation (ELO system)
(define-private (calculate-expected-score (rating-a uint) (rating-b uint))
    (let ((rating-diff (if (>= rating-a rating-b)
                          (- rating-a rating-b)
                          (- rating-b rating-a))))
        ;; Simplified expected score calculation
        ;; Returns a value representing probability * 100
        (if (>= rating-a rating-b)
            (if (> rating-diff u400) u95
            (if (> rating-diff u200) u75
            (if (> rating-diff u100) u64
            (if (> rating-diff u50) u57
                u50))))
            (if (> rating-diff u400) u5
            (if (> rating-diff u200) u25
            (if (> rating-diff u100) u36
            (if (> rating-diff u50) u43
                u50))))
        )
    )
)

;; Update player MMR after duel completion
(define-private (update-mmr (player principal) (opponent principal) (game-type uint) (won bool))
    (let (
        (player-stats (unwrap! (map-get? player-mmr { player: player, game-type: game-type }) false))
        (opponent-stats (unwrap! (map-get? player-mmr { player: opponent, game-type: game-type }) false))
        (player-mmr-val (get mmr player-stats))
        (opponent-mmr-val (get mmr opponent-stats))
        (expected-score (calculate-expected-score player-mmr-val opponent-mmr-val))
        (actual-score (if won u100 u0))
        (score-diff (if (>= actual-score expected-score)
                       (- actual-score expected-score)
                       (- expected-score actual-score)))
        (mmr-change (/ (* K_FACTOR score-diff) u100))
        (new-mmr (if won
                    (+ player-mmr-val mmr-change)
                    (if (> player-mmr-val mmr-change)
                        (- player-mmr-val mmr-change)
                        u0)))
    )
        (map-set player-mmr
            { player: player, game-type: game-type }
            {
                mmr: new-mmr,
                games-played: (+ (get games-played player-stats) u1),
                wins: (if won (+ (get wins player-stats) u1) (get wins player-stats)),
                losses: (if won (get losses player-stats) (+ (get losses player-stats) u1))
            }
        )
    )
)

;; Calculate protocol fee
(define-private (calculate-fee (amount uint))
    (/ (* amount (var-get protocol-fee-percentage)) u100)
)

;; public functions

;; Create a new duel
(define-public (create-duel (bet-amount uint) (game-type uint))
    (let (
        (duel-id (+ (var-get duel-nonce) u1))
        (player-duels-data (default-to
            { total-duels: u0, active-duels: u0 }
            (map-get? player-duels tx-sender)))
    )
        ;; Validate inputs
        (asserts! (>= bet-amount MINIMUM_BET_AMOUNT) ERR_MINIMUM_BET)
        (asserts! (or (is-eq game-type GAME_TYPE_CHESS)
                      (or (is-eq game-type GAME_TYPE_POKER)
                          (or (is-eq game-type GAME_TYPE_DICE)
                              (is-eq game-type GAME_TYPE_COINFLIP))))
                  ERR_INVALID_GAME_TYPE)

        ;; Transfer bet to contract (escrow)
        (try! (stx-transfer? bet-amount tx-sender (as-contract tx-sender)))

        ;; Initialize player MMR if needed
        (initialize-player-mmr tx-sender game-type)

        ;; Create duel
        (map-set duels duel-id
            {
                creator: tx-sender,
                opponent: none,
                bet-amount: bet-amount,
                game-type: game-type,
                status: "open",
                winner: none,
                created-at: stacks-block-height,
                completed-at: none
            }
        )

        ;; Set escrow
        (map-set duel-escrow duel-id { total-staked: bet-amount })

        ;; Update player duels count
        (map-set player-duels tx-sender
            {
                total-duels: (+ (get total-duels player-duels-data) u1),
                active-duels: (+ (get active-duels player-duels-data) u1)
            }
        )

        ;; Increment nonce
        (var-set duel-nonce duel-id)

        (ok duel-id)
    )
)

;; Join an existing duel
(define-public (join-duel (duel-id uint))
    (let (
        (duel (unwrap! (map-get? duels duel-id) ERR_DUEL_NOT_FOUND))
        (bet-amount (get bet-amount duel))
        (creator (get creator duel))
        (game-type (get game-type duel))
        (player-duels-data (default-to
            { total-duels: u0, active-duels: u0 }
            (map-get? player-duels tx-sender)))
        (creator-duels-data (default-to
            { total-duels: u0, active-duels: u0 }
            (map-get? player-duels creator)))
    )
        ;; Validate duel state
        (asserts! (is-eq (get status duel) "open") ERR_DUEL_ALREADY_STARTED)
        (asserts! (is-none (get opponent duel)) ERR_DUEL_FULL)
        (asserts! (not (is-eq tx-sender creator)) ERR_CANNOT_JOIN_OWN_DUEL)

        ;; Transfer bet to contract
        (try! (stx-transfer? bet-amount tx-sender (as-contract tx-sender)))

        ;; Initialize opponent MMR if needed
        (initialize-player-mmr tx-sender game-type)

        ;; Update duel status
        (map-set duels duel-id
            (merge duel {
                opponent: (some tx-sender),
                status: "active"
            })
        )

        ;; Update escrow
        (map-set duel-escrow duel-id
            { total-staked: (* bet-amount u2) }
        )

        ;; Update player duels count
        (map-set player-duels tx-sender
            {
                total-duels: (+ (get total-duels player-duels-data) u1),
                active-duels: (+ (get active-duels player-duels-data) u1)
            }
        )

        (ok true)
    )
)

;; Complete a duel and declare winner
(define-public (complete-duel (duel-id uint) (winner principal))
    (let (
        (duel (unwrap! (map-get? duels duel-id) ERR_DUEL_NOT_FOUND))
        (creator (get creator duel))
        (opponent (unwrap! (get opponent duel) ERR_DUEL_NOT_STARTED))
        (bet-amount (get bet-amount duel))
        (game-type (get game-type duel))
        (total-pot (* bet-amount u2))
        (fee (calculate-fee total-pot))
        (prize (- total-pot fee))
        (loser (if (is-eq winner creator) opponent creator))
        (creator-duels-data (unwrap! (map-get? player-duels creator) ERR_UNAUTHORIZED))
        (opponent-duels-data (unwrap! (map-get? player-duels opponent) ERR_UNAUTHORIZED))
    )
        ;; Validate
        (asserts! (is-eq (get status duel) "active") ERR_DUEL_NOT_STARTED)
        (asserts! (or (is-eq winner creator) (is-eq winner opponent)) ERR_INVALID_WINNER)

        ;; Update duel status
        (map-set duels duel-id
            (merge duel {
                status: "completed",
                winner: (some winner),
                completed-at: (some stacks-block-height)
            })
        )

        ;; Update MMR for both players
        (update-mmr winner loser game-type true)
        (update-mmr loser winner game-type false)

        ;; Transfer prize to winner
        (try! (as-contract (stx-transfer? prize tx-sender winner)))

        ;; Collect protocol fee
        (var-set total-fees-collected (+ (var-get total-fees-collected) fee))

        ;; Update active duels count
        (map-set player-duels creator
            (merge creator-duels-data {
                active-duels: (- (get active-duels creator-duels-data) u1)
            })
        )
        (map-set player-duels opponent
            (merge opponent-duels-data {
                active-duels: (- (get active-duels opponent-duels-data) u1)
            })
        )

        (ok prize)
    )
)

;; Cancel an open duel (only creator can cancel, only if no opponent)
(define-public (cancel-duel (duel-id uint))
    (let (
        (duel (unwrap! (map-get? duels duel-id) ERR_DUEL_NOT_FOUND))
        (creator (get creator duel))
        (bet-amount (get bet-amount duel))
        (player-duels-data (unwrap! (map-get? player-duels tx-sender) ERR_UNAUTHORIZED))
    )
        ;; Validate
        (asserts! (is-eq tx-sender creator) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status duel) "open") ERR_DUEL_ALREADY_STARTED)
        (asserts! (is-none (get opponent duel)) ERR_ALREADY_JOINED)

        ;; Return bet to creator
        (try! (as-contract (stx-transfer? bet-amount tx-sender creator)))

        ;; Update duel status
        (map-set duels duel-id
            (merge duel { status: "cancelled" })
        )

        ;; Update player duels count
        (map-set player-duels tx-sender
            (merge player-duels-data {
                active-duels: (- (get active-duels player-duels-data) u1)
            })
        )

        (ok true)
    )
)

;; Withdraw collected fees (contract owner only)
(define-public (withdraw-fees (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= amount (var-get total-fees-collected)) ERR_INSUFFICIENT_FUNDS)
        (try! (as-contract (stx-transfer? amount tx-sender CONTRACT_OWNER)))
        (var-set total-fees-collected (- (var-get total-fees-collected) amount))
        (ok amount)
    )
)

;; read only functions

;; Get duel information
(define-read-only (get-duel (duel-id uint))
    (map-get? duels duel-id)
)

;; Get player MMR for specific game type
(define-read-only (get-player-mmr (player principal) (game-type uint))
    (map-get? player-mmr { player: player, game-type: game-type })
)

;; Get player duel statistics
(define-read-only (get-player-stats (player principal))
    (map-get? player-duels player)
)

;; Get current duel nonce
(define-read-only (get-duel-nonce)
    (ok (var-get duel-nonce))
)

;; Get protocol fee percentage
(define-read-only (get-protocol-fee-percentage)
    (ok (var-get protocol-fee-percentage))
)

;; Get total fees collected
(define-read-only (get-total-fees-collected)
    (ok (var-get total-fees-collected))
)

;; Get duel escrow amount
(define-read-only (get-duel-escrow (duel-id uint))
    (map-get? duel-escrow duel-id)
)

;; Get player leaderboard stats for a game type
(define-read-only (get-leaderboard-stats (player principal) (game-type uint))
    (let ((stats (map-get? player-mmr { player: player, game-type: game-type })))
        (if (is-some stats)
            stats
            (some { mmr: INITIAL_MMR, games-played: u0, wins: u0, losses: u0 })
        )
    )
)
