
LeaseFi is a decentralized asset leasing platform built on Stacks blockchain using Clarity smart contracts. The system enables equipment owners to rent out their assets using locked tokens as collateral, creating a trustless and transparent leasing ecosystem.

## Features

### Core Functionality
- **Asset Registration**: Equipment owners can register their assets on-chain
- **Lease Creation**: Create lease agreements with specified terms and collateral requirements
- **Token Locking**: Renters must lock tokens as collateral before accessing equipment
- **Automated Enforcement**: Smart contract enforces lease terms and handles disputes
- **Flexible Pricing**: Support for various pricing models (hourly, daily, monthly)
- **Collateral Management**: Automatic collateral handling based on lease compliance

### Key Benefits
- **Trustless Operations**: No intermediaries required for lease agreements
- **Transparent Terms**: All lease conditions stored immutably on-chain
- **Automated Compliance**: Smart contract handles payments and collateral automatically
- **Global Access**: Anyone can participate in the leasing ecosystem
- **Dispute Resolution**: Built-in mechanisms for handling lease violations

## Smart Contract Architecture

### Main Contract: `asset-leasing`
The core contract manages all leasing operations including:
- Asset registration and management
- Lease agreement creation and execution
- Collateral locking and release
- Payment processing
- Dispute handling

### Key Data Structures
- **Assets**: Equipment details, ownership, and availability status
- **Leases**: Active lease agreements with terms and conditions
- **Collateral**: Locked tokens for each active lease
- **Payments**: Payment history and schedules

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for testing

### Installation
```bash
git clone <repository-url>
cd LeaseFi
npm install
```

### Testing
```bash
clarinet check
clarinet test
```

### Deployment
```bash
clarinet deploy
```

## Usage Examples

### Registering an Asset
Equipment owners can register their assets by calling the `register-asset` function with asset details and pricing information.

### Creating a Lease
Renters can initiate leases by calling `create-lease` with the desired asset ID and lease duration.

### Managing Collateral
The system automatically handles collateral locking when leases are created and releases collateral upon successful lease completion.

## Security Features

- **Collateral Protection**: Locked tokens ensure compliance with lease terms
- **Owner Verification**: Only asset owners can modify their registered equipment
- **Payment Validation**: All payments are validated and recorded on-chain
- **Lease Enforcement**: Automated enforcement of lease terms and conditions

## Contract Functions

### Public Functions
- `register-asset`: Register new equipment for leasing
- `create-lease`: Initiate a new lease agreement
- `end-lease`: Terminate an active lease
- `claim-collateral`: Claim collateral for lease violations
- `make-payment`: Process lease payments

### Read-Only Functions
- `get-asset-info`: Retrieve asset details
- `get-lease-info`: Get lease agreement information
- `get-collateral-amount`: Check locked collateral
- `is-lease-active`: Check lease status

## Economic Model

The LeaseFi platform uses a collateral-based system where:
- Renters lock tokens as collateral (typically 110-150% of asset value)
- Payments are processed automatically according to lease terms
- Collateral is released upon successful lease completion
- Asset owners can claim collateral for lease violations

## Roadmap

- ✅ Core leasing functionality
- ✅ Collateral management system
- 🔄 Multi-asset support
- 🔄 Advanced pricing models
- 📋 Integration with external oracles
- 📋 Mobile application interface
- 📋 Cross-chain compatibility

## Contributing

1. Fork the repository
2. Create a feature branch
3. Implement your changes
4. Add comprehensive tests
5. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For questions and support, please open an issue in the GitHub repository or contact the development team.