;; SatStream - Bitcoin Micropayments Platform
;; A smart contract for streaming micropayments on Stacks

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-stream-not-active (err u104))
(define-constant err-unauthorized (err u105))

;; Data Variables
(define-data-var platform-fee-basis-points uint u250) ;; 2.5% platform fee
(define-data-var min-stream-amount uint u1000) ;; Minimum 1000 micro-STX per stream

;; Data Maps
(define-map streams
    { stream-id: uint }
    {
        sender: principal,
        recipient: principal,
        amount-per-second: uint,
        total-amount: uint,
        start-block: uint,
        end-block: uint,
        withdrawn: uint,
        active: bool
    }
)

(define-map user-balances
    { user: principal }
    { balance: uint }
)

(define-map stream-counter
    { dummy: bool }
    { counter: uint }
)

;; Initialize stream counter
(map-set stream-counter { dummy: true } { counter: u0 })

;; Read-only functions

(define-read-only (get-stream (stream-id uint))
    (map-get? streams { stream-id: stream-id })
)

(define-read-only (get-user-balance (user principal))
    (default-to u0 (get balance (map-get? user-balances { user: user })))
)

(define-read-only (get-platform-fee-basis-points)
    (var-get platform-fee-basis-points)
)

(define-read-only (get-min-stream-amount)
    (var-get min-stream-amount)
)

(define-read-only (calculate-withdrawable (stream-id uint))
    (match (map-get? streams { stream-id: stream-id })
        stream
        (let
            (
                (current-block stacks-block-height)
                (start-block (get start-block stream))
                (end-block (get end-block stream))
                (amount-per-second (get amount-per-second stream))
                (withdrawn (get withdrawn stream))
                (active (get active stream))
            )
            (if (and active (>= current-block start-block))
                (let
                    (
                        (blocks-elapsed (if (>= current-block end-block)
                                          (- end-block start-block)
                                          (- current-block start-block)))
                        (total-earned (* blocks-elapsed amount-per-second))
                    )
                    (if (>= total-earned withdrawn)
                        (ok (- total-earned withdrawn))
                        (ok u0)
                    )
                )
                (ok u0)
            )
        )
        (err err-not-found)
    )
)

;; Public functions

(define-public (deposit (amount uint))
    (let
        (
            (current-balance (get-user-balance tx-sender))
        )
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (map-set user-balances 
            { user: tx-sender } 
            { balance: (+ current-balance amount) }
        )
        (ok true)
    )
)

(define-public (withdraw-balance (amount uint))
    (let
        (
            (current-balance (get-user-balance tx-sender))
        )
        (asserts! (>= current-balance amount) err-insufficient-balance)
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
        (map-set user-balances 
            { user: tx-sender } 
            { balance: (- current-balance amount) }
        )
        (ok true)
    )
)

(define-public (create-stream (recipient principal) (amount-per-second uint) (duration-blocks uint))
    (let
        (
            (stream-id (+ (default-to u0 (get counter (map-get? stream-counter { dummy: true }))) u1))
            (total-amount (* amount-per-second duration-blocks))
            (sender-balance (get-user-balance tx-sender))
        )
        ;; Validate inputs
        (asserts! (>= total-amount (var-get min-stream-amount)) err-invalid-amount)
        (asserts! (> amount-per-second u0) err-invalid-amount)
        (asserts! (> duration-blocks u0) err-invalid-amount)
        (asserts! (>= sender-balance total-amount) err-insufficient-balance)
        
        ;; Deduct from sender balance
        (map-set user-balances 
            { user: tx-sender } 
            { balance: (- sender-balance total-amount) }
        )
        
        ;; Create stream
        (map-set streams
            { stream-id: stream-id }
            {
                sender: tx-sender,
                recipient: recipient,
                amount-per-second: amount-per-second,
                total-amount: total-amount,
                start-block: stacks-block-height,
                end-block: (+ stacks-block-height duration-blocks),
                withdrawn: u0,
                active: true
            }
        )
        
        ;; Update counter
        (map-set stream-counter { dummy: true } { counter: stream-id })
        
        (ok stream-id)
    )
)

(define-public (withdraw-from-stream (stream-id uint))
    (match (map-get? streams { stream-id: stream-id })
        stream
        (let
            (
                (recipient (get recipient stream))
                (withdrawable-result (calculate-withdrawable stream-id))
            )
            (asserts! (is-eq tx-sender recipient) err-unauthorized)
            (asserts! (get active stream) err-stream-not-active)
            
            (match withdrawable-result
                withdrawable-amount
                (if (> withdrawable-amount u0)
                    (let
                        (
                            (platform-fee (/ (* withdrawable-amount (var-get platform-fee-basis-points)) u10000))
                            (net-amount (- withdrawable-amount platform-fee))
                            (current-withdrawn (get withdrawn stream))
                        )
                        ;; Transfer to recipient
                        (try! (as-contract (stx-transfer? net-amount tx-sender recipient)))
                        
                        ;; Transfer platform fee to contract owner
                        (try! (as-contract (stx-transfer? platform-fee tx-sender contract-owner)))
                        
                        ;; Update stream withdrawn amount
                        (map-set streams
                            { stream-id: stream-id }
                            (merge stream { withdrawn: (+ current-withdrawn withdrawable-amount) })
                        )
                        
                        (ok net-amount)
                    )
                    (ok u0)
                )
                error-code
                error-code
            )
        )
        err-not-found
    )
)

(define-public (cancel-stream (stream-id uint))
    (match (map-get? streams { stream-id: stream-id })
        stream
        (let
            (
                (sender (get sender stream))
                (recipient (get recipient stream))
                (total-amount (get total-amount stream))
                (withdrawn (get withdrawn stream))
            )
            (asserts! (or (is-eq tx-sender sender) (is-eq tx-sender recipient)) err-unauthorized)
            (asserts! (get active stream) err-stream-not-active)
            
            ;; First, allow recipient to withdraw any pending amount
            (match (calculate-withdrawable stream-id)
                withdrawable-amount
                (if (> withdrawable-amount u0)
                    (let
                        (
                            (platform-fee (/ (* withdrawable-amount (var-get platform-fee-basis-points)) u10000))
                            (net-amount (- withdrawable-amount platform-fee))
                        )
                        (try! (as-contract (stx-transfer? net-amount tx-sender recipient)))
                        (try! (as-contract (stx-transfer? platform-fee tx-sender contract-owner)))
                        (map-set streams
                            { stream-id: stream-id }
                            (merge stream { withdrawn: (+ withdrawn withdrawable-amount) })
                        )
                        true
                    )
                    true
                )
                error-code
                false
            )
            
            ;; Return remaining balance to sender
            (let
                (
                    (updated-withdrawn (get withdrawn (unwrap-panic (map-get? streams { stream-id: stream-id }))))
                    (remaining-amount (- total-amount updated-withdrawn))
                    (sender-balance (get-user-balance sender))
                )
                (if (> remaining-amount u0)
                    (map-set user-balances 
                        { user: sender } 
                        { balance: (+ sender-balance remaining-amount) }
                    )
                    true
                )
            )
            
            ;; Mark stream as inactive
            (map-set streams
                { stream-id: stream-id }
                (merge stream { active: false })
            )
            
            (ok true)
        )
        err-not-found
    )
)

;; Admin functions

(define-public (set-platform-fee (new-fee-basis-points uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-fee-basis-points u1000) err-invalid-amount) ;; Max 10% fee
        (var-set platform-fee-basis-points new-fee-basis-points)
        (ok true)
    )
)

(define-public (set-min-stream-amount (new-min-amount uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set min-stream-amount new-min-amount)
        (ok true)
    )
)