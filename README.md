
A blockchain-based invoice factoring platform that enables small and medium enterprises (SMEs) to convert their outstanding invoices into immediate liquidity by selling them to decentralized liquidity pools.

## Overview

This system allows businesses to:
- Submit verified invoices for factoring
- Sell invoices to liquidity pools at discounted rates
- Receive immediate payment instead of waiting for invoice due dates
- Participate as liquidity providers to earn returns

## Key Features

### For Invoice Sellers (SMEs)
- Register invoices with complete details (amount, due date, debtor information)
- Submit invoices for verification and approval
- Receive immediate payment at a discounted rate
- Track invoice status throughout the lifecycle
- Repay invoice amounts when debtor settles

### For Liquidity Providers
- Contribute STX tokens to liquidity pools
- Earn returns from invoice factoring fees
- Withdraw liquidity with accumulated earnings
- View pool performance and statistics

### System Capabilities
- Multi-stage invoice verification workflow
- Automated discount rate calculation based on risk and time
- Pool-based liquidity management
- Fee distribution to liquidity providers
- Invoice status tracking (pending, approved, funded, repaid, defaulted)
- Risk-based pricing mechanism

## Architecture

The contract manages:
- Invoice registration and lifecycle
- Liquidity pool deposits and withdrawals
- Factoring transactions and settlements
- Fee calculations and distributions
- Access control and permissions

## Smart Contract Functions

### Invoice Management
- `register-invoice`: Submit a new invoice for factoring
- `approve-invoice`: Verify and approve pending invoices
- `reject-invoice`: Decline invalid invoices
- `factor-invoice`: Purchase approved invoice with pool liquidity
- `repay-invoice`: Settle factored invoice when debtor pays
- `mark-invoice-default`: Handle non-payment situations

### Liquidity Pool Operations
- `add-liquidity`: Contribute funds to the pool
- `remove-liquidity`: Withdraw funds and earnings
- `calculate-discount-rate`: Determine factoring cost
- `distribute-fees`: Allocate earnings to providers

### Information Queries
- `get-invoice-details`: Retrieve invoice information
- `get-pool-stats`: View liquidity pool metrics
- `get-user-liquidity`: Check provider balance
- `get-invoice-status`: Track invoice state

## Usage

### For SMEs Seeking Liquidity

1. Register your invoice with debtor and payment details
2. Wait for verification and approval
3. Receive factored amount (invoice value minus discount)
4. Repay full invoice amount when debtor settles

### For Liquidity Providers

1. Deposit STX tokens to the liquidity pool
2. Earn proportional share of factoring fees
3. Monitor pool performance
4. Withdraw funds when desired

## Technical Details

- Built with Clarity smart contract language
- Deployed on Stacks blockchain
- All transactions verified on-chain
- Transparent fee structure
- Automated settlement mechanisms

## Security Considerations

- Only contract owner can approve invoices
- Invoice sellers must repay factored amounts
- Liquidity providers can only withdraw their own funds
- All state changes are atomic and verifiable
- Protection against double-spending and re-entrancy

## Development

This project uses Clarinet for development and testing.

### Setup
```bash
clarinet check
```

### Testing
```bash
clarinet test
```

## License

MIT
