#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
source ./deploy.config.sh

if (( $# )); then
  echo 'Usage: npm run deploy (configure targets in deploy.config.sh or the environment).' >&2
  exit 2
fi
for setting in DEPLOY_WEBSITE DEPLOY_FILEBASE DEPLOY_PINNER; do
  case "${!setting}" in
    true|false) ;;
    *) echo "$setting must be true or false." >&2; exit 2 ;;
  esac
done
if [[ "$DEPLOY_WEBSITE" == false && "$DEPLOY_FILEBASE" == false && "$DEPLOY_PINNER" == false ]]; then
  echo 'All deployment targets are disabled. Nothing to do.'
  exit 0
fi

# Check the selected targets before building or deploying.
if [[ "$DEPLOY_WEBSITE" == true ]]; then
  command -v firebase >/dev/null || { echo 'Firebase CLI is required for website deployment.' >&2; exit 1; }
fi
if [[ "$DEPLOY_FILEBASE" == true ]]; then
  bash scripts/deploy-ipfs.sh --check
fi
if [[ "$DEPLOY_PINNER" == true ]]; then
  for tool in curl ipfs-car; do
    command -v "$tool" >/dev/null || { echo "$tool is required for Pinner deployment." >&2; exit 1; }
  done
  if [[ ! -f "$PINNER_CURL_CONFIG" || ! -r "$PINNER_CURL_CONFIG" ]]; then
    echo "Pinner credentials file is not readable: $PINNER_CURL_CONFIG" >&2
    exit 1
  fi
  export PINNER_CURL_CONFIG
fi

npm run build
if [[ "$DEPLOY_FILEBASE" == true || "$DEPLOY_PINNER" == true ]]; then
  car=$(npm run --silent car -- --print-path)
fi
if [[ "$DEPLOY_WEBSITE" == true ]]; then
  npm run deploy:website
fi
if [[ "$DEPLOY_FILEBASE" == false && "$DEPLOY_PINNER" == false ]]; then
  exit 0
fi

# Update the names after every selected IPFS upload succeeds.
if [[ "$DEPLOY_FILEBASE" == true ]]; then
  FILEBASE_IPNS_LABEL= npm run deploy:ipfs -- "$car"
fi
if [[ "$DEPLOY_PINNER" == true ]]; then
  root_cid=$(npm run --silent pinner:car:upload -- "$car")
  echo "Pinner pinned $root_cid"
else
  root_cid=$(ipfs-car roots "$car")
fi
if [[ "$DEPLOY_FILEBASE" == true && -n "$FILEBASE_IPNS_LABEL" ]]; then
  npm run deploy:ipns -- "$root_cid"
fi
if [[ "$DEPLOY_PINNER" == true && -n "$PINNER_IPNS_LABEL" ]]; then
  npm run pinner:ipns:update -- "$PINNER_IPNS_LABEL" "$root_cid"
fi
