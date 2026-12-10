#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
source ./deploy.config.sh

fail() { echo "$*" >&2; exit 1; }
(( $# == 1 )) || fail 'Usage: npm run deploy:ipns -- UPLOADED_ROOT_CID'
[[ -n "$FILEBASE_IPNS_LABEL" ]] || fail 'Set FILEBASE_IPNS_LABEL to an existing Filebase Names label.'
for tool in curl jq; do
  command -v "$tool" >/dev/null || fail "$tool is required for IPNS updates."
done
[[ -f "$FILEBASE_IPNS_CURL_CONFIG" && -r "$FILEBASE_IPNS_CURL_CONFIG" ]] ||
  fail "Filebase IPNS credentials file is not readable: $FILEBASE_IPNS_CURL_CONFIG"
if [[ "$1" == --check ]]; then
  exit 0
fi

cid=$1
[[ "$cid" =~ ^[a-zA-Z0-9]+$ ]] || fail 'Pass the bare IPFS root CID of an uploaded release.'
label=$(jq -nr --arg label "$FILEBASE_IPNS_LABEL" '$label | @uri')
[[ "$label" != . && "$label" != .. ]] || fail 'Invalid Filebase Names label.'
payload=$(jq -nc --arg cid "$cid" '{cid: $cid}')
proxy_args=()
if [[ -n "$FILEBASE_PROXY" ]]; then
  proxy_args=(--proxy "$FILEBASE_PROXY")
fi

status=$(curl --disable --config "$FILEBASE_IPNS_CURL_CONFIG" \
  --silent --show-error --max-time 30 "${proxy_args[@]}" \
  --request PUT --header 'Content-Type: application/json' --data "$payload" \
  --output /dev/null --write-out '%{http_code}' "https://api.filebase.io/v1/names/$label")
[[ "$status" == 2[0-9][0-9] ]] || fail "Filebase IPNS update for '$FILEBASE_IPNS_LABEL' returned HTTP $status."
echo "Filebase accepted the IPNS update for $FILEBASE_IPNS_LABEL → $cid"
