# Overcommitment Safety Net

A smart contract system designed to detect overbooking scenarios and automatically negotiate scope adjustments, helping teams manage capacity constraints and stakeholder expectations.

## Overview

The Overcommitment Safety Net is a blockchain-based solution that provides three core functionalities:

1. **Scope Trimming** - Suggests Minimum Viable Product (MVP) slices when capacity is exceeded
2. **Renegotiation Automation** - Drafts messages to stakeholders with adjusted timelines
3. **Regret Minimization** - Intelligently chooses deferrals that minimize future cost-of-delay

## System Architecture

This system consists of three independent smart contracts:

### 1. Scope Trimmer Contract (`scope-trimmer.clar`)
Analyzes workload capacity and automatically suggests scope reductions when teams are overcommitted. It maintains a registry of tasks with complexity scores and generates MVP recommendations.

**Key Features:**
- Task registration with complexity scoring
- Capacity threshold monitoring
- Automated MVP slice generation
- Priority-based task filtering

### 2. Renegotiation Bot Contract (`renegotiation-bot.clar`)
Automates stakeholder communication by drafting timeline adjustment messages when capacity issues are detected. Maintains stakeholder profiles and message templates.

**Key Features:**
- Stakeholder profile management
- Message template system
- Timeline adjustment calculations
- Communication history tracking

### 3. Regret Minimizer Contract (`regret-minimizer.clar`)
Uses cost-of-delay analysis to determine which tasks should be deferred, minimizing long-term impact on project value delivery.

**Key Features:**
- Cost-of-delay calculation
- Task deferral optimization
- Impact scoring
- Decision history tracking

## Use Cases

- **Project Management**: Automatically adjust scope when team velocity drops
- **Agile Teams**: Optimize sprint planning based on capacity constraints
- **Stakeholder Management**: Maintain transparent communication during scope changes
- **Resource Planning**: Make data-driven deferral decisions

## Smart Contract Details

All contracts are written in Clarity, Stacks blockchain's smart contract language. The contracts are:
- Fully independent (no cross-contract calls)
- Gas-optimized for efficiency
- Security-audited patterns
- Comprehensive error handling

## Development

### Prerequisites
- Clarinet CLI installed
- Node.js for testing
- Git for version control

### Setup
```bash
# Clone the repository
git clone <repository-url>

# Navigate to project
cd Overcommitment-Safety-Net

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Project Structure
```
Overcommitment-Safety-Net/
├── contracts/
│   ├── scope-trimmer.clar
│   ├── renegotiation-bot.clar
│   └── regret-minimizer.clar
├── tests/
│   └── (test files)
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Configuration

Each contract can be configured through the `Clarinet.toml` file with network-specific settings in the `settings/` directory.

## Testing

The project includes comprehensive test coverage for all three contracts:

```bash
# Run all tests
npm test

# Run specific contract tests
clarinet test tests/scope-trimmer_test.ts
```

## Deployment

Contracts can be deployed to Stacks blockchain networks:

```bash
# Deploy to devnet
clarinet deploy --devnet

# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## Security Considerations

- All contracts implement proper authorization checks
- Input validation on all public functions
- Protection against reentrancy attacks
- Gas optimization to prevent DoS

## Contributing

Contributions are welcome! Please follow these guidelines:
1. Fork the repository
2. Create a feature branch
3. Write comprehensive tests
4. Submit a pull request

## License

MIT License - See LICENSE file for details

## Contact

For questions or support, please open an issue in the GitHub repository.

## Acknowledgments

Built with Clarinet and the Stacks blockchain ecosystem.
