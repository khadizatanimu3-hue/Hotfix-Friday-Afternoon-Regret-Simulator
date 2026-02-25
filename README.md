# Hotfix-Friday-Afternoon-Regret-Simulator

A Clarity smart contract system that quantifies the disaster probability of deploying "tiny changes" at 4:47 PM before a long weekend.

## Overview

This project implements a predictive smart contract system on the Stacks blockchain that measures deployment confidence and correlates Friday afternoon deployments with weekend on-call incidents. It's designed to track and analyze the relationship between deployment timing, developer hubris, and production incidents.

## Contracts

### 1. deployment-hubris-measurement
Measures and tracks the confidence level in deployments, particularly those infamous "just a one-liner" changes merged without proper staging tests.

**Key Features:**
- Records deployment confidence scores
- Tracks deployment timing (day of week, hour)
- Maintains historical deployment outcomes
- Calculates hubris index based on confidence vs. actual results
- Provides deployment risk assessment

### 2. weekend-on-call-curse-activation
Analyzes the correlation between "should be fine" Friday deployments and 2 AM PagerDuty incidents over the weekend.

**Key Features:**
- Logs weekend incident occurrences
- Correlates incidents with Friday deployments
- Tracks time-to-incident metrics
- Maintains incident severity ratings
- Generates curse activation probability scores

## Architecture

The system uses two independent smart contracts that work together conceptually but maintain no cross-contract dependencies:

```
┌─────────────────────────────────────┐
│  deployment-hubris-measurement      │
│  - Records deployments              │
│  - Tracks confidence levels         │
│  - Calculates risk scores           │
└─────────────────────────────────────┘

┌─────────────────────────────────────┐
│  weekend-on-call-curse-activation   │
│  - Logs weekend incidents           │
│  - Correlates with deployments      │
│  - Tracks incident patterns         │
└─────────────────────────────────────┘
```

## Use Cases

1. **Pre-Deployment Risk Assessment**: Check historical patterns before deploying on Friday afternoon
2. **Incident Analysis**: Review correlations between deployment confidence and actual incidents
3. **Team Awareness**: Educate developers about deployment timing risks
4. **Metrics Tracking**: Generate data-driven insights on deployment practices

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Basic understanding of Clarity smart contracts
- Stacks wallet for interacting with contracts

### Installation

```bash
# Clone the repository
git clone https://github.com/khadizatanimu3-hue/Hotfix-Friday-Afternoon-Regret-Simulator.git

# Navigate to the project directory
cd Hotfix-Friday-Afternoon-Regret-Simulator

# Check contract syntax
clarinet check

# Run tests
clarinet test
```

### Development

```bash
# Create a new contract
clarinet contract new <contract-name>

# Start Clarinet console
clarinet console

# Deploy to devnet
clarinet integrate
```

## Testing

The project includes comprehensive test suites for both contracts:

```bash
# Run all tests
clarinet test

# Run specific test file
clarinet test tests/deployment-hubris-measurement_test.ts
```

## Deployment

### Testnet Deployment
```bash
clarinet deploy --testnet
```

### Mainnet Deployment
```bash
clarinet deploy --mainnet
```

## Data Models

### Deployment Record
- `deployment-id`: Unique identifier
- `deployer`: Principal address
- `confidence-level`: uint (0-100)
- `day-of-week`: uint (0=Monday, 4=Friday)
- `hour`: uint (0-23)
- `is-tested`: bool
- `outcome`: (optional string) - "success" | "incident" | "rollback"

### Incident Record
- `incident-id`: Unique identifier
- `linked-deployment`: uint
- `occurred-at`: uint (timestamp)
- `severity`: uint (1-5)
- `time-to-resolution`: uint (minutes)
- `was-friday-deploy`: bool

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

MIT License - see LICENSE file for details

## Acknowledgments

Built with Clarity on Stacks blockchain. Inspired by every developer who's ever said "what could possibly go wrong?" on a Friday afternoon.

## Contact

- GitHub: [@khadizatanimu3-hue](https://github.com/khadizatanimu3-hue)
- Project Link: [https://github.com/khadizatanimu3-hue/Hotfix-Friday-Afternoon-Regret-Simulator](https://github.com/khadizatanimu3-hue/Hotfix-Friday-Afternoon-Regret-Simulator)

---

**Disclaimer**: This project is meant to provide insights and awareness about deployment practices. Deploy responsibly, especially on Fridays! 🚀
