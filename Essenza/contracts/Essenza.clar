;; Essenza - Mystical Treasury and Enchantment Protocol
;; A decentralized magical treasury for enchanting artifacts on Stacks blockchain

;; Error codes
(define-constant err-keeper-only (err u400))
(define-constant err-not-authorized (err u401))
(define-constant err-insufficient-essence (err u402))
(define-constant err-invalid-essence (err u403))
(define-constant err-vault-not-found (err u404))
(define-constant err-already-enchanting (err u405))
(define-constant err-not-enchanting (err u406))
(define-constant err-invalid-vault (err u407))
(define-constant err-keep-sealed (err u408))
(define-constant err-invalid-ritual (err u409))
(define-constant err-enchantment-incomplete (err u410))

;; Dragon keeper
(define-data-var dragon-keeper principal tx-sender)
(define-data-var keep-sealed bool false)

;; Vault configuration
(define-map mystical-vaults
  { vault-id: uint }
  {
    artifact-type: (string-ascii 32),
    enchantment-power: uint,
    min-essence-cost: uint,
    ritual-duration: uint,
    total-enchanted: uint,
    active: bool
  }
)

;; Enchanter rituals
(define-map enchanter-chambers
  { enchanter: principal, vault-id: uint }
  {
    essence-committed: uint,
    ritual-start: uint,
    last-channeling: uint,
    magic-accumulated: uint
  }
)

;; Vault counter
(define-data-var vault-counter uint u0)

;; Total keep treasury
(define-data-var keep-treasury uint u0)

;; Mana pool reserves
(define-data-var mana-pool uint u0)

;; Read-only functions

;; Get dragon keeper
(define-read-only (get-dragon-keeper)
  (var-get dragon-keeper)
)

;; Check if keep is sealed
(define-read-only (is-keep-sealed)
  (var-get keep-sealed)
)

;; Get vault information
(define-read-only (get-vault-info (vault-id uint))
  (map-get? mystical-vaults { vault-id: vault-id })
)

;; Get enchanter chamber information
(define-read-only (get-enchanter-chamber (enchanter principal) (vault-id uint))
  (map-get? enchanter-chambers { enchanter: enchanter, vault-id: vault-id })
)

;; Calculate channeled magic
(define-read-only (calculate-channeled-magic (enchanter principal) (vault-id uint))
  (let
    (
      (chamber-info (unwrap! (get-enchanter-chamber enchanter vault-id) (err u0)))
      (vault-info (unwrap! (get-vault-info vault-id) (err u0)))
      (current-moon stacks-block-height)
      (moon-diff (- current-moon (get last-channeling chamber-info)))
      (essence-amount (get essence-committed chamber-info))
      (enchantment-power (get enchantment-power vault-info))
    )
    (ok (/ (* essence-amount enchantment-power moon-diff) u52560)) ;; Annual enchantment rate calculation
  )
)

;; Get total vaults count
(define-read-only (get-total-vaults)
  (var-get vault-counter)
)

;; Get keep treasury
(define-read-only (get-keep-treasury)
  (var-get keep-treasury)
)

;; Get mana pool
(define-read-only (get-mana-pool)
  (var-get mana-pool)
)

;; Private functions

;; Check if caller is dragon keeper
(define-private (is-dragon-keeper (caller principal))
  (is-eq caller (var-get dragon-keeper))
)

;; Update enchanter magic
(define-private (update-enchanter-magic (enchanter principal) (vault-id uint))
  (let
    (
      (channeled-magic (unwrap! (calculate-channeled-magic enchanter vault-id) (err u0)))
      (chamber-info (unwrap! (get-enchanter-chamber enchanter vault-id) (err u0)))
      (current-moon stacks-block-height)
    )
    (map-set enchanter-chambers
      { enchanter: enchanter, vault-id: vault-id }
      (merge chamber-info {
        last-channeling: current-moon,
        magic-accumulated: (+ (get magic-accumulated chamber-info) channeled-magic)
      })
    )
    (ok channeled-magic)
  )
)

;; Public functions

;; Create a new mystical vault (keeper only)
(define-public (create-vault (artifact-type (string-ascii 32)) (enchantment-power uint) (min-essence-cost uint) (ritual-duration uint))
  (let
    (
      (new-vault-id (+ (var-get vault-counter) u1))
    )
    (asserts! (is-dragon-keeper tx-sender) err-keeper-only)
    (asserts! (not (var-get keep-sealed)) err-keep-sealed)
    (asserts! (> enchantment-power u0) err-invalid-essence)
    (asserts! (> min-essence-cost u0) err-invalid-essence)
    
    (map-set mystical-vaults
      { vault-id: new-vault-id }
      {
        artifact-type: artifact-type,
        enchantment-power: enchantment-power,
        min-essence-cost: min-essence-cost,
        ritual-duration: ritual-duration,
        total-enchanted: u0,
        active: true
      }
    )
    (var-set vault-counter new-vault-id)
    (ok new-vault-id)
  )
)

;; Begin enchantment ritual in a vault
(define-public (begin-ritual (vault-id uint) (essence uint))
  (let
    (
      (vault-info (unwrap! (get-vault-info vault-id) err-vault-not-found))
      (current-moon stacks-block-height)
      (existing-chamber (map-get? enchanter-chambers { enchanter: tx-sender, vault-id: vault-id }))
    )
    (asserts! (not (var-get keep-sealed)) err-keep-sealed)
    (asserts! (get active vault-info) err-invalid-vault)
    (asserts! (>= essence (get min-essence-cost vault-info)) err-invalid-essence)
    (asserts! (>= (stx-get-balance tx-sender) essence) err-insufficient-essence)
    (asserts! (is-none existing-chamber) err-already-enchanting)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? essence tx-sender (as-contract tx-sender)))
    
    ;; Update keep treasury
    (var-set keep-treasury (+ (var-get keep-treasury) essence))
    
    ;; Update vault total enchanted
    (map-set mystical-vaults
      { vault-id: vault-id }
      (merge vault-info { total-enchanted: (+ (get total-enchanted vault-info) essence) })
    )
    
    ;; Create chamber record
    (map-set enchanter-chambers
      { enchanter: tx-sender, vault-id: vault-id }
      {
        essence-committed: essence,
        ritual-start: current-moon,
        last-channeling: current-moon,
        magic-accumulated: u0
      }
    )
    
    (ok true)
  )
)

;; End enchantment ritual and withdraw essence
(define-public (end-ritual (vault-id uint))
  (let
    (
      (chamber-info (unwrap! (get-enchanter-chamber tx-sender vault-id) err-not-enchanting))
      (vault-info (unwrap! (get-vault-info vault-id) err-vault-not-found))
      (current-moon stacks-block-height)
      (essence-amount (get essence-committed chamber-info))
      (ritual-complete (+ (get ritual-start chamber-info) (get ritual-duration vault-info)))
    )
    (asserts! (not (var-get keep-sealed)) err-keep-sealed)
    (asserts! (>= current-moon ritual-complete) err-enchantment-incomplete)
    
    ;; Update magic before ending ritual
    (try! (update-enchanter-magic tx-sender vault-id))
    
    ;; Transfer essence back to enchanter
    (try! (as-contract (stx-transfer? essence-amount tx-sender tx-sender)))
    
    ;; Update keep treasury
    (var-set keep-treasury (- (var-get keep-treasury) essence-amount))
    
    ;; Update vault total enchanted
    (map-set mystical-vaults
      { vault-id: vault-id }
      (merge vault-info { total-enchanted: (- (get total-enchanted vault-info) essence-amount) })
    )
    
    ;; Remove chamber record
    (map-delete enchanter-chambers { enchanter: tx-sender, vault-id: vault-id })
    
    (ok essence-amount)
  )
)

;; Claim enchanted magic
(define-public (claim-magic (vault-id uint))
  (let
    (
      (chamber-info (unwrap! (get-enchanter-chamber tx-sender vault-id) err-not-enchanting))
      (channeled-magic (unwrap! (calculate-channeled-magic tx-sender vault-id) (err u0)))
      (total-magic (+ channeled-magic (get magic-accumulated chamber-info)))
    )
    (asserts! (not (var-get keep-sealed)) err-keep-sealed)
    (asserts! (> total-magic u0) err-invalid-essence)
    (asserts! (>= (var-get mana-pool) total-magic) err-insufficient-essence)
    
    ;; Transfer magic to enchanter
    (try! (as-contract (stx-transfer? total-magic tx-sender tx-sender)))
    
    ;; Update mana pool
    (var-set mana-pool (- (var-get mana-pool) total-magic))
    
    ;; Reset enchanter magic
    (let
      (
        (current-moon stacks-block-height)
      )
      (map-set enchanter-chambers
        { enchanter: tx-sender, vault-id: vault-id }
        (merge chamber-info {
          last-channeling: current-moon,
          magic-accumulated: u0
        })
      )
    )
    
    (ok total-magic)
  )
)

;; Replenish mana pool (keeper only)
(define-public (replenish-mana (amount uint))
  (begin
    (asserts! (is-dragon-keeper tx-sender) err-keeper-only)
    (asserts! (> amount u0) err-invalid-essence)
    (asserts! (>= (stx-get-balance tx-sender) amount) err-insufficient-essence)
    
    ;; Transfer STX to contract for mana
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update mana pool
    (var-set mana-pool (+ (var-get mana-pool) amount))
    
    (ok true)
  )
)

;; Update vault settings (keeper only)
(define-public (update-vault (vault-id uint) (enchantment-power uint) (active bool))
  (let
    (
      (vault-info (unwrap! (get-vault-info vault-id) err-vault-not-found))
    )
    (asserts! (is-dragon-keeper tx-sender) err-keeper-only)
    (asserts! (> enchantment-power u0) err-invalid-essence)
    
    (map-set mystical-vaults
      { vault-id: vault-id }
      (merge vault-info {
        enchantment-power: enchantment-power,
        active: active
      })
    )
    
    (ok true)
  )
)

;; Seal/unseal keep (keeper only)
(define-public (toggle-keep-seal)
  (begin
    (asserts! (is-dragon-keeper tx-sender) err-keeper-only)
    (var-set keep-sealed (not (var-get keep-sealed)))
    (ok (var-get keep-sealed))
  )
)

;; Transfer dragon keepership (keeper only)
(define-public (transfer-keepership (new-keeper principal))
  (begin
    (asserts! (is-dragon-keeper tx-sender) err-keeper-only)
    (var-set dragon-keeper new-keeper)
    (ok true)
  )
)

;; Emergency dragon hoard (keeper only) - for keep upgrades or emergencies
(define-public (emergency-hoard (amount uint))
  (begin
    (asserts! (is-dragon-keeper tx-sender) err-keeper-only)
    (asserts! (>= (var-get keep-treasury) amount) err-insufficient-essence)
    
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    (var-set keep-treasury (- (var-get keep-treasury) amount))
    
    (ok amount)
  )
)