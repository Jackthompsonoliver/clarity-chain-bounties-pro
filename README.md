# Clarity Chain Bounties Pro

A decentralized bounty platform built on the Stacks blockchain using Clarity smart contracts. This platform enables developers, bug hunters, and researchers to create, manage, and participate in bounties with built-in reward locking, dispute resolution, and staking-powered reputation.

## Overview

Clarity Chain Bounties Pro provides a trustless environment for bounty creation and completion. Bounty creators can lock rewards in the contract, while participants can submit their work and compete for rewards. The platform includes a dispute resolution mechanism and reputation tracking through staking.

## Features

- **Bounty Creation**: Create bounties with customizable rewards and deadlines
- **Staking System**: Stake STX tokens to build reputation and access higher-tier bounties
- **Submission Management**: Submit work for review and track submission status
- **Reward Distribution**: Automated reward distribution upon bounty completion
- **Dispute Resolution**: Built-in mechanism for handling disputes between creators and participants
- **Reputation Tracking**: Track user reputation through completed bounties and stakes

## Smart Contracts

### bounty-core.clar

The main contract that handles:
- Bounty creation and management
- Staking logic for reputation
- Submission handling and approval
- Reward distribution
- Dispute processing and resolution

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm for testing

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd clarity-chain-bounties-pro

# Install dependencies
npm install

# Run tests
npm test
```

### Running Checks

```bash
# Check contract syntax
clarinet check

# Run the test suite
clarinet test
```

## Usage

### Creating a Bounty

Bounty creators can create bounties by specifying:
- Title and description
- Reward amount in STX
- Deadline for submissions
- Required reputation level

### Staking

Users can stake STX tokens to:
- Build their reputation score
- Gain access to higher-value bounties
- Demonstrate commitment to the platform

### Submitting Work

Participants can submit their work for bounties they qualify for. Submissions include:
- Link to work or proof of completion
- Description of the solution
- Optional supporting materials

### Claiming Rewards

Once a submission is approved by the bounty creator, the participant can claim their reward from the smart contract.

## Project Structure

```
clarity-chain-bounties-pro/
├── contracts/
│   └── bounty-core.clar
├── tests/
│   └── bounty-core.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Testing

The project includes comprehensive tests covering:
- Bounty creation and management
- Staking and reputation tracking
- Submission workflows
- Reward distribution
- Dispute resolution
- Edge cases and error handling

## Security Considerations

- All bounty rewards are locked in the contract until completion or dispute resolution
- Staking prevents spam and encourages good-faith participation
- Dispute resolution requires consensus or time-based resolution
- No admin privileges that can arbitrarily control funds

## Contributing

Contributions are welcome! Please ensure all tests pass and follow the existing code style.

## License

MIT License

## Contact

For questions or support, please open an issue in the repository.
