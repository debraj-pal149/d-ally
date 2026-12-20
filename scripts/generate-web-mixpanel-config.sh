#!/bin/sh
set -eu

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
source_file="$repo_root/DAlly/Config/Mixpanel.xcconfig"
output_file="$repo_root/website/js/mixpanel-config.js"

if [ ! -f "$source_file" ]; then
  echo "Missing $source_file. Copy Mixpanel.xcconfig.example and add both tokens." >&2
  exit 1
fi

token_value() {
  key=$1
  sed -n "s/^[[:space:]]*$key[[:space:]]*=[[:space:]]*//p" "$source_file" | tail -n 1 | tr -d '\r'
}

dev_token=$(token_value MIXPANEL_DEV_TOKEN)
prod_token=$(token_value MIXPANEL_PROD_TOKEN)

if [ -z "$dev_token" ] || [ -z "$prod_token" ]; then
  echo "Both MIXPANEL_DEV_TOKEN and MIXPANEL_PROD_TOKEN are required." >&2
  exit 1
fi

sed \
  -e "s|development: \"\"|development: \"$dev_token\"|" \
  -e "s|production: \"\"|production: \"$prod_token\"|" \
  "$repo_root/website/js/mixpanel-config.example.js" > "$output_file"

echo "Generated $output_file"
