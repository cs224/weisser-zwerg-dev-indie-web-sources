# Defaults for npm run deploy. Environment variables override these settings.
DEPLOY_WEBSITE="${DEPLOY_WEBSITE:-true}"
DEPLOY_IPFS="${DEPLOY_IPFS:-false}"

# An existing Filebase IPFS bucket. Keep credentials in the private curl file.
FILEBASE_BUCKET="${FILEBASE_BUCKET:-delightful-purple-lark}"
FILEBASE_CURL_CONFIG="${FILEBASE_CURL_CONFIG:-$HOME/.config/filebase/ipfs.curl}"
# An existing Filebase Names label. Set it to an empty string to upload without updating IPNS.
FILEBASE_IPNS_LABEL="${FILEBASE_IPNS_LABEL-weisser-zwerg}"
FILEBASE_IPNS_CURL_CONFIG="${FILEBASE_IPNS_CURL_CONFIG:-$HOME/.config/filebase/ipns.curl}"
# Optional, for example socks5h://127.0.0.1:1090.
FILEBASE_PROXY="${FILEBASE_PROXY:-}"
