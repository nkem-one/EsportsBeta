# EsportsBeta

A decentralized synthetic protocol on the Stacks blockchain that enables users to take positions on esports tournament revenues. Built with Clarity smart contracts, EsportsBeta allows participants to create tournaments, open long or short positions, and settle based on actual tournament performance.

## Overview

EsportsBeta creates a prediction market for competitive gaming and esports industry revenues. Users can speculate on whether tournaments will meet, exceed, or fall short of target revenue goals through a collateralized position system.

## Features

- **Tournament Creation**: Organizers can create new esports tournaments with target revenue goals and duration
- **Long Positions**: Take positions betting that tournament revenue will exceed targets
- **Short Positions**: Take positions betting that tournament revenue will fall short of targets
- **Collateralized Trading**: All positions require 150% minimum collateral ratio for risk management
- **Oracle-Based Price Feeds**: Authorized oracles update tournament revenue data in real-time
- **Automated Settlement**: Calculate and distribute payouts based on final tournament performance
- **Protocol Fees**: Configurable protocol fee system (default 0.25%)
- **Revenue Snapshots**: Historical tracking of tournament revenue at different block heights

## Technical Specifications

### Blockchain Platform
- **Blockchain**: Stacks
- **Language**: Clarity 3.0
- **Token Standard**: SIP-010 Fungible Token (esports-synth-token)

### Key Parameters
- **Minimum Collateral Ratio**: 150%
- **Default Protocol Fee**: 0.25% (25 basis points)
- **Maximum Protocol Fee**: 1% (100 basis points)

### Contract Components

#### Data Structures

**Tournaments**
- Name (50 character limit)
- Game title (30 character limit)
- Organizer principal
- Target revenue
- Actual revenue (updated by oracle)
- Start/end block heights
- Finalization status
- Total long/short positions

**User Positions**
- Position type (long or short)
- Position amount
- Entry price
- Collateral amount
- Settlement status

**Revenue Snapshots**
- Tournament ID
- Block height
- Revenue amount
- Timestamp

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity runtime packaged as a CLI tool
- [Node.js](https://nodejs.org/) (v14 or higher)
- [Git](https://git-scm.com/)

### Setup Instructions

1. Clone the repository:
```bash
git clone <repository-url>
cd EsportsBeta
```

2. Navigate to the contract directory:
```bash
cd EsportsBeta_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the contract setup:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Initialize the Contract

```clarity
(contract-call? .EsportsBeta initialize)
```

### Create a Tournament

```clarity
(contract-call? .EsportsBeta create-tournament
  "World Championship 2026"
  "League of Legends"
  u10000000000  ;; Target revenue: 10,000 STX (in microSTX)
  u1008         ;; Duration: ~1 week (assuming 10min blocks)
)
```

### Open a Long Position

```clarity
(contract-call? .EsportsBeta open-long-position
  u1                ;; Tournament ID
  u1000000000       ;; Position amount: 1,000 STX
  u1500000000       ;; Collateral: 1,500 STX (150% ratio)
)
```

### Open a Short Position

```clarity
(contract-call? .EsportsBeta open-short-position
  u1                ;; Tournament ID
  u500000000        ;; Position amount: 500 STX
  u750000000        ;; Collateral: 750 STX (150% ratio)
)
```

### Update Tournament Revenue (Oracle Only)

```clarity
(contract-call? .EsportsBeta update-tournament-revenue
  u1                ;; Tournament ID
  u12000000000      ;; Actual revenue: 12,000 STX
)
```

### Finalize Tournament (Oracle Only)

```clarity
(contract-call? .EsportsBeta finalize-tournament u1)
```

### Settle Position

```clarity
(contract-call? .EsportsBeta settle-position u1)
```

## Contract Functions Documentation

### Public Functions

#### Administrative Functions

**`initialize`**
- Initializes the contract and sets the deployer as an oracle operator
- Callable only by contract owner
- Returns: `(ok bool)`

**`add-oracle-operator (operator principal)`**
- Adds a new authorized oracle operator
- Callable only by contract owner
- Returns: `(ok bool)`

**`remove-oracle-operator (operator principal)`**
- Removes an oracle operator's authorization
- Callable only by contract owner
- Returns: `(ok bool)`

**`set-protocol-fee (new-fee uint)`**
- Updates the protocol fee percentage (max 1%)
- Callable only by contract owner
- Returns: `(ok bool)`

**`withdraw-protocol-fees`**
- Withdraws accumulated protocol fees to contract owner
- Callable only by contract owner
- Returns: `(ok uint)` - amount withdrawn

#### Tournament Management

**`create-tournament (name string-ascii-50) (game-title string-ascii-30) (target-revenue uint) (duration-blocks uint)`**
- Creates a new esports tournament
- Parameters:
  - `name`: Tournament name (max 50 characters)
  - `game-title`: Game name (max 30 characters)
  - `target-revenue`: Revenue target in microSTX
  - `duration-blocks`: Tournament duration in blocks
- Returns: `(ok uint)` - tournament ID

**`update-tournament-revenue (tournament-id uint) (revenue uint)`**
- Updates actual revenue for a tournament (oracle only)
- Creates a revenue snapshot at current block height
- Returns: `(ok bool)`

**`finalize-tournament (tournament-id uint)`**
- Finalizes tournament and enables position settlement (oracle only)
- Can only be called after tournament end block
- Returns: `(ok bool)`

#### Position Management

**`open-long-position (tournament-id uint) (amount uint) (collateral-amount uint)`**
- Opens a long position (bet revenue exceeds target)
- Requires minimum 150% collateral ratio
- Transfers collateral from user to contract
- Returns: `(ok bool)`

**`open-short-position (tournament-id uint) (amount uint) (collateral-amount uint)`**
- Opens a short position (bet revenue falls short)
- Requires minimum 150% collateral ratio
- Transfers collateral from user to contract
- Returns: `(ok bool)`

**`settle-position (tournament-id uint)`**
- Settles user's position after tournament finalization
- Calculates payout based on price movement
- Transfers payout to user
- Returns: `(ok uint)` - payout amount

### Read-Only Functions

**`get-tournament (tournament-id uint)`**
- Retrieves tournament details
- Returns: `(ok (optional tournament-data))`

**`get-user-position (tournament-id uint) (user principal)`**
- Retrieves user's position details
- Returns: `(ok (optional position-data))`

**`get-current-price (tournament-id uint)`**
- Calculates current synthetic price based on revenue vs target
- Formula: `(actual-revenue / target-revenue) * 100`
- Returns: `uint` - price value

**`is-oracle-authorized (operator principal)`**
- Checks if an address is an authorized oracle
- Returns: `bool`

**`get-protocol-stats`**
- Returns protocol statistics
- Returns: `(ok { tournament-count, protocol-fees, fee-percentage })`

### Private Functions

**`calculate-required-collateral (amount uint) (price uint)`**
- Calculates minimum collateral required for a position
- Uses 150% collateral ratio

**`calculate-payout (tournament-id uint) (user principal)`**
- Calculates settlement payout for a position
- Long positions profit when price increases
- Short positions profit when price decreases

## Deployment Guide

### Local Development (Devnet)

1. Start a local Clarinet console:
```bash
clarinet console
```

2. Deploy and test the contract:
```clarity
::deploy .EsportsBeta
(contract-call? .EsportsBeta initialize)
```

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully

4. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

5. Initialize the contract:
```bash
# Call initialize function after deployment
```

## Security Notes

### Access Control
- **Contract Owner**: Has exclusive rights to manage oracle operators, set protocol fees, and withdraw fees
- **Oracle Operators**: Can update tournament revenue and finalize tournaments
- **Users**: Can create tournaments and manage their own positions

### Risk Management
- **Minimum Collateral Ratio**: 150% collateral requirement protects against position losses
- **Collateral Lock**: User collateral is transferred to contract and held until settlement
- **Settlement Validation**: Positions can only be settled once and only after tournament finalization

### Oracle Trust Model
- Revenue data depends on authorized oracle operators
- Multiple oracles can be authorized for redundancy
- Contract owner controls oracle authorization
- Consider implementing multi-signature requirements for critical oracle functions

### Economic Considerations
- **Price Calculation**: Simple ratio-based pricing (actual/target * 100)
- **Payout Mechanism**: Profit/loss calculated based on entry price vs final price
- **Maximum Loss**: Limited to collateral amount (cannot lose more than deposited)
- **Protocol Fees**: Default 0.25%, capped at 1% maximum

### Potential Risks
- **Oracle Manipulation**: Malicious oracles could provide false revenue data
- **Tournament Finalization**: Requires oracle to call finalize function
- **Price Volatility**: Large positions could impact synthetic pricing
- **Front-Running**: Public blockchain nature allows transaction visibility

### Best Practices
1. Use multiple trusted oracle operators
2. Verify tournament finalization before settlement
3. Monitor collateral ratios for position health
4. Start with small position sizes for new tournaments
5. Implement off-chain monitoring for oracle data verification
6. Consider timelock mechanisms for critical administrative functions

## Contract Error Codes

- `u100`: Owner only operation
- `u101`: Not authorized
- `u102`: Invalid amount
- `u103`: Insufficient balance
- `u104`: Tournament not found
- `u105`: Tournament already exists
- `u106`: Tournament already finalized
- `u107`: Tournament still active
- `u108`: Position not found
- `u109`: Invalid price
- `u110`: Settlement failed

## License

This project is provided as-is for educational and development purposes. Please review and audit the code thoroughly before any production use.

## Contributing

Contributions are welcome. Please ensure all code follows Clarity best practices and includes appropriate tests.

## Support

For issues, questions, or contributions, please open an issue in the repository.
