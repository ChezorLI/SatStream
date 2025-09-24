# SatStream 🌊⚡

**Bitcoin Micropayments Platform on Stacks**

SatStream enables real-time micropayments streaming on the Stacks blockchain, leveraging Bitcoin's security for small, continuous payments to content creators, service providers, and applications.

## 🚀 Features

- **Real-time Streaming**: Create continuous payment streams that flow per block
- **Bitcoin-Secured**: Built on Stacks for Bitcoin-level security
- **Low Fees**: Optimized for micropayments with minimal platform fees (2.5%)
- **Flexible Duration**: Set custom stream durations in blocks
- **Instant Withdrawals**: Recipients can withdraw earned funds at any time
- **Stream Management**: Cancel streams and recover unused funds

## 📋 Use Cases

- **Content Creators**: Continuous payments for subscribers/viewers
- **API Services**: Pay-per-use for API calls and services  
- **Gaming**: Micro-rewards and in-game payments
- **IoT Devices**: Machine-to-machine micropayments
- **Subscriptions**: Block-by-block subscription payments
- **Freelancing**: Time-based payment streaming

## 🛠 Smart Contract Functions

### Core Functions

#### `deposit(amount)`
Deposit STX tokens to your SatStream balance for creating payment streams.

#### `create-stream(recipient, amount-per-second, duration-blocks)`
Create a new payment stream:
- `recipient`: Principal receiving the stream
- `amount-per-second`: Micro-STX amount per block
- `duration-blocks`: Stream duration in blocks

#### `withdraw-from-stream(stream-id)`
Withdraw earned funds from a stream (recipient only).

#### `cancel-stream(stream-id)` 
Cancel an active stream (sender or recipient can call).

### Read-Only Functions

#### `get-stream(stream-id)`
Get complete stream information.

#### `calculate-withdrawable(stream-id)`
Calculate how much the recipient can withdraw from a stream.

#### `get-user-balance(user)`
Get user's deposited balance.

## 💡 Example Usage

### Creating a Payment Stream

```clarity
;; Deposit 100,000 micro-STX
(contract-call? .satstream deposit u100000)

;; Create stream: 100 micro-STX per block for 1000 blocks
(contract-call? .satstream create-stream 
    'ST1RECIPIENT... 
    u100 
    u1000)
```

### Withdrawing from Stream

```clarity
;; Withdraw available funds from stream #1
(contract-call? .satstream withdraw-from-stream u1)
```

### Checking Stream Status

```clarity
;; Get stream details
(contract-call? .satstream get-stream u1)

;; Check withdrawable amount
(contract-call? .satstream calculate-withdrawable u1)
```

## 📊 Fee Structure

- **Platform Fee**: 2.5% (250 basis points) on withdrawn amounts
- **Minimum Stream**: 1,000 micro-STX total
- **Gas Costs**: Standard Stacks transaction fees apply

## 🔒 Security Features

- **Bitcoin Security**: Inherits Bitcoin's security through Stacks
- **Access Controls**: Only stream participants can manage streams
- **Balance Validation**: Prevents overspending and double-spending
- **Safe Math**: Protected against overflow/underflow attacks

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📈 Roadmap

- [ ] Web interface for stream management
- [ ] Mobile app integration
- [ ] Batch stream creation
- [ ] Stream templates
- [ ] Analytics dashboard
- [ ] Multi-token support
- [ ] Recurring stream automation

