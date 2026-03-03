# Wagyu — Cross-Chain Crypto Swap Skill

## When to Use This Skill

Use this skill when the user wants to:
- Swap / exchange / bridge cryptocurrency across chains
- Convert between XMR, BTC, ETH, SOL, USDC, USDT, or other supported tokens
- Get a quote for a cross-chain swap
- Check the status of an existing swap order
- List supported chains or tokens on Wagyu

**Trigger phrases:** "swap", "exchange", "bridge", "convert" + crypto token names, or "wagyu" explicitly.

## API Base

```
https://api.wagyu.xyz
```

No API key required. Optional `X-API-KEY` header for integrator fee collection (set via `WAGYU_API_KEY` env var).

## Chain & Token Reference

| Chain | `chainId` | Token | `fromToken` / `toToken` value |
|-------|-----------|-------|-------------------------------|
| Monero | `0` | XMR | `XMR` |
| Bitcoin | `20000000000001` | BTC | `BTC` |
| Arbitrum | `42161` | USDC | `0xaf88d065e77c8cC2239327C5EDb3A432268e5831` |
| Arbitrum | `42161` | USDT | `0xFd086bC7CD5C481DCC9C85ebE478A1C0b69FCbb9` |
| Arbitrum | `42161` | ETH | `0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE` |
| Solana | `1151111081099710` | SOL | `11111111111111111111111111111111` |
| Solana | `1151111081099710` | USDC | `EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v` |

## Amount Conversion

`fromAmount` must be in the **smallest unit** of the token:

| Token | Decimals | 1 unit in smallest | Example |
|-------|----------|--------------------|---------|
| XMR | 12 | `1000000000000` | 0.5 XMR = `500000000000` |
| BTC | 8 | `100000000` | 0.01 BTC = `1000000` |
| ETH | 18 | `1000000000000000000` | 0.1 ETH = `100000000000000000` |
| USDC | 6 | `1000000` | 100 USDC = `100000000` |
| USDT | 6 | `1000000` | 50 USDT = `50000000` |
| SOL | 9 | `1000000000` | 1 SOL = `1000000000` |

**Conversion formula:** `smallestUnit = humanAmount × 10^decimals`

To convert in bash without floating point issues:
```bash
# Example: 0.5 XMR (12 decimals)
echo "0.5 * 10^12" | bc | cut -d. -f1
# Result: 500000000000
```

## Workflow

### Step 1: Parse User Intent

Extract from the user's message:
- **Source token** and chain (e.g., "10 XMR")
- **Destination token** and chain (e.g., "to BTC")
- **Destination address** (e.g., "address bc1q...")
- **Amount** in human-readable form

If any required info is missing, ask the user.

### Step 2: Get a Quote

```bash
bash <SKILL_DIR>/scripts/wagyu.sh quote \
  --from-chain 0 --to-chain 20000000000001 \
  --from-token XMR --to-token BTC \
  --amount 500000000000
```

Or directly via curl:
```bash
curl -s -X POST https://api.wagyu.xyz/v1/quote \
  -H "Content-Type: application/json" \
  -d '{
    "fromChainId": 0,
    "toChainId": 20000000000001,
    "fromToken": "XMR",
    "toToken": "BTC",
    "fromAmount": "500000000000"
  }'
```

Present the quote to the user clearly:
- Amount sending
- Estimated amount receiving
- Exchange rate
- Any fees

### Step 3: Confirm with User

⚠️ **ALWAYS confirm before creating an order.** Show the quote and ask:
> "You'll send **0.5 XMR** and receive approximately **X.XXXX BTC** to address `bc1q...`. Proceed?"

**Never skip this step.**

### Step 4: Create Order

Only after user confirms:

```bash
bash <SKILL_DIR>/scripts/wagyu.sh order \
  --from-chain 0 --to-chain 20000000000001 \
  --from-token XMR --to-token BTC \
  --amount 500000000000 \
  --to-address "bc1qXXXXXX"
```

Response includes:
- `orderId` — save this for tracking
- `depositAddress` — where the user sends funds
- `depositMemo` — include if present (required for some chains)
- Estimated output amount

Report to user:
> "Order created! Send **0.5 XMR** to deposit address: `XXXXXXX`
> Order ID: `abc123`
> ⏰ Deposit within 2 hours or the order expires."

Include `depositMemo` if the API returns one.

### Step 5: Track Status

```bash
bash <SKILL_DIR>/scripts/wagyu.sh status --order-id <orderId>
```

Status progression: `pending` → `awaiting_deposit` → `confirming` → `exchanging` → `sending` → `completed`

Failed states: `failed`, `expired`

Poll periodically if user asks, or check on demand.

## Error Handling

- **HTTP 4xx/5xx:** Report the error message from the API response body.
- **Amount too low:** Minimum swap is ~$20-25. Tell user to increase amount.
- **Invalid address:** API will reject; report the validation error.
- **Order expired:** Inform user the 2-hour window passed. They need to create a new order.
- **Network issues:** Retry once, then report connectivity problem.

## Important Notes

- Large XMR orders are automatically split via TWAP (sell >$5k, buy >$25k).
- Orders expire after **2 hours** without a deposit.
- The `verify` query param on status endpoint lets you verify the destination address matches: `GET /v1/order/:id?verify=<address>`
- All amounts in API calls use **string** type for large numbers.

## Example Conversations

### Example 1: XMR → BTC swap

**User:** "Swap 2 XMR to BTC, my address is bc1qxy2kgdygjrsqtzq2n0yrf2493p83kkfjhx0wlh"

**Agent actions:**
1. Parse: 2 XMR → BTC, address bc1qxy2kgdygjrsqtzq2n0yrf2493p83kkfjhx0wlh
2. Convert: 2 XMR = `2000000000000` (12 decimals)
3. Call quote: fromChain=0, toChain=20000000000001, fromToken=XMR, toToken=BTC, amount=2000000000000
4. Show quote to user, ask confirmation
5. On confirm, create order
6. Report deposit address and order ID

### Example 2: USDC (Arbitrum) → SOL

**User:** "Convert 500 USDC to SOL, send to HN7cABqLq46Es1jh92dQQisAq662SmxELLLsHHe4YWrH"

**Agent actions:**
1. Parse: 500 USDC (Arb) → SOL, address HN7cAB...
2. Convert: 500 USDC = `500000000` (6 decimals)
3. Call quote: fromChain=42161, toChain=1151111081099710, fromToken=0xaf88d065e77c8cC2239327C5EDb3A432268e5831, toToken=11111111111111111111111111111111, amount=500000000
4. Show quote, confirm
5. Create order, report deposit address

### Example 3: Check order status

**User:** "Check my wagyu order abc123"

**Agent actions:**
1. Call status: `wagyu.sh status --order-id abc123`
2. Report current status to user
