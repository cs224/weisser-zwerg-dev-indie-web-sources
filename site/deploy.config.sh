# Defaults for npm run deploy. Environment variables override these settings.
DEPLOY_WEBSITE="${DEPLOY_WEBSITE:-true}"
DEPLOY_FILEBASE="${DEPLOY_FILEBASE:-${DEPLOY_IPFS:-false}}"
DEPLOY_PINNER="${DEPLOY_PINNER:-${DEPLOY_IPFS:-false}}"

# An existing Filebase IPFS bucket. Keep credentials in the private curl file.
FILEBASE_BUCKET="${FILEBASE_BUCKET:-delightful-purple-lark}"
FILEBASE_CURL_CONFIG="${FILEBASE_CURL_CONFIG:-$HOME/.config/filebase/ipfs.curl}"
# An existing Filebase Names label. Set it to an empty string to upload without updating IPNS.
FILEBASE_IPNS_LABEL="${FILEBASE_IPNS_LABEL-weisser-zwerg}"
FILEBASE_IPNS_CURL_CONFIG="${FILEBASE_IPNS_CURL_CONFIG:-$HOME/.config/filebase/ipns.curl}"

# Keep the Pinner token and any proxy settings in the private curl file.
PINNER_CURL_CONFIG="${PINNER_CURL_CONFIG:-$HOME/.config/pinner/ipfs.curl}"
# Local label of an IPNS key already imported into Pinner. Set it to an empty string for pinning only.
PINNER_IPNS_LABEL="${PINNER_IPNS_LABEL-weisser-zwerg}"
