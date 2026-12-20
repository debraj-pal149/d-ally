#!/bin/sh
set -eu

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
xcconfig="$repo_root/DAlly/Config/Mixpanel.xcconfig"
web_config="$repo_root/website/js/mixpanel-config.js"

token_value() {
  key=$1
  sed -n "s/^[[:space:]]*$key[[:space:]]*=[[:space:]]*//p" "$xcconfig" | tail -n 1 | tr -d '\r'
}

web_token_value() {
  key=$1
  sed -n "s/^[[:space:]]*$key:[[:space:]]*\"\([^\"]*\)\".*/\1/p" "$web_config" | tail -n 1
}

if [ ! -f "$xcconfig" ] || [ ! -f "$web_config" ]; then
  echo "Missing analytics configuration. Run ./scripts/generate-web-mixpanel-config.sh first." >&2
  exit 1
fi

app_dev=$(token_value MIXPANEL_DEV_TOKEN)
app_prod=$(token_value MIXPANEL_PROD_TOKEN)
web_dev=$(web_token_value development)
web_prod=$(web_token_value production)

[ -n "$app_dev" ] && [ -n "$app_prod" ] || {
  echo "App Mixpanel tokens are not fully configured." >&2
  exit 1
}
[ "$app_dev" = "$web_dev" ] || {
  echo "Development token mismatch between iOS and website." >&2
  exit 1
}
[ "$app_prod" = "$web_prod" ] || {
  echo "Production token mismatch between iOS and website." >&2
  exit 1
}

echo "Verified: iOS and website share the development token."
echo "Verified: iOS and website share the production token."

if [ "${1:-}" != "--send-dev-events" ]; then
  exit 0
fi

run_id="analytics-verifier-$(date -u +%Y%m%dT%H%M%SZ)-$$"

send_event() {
  event_name=$1
  event_source=$2
  response=$(curl --silent --show-error --fail \
    -H "Content-Type: application/json" \
    -X POST "https://api.mixpanel.com/track?verbose=1" \
    --data "[{\"event\":\"$event_name\",\"properties\":{\"token\":\"$app_dev\",\"distinct_id\":\"$run_id\",\"event_source\":\"$event_source\",\"environment\":\"development\",\"verifier_run_id\":\"$run_id\"}}]")
  case "$response" in
    *'"status":1'*|*'"status": 1'*|1) echo "Accepted by Mixpanel: $event_name ($event_source)" ;;
    *) echo "Mixpanel rejected $event_name: $response" >&2; exit 1 ;;
  esac
}

send_event app_verifier_ping ios_app
send_event web_verifier_ping website
echo "Verifier run ID: $run_id"
echo "Check the Mixpanel development project for app_verifier_ping and web_verifier_ping."
