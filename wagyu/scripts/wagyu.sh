#!/usr/bin/env bash
# wagyu.sh — Cross-chain crypto swap CLI via Wagyu API
# Usage: wagyu.sh <command> [options]
# Run wagyu.sh --help for full reference.
set -euo pipefail

API_BASE="https://api.wagyu.xyz"
WAGYU_API_KEY="${WAGYU_API_KEY:-}"

# --- Helpers ---

die() { echo "ERROR: $*" >&2; exit 1; }

# Build curl auth args into an array
_curl_auth=()
if [[ -n "$WAGYU_API_KEY" ]]; then
  _curl_auth=(-H "X-API-KEY: $WAGYU_API_KEY")
fi

api_get() {
  local url="$1"
  local http_code body
  body=$(curl -sS -w '\n%{http_code}' "${_curl_auth[@]}" "$url" 2>&1) || die "Network error: $body"
  http_code=$(echo "$body" | tail -1)
  body=$(echo "$body" | sed '$d')
  if [[ "$http_code" -ge 400 ]]; then
    die "API error ($http_code): $body"
  fi
  echo "$body"
}

api_post() {
  local url="$1" data="$2"
  local http_code body
  body=$(curl -sS -w '\n%{http_code}' -X POST \
    -H "Content-Type: application/json" \
    "${_curl_auth[@]}" \
    -d "$data" "$url" 2>&1) || die "Network error: $body"
  http_code=$(echo "$body" | tail -1)
  body=$(echo "$body" | sed '$d')
  if [[ "$http_code" -ge 400 ]]; then
    die "API error ($http_code): $body"
  fi
  echo "$body"
}

# Convert human-readable amount to smallest unit
# Usage: to_smallest <amount> <decimals>
# Example: to_smallest 0.5 12 → 500000000000
to_smallest() {
  local amount="$1" decimals="$2"
  python3 -c "print(int(float('$amount') * 10**$decimals))" 2>/dev/null \
    || die "Invalid amount: $amount (decimals: $decimals)"
}

# --- Token decimals lookup ---
get_decimals() {
  local token="$1"
  case "$token" in
    XMR) echo 12 ;;
    BTC) echo 8 ;;
    SOL|11111111111111111111111111111111) echo 9 ;;
    0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE) echo 18 ;;
    0xaf88d065e77c8cC2239327C5EDb3A432268e5831) echo 6 ;;
    0xFd086bC7CD5C481DCC9C85ebE478A1C0b69FCbb9) echo 6 ;;
    EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v) echo 6 ;;
    *) echo "" ;;
  esac
}

# --- Usage ---

usage() {
  cat <<'EOF'
wagyu.sh — Cross-chain crypto swap CLI via Wagyu API

USAGE:
  wagyu.sh <command> [options]

COMMANDS:
  chains                          List supported chains and tokens
  tokens  --chain <chainId>       List tokens on a specific chain
  quote   [options]               Get exchange quote
  order   [options]               Create swap order
  status  --order-id <id>         Check order status

QUOTE / ORDER OPTIONS:
  --from-chain <chainId>          Source chain ID
  --to-chain <chainId>            Destination chain ID
  --from-token <token>            Source token (symbol or contract address)
  --to-token <token>              Destination token (symbol or contract address)
  --amount <value>                Amount in smallest unit (or use --human-amount)
  --human-amount <value>          Amount in human-readable form (auto-converts)
  --decimals <n>                  Decimals for --human-amount (auto-detected for known tokens)

ORDER ADDITIONAL OPTIONS:
  --to-address <address>          Destination wallet address

STATUS OPTIONS:
  --order-id <id>                 Order ID to check
  --verify <address>              Verify destination address matches

ENVIRONMENT:
  WAGYU_API_KEY                   Optional API key for integrator fees

EXAMPLES:
  # List all chains
  wagyu.sh chains

  # List tokens on Arbitrum
  wagyu.sh tokens --chain 42161

  # Quote 0.5 XMR → BTC
  wagyu.sh quote --from-chain 0 --to-chain 20000000000001 \
    --from-token XMR --to-token BTC --human-amount 0.5

  # Same quote using smallest unit directly
  wagyu.sh quote --from-chain 0 --to-chain 20000000000001 \
    --from-token XMR --to-token BTC --amount 500000000000

  # Create order
  wagyu.sh order --from-chain 0 --to-chain 20000000000001 \
    --from-token XMR --to-token BTC --human-amount 0.5 \
    --to-address "bc1qexample..."

  # Check status
  wagyu.sh status --order-id "abc-123-def"
EOF
}

# --- Commands ---

cmd_chains() {
  local response
  response=$(api_get "${API_BASE}/v1/chains")
  echo "$response" | jq -r '
    if type == "array" then
      .[] | "Chain: \(.name // .chainId) | ID: \(.chainId) | Tokens: \((.tokens // []) | length)"
    else . end
  ' 2>/dev/null || echo "$response"
}

cmd_tokens() {
  local chain_id=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --chain) chain_id="$2"; shift 2 ;;
      *) die "Unknown option: $1" ;;
    esac
  done
  [[ -z "$chain_id" ]] && die "--chain <chainId> is required"

  local response
  response=$(api_get "${API_BASE}/v1/chains")
  echo "$response" | jq -r --argjson cid "$chain_id" '
    if type == "array" then
      .[] | select(.chainId == $cid) |
      "Chain: \(.name // .chainId) (ID: \(.chainId))\n",
      (.tokens // [] | .[] |
        "  \(.symbol // "?") | Address: \(.address // "native") | Decimals: \(.decimals // "?")")
    else "Chain not found" end
  ' 2>/dev/null || echo "$response"
}

# Parse common swap options
parse_swap_opts() {
  FROM_CHAIN="" TO_CHAIN="" FROM_TOKEN="" TO_TOKEN="" AMOUNT="" TO_ADDRESS=""
  local human_amount="" decimals_override=""

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --from-chain)    FROM_CHAIN="$2"; shift 2 ;;
      --to-chain)      TO_CHAIN="$2"; shift 2 ;;
      --from-token)    FROM_TOKEN="$2"; shift 2 ;;
      --to-token)      TO_TOKEN="$2"; shift 2 ;;
      --amount)        AMOUNT="$2"; shift 2 ;;
      --human-amount)  human_amount="$2"; shift 2 ;;
      --decimals)      decimals_override="$2"; shift 2 ;;
      --to-address)    TO_ADDRESS="$2"; shift 2 ;;
      *) die "Unknown option: $1" ;;
    esac
  done

  # Auto-convert human amount if provided
  if [[ -n "$human_amount" && -z "$AMOUNT" ]]; then
    local dec="$decimals_override"
    if [[ -z "$dec" ]]; then
      dec=$(get_decimals "$FROM_TOKEN")
      [[ -z "$dec" ]] && die "Cannot auto-detect decimals for token '$FROM_TOKEN'. Use --decimals <n>"
    fi
    AMOUNT=$(to_smallest "$human_amount" "$dec")
    echo "Converted: $human_amount → $AMOUNT (${dec} decimals)" >&2
  fi

  [[ -z "$FROM_CHAIN" ]] && die "--from-chain is required"
  [[ -z "$TO_CHAIN" ]]   && die "--to-chain is required"
  [[ -z "$FROM_TOKEN" ]] && die "--from-token is required"
  [[ -z "$TO_TOKEN" ]]   && die "--to-token is required"
  [[ -z "$AMOUNT" ]]     && die "--amount or --human-amount is required"
}

cmd_quote() {
  parse_swap_opts "$@"

  local body
  body=$(jq -n \
    --argjson fromChainId "$FROM_CHAIN" \
    --argjson toChainId "$TO_CHAIN" \
    --arg fromToken "$FROM_TOKEN" \
    --arg toToken "$TO_TOKEN" \
    --arg fromAmount "$AMOUNT" \
    '{fromChainId: $fromChainId, toChainId: $toChainId, fromToken: $fromToken, toToken: $toToken, fromAmount: $fromAmount}')

  local response
  response=$(api_post "${API_BASE}/v1/quote" "$body")
  echo "$response" | jq -r '
    "Quote Result:",
    "  From:     \(.fromAmount // "N/A") \(.fromToken // "")",
    "  To:       \(.toAmount // "N/A") \(.toToken // "")",
    "  Rate:     \(.rate // "N/A")",
    "  Expires:  \(.expiresAt // "N/A")",
    ""
  ' 2>/dev/null || echo "$response"
}

cmd_order() {
  parse_swap_opts "$@"
  [[ -z "$TO_ADDRESS" ]] && die "--to-address is required for order creation"

  local body
  body=$(jq -n \
    --argjson fromChainId "$FROM_CHAIN" \
    --argjson toChainId "$TO_CHAIN" \
    --arg fromToken "$FROM_TOKEN" \
    --arg toToken "$TO_TOKEN" \
    --arg fromAmount "$AMOUNT" \
    --arg toAddress "$TO_ADDRESS" \
    '{fromChainId: $fromChainId, toChainId: $toChainId, fromToken: $fromToken, toToken: $toToken, fromAmount: $fromAmount, toAddress: $toAddress}')

  local response
  response=$(api_post "${API_BASE}/v1/order" "$body")
  echo "$response" | jq -r '
    "Order Created!",
    "  Order ID:        \(.orderId // "N/A")",
    "  Deposit Address: \(.depositAddress // "N/A")",
    (if .depositMemo then "  Deposit Memo:    \(.depositMemo)" else empty end),
    "  Send Amount:     \(.fromAmount // "N/A")",
    "  Est. Receive:    \(.toAmount // "N/A")",
    "  Status:          \(.status // "N/A")",
    "",
    "⏰ Deposit within 2 hours or the order expires."
  ' 2>/dev/null || echo "$response"
}

cmd_status() {
  local order_id="" verify=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --order-id) order_id="$2"; shift 2 ;;
      --verify)   verify="$2"; shift 2 ;;
      *) die "Unknown option: $1" ;;
    esac
  done
  [[ -z "$order_id" ]] && die "--order-id is required"

  local url="${API_BASE}/v1/order/${order_id}"
  [[ -n "$verify" ]] && url="${url}?verify=${verify}"

  local response
  response=$(api_get "$url")
  echo "$response" | jq -r '
    "Order Status:",
    "  Order ID:     \(.orderId // "N/A")",
    "  Status:       \(.status // "N/A")",
    "  From:         \(.fromAmount // "N/A")",
    "  To:           \(.toAmount // "N/A")",
    "  Deposit Addr: \(.depositAddress // "N/A")",
    (if .txHash then "  Tx Hash:      \(.txHash)" else empty end),
    ""
  ' 2>/dev/null || echo "$response"
}

# --- Main dispatch ---
case "${1:-}" in
  chains)  shift; cmd_chains "$@" ;;
  tokens)  shift; cmd_tokens "$@" ;;
  quote)   shift; cmd_quote "$@" ;;
  order)   shift; cmd_order "$@" ;;
  status)  shift; cmd_status "$@" ;;
  -h|--help|help) usage ;;
  "")      usage; exit 1 ;;
  *)       die "Unknown command: $1. Run 'wagyu.sh --help' for usage." ;;
esac
