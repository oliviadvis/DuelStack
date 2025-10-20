# DuelStack

A decentralized 1v1 gambling duel protocol built on the Stacks blockchain. DuelStack enables players to create and join competitive duels across multiple game types with an integrated matchmaking rating (MMR) system and automated prize distribution.

## Overview

DuelStack provides a trustless, on-chain platform for competitive gaming with real stakes. The protocol supports multiple game types, tracks player performance through an MMR system, and ensures fair play through smart contract-enforced rules and automated escrow.

## Features

- **Multiple Game Types**: Support for Chess, Poker, Dice, and Coinflip
- **Unified MMR System**: ELO-based rating system tracking player performance across different game types
- **Automated Escrow**: Smart contract holds all bets securely until duel completion
- **Fair Prize Distribution**: Automatic winner payout minus protocol fee
- **Player Statistics**: Comprehensive tracking of games played, wins, losses, and MMR per game type
- **Duel Management**: Create, join, complete, and cancel duels with full state tracking
- **Protocol Fees**: Built-in fee mechanism (2% default) for platform sustainability
- **Anti-Abuse Measures**: Prevents self-dueling and ensures proper duel state transitions

## Technical Specifications

### Blockchain
- **Network**: Stacks
- **Language**: Clarity 3
- **Contract Version**: 1.0.0

### Constants

#### Game Types
- `GAME_TYPE_CHESS` (1): Strategic chess matches
- `GAME_TYPE_POKER` (2): Poker games
- `GAME_TYPE_DICE` (3): Dice-based games
- `GAME_TYPE_COINFLIP` (4): Simple coin flip duels

#### MMR Configuration
- `INITIAL_MMR`: 1000 (starting rating for all players)
- `K_FACTOR`: 32 (ELO rating adjustment multiplier)

#### Financial Parameters
- `MINIMUM_BET_AMOUNT`: 1,000,000 microSTX (1 STX)
- `PROTOCOL_FEE_PERCENTAGE`: 2% of total pot

### Data Structures

#### Duel
```clarity
{
    creator: principal,
    opponent: (optional principal),
    bet-amount: uint,
    game-type: uint,
    status: (string-ascii 20),  // "open", "active", "completed", "cancelled"
    winner: (optional principal),
    created-at: uint,
    completed-at: (optional uint)
}
```

#### Player MMR
```clarity
{
    mmr: uint,
    games-played: uint,
    wins: uint,
    losses: uint
}
```

#### Player Duels
```clarity
{
    total-duels: uint,
    active-duels: uint
}
```

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- Node.js (v14 or higher)
- Stacks wallet for testnet/mainnet deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd DuelStack
```

2. Navigate to the contract directory:
```bash
cd DuelStack_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify contract syntax:
```bash
clarinet check
```

5. Run tests:
```bash
clarinet test
```

## Usage Examples

### Creating a Duel

Create a new duel with a 5 STX bet for a chess game:

```clarity
(contract-call? .DuelStack create-duel u5000000 u1)
```

Parameters:
- `bet-amount`: Amount in microSTX (u5000000 = 5 STX)
- `game-type`: Game type constant (u1 = Chess)

Returns: Duel ID

### Joining a Duel

Join an existing open duel:

```clarity
(contract-call? .DuelStack join-duel u1)
```

Parameters:
- `duel-id`: ID of the duel to join

Returns: Success boolean

### Completing a Duel

Declare the winner and distribute prizes:

```clarity
(contract-call? .DuelStack complete-duel u1 'ST1PLAYER123...)
```

Parameters:
- `duel-id`: ID of the completed duel
- `winner`: Principal address of the winning player

Returns: Prize amount sent to winner

### Canceling a Duel

Cancel an open duel before anyone joins (creator only):

```clarity
(contract-call? .DuelStack cancel-duel u1)
```

Parameters:
- `duel-id`: ID of the duel to cancel

Returns: Success boolean

### Querying Player Stats

Get MMR and statistics for a specific game type:

```clarity
(contract-call? .DuelStack get-player-mmr 'ST1PLAYER123... u1)
```

Returns:
```clarity
{
    mmr: uint,
    games-played: uint,
    wins: uint,
    losses: uint
}
```

### Viewing Duel Information

Retrieve details about a specific duel:

```clarity
(contract-call? .DuelStack get-duel u1)
```

### Getting Player Duel Statistics

View overall player activity:

```clarity
(contract-call? .DuelStack get-player-stats 'ST1PLAYER123...)
```

Returns:
```clarity
{
    total-duels: uint,
    active-duels: uint
}
```

## Contract Functions

### Public Functions

#### create-duel
```clarity
(define-public (create-duel (bet-amount uint) (game-type uint)))
```
Creates a new duel with specified bet amount and game type. Transfers bet to escrow.

**Requirements:**
- Bet amount >= 1 STX
- Valid game type (1-4)
- Sufficient STX balance

**Returns:** Duel ID

#### join-duel
```clarity
(define-public (join-duel (duel-id uint)))
```
Joins an existing open duel as the opponent. Transfers matching bet to escrow.

**Requirements:**
- Duel exists and is open
- Not the duel creator
- Sufficient STX balance

**Returns:** Success boolean

#### complete-duel
```clarity
(define-public (complete-duel (duel-id uint) (winner principal)))
```
Completes an active duel, updates MMR, and distributes prizes.

**Requirements:**
- Duel is active
- Winner is either creator or opponent
- Called by contract (implementation-specific authorization)

**Returns:** Prize amount

#### cancel-duel
```clarity
(define-public (cancel-duel (duel-id uint)))
```
Cancels an open duel before opponent joins. Returns bet to creator.

**Requirements:**
- Caller is duel creator
- Duel is open
- No opponent has joined

**Returns:** Success boolean

#### withdraw-fees
```clarity
(define-public (withdraw-fees (amount uint)))
```
Withdraws accumulated protocol fees (owner only).

**Requirements:**
- Caller is contract owner
- Requested amount <= total fees collected

**Returns:** Withdrawn amount

### Read-Only Functions

#### get-duel
```clarity
(define-read-only (get-duel (duel-id uint)))
```
Returns complete duel information.

#### get-player-mmr
```clarity
(define-read-only (get-player-mmr (player principal) (game-type uint)))
```
Returns player MMR and statistics for specific game type.

#### get-player-stats
```clarity
(define-read-only (get-player-stats (player principal)))
```
Returns player's total and active duel counts.

#### get-duel-nonce
```clarity
(define-read-only (get-duel-nonce))
```
Returns current duel counter (total duels created).

#### get-protocol-fee-percentage
```clarity
(define-read-only (get-protocol-fee-percentage))
```
Returns current protocol fee percentage.

#### get-total-fees-collected
```clarity
(define-read-only (get-total-fees-collected))
```
Returns total protocol fees accumulated.

#### get-duel-escrow
```clarity
(define-read-only (get-duel-escrow (duel-id uint)))
```
Returns total STX held in escrow for a specific duel.

#### get-leaderboard-stats
```clarity
(define-read-only (get-leaderboard-stats (player principal) (game-type uint)))
```
Returns player stats for leaderboard display, with defaults for new players.

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

3. Verify deployment:
```bash
clarinet console --testnet
```

### Mainnet Deployment

1. Review and configure mainnet settings in `settings/Mainnet.toml`

2. Audit the contract thoroughly before deployment

3. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

4. Review the deployment plan carefully

5. Deploy to mainnet:
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

### Post-Deployment

1. Verify contract on Stacks Explorer
2. Test all functions with small amounts
3. Monitor for any issues
4. Document the deployed contract address

## MMR System

The protocol implements an ELO-based rating system with the following characteristics:

### Rating Calculation

1. **Expected Score**: Calculated based on rating difference between players
   - Difference > 400: 95% vs 5% win probability
   - Difference > 200: 75% vs 25% win probability
   - Difference > 100: 64% vs 36% win probability
   - Difference > 50: 57% vs 43% win probability
   - Equal ratings: 50% vs 50% win probability

2. **Rating Adjustment**:
   - Formula: `new_rating = old_rating +/- (K_FACTOR * score_difference / 100)`
   - K_FACTOR = 32 (provides moderate rating volatility)

3. **Rating Floor**: Player ratings cannot go below 0

### Per-Game-Type Tracking

MMR is tracked separately for each game type, allowing players to specialize and compete at different skill levels across games.

## Security Notes

### Smart Contract Security

1. **Escrow Protection**: All bets are held in contract escrow and cannot be withdrawn except through proper duel completion or cancellation

2. **State Validation**: Strict state machine enforcement prevents invalid transitions (e.g., completing a non-active duel)

3. **Authorization Checks**:
   - Only duel creators can cancel their duels
   - Only contract owner can withdraw fees
   - Cannot join your own duel

4. **Minimum Bet**: 1 STX minimum prevents dust attacks and ensures meaningful stakes

5. **No Re-entrancy**: Contract uses check-effects-interactions pattern

### Known Limitations

1. **Oracle Problem**: The contract does not verify game outcomes. Winner declaration requires an external oracle or trusted mechanism (implementation-specific).

2. **No Dispute Resolution**: Once a winner is declared, the decision is final. Implement off-chain verification before calling `complete-duel`.

3. **No Timeouts**: Duels do not expire automatically. Consider implementing timeout mechanisms in production.

4. **Fee Withdrawal**: Contract owner has unlimited fee withdrawal capability. Consider implementing governance or timelocks for production.

### Best Practices

1. **Testing**: Thoroughly test all duel flows before mainnet deployment
2. **Auditing**: Conduct professional security audit before handling significant value
3. **Oracle Integration**: Implement robust game outcome verification
4. **Monitoring**: Set up monitoring for suspicious activity or failed transactions
5. **Gradual Rollout**: Start with low bet limits and increase gradually
6. **Emergency Procedures**: Establish clear protocols for handling bugs or exploits

## Error Codes

- `u100` - ERR_UNAUTHORIZED: Caller not authorized for this action
- `u101` - ERR_DUEL_NOT_FOUND: Specified duel does not exist
- `u102` - ERR_DUEL_ALREADY_STARTED: Duel has already begun
- `u103` - ERR_DUEL_NOT_STARTED: Duel has not started yet
- `u104` - ERR_INSUFFICIENT_FUNDS: Insufficient balance or funds
- `u105` - ERR_ALREADY_JOINED: Duel already has an opponent
- `u106` - ERR_INVALID_GAME_TYPE: Invalid game type specified
- `u107` - ERR_DUEL_FULL: Duel already has maximum players
- `u108` - ERR_DUEL_ALREADY_COMPLETED: Duel is already finished
- `u109` - ERR_INVALID_WINNER: Winner must be creator or opponent
- `u110` - ERR_MINIMUM_BET: Bet amount below minimum (1 STX)
- `u111` - ERR_CANNOT_JOIN_OWN_DUEL: Cannot join a duel you created

## Project Structure

```
DuelStack/
├── README.md
└── DuelStack_contract/
    ├── contracts/
    │   └── DuelStack.clar          # Main smart contract
    ├── settings/
    │   ├── Devnet.toml             # Development network config
    │   ├── Testnet.toml            # Testnet configuration
    │   └── Mainnet.toml            # Mainnet configuration
    ├── Clarinet.toml               # Project configuration
    ├── package.json                # Node.js dependencies
    └── tsconfig.json               # TypeScript configuration
```

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with detailed description

## License

This project is provided as-is for educational and development purposes. Review and modify according to your needs before production use.

## Support

For questions, issues, or contributions:
- Open an issue on the project repository
- Review the Clarity documentation: https://docs.stacks.co/clarity
- Join the Stacks community: https://discord.gg/stacks

## Disclaimer

This smart contract handles real cryptocurrency. Users should:
- Understand the risks of blockchain-based gambling
- Only bet amounts they can afford to lose
- Verify all transactions before signing
- Understand that blockchain transactions are irreversible
- Comply with local gambling regulations

The developers are not responsible for any losses incurred through use of this protocol.
