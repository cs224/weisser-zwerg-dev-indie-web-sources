#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
source ./deploy.config.sh

fail() { echo "$*" >&2; exit 1; }
if (( $# > 1 )) || [[ "${1:-}" != '' && "${1:-}" != --check ]]; then
  fail 'Usage: npm run deploy:ipfs (uploads the latest CAR without rebuilding).'
fi
for tool in curl ipfs-car sha256sum; do
  command -v "$tool" >/dev/null || fail "$tool is required for IPFS deployment."
done
[[ -r "$FILEBASE_CURL_CONFIG" ]] || fail "Filebase credentials file is not readable: $FILEBASE_CURL_CONFIG"
if [[ -n "$FILEBASE_IPNS_LABEL" ]]; then
  bash scripts/deploy-ipns.sh --check
fi
if [[ "${1:-}" == --check ]]; then
  exit 0
fi

# UTC filenames sort in release order. Do not fall back to an older file on error.
shopt -s nullglob
archives=(.build/releases/site-v*.car)
(( ${#archives[@]} )) || fail 'No CAR release found. Run npm run car first.'
car="${archives[-1]}"
[[ -f "$car" ]] || fail "Not a CAR file: $car"
root_cid=$(ipfs-car roots "$car")
[[ -n "$root_cid" && "$root_cid" != *$'\n'* ]] || fail 'Expected exactly one root CID in the CAR.'
sha256=$(sha256sum "$car")
sha256="${sha256%% *}"
upload_url="https://s3.filebase.com/$FILEBASE_BUCKET/${car##*/}"
headers="${car%.car}-filebase.headers"
body="${car%.car}-filebase.body"
proxy_args=()
if [[ -n "$FILEBASE_PROXY" ]]; then
  proxy_args=(--proxy "$FILEBASE_PROXY")
fi

echo "Uploading $car to $upload_url"
curl --disable --config "$FILEBASE_CURL_CONFIG" \
  --fail-with-body --silent --show-error \
  "${proxy_args[@]}" \
  --header "x-amz-content-sha256: $sha256" \
  --header 'Content-Type: application/vnd.ipld.car' \
  --header 'x-amz-meta-import: car' \
  --upload-file "$car" \
  --dump-header "$headers" \
  --output "$body" \
  "$upload_url"

returned_cid=$(awk 'tolower($1) == "x-amz-meta-cid:" { gsub(/\r/, "", $2); cid = $2 } END { print cid }' "$headers")
[[ "$returned_cid" == "$root_cid" ]] || fail "Filebase did not return the CAR root CID. See $headers and $body."
echo "Filebase accepted $car"
echo "IPFS root CID: $root_cid"

if [[ -n "$FILEBASE_IPNS_LABEL" ]]; then
  npm run deploy:ipns -- "$root_cid"
fi
