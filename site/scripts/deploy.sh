#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
source ./deploy.config.sh

if (( $# )); then
  echo 'Usage: npm run deploy (configure targets in deploy.config.sh or the environment).' >&2
  exit 2
fi
for setting in DEPLOY_WEBSITE DEPLOY_IPFS; do
  case "${!setting}" in
    true|false) ;;
    *) echo "$setting must be true or false." >&2; exit 2 ;;
  esac
done
if [[ "$DEPLOY_WEBSITE" == false && "$DEPLOY_IPFS" == false ]]; then
  echo 'Both deployment targets are disabled; nothing to do.'
  exit 0
fi

# Check the selected targets before building or starting either deployment.
if [[ "$DEPLOY_WEBSITE" == true ]]; then
  command -v firebase >/dev/null || { echo 'Firebase CLI is required for website deployment.' >&2; exit 1; }
fi
if [[ "$DEPLOY_IPFS" == true ]]; then
  bash scripts/deploy-ipfs.sh --check
fi

npm run build
if [[ "$DEPLOY_IPFS" == true ]]; then
  npm run car
fi
if [[ "$DEPLOY_WEBSITE" == true ]]; then
  npm run deploy:website
fi
if [[ "$DEPLOY_IPFS" == true ]]; then
  npm run deploy:ipfs
fi
