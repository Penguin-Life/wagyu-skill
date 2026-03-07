# Wagyu — Cross-Chain Crypto Swap Skill

## When to Use

Use this skill when the user wants to:
- Swap / exchange / bridge cryptocurrency across chains
- Convert between XMR, BTC, ETH, SOL, USDC, USDT, or other supported tokens
- Get a quote for a cross-chain swap
- Check the status of an existing swap order

**Trigger phrases:** "swap", "exchange", "bridge", "convert" + crypto token names, or "wagyu" explicitly.

## API Base

```
https://api.wagyu.xyz
```

No API key required. Optional `WAGYU_API_KEY` env var for integrator fees.

## Chain & Token Reference

| Chain | `chainId` | Token | Address / Symbol | Decimals |
|-------|-----------|-------|------------------|----------|
| Monero | `0` | XMR | `XMR` | 12 |
| Bitcoin | `20000000000001` | BTC | `BTC` | 8 |
| Arbitrum | `42161` | ETH | `0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE` | 18 |
| Arbitrum | `42161` | USDC | `0xaf88d065e77c8cC2239327C5EDb3A432268e5831` | 6 |
| Arbitrum | `42161` | USDT | `0xFd086bC7CD5C481DCC9C85ebE478A1C0b69FCbb9` | 6 |
| Solana | `1151111081099710` | SOL | `11111111111111111111111111111111` | 9 |
| Solana | `1151111081099710` | USDC | `EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v` | 6 |

## Workflow

### Step 1: Parse User Intent

Extract: source token/chain, destination token/chain, destination address, amount.
If anything is missing, ask the user.

### Step 2: Get a Quote

```bash
bash <SKILL_DIR>/scripts/wagyu.sh quote \
  --from-chain 0 --to-chain 20000000000001 \
  --from-token XMR --to-token BTC --human-amount 0.5
```

The `--human-amount` flag auto-converts to smallest units (0.5 XMR → 500000000000).
For known tokens, decimals are auto-detected. For unknown tokens, add `--decimals <n>`.

You can also use `--amount <smallest_unit>` directly if you already have the raw value.

Present the quote clearly: amount sending, estimated receiving, exchange rate, fees.

### Step 3: Confirm with User

⚠️ **ALWAYS confirm before creating an order.** Show the quote and ask:
> "You'll send **0.5 XMR** and receive approximately **X.XXXX BTC** to address `bc1q...`. Proceed?"

**Never skip this step.**

### Step 4: Create Order

Only after user confirms:

```bash
bash <SKILL_DIR>/scripts/wagyu.sh order \
  --from-chain 0 --to-chain 20000000000001 \
  --from-token XMR --to-token BTC --human-amount 0.5 \
  --to-address "bc1qXXXXXX"
```

Report to user: deposit address, order ID, and the 2-hour deadline.
Include `depositMemo` if the API returns one (required for some chains).

### Step 5: Track Status

```bash
bash <SKILL_DIR>/scripts/wagyu.sh status --order-id <orderId>
```

Status progression: `pending` → `awaiting_deposit` → `confirming` → `exchanging` → `sending` → `completed`

Failed states: `failed`, `expired`

### Other Commands

```bash
# List supported chains
bash <SKILL_DIR>/scripts/wagyu.sh chains

# List tokens on a specific chain
bash <SKILL_DIR>/scripts/wagyu.sh tokens --chain 42161
```

## Error Handling

- **HTTP 4xx/5xx:** The script reports the API error message. Relay it to the user.
- **Amount too low:** Minimum swap is ~$20-25. Tell user to increase amount.
- **Invalid address:** API will reject; report the validation error.
- **Order expired:** 2-hour window passed. Create a new order.

## Important Notes

- Large XMR orders are automatically split via TWAP (sell >$5k, buy >$25k).
- Orders expire after **2 hours** without a deposit.
- The `--verify` flag on status lets you verify the destination address matches.
- All amounts in API calls use **string** type for large numbers.
