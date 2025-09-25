# 🎯 GivChain - Transparent Charity Donation Tracker

> A blockchain-powered smart contract system that ensures complete transparency from donor to beneficiary 🔍✨

## 🏗️ Project Overview

**GivChain** is a Clarity smart contract built for the Stacks blockchain that creates an immutable, transparent record of charitable donations. Every donation is tracked from the initial contribution through allocation and final spending, ensuring donors can see exactly how their funds are being used.

### 🎯 Key Features

- 🏛️ **Charity Registration**: Only contract owner can register legitimate charities
- 👥 **Donor Management**: Self-service donor registration with donation history tracking
- 💰 **Transparent Donations**: Complete audit trail for every STX donation
- 📋 **Fund Allocation**: Charities can allocate funds to specific beneficiaries
- 📊 **Spending Tracking**: Real-time visibility into how funds are spent
- 🔒 **Access Control**: Only authorized charity wallets can allocate/spend funds
- 📈 **Analytics**: Built-in statistics for donations, allocations, and spending
- ⛓️ **Immutable Records**: All transactions permanently recorded on-chain

## 💎 Smart Contract Features

### Core Functions

| Function | Description | Access Level |
|----------|-------------|-------------|
| `register-charity` | Register a new charity with metadata | Contract Owner Only |
| `register-donor` | Register as a donor (self-service) | Public |
| `donate` | Make a donation to a specific charity/beneficiary | Registered Donors |
| `allocate-funds` | Allocate received donations to beneficiaries | Charity Wallets |
| `spend-funds` | Record spending of allocated funds | Charity Wallets |
| `deactivate-charity` | Deactivate a charity | Contract Owner Only |

### Read-Only Functions

| Function | Purpose |
|----------|--------|
| `get-charity` | Get charity information and stats |
| `get-donor` | Get donor profile and donation history |
| `get-donation` | Get specific donation details |
| `get-beneficiary-info` | Get beneficiary allocation/spending totals |
| `get-charity-stats` | Get detailed charity financial statistics |
| `get-contract-info` | Get contract metadata and current state |

## ⚙️ Installation & Development

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- [Node.js](https://nodejs.org/) (v16+)
- Stacks wallet for testing

### Quick Start

```bash
# Clone the repository
git clone https://github.com/yourusername/Transparent-Charity-Donation-Tracker.git
cd Transparent-Charity-Donation-Tracker

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test

# Start local development environment
clarinet integrate
```

## 📜 Usage Examples

### 1. Register a Charity (Contract Owner)

```clarity
(contract-call? .GivChain register-charity 
  "Red Cross" 
  "International humanitarian aid organization" 
  'ST1CHARITY...WALLET)
```

### 2. Register as a Donor

```clarity
(contract-call? .GivChain register-donor "John Doe")
```

### 3. Make a Donation

```clarity
(contract-call? .GivChain donate 
  u1                          ;; charity-id
  "Disaster Relief Fund"      ;; beneficiary
  u1000000)                   ;; amount in microSTX (1 STX)
```

### 4. Allocate Funds (Charity Wallet)

```clarity
(contract-call? .GivChain allocate-funds u1)  ;; donation-id
```

### 5. Spend Funds (Charity Wallet)

```clarity
(contract-call? .GivChain spend-funds 
  u1                                    ;; donation-id
  "Emergency medical supplies purchase") ;; description
```

### 6. Query Charity Statistics

```clarity
(contract-call? .GivChain get-charity-stats u1)
```

**Returns:**
```clarity
{
  total-received: u5000000,     ;; 5 STX total received
  total-allocated: u3000000,    ;; 3 STX allocated to beneficiaries
  total-spent: u1500000,        ;; 1.5 STX actually spent
  unallocated: u2000000,        ;; 2 STX not yet allocated
  allocated-unspent: u1500000,  ;; 1.5 STX allocated but not spent
  active: true                  ;; charity is active
}
```

## 🔧 Contract Architecture

### Data Maps

- **`charities`**: Charity profiles and financial summaries
- **`donors`**: Donor profiles and donation history  
- **`donations`**: Individual donation records with full lifecycle
- **`charity-beneficiaries`**: Per-beneficiary allocation/spending totals
- **`donor-charity-totals`**: Donor-specific giving patterns per charity

### Events

The contract emits events for all major actions:
- `charity-registered`
- `donor-registered` 
- `donation-made`
- `funds-allocated`
- `funds-spent`
- `charity-deactivated`

## 🚀 Deployment

### Testnet Deployment

```bash
# Deploy to testnet
clarinet deployments generate --testnet
clarinet deployments apply -p testnet
```

### Mainnet Deployment

```bash
# Deploy to mainnet (use with caution)
clarinet deployments generate --mainnet
clarinet deployments apply -p mainnet
```

## 🛡️ Security Features

- **Access Control**: Function-level permissions prevent unauthorized actions
- **Input Validation**: All inputs are validated for type and range
- **State Consistency**: Prevents double-spending and invalid state transitions  
- **Immutable Records**: On-chain storage ensures tamper-proof donation tracking
- **Event Logging**: All actions emit events for external monitoring

## 📊 Monitoring & Analytics

### Track Donation Flow

```bash
# Get all donations for a charity
clarinet console
> (contract-call? .GivChain get-charity u1)

# Check specific donation status
> (contract-call? .GivChain get-donation u1)

# Monitor beneficiary funding
> (contract-call? .GivChain get-beneficiary-info u1 "Emergency Fund")
```

### Real-time Statistics

- Total donations per charity
- Allocation rates and timing
- Spending transparency with descriptions
- Donor giving patterns
- Beneficiary funding distribution

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch: `git checkout -b feature/amazing-feature`
3. Commit changes: `git commit -m 'Add amazing feature'`
4. Push to branch: `git push origin feature/amazing-feature`
5. Open a Pull Request

## 📄 License

MIT License - see [LICENSE](LICENSE) file for details.

## 🆘 Support

- 📧 Email: support@givchain.org
- 💬 Discord: [Join our community](https://discord.gg/givchain)
- 📖 Documentation: [Full API docs](https://docs.givchain.org)
- 🐛 Issues: [GitHub Issues](https://github.com/yourusername/Transparent-Charity-Donation-Tracker/issues)

---

**Built with ❤️ for transparency in charitable giving** 🌟

