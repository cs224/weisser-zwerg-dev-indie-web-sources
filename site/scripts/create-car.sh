#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

if (( $# > 1 )) || [[ "${1:-}" != '' && "$1" != --print-path ]]; then
  echo 'Usage: npm run car [-- --print-path]' >&2
  exit 2
fi

release_dir=.build/releases
car="$release_dir/site-v$(date -u +%Y%m%dT%H%M%S).car"
mkdir -p -- "$release_dir"
staging=$(mktemp -d "$release_dir/.car-XXXXXXXX")
trap 'rm -f -- "$staging/site.car"; rmdir -- "$staging"' EXIT
root_cid=$(ipfs-car pack dist --hidden --output "$staging/site.car")
ln -T -- "$staging/site.car" "$car"

if [[ "${1:-}" == --print-path ]]; then
  echo "IPFS root CID: $root_cid" >&2
  echo "$car"
else
  echo "$root_cid"
fi
