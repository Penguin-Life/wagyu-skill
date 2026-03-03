#!/usr/bin/env bash
set -euo pipefail

API_BASE="https://api.wagyu.xyz"
WAGYU_API_KEY="${WAGYU_API_KEY:-}"

# Build auth header if API key is set
auth_header() {
  if [[ -n "$WAGYU_API_KEY" ]]; then
    echo "-H" "X-API-KEY: $WAGYU_API_KEY"
  fi
}

usage() {
  cat <<'EOF'
wagyu.sh — Cross-chain crypto swap CLI via Wagyu API

USAGE:
  wagyu.sh <command> [options]

COMMANDS:
  chains                          List supported chains
  quote   [options]               Get exchange quote
  order   [options]               Create swap order
  status  --order-id <id>         Check order status

QUOTE / ORDER OPTIONS:
  --from-chain <chainId>          Source chain ID
  --to-chain <chainId>            Destination chain ID
  --from-token <token>            Source token (symbol or contract address)
  --to-token <token>              Destination token (symbol or contract address)
  --amount <smallest_unit>        Amount in smallest unit (string)

ORDER ADDITIONAL OPTIONS:
  --to-address <address>          Destination wallet address

STATUS OPTIONS:
  --order-id <id>                 Order ID to check
  --verify <address>              Verify destination address matches

ENVIRONMENT:
  WAGYU_API_KEY                   Optional API key for integrator fees

EXAMPLES:
  # List chains
  wagyu.sh chains

  # Quote 0.5 XMR → BTC (0.5 XMR = 500000000000 piconero)
  wagyu.sh quote --from-chain 0 --to-chain 20000000000001 \
    --from-token XMR --to-token BTC --amount 500000000000

  # Create order
  wagyu.sh order --from-chain 0 --to-chain 20000000000001 \
    --from-token XMR --to-token BTC --amount 500000000000 \
    --to-address "bc1qexample..."

  # Check status
  wagyu.sh status --order-id "abc-123-def"
EOF
}

cmd_chains() {
  local response
  response=$(curl -sf "${API_BASE}/v1/chains" $(auth_header) 2>&1) || {
    echo "ERROR: Failed to fetch chains" >&2
    echo "$response" >&2
    exit 1
  }
  echo "$response" | jq -r '
    if type == "array" then
      .[] | "Chain: \(.name // .chainId) | ID: \(.chainId) | Tokens: \((.tokens // []) | map(.symbol // .address) | join(", "))"
    else
      .
    end
  ' 2>/dev/null || echo "$response"
}

cmd_quote() {
  local from_chain="" to_chain="" from_token="" to_token="" amount=""

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --from-chain) from_chain="$2"; shift 2 ;;
      --to-chain) to_chain="$2"; shift 2 ;;
      --from-token) from_token="$2"; shift 2 ;;
      --to-token) to_token="$2"; shift 2 ;;
      --amount) amount="$2"; shift 2 ;;
      *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
  done

  if [[ -z "$from_chain" || -z "$to_chain" || -z "$from_token" || -z "$to_token" || -z "$amount" ]]; then
    echo "ERROR: All options required: --from-chain, --to-chain, --from-token, --to-token, --amount" >&2
    exit 1
  fi

  local body
  body=$(jq -n \
    --argjson fromChainId "$from_chain" \
    --argjson toChainId "$to_chain" \
    --arg fromToken "$from_token" \
    --arg toToken "$to_token" \
    --arg fromAmount "$amount" \
    '{fromChainId: $fromChainId, toChainId: $toChainId, fromToken: $fromToken, toToken: $toToken, fromAmount: $fromAmount}')

  local response
  response=$(curl -sf -X POST "${API_BASE}/v1/quote" \
    -H "Content-Type: application/json" \
    $(auth_header) \
    -d "$body" 2>&1) || {
    echo "ERROR: Quote request failed" >&2
    echo "$response" >&2
    exit 1
  }

  # Pretty print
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
  local from_chain="" to_chain="" from_token="" to_token="" amount="" to_address=""

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --from-chain) from_chain="$2"; shift 2 ;;
      --to-chain) to_chain="$2"; shift 2 ;;
      --from-token) from_token="$2"; shift 2 ;;
      --to-token) to_token="$2"; shift 2 ;;
      --amount) amount="$2"; shift 2 ;;
      --to-address) to_address="$2"; shift 2 ;;
      *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
  done

  if [[ -z "$from_chain" || -z "$to_chain" || -z "$from_token" || -z "$to_token" || -z "$amount" || -z "$to_address" ]]; then
    echo "ERROR: All options required: --from-chain, --to-chain, --from-token, --to-token, --amount, --to-address" >&2
    exit 1
  fi

  local body
  body=$(jq -n \
    --argjson fromChainId "$from_chain" \
    --argjson toChainId "$to_chain" \
    --arg fromToken "$from_token" \
    --arg toToken "$to_token" \
    --arg fromAmount "$amount" \
    --arg toAddress "$to_address" \
    '{fromChainId: $fromChainId, toChainId: $toChainId, fromToken: $fromToken, toToken: $toToken, fromAmount: $fromAmount, toAddress: $toAddress}')

  local response
  response=$(curl -sf -X POST "${API_BASE}/v1/order" \
    -H "Content-Type: application/json" \
    $(auth_header) \
    -d "$body" 2>&1) || {
    echo "ERROR: Order creation failed" >&2
    echo "$response" >&2
    exit 1
  }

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
      --verify) verify="$2"; shift 2 ;;
      *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
  done

  if [[ -z "$order_id" ]]; then
    echo "ERROR: --order-id is required" >&2
    exit 1
  fi

  local url="${API_BASE}/v1/order/${order_id}"
  if [[ -n "$verify" ]]; then
    url="${url}?verify=${verify}"
  fi

  local response
  response=$(curl -sf "${url}" $(auth_header) 2>&1) || {
    echo "ERROR: Failed to fetch order status" >&2
    echo "$response" >&2
    exit 1
  }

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

# Main dispatch
case "${1:-}" in
  chains) shift; cmd_chains "$@" ;;
  quote)  shift; cmd_quote "$@" ;;
  order)  shift; cmd_order "$@" ;;
  status) shift; cmd_status "$@" ;;
  -h|--help|help) usage ;;
  *)
    echo "Unknown command: ${1:-}" >&2
    usage >&2
    exit 1
    ;;
esac
