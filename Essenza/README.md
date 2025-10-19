# Essenza - Mystical Treasury and Enchantment Protocol

A decentralized magical treasury smart contract for enchanting artifacts on the Stacks blockchain. DragonKeep allows users to deposit STX tokens into mystical vaults and earn enchantment rewards over time.

## Overview

Essenza is a yield-generating protocol themed around magical enchantments. Users (called "enchanters") can deposit STX into various "mystical vaults," and their deposits accumulate "magic" (rewards) based on the vault's enchantment power and duration of deposit.

## Key Concepts

- **Dragon Keeper**: The contract administrator who manages vaults and system parameters
- **Mystical Vaults**: Different staking pools with unique characteristics and reward rates
- **Enchanter Chambers**: Individual staking positions within vaults
- **Essence**: STX tokens deposited by enchanters
- **Magic**: Rewards accumulated over time based on staked essence
- **Mana Pool**: Reserve of STX tokens used to pay out rewards
- **Keep Treasury**: Total STX deposited across all vaults
- **Ritual**: The staking period during which essence generates magic

## Core Features

### For Enchanters (Users)

#### Begin Ritual (Stake)
Deposit STX into a vault to start earning rewards:
```clarity
(begin-ritual vault-id essence-amount)
```
- Requires minimum essence amount specified by vault
- Creates an enchanter chamber tracking your deposit
- Starts accumulating magic immediately

#### Claim Magic (Claim Rewards)
Withdraw accumulated rewards without ending your ritual:
```clarity
(claim-magic vault-id)
```
- Claims all accumulated magic to date
- Resets magic counter to zero
- Continues the ritual (principal remains staked)

#### End Ritual (Unstake)
Complete the ritual and withdraw your original deposit:
```clarity
(end-ritual vault-id)
```
- Must wait until minimum ritual duration has passed
- Automatically claims any remaining magic
- Returns original essence to enchanter
- Closes the enchanter chamber

### For Dragon Keeper (Admin)

#### Create Vault
Set up new staking pools:
```clarity
(create-vault artifact-type enchantment-power min-essence-cost ritual-duration)
```
- `artifact-type`: Descriptive name (up to 32 characters)
- `enchantment-power`: APY rate basis (higher = more rewards)
- `min-essence-cost`: Minimum deposit required
- `ritual-duration`: Minimum blocks before withdrawal allowed

#### Update Vault
Modify existing vault parameters:
```clarity
(update-vault vault-id enchantment-power active)
```
- Adjust reward rates
- Activate or deactivate vaults

#### Replenish Mana Pool
Add STX to the rewards pool:
```clarity
(replenish-mana amount)
```
- Keeper deposits STX for paying out rewards
- Essential for sustainable reward distribution

#### Toggle Keep Seal
Emergency pause mechanism:
```clarity
(toggle-keep-seal)
```
- Prevents all user operations when sealed
- Used for emergencies or maintenance

#### Transfer Keepership
Change contract administrator:
```clarity
(transfer-keepership new-keeper-address)
```

#### Emergency Hoard
Extract funds in emergencies:
```clarity
(emergency-hoard amount)
```
- Allows keeper to withdraw from treasury
- Use with caution - impacts system solvency

## Reward Calculation

Magic (rewards) accumulates using this formula:

```
magic = (essence × enchantment-power × blocks-elapsed) / 52,560
```

Where:
- `essence`: Amount of STX staked
- `enchantment-power`: Vault's reward multiplier
- `blocks-elapsed`: Number of blocks since last channeling
- `52,560`: Approximate annual block count (normalizes to yearly rate)

### Example

If you stake 1,000 STX in a vault with enchantment power of 500:
- After ~5,256 blocks (~10% of year): 9.5 STX earned
- After ~52,560 blocks (~1 year): 95 STX earned

## Read-Only Functions

Query contract state without transactions:

```clarity
(get-dragon-keeper)                           ; Returns current keeper address
(is-keep-sealed)                              ; Returns true if paused
(get-vault-info vault-id)                     ; Returns vault configuration
(get-enchanter-chamber enchanter vault-id)     ; Returns staking position
(calculate-channeled-magic enchanter vault-id) ; Returns pending rewards
(get-total-vaults)                            ; Returns number of vaults
(get-keep-treasury)                           ; Returns total staked STX
(get-mana-pool)                               ; Returns available rewards
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u400 | err-keeper-only | Only dragon keeper can perform this action |
| u401 | err-not-authorized | Caller not authorized |
| u402 | err-insufficient-essence | Insufficient STX balance or rewards |
| u403 | err-invalid-essence | Invalid amount specified |
| u404 | err-vault-not-found | Vault doesn't exist |
| u405 | err-already-enchanting | Already have active ritual in this vault |
| u406 | err-not-enchanting | No active ritual found |
| u407 | err-invalid-vault | Vault is inactive |
| u408 | err-keep-sealed | Contract is paused |
| u409 | err-invalid-ritual | Ritual parameters invalid |
| u410 | err-enchantment-incomplete | Minimum ritual duration not met |

## Security Considerations

### For Enchanters
- **Minimum Lock Period**: Essence is locked for the vault's ritual duration
- **Mana Pool Solvency**: Rewards can only be claimed if mana pool has sufficient balance
- **Keep Seal Risk**: Keeper can pause all operations
- **Keeper Trust**: Keeper has emergency withdrawal capabilities

### For Dragon Keeper
- **Proper Mana Management**: Ensure mana pool stays adequately funded
- **Reward Rate Balance**: Set enchantment powers that match mana replenishment
- **Emergency Use Only**: Use emergency-hoard sparingly to maintain trust

## Deployment Steps

1. Deploy contract to Stacks blockchain
2. Dragon keeper is automatically set to deployer (tx-sender)
3. Create initial vaults with appropriate parameters
4. Replenish mana pool with initial rewards budget
5. Announce vaults to community
6. Monitor mana pool and replenish regularly

## Best Practices

### For Enchanters
- Start with smaller deposits to test the system
- Understand the ritual duration before depositing
- Claim magic regularly to compound rewards
- Monitor mana pool levels before large deposits

### For Dragon Keeper
- Set realistic enchantment powers based on available mana
- Keep mana pool funded at 2-3x current treasury
- Test vault parameters on testnet first
- Communicate clearly about any keep seal actions
- Only use emergency functions when absolutely necessary

## Example Usage Flow

```clarity
;; 1. Keeper creates a vault
(contract-call? .dragonkeep create-vault "Ancient Rune" u500 u100000000 u1000)
;; Returns: (ok u1) - first vault created

;; 2. Keeper funds mana pool
(contract-call? .dragonkeep replenish-mana u50000000000)
;; Returns: (ok true)

;; 3. Enchanter begins ritual with 1000 STX
(contract-call? .dragonkeep begin-ritual u1 u1000000000)
;; Returns: (ok true)

;; 4. Wait some blocks...

;; 5. Check accumulated magic
(contract-call? .dragonkeep calculate-channeled-magic tx-sender u1)
;; Returns: (ok u9523809) - ~9.5 STX earned

;; 6. Claim magic
(contract-call? .dragonkeep claim-magic u1)
;; Returns: (ok u9523809)

;; 7. After ritual duration, end ritual
(contract-call? .dragonkeep end-ritual u1)
;; Returns: (ok u1000000000) - original essence returned
```

## Contract Architecture

```
DragonKeep
├── State Variables
│   ├── dragon-keeper (admin address)
│   ├── keep-sealed (pause flag)
│   ├── vault-counter (total vaults)
│   ├── keep-treasury (total staked)
│   └── mana-pool (rewards available)
├── Data Maps
│   ├── mystical-vaults (vault configurations)
│   └── enchanter-chambers (user positions)
└── Functions
    ├── User Functions
    │   ├── begin-ritual
    │   ├── end-ritual
    │   └── claim-magic
    └── Admin Functions
        ├── create-vault
        ├── update-vault
        ├── replenish-mana
        ├── toggle-keep-seal
        ├── transfer-keepership
        └── emergency-hoard
```

## Future Enhancements

Potential additions for future versions:
- Multiple artifact types per user
- Compound magic auto-reinvestment
- Vault-specific bonuses for long-term enchanters
- DAO governance for keeper actions
- NFT integration for enchanted artifacts
- Multi-sig keeper controls