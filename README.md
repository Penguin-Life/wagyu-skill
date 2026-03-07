# 🥩 wagyu-skill

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![OpenClaw Skill](https://img.shields.io/badge/OpenClaw-Skill-6366F1)](https://clawhub.com)
[![shellcheck](https://github.com/Penguin-Life/wagyu-skill/actions/workflows/ci.yml/badge.svg)](https://github.com/Penguin-Life/wagyu-skill/actions/workflows/ci.yml)

**Cross-chain crypto swap skill for [OpenClaw](https://github.com/openclaw/openclaw) agents — powered by the [Wagyu API](https://api.wagyu.xyz).**

Swap between XMR, BTC, ETH, SOL, USDC, USDT, and more across chains with natural language commands. No account, no KYC.

---

## How It Works

```
┌──────────┐     "Swap 0.5 XMR      ┌──────────────┐
│          │      to BTC"            │              │
│   User   │ ──────────────────────► │  AI Agent    │
│          │                         │  (OpenClaw)  │
└──────────┘                         └──────┬───────┘
                                            │
                                   1. Quote │ POST /v1/quote
                                   2. Show  │ & confirm
                                   3. Order │ POST /v1/order
                                            ▼
                                     ┌──────────────┐
                                     │  Wagyu API   │
                                     │ (cross-chain │
                                     │   swap)      │
                                     └──────┬───────┘
                                            │
                                   Deposit address
                                            │
                                            ▼
                                     ┌──────────────┐
                                     │  User sends  │
                                     │  crypto to   │
                                     │  deposit addr│
                                     └──────┬───────┘
                                            │
                                     Auto-swap &
                                     delivery to
                                     destination
```

## Quick Start (OpenClaw)

1. Install the skill:
   ```bash
   clawhub install Penguin-Life/wagyu-skill
   ```

2. Talk to your agent:
   > "Swap 0.5 XMR to BTC, address bc1qxy2kgdygjrsqtzq2n0yrf2493p83kkfjhx0wlh"

   The agent gets a quote → confirms with you → creates the order → gives you a deposit address.

---

## Standalone CLI

The included `wagyu/scripts/wagyu.sh` works standalone too:

```bash
chmod +x wagyu/scripts/wagyu.sh

# List supported chains
./wagyu/scripts/wagyu.sh chains

# List tokens on Arbitrum
./wagyu/scripts/wagyu.sh tokens --chain 42161

# Quote: 0.5 XMR → BTC (auto-converts human amount)
./wagyu/scripts/wagyu.sh quote \
  --from-chain 0 --to-chain 20000000000001 \
  --from-token XMR --to-token BTC --human-amount 0.5

# Create order
./wagyu/scripts/wagyu.sh order \
  --from-chain 0 --to-chain 20000000000001 \
  --from-token XMR --to-token BTC --human-amount 0.5 \
  --to-address "bc1qexampleaddress"

# Check order status
./wagyu/scripts/wagyu.sh status --order-id "your-order-id"
```

### Example Output

```
$ ./wagyu.sh quote --from-chain 0 --to-chain 20000000000001 \
    --from-token XMR --to-token BTC --human-amount 0.5

Converted: 0.5 → 500000000000 (12 decimals)
Quote Result:
  From:     500000000000 XMR
  To:       123456 BTC
  Rate:     0.00024691
  Expires:  2026-03-08T12:00:00Z
```

```
$ ./wagyu.sh order ... --to-address "bc1qexample"

Order Created!
  Order ID:        abc-123-def
  Deposit Address: 4ABC...XYZ
  Send Amount:     500000000000
  Est. Receive:    123456
  Status:          awaiting_deposit

⏰ Deposit within 2 hours or the order expires.
```

---

## Supported Chains & Tokens

| Chain | Chain ID | Tokens |
|-------|----------|--------|
| Monero | `0` | XMR |
| Bitcoin | `20000000000001` | BTC |
| Arbitrum | `42161` | ETH, USDC, USDT |
| Solana | `1151111081099710` | SOL, USDC |

### Human-Readable Amounts

Use `--human-amount` instead of manually calculating smallest units:

```bash
# These are equivalent:
--human-amount 0.5   # (for XMR, auto-detects 12 decimals)
--amount 500000000000

# For unknown tokens, specify decimals:
--human-amount 100 --decimals 6
```

---

## Order Lifecycle

```
pending → awaiting_deposit → confirming → exchanging → sending → completed
                                                                  ↘ failed
                                                                  ↘ expired (2h timeout)
```

## Requirements

- `curl`, `jq`, `python3` (for amount conversion)

## Project Structure

```
wagyu-skill/
├── skill.json              # Package manifest
├── README.md               # This file (for humans)
├── wagyu/
│   ├── SKILL.md            # Agent instructions (for AI)
│   └── scripts/
│       └── wagyu.sh        # CLI wrapper
└── .github/workflows/
    └── ci.yml              # shellcheck + smoke tests
```

## License

[MIT](LICENSE)

---

Built with 🐧 by [Penguin-Life](https://github.com/Penguin-Life)
