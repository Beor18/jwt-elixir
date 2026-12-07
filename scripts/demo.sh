#!/usr/bin/env bash
# Walks through the whole API against a running server and fails on any
# unexpected status. CI runs it against the Docker image.
#
#   docker compose up --build --wait
#   ./scripts/demo.sh                      # or API_URL=https://... ./scripts/demo.sh
#
# Requires curl and jq.
set -euo pipefail

API="${API_URL:-http://localhost:4000}/api"
EMAIL="demo-$(date +%s)-$RANDOM@example.com"
PASSWORD="correct horse battery staple"

bold=$'\033[1m' dim=$'\033[2m' green=$'\033[32m' red=$'\033[31m' reset=$'\033[0m'

step() { printf '\n%s▶ %s%s\n' "$bold" "$*" "$reset"; }

# request METHOD PATH [TOKEN] [JSON]  ->  sets STATUS and BODY
request() {
  local method=$1 path=$2 token=${3:-} body=${4:-}
  local args=(--silent --show-error --request "$method" --header "accept: application/json"
    --write-out $'\n%{http_code}')
  [[ -n $token ]] && args+=(--header "authorization: Bearer $token")
  [[ -n $body ]] && args+=(--header "content-type: application/json" --data "$body")

  local out
  out=$(curl "${args[@]}" "$API$path")
  STATUS=${out##*$'\n'}
  BODY=${out%$'\n'*}
  printf '%s%s %s -> %s%s\n' "$dim" "$method" "$path" "$STATUS" "$reset"
}

expect() {
  if [[ $STATUS != "$1" ]]; then
    printf '%sExpected HTTP %s, got %s%s\n%s\n' "$red" "$1" "$STATUS" "$reset" "$BODY"
    exit 1
  fi
}

show() { [[ -n $BODY ]] && jq -C "${1:-.}" <<<"$BODY"; return 0; }

step "Health check"
request GET /health
expect 200 && show

step "Register $EMAIL"
request POST /v1/auth/register "" "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}"
expect 201 && show '.data | {token_type, expires_in, refresh_token_expires_in, user}'
ACCESS=$(jq -r .data.access_token <<<"$BODY")
REFRESH=$(jq -r .data.refresh_token <<<"$BODY")

step "Who am I? (Authorization: Bearer <access token>)"
request GET /v1/me "$ACCESS"
expect 200 && show

step "Without a token the API answers 401 with RFC 9457 problem details"
request GET /v1/me
expect 401 && show

step "Create a hotel"
request POST /v1/hotels "$ACCESS" '{"name":"Hotel Iguazú","price":"129.90"}'
expect 201 && show
HOTEL_ID=$(jq -r .data.id <<<"$BODY")

step "List hotels"
request GET "/v1/hotels?page_size=5" "$ACCESS"
expect 200 && show '{count: (.data | length), meta}'

step "Update it (only the owner can)"
request PATCH "/v1/hotels/$HOTEL_ID" "$ACCESS" '{"price":99.5}'
expect 200 && show '.data | {name, price}'

step "Refresh: a new access token AND a new refresh token"
request POST /v1/auth/refresh "" "{\"refresh_token\":\"$REFRESH\"}"
expect 200 && show '.data | {expires_in, refresh_token_rotated: (.refresh_token != "'"$REFRESH"'")}'
NEW_ACCESS=$(jq -r .data.access_token <<<"$BODY")

step "Replaying the old refresh token is detected as theft..."
request POST /v1/auth/refresh "" "{\"refresh_token\":\"$REFRESH\"}"
expect 401 && show .detail

step "...and the whole session is revoked, even the newest access token"
request GET /v1/me "$NEW_ACCESS"
expect 401 && show .detail

step "Log in again, then log out"
request POST /v1/auth/login "" "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}"
expect 200
ACCESS=$(jq -r .data.access_token <<<"$BODY")
request POST /v1/auth/logout "$ACCESS"
expect 204

step "Logout is immediate: the access token stops working right away"
request GET /v1/me "$ACCESS"
expect 401 && show .detail

printf '\n%s✔ Every step behaved as expected.%s\n' "$green" "$reset"
