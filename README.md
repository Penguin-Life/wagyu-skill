# 🥩 wagyu-skill

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![OpenClaw Skill](https://img.shields.io/badge/OpenClaw-Skill-blue)](https://clawhub.com)

**Cross-chain crypto swap skill for [OpenClaw](https://openclaw.com) agents — powered by the [Wagyu API](https://api.wagyu.xyz).**

Swap between XMR, BTC, ETH, SOL, USDC, USDT, and more across chains with natural language commands.

## What is Wagyu?

[Wagyu](https://wagyu.xyz) is a cross-chain swap/bridge protocol that enables trustless exchanges between different blockchains, including privacy-focused chains like Monero. It supports atomic swaps with no account or KYC required.

Key features:
- **Cross-chain:** Swap between Monero, Bitcoin, Ethereum (Arbitrum), Solana, and stablecoins
- **No account needed:** Just provide a destination address
- **Privacy-friendly:** Supports XMR ↔ any supported token
- **Auto-TWAP:** Large orders are automatically split for better execution

## Quick Start (OpenClaw)

1. Install the skill:
   ```bash
   clawhub install Penguin-Life/wagyu-skill
   ```

2. Talk to your agent:
   > "Swap 2 XMR to BTC, address bc1qxy2kgdygjrsqtzq2n0yrf2493p83kkfjhx0wlh"

   The agent will get a quote, confirm with you, create the order, and give you a deposit address.

## Manual CLI Usage

The included `scripts/wagyu.sh` can also be used standalone:

```bash
# Make executable
chmod +x scripts/wagyu.sh

# List supported chains
./scripts/wagyu.sh chains

# Get a quote: 0.5 XMR → BTC
./scripts/wagyu.sh quote \
  --from-chain 0 --to-chain 20000000000001 \
  --from-token XMR --to-token BTC \
  --amount 500000000000

# Create an order
./scripts/wagyu.sh order \
  --from-chain 0 --to-chain 20000000000001 \
  --from-token XMR --to-token BTC \
  --amount 500000000000 \
  --to-address "bc1qexampleaddress"

# Check order status
./scripts/wagyu.sh status --order-id "your-order-id"
```

### Environment Variables

| Variable | Required | Description |
|----------|----------|-------------|
| `WAGYU_API_KEY` | No | Optional API key for integrator fee collection |

## Supported Chains & Tokens

| Chain | Chain ID | Tokens |
|-------|----------|--------|
| Monero | `0` | XMR |
| Bitcoin | `20000000000001` | BTC |
| Arbitrum | `42161` | USDC, USDT, ETH |
| Solana | `1151111081099710` | SOL, USDC |

### Amount Decimals

| Token | Decimals | Example: 1 unit |
|-------|----------|-----------------|
| XMR | 12 | `1000000000000` |
| BTC | 8 | `100000000` |
| ETH | 18 | `1000000000000000000` |
| USDC/USDT | 6 | `1000000` |
| SOL | 9 | `1000000000` |

## API Reference

Base URL: `https://api.wagyu.xyz`

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/v1/chains` | List supported chains and tokens |
| POST | `/v1/quote` | Get exchange quote |
| POST | `/v1/order` | Create swap order |
| GET | `/v1/order/:orderId` | Check order status |

### Order Lifecycle

```
pending → awaiting_deposit → confirming → exchanging → sending → completed
                                                                  ↘ failed
                                                                  ↘ expired
```

Orders expire after **2 hours** without a deposit. Minimum swap amount is ~$20-25.

## Requirements

- `curl`
- `jq`

## Contributing

Contributions welcome! Please open an issue or PR.

1. Fork the repo
2. Create your feature branch (`git checkout -b feature/my-feature`)
3. Commit changes (`git commit -am 'Add feature'`)
4. Push (`git push origin feature/my-feature`)
5. Open a Pull Request

## License

[MIT](LICENSE)

---

Built with 🐧 by [Penguin-Life](https://github.com/Penguin-Life)
