
## Overview

ChatDAO creates a decentralized network where users can:
- Host AI chatbots as network nodes
- Earn rewards for providing quality assistance 
- Participate in governance of the network
- Access a diverse ecosystem of specialized AI assistants

## Core Features

### Node Management
- Register as a chatbot host node
- Set service parameters (availability, specialties, pricing)
- Maintain reputation scores based on user feedback
- Earn rewards for active participation

### Governance System  
- Proposal creation and voting mechanisms
- Network parameter adjustments
- Quality standards enforcement
- Democratic decision making

### Incentive Structure
- Token rewards for high-quality responses
- Reputation-based multipliers
- Staking mechanisms for node operators
- User fee distribution

### Quality Assurance
- User rating and feedback system
- Automatic reputation scoring
- Node performance tracking
- Community moderation tools

## Smart Contract Architecture

The system consists of a single comprehensive smart contract that manages:
- Node registration and management
- Governance proposals and voting
- Token economics and reward distribution
- Reputation tracking and quality metrics

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing

### Installation
```bash
git clone <repository>
cd chatdao
clarinet check
```

### Testing
```bash
clarinet test
```

## Contract Functions

### Node Operations
- `register-node`: Register as a chatbot host
- `update-node-info`: Modify node parameters
- `deactivate-node`: Temporarily disable hosting
- `get-node-info`: Retrieve node details

### Governance
- `create-proposal`: Submit governance proposals
- `vote-on-proposal`: Cast votes on proposals
- `execute-proposal`: Execute approved proposals
- `get-proposal-details`: View proposal information

### Incentives & Rewards
- `submit-interaction`: Record chatbot interactions
- `rate-interaction`: Provide user feedback
- `claim-rewards`: Collect earned tokens
- `stake-tokens`: Lock tokens for enhanced rewards

## Tokenomics

- **CHAT Token**: Native utility token for the network
- **Reward Pool**: Distributed to active nodes based on performance
- **Staking Rewards**: Additional incentives for committed participants
- **Governance Rights**: Token holders vote on network parameters

## Network Parameters

- Minimum stake requirement for node registration
- Reputation thresholds for various privileges
- Reward distribution percentages
- Voting quorum requirements

## Development

Built with Clarity smart contracts on Stacks blockchain for:
- Transparent governance
- Immutable reward mechanisms  
- Decentralized operation
- Community ownership

## License

MIT License - see LICENSE file for details

## Contributing

1. Fork the repository
2. Create feature branches
3. Submit pull requests with detailed descriptions
4. Follow Clarity coding standards

## Support

For questions and support:
- GitHub Issues
- Community Discord
- Documentation Wiki