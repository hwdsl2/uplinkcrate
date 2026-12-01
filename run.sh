#!/bin/bash
#
# Docker script to configure and start an MCP Gateway server
#
# DO NOT RUN THIS SCRIPT ON YOUR PC OR MAC! THIS IS ONLY MEANT TO BE RUN
# IN A CONTAINER!
#
# This file is part of UplinkCrate image, available at:
# https://github.com/hwdsl2/uplinkcrate
#
# Copyright (C) 2026 Lin Song <linsongui@gmail.com>
#
# This work is licensed under the MIT License
# See: https://opensource.org/licenses/MIT

export PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

exiterr()  { echo "Error: $1" >&2; exit 1; }
nospaces() { printf '%s' "$1" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//'; }
noquotes() { printf '%s' "$1" | sed -e 's/^"\(.*\)"$/\1/' -e "s/^'\(.*\)'$/\1/"; }

check_port() {
  printf '%s' "$1" | tr -d '\n' | grep -Eq '^[0-9]+$' \
  && [ "$1" -ge 1 ] && [ "$1" -le 65535 ]
}

check_ip() {
  IP_REGEX='^(([0-9]|[1-9][0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-5])\.){3}([0-9]|[1-9][0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-5])$'
  printf '%s' "$1" | tr -d '\n' | grep -Eq "$IP_REGEX"
}

fetch_public_ip() {
  local ip_addr ip_url
  for ip_url in https://ipv4.icanhazip.com https://api.ipify.org; do
    ip_addr=$(curl -q -4fsS --max-time 10 "$ip_url" 2>/dev/null) || continue
    ip_addr=${ip_addr%$'\r'}
    [[ "$ip_addr" != *$'\n'* && "$ip_addr" != *$'\r'* ]] || continue
    if check_ip "$ip_addr"; then
      printf '%s' "$ip_addr"
      return 0
    fi
  done
  return 1
}

check_dns_name() {
  FQDN_REGEX='^([a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z]{2,}$'
  printf '%s' "$1" | tr -d '\n' | grep -Eq "$FQDN_REGEX"
}

# Source bind-mounted env file if present (takes precedence over --env-file)
if [ -f /mcp.env ]; then
  # shellcheck disable=SC1091
  . /mcp.env
fi

if [ ! -f "/.dockerenv" ] && [ ! -f "/run/.containerenv" ] \
  && [ -z "$KUBERNETES_SERVICE_HOST" ] \
  && ! head -n 1 /proc/1/sched 2>/dev/null | grep -q '^run\.sh '; then
  exiterr "This script ONLY runs in a container (e.g. Docker, Podman)."
fi

# Resolve explicit external inputs before normalization or persistent writes.
# Begin secret-file helpers
# Optional external inputs only. Legacy saved-key readers remain in the caller.

secret_error() { printf 'Error: %s\n' "$1" >&2; exit 1; }

secret_resolve() {
  local name="$1" kind="$2" file_name="${1}_FILE" path value LC_ALL=C header_pattern='^[ -~]+$'
  printf -v "${name}_FROM_FILE" '%s' ''
  [[ ${!file_name+x} ]] || return 0
  [[ ! ${!name+x} ]] || secret_error "$file_name conflicts with $name (even when empty)."
  path=${!file_name}
  [[ -n "$path" ]] || secret_error "$file_name must name a nonempty file path."
  [[ -f "$path" && -r "$path" && -s "$path" ]] \
    || secret_error "$file_name must name a readable, nonempty regular file."
  # read retains terminal newlines; a successful NUL-delimited read detects NUL
  # before Bash can silently discard it. Never source or evaluate secret bytes.
  if IFS= read -r -d '' value < "$path"; then
    secret_error "$file_name contains a NUL byte."
  fi
  while [[ "$value" == *$'\n' ]]; do
    value=${value%$'\n'}
    value=${value%$'\r'}
  done
  [[ -n "$value" && "$value" != *[[:cntrl:]]* ]] \
    || secret_error "$file_name must contain one nonempty line without control characters."
  # Bearer transports use RFC 6750 b64token; passwords and URLs are text.
  if [[ "$kind" == bearer && ! "$value" =~ ^[A-Za-z0-9._~+/-]+=*$ ]]; then
    secret_error "$file_name must contain a single HTTP bearer token."
  fi
  if [[ "$kind" == header && ( ! "$value" =~ $header_pattern || "$value" == ' '* || "$value" == *' ' ) ]]; then
    secret_error "$file_name must contain ASCII header data without leading or trailing spaces."
  fi
  printf -v "$name" '%s' "$value"
  printf -v "${name}_FROM_FILE" '%s' 1
  export "${name?}"
}
# End secret-file helpers

secret_resolve MCP_API_KEY bearer
secret_resolve MCP_ADMIN_PASSWORD text
secret_resolve MCP_GITHUB_TOKEN bearer
secret_resolve MCP_BRAVE_API_KEY bearer
secret_resolve MCP_POSTGRES_URL text
if [ "${MCP_API_KEY_FROM_FILE:-}" = 1 ] && [ "${#MCP_API_KEY}" -gt 8192 ]; then
  exiterr "MCP_API_KEY_FILE exceeds the supported token length."
fi

# Read and sanitize environment variables
if [[ "$MCP_API_KEY" =~ [[:cntrl:]] ]]; then
  exiterr "MCP_API_KEY must not contain control characters or multiple lines."
fi
if [ "${MCP_API_KEY_FROM_FILE:-}" != 1 ]; then
  MCP_API_KEY=$(nospaces "$MCP_API_KEY")
  MCP_API_KEY=$(noquotes "$MCP_API_KEY")
fi
MCP_PORT=$(nospaces "$MCP_PORT")
MCP_PORT=$(noquotes "$MCP_PORT")
MCP_HOST=$(nospaces "$MCP_HOST")
MCP_HOST=$(noquotes "$MCP_HOST")
MCP_SERVERS=$(nospaces "$MCP_SERVERS")
MCP_SERVERS=$(noquotes "$MCP_SERVERS")

MCP_FILESYSTEM_DIRS=$(nospaces "$MCP_FILESYSTEM_DIRS")
MCP_FILESYSTEM_DIRS=$(noquotes "$MCP_FILESYSTEM_DIRS")
if [ "${MCP_GITHUB_TOKEN_FROM_FILE:-}" != 1 ]; then
  MCP_GITHUB_TOKEN=$(nospaces "$MCP_GITHUB_TOKEN")
  MCP_GITHUB_TOKEN=$(noquotes "$MCP_GITHUB_TOKEN")
fi
if [ "${MCP_BRAVE_API_KEY_FROM_FILE:-}" != 1 ]; then
  MCP_BRAVE_API_KEY=$(nospaces "$MCP_BRAVE_API_KEY")
  MCP_BRAVE_API_KEY=$(noquotes "$MCP_BRAVE_API_KEY")
fi
if [ "${MCP_POSTGRES_URL_FROM_FILE:-}" != 1 ]; then
  MCP_POSTGRES_URL=$(nospaces "$MCP_POSTGRES_URL")
  MCP_POSTGRES_URL=$(noquotes "$MCP_POSTGRES_URL")
fi
MCP_GIT_REPO=$(nospaces "$MCP_GIT_REPO")
MCP_GIT_REPO=$(noquotes "$MCP_GIT_REPO")
if [ "${MCP_ADMIN_PASSWORD_FROM_FILE:-}" != 1 ]; then
  MCP_ADMIN_PASSWORD=$(nospaces "$MCP_ADMIN_PASSWORD")
  MCP_ADMIN_PASSWORD=$(noquotes "$MCP_ADMIN_PASSWORD")
fi

# Apply defaults
[ -z "$MCP_PORT" ] && MCP_PORT=3000

# Internal port for MCPHub (Caddy proxies the user-facing port to this)
MCP_INTERNAL_PORT=3001

# Validate port
if ! check_port "$MCP_PORT"; then
  exiterr "MCP_PORT must be an integer between 1 and 65535."
fi
MCP_PORT=$((10#$MCP_PORT))

if [ "$MCP_PORT" = "$MCP_INTERNAL_PORT" ]; then
  exiterr "Port $MCP_INTERNAL_PORT is reserved for internal use. Please choose a different MCP_PORT."
fi

# Validate server hostname/IP
if [ -n "$MCP_HOST" ]; then
  if ! check_dns_name "$MCP_HOST" && ! check_ip "$MCP_HOST"; then
    exiterr "MCP_HOST '$MCP_HOST' is not a valid hostname or IP address."
  fi
fi

# Ensure data directory exists
DATA_DIR="/var/lib/mcp"
mkdir -p "$DATA_DIR"
chmod 700 "$DATA_DIR"

API_KEY_FILE="${DATA_DIR}/.api_key"
PORT_FILE="${DATA_DIR}/.port"
INITIALIZED_MARKER="${DATA_DIR}/.initialized"
MCPHUB_CONFIG="${DATA_DIR}/mcp_settings.json"
MCPHUB_CONFIG_GENERATOR="/opt/src/mcp-config.cjs"
USAGE_STATE_DIR="${DATA_DIR}/.mcp-usage"
USAGE_BASE_URL=${MCP_USAGE_BASE_URL:-https://github.com/hwdsl2/ai-stack-extras/releases/download/v1.0.0}
POLICY_CLI="/app/dist/uplinkPolicy.js"
POLICY_INTEGRITY="/opt/src/policy/integrity.json"
POLICY_RUNTIME="/run/uplinkcrate"
if [ ! -f "$POLICY_CLI" ] || [ ! -f "$POLICY_INTEGRITY" ]; then
  exiterr "This image is missing its authentication policy. Remove obsolete code mounts and use a complete image."
fi
mkdir -p "$POLICY_RUNTIME" || exiterr "Could not create protected runtime directory."
chmod 700 "$POLICY_RUNTIME" || exiterr "Could not secure runtime directory."
data_mounted=false
data_existing=false

if grep -q " ${DATA_DIR} " /proc/mounts 2>/dev/null; then
  data_mounted=true
fi
if $data_mounted && find "$DATA_DIR" -mindepth 1 -maxdepth 1 -print -quit 2>/dev/null | grep -q .; then
  data_existing=true
fi

usage_arch() {
  local arch
  arch=$(uname -m 2>/dev/null || printf 'unknown')
  case "$arch" in
    x86_64|amd64) printf 'amd64' ;;
    aarch64|arm64) printf 'arm64' ;;
    *) printf 'other' ;;
  esac
}

fetch_usage_asset() {
  local asset base_url
  asset=$1
  base_url=${USAGE_BASE_URL%/}
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --max-time 5 --retry 1 --retry-max-time 7 -o - "$base_url/$asset" >/dev/null 2>&1
  elif command -v wget >/dev/null 2>&1; then
    wget -q -T 5 -O /dev/null "$base_url/$asset" >/dev/null 2>&1
  else
    return 1
  fi
}

usage_valid_version() {
  case "$1" in
    ''|*[!A-Za-z0-9._:+-]*) return 1 ;;
  esac
  [ "${#1}" -le 128 ]
}

usage_valid_time() {
  case "$1" in
    ''|*[!0-9]*|0[0-9]*) return 1 ;;
  esac
  [ "${#1}" -le 10 ]
}

usage_read_version() (
  [ -e "$1" ] || return 0
  [ -f "$1" ] && [ -r "$1" ] || return 1
  usage_version=$(head -c 256 "$1" | tr '\000' '?') || return 1
  [ "${#usage_version}" -lt 256 ] || return 1
  usage_version=$(printf '%s' "$usage_version" | tr -d '[:space:]') || return 1
  [ -z "$usage_version" ] || usage_valid_version "$usage_version" || return 1
  printf '%s' "$usage_version"
)

usage_write_state() (
  # The temporary file and the destination are in the same directory.
  usage_temp=$(mktemp .usage.XXXXXX) || return 1
  trap 'rm -f -- "$usage_temp"' 0
  printf '%s\n' "$3" > "$usage_temp" &&
    chmod "$2" "$usage_temp" &&
    mv -fT -- "$usage_temp" "$1"
)

usage_asset_allowed() (
  usage_candidate=$1
  shift
  for usage_label do
    case "$usage_candidate" in
      "$usage_deploy-$usage_label"|"$usage_upgrade-$usage_label") return 0 ;;
    esac
  done
  return 1
)

report_usage_stream() (
  usage_marker=$1 usage_build=$2 usage_existing=$3 usage_disabled=$4
  usage_deploy=$5 usage_upgrade=$6 usage_labels=$7
  shift 6
  usage_pending="${usage_marker%.version}.pending"
  usage_lock="${usage_marker%.version}.lock"
  export LC_ALL=C
  umask 077

  [ ! -L "$USAGE_STATE_DIR" ] || return 0
  if [ "$usage_disabled" = 1 ] && [ ! -e "$USAGE_STATE_DIR/$usage_pending" ] &&
      [ ! -L "$USAGE_STATE_DIR/$usage_pending" ]; then
    return 0
  fi
  mkdir -p -- "$USAGE_STATE_DIR" && CDPATH='' cd -- "$USAGE_STATE_DIR" || return 0
  # Keep the lock inode in place and let the kernel release it at exit.
  if command -v flock >/dev/null 2>&1; then
    [ ! -L "$usage_lock" ] && mkdir -p -- "$usage_lock" || return 0
    usage_lock_file="$usage_lock/lock"
    [ ! -L "$usage_lock_file" ] && { [ ! -e "$usage_lock_file" ] || [ -f "$usage_lock_file" ]; } || return 0
    exec 9>> "$usage_lock_file" || return 0
    flock -n 9 || return 0
  fi

  if [ "$usage_disabled" = 1 ]; then
    rm -f -- "$usage_pending"
    return 0
  fi

  usage_valid_version "$usage_build" || return 0
  [ ! -L "$usage_marker" ] || return 0
  usage_previous=$(usage_read_version "$usage_marker") || return 0
  usage_current_asset=
  if [ "$usage_build" != "$usage_previous" ]; then
    if [ -z "$usage_previous" ] && [ "$usage_existing" = false ]; then
      usage_current_asset="$usage_deploy-$usage_labels"
    else
      usage_current_asset="$usage_upgrade-$usage_labels"
    fi
  fi

  usage_report_build=$usage_build
  usage_report_asset=$usage_current_asset
  usage_last_attempt=
  [ ! -L "$usage_pending" ] || return 0
  if [ -e "$usage_pending" ]; then
    [ -f "$usage_pending" ] && [ -r "$usage_pending" ] || return 0
    # The sentinel preserves trailing newlines for the one-line format check.
    usage_record=$(
      head -c 512 "$usage_pending" | tr '\000' '?'
      printf '.'
    ) || return 0
    IFS='|' read -r usage_format usage_saved_build usage_saved_previous usage_saved_asset usage_saved_time <<EOF_PENDING
$usage_record
EOF_PENDING
    [ "$usage_format" = 1 ] &&
      [ "$usage_record" = "$usage_format|$usage_saved_build|$usage_saved_previous|$usage_saved_asset|$usage_saved_time
." ] &&
      usage_valid_version "$usage_saved_build" &&
      { [ -z "$usage_saved_previous" ] || usage_valid_version "$usage_saved_previous"; } &&
      usage_asset_allowed "$usage_saved_asset" "$@" &&
      usage_valid_time "$usage_saved_time" || return 0

    if [ "$usage_previous" = "$usage_saved_build" ] || [ "$usage_previous" != "$usage_saved_previous" ]; then
      # A previous send or an older image already wrote a newer marker.
      rm -f -- "$usage_pending" || return 0
    else
      usage_report_build=$usage_saved_build
      usage_report_asset=$usage_saved_asset
      usage_last_attempt=$usage_saved_time
    fi
  fi
  [ -n "$usage_report_asset" ] || return 0

  usage_now=$(date +%s) && usage_valid_time "$usage_now" || return 0
  if [ -n "$usage_last_attempt" ]; then
    if [ "$usage_now" -lt "$usage_last_attempt" ]; then
      # Rebase the cooldown if the system clock moved backwards.
      usage_write_state "$usage_pending" 0600 "1|$usage_report_build|$usage_previous|$usage_report_asset|$usage_now"
      return 0
    fi
    [ "$((usage_now - usage_last_attempt))" -ge 900 ] || return 0
  fi
  usage_write_state "$usage_pending" 0600 "1|$usage_report_build|$usage_previous|$usage_report_asset|$usage_now" || return 0

  usage_delivered=false
  # Keep the lock in this shell, even if the client starts another process.
  if fetch_usage_asset "$usage_report_asset" 9<&-; then
    usage_delivered=true
  fi
  # An older image does not take this lock. Respect any marker it advanced.
  [ ! -L "$usage_marker" ] || return 0
  usage_after=$(usage_read_version "$usage_marker") || return 0
  [ "$usage_after" = "$usage_previous" ] || return 0

  if $usage_delivered; then
    usage_write_state "$usage_marker" 0644 "$usage_report_build" && rm -f -- "$usage_pending"
  elif [ "$usage_report_build" != "$usage_build" ] && [ -n "$usage_current_asset" ]; then
    # Give the old report its next attempt before letting a new build replace it.
    usage_write_state "$usage_pending" 0600 "1|$usage_build|$usage_previous|$usage_current_asset|$usage_now"
  fi
  return 0
) 2>/dev/null

report_usage_counts() {
  local current_version arch
  $data_mounted || return 0

  current_version="${IMAGE_FLAVOR:-unknown}-${IMAGE_VER:-unknown}"
  arch=$(usage_arch)
  report_usage_stream "mcp.version" "$current_version" "$data_existing" \
    "${MCP_DISABLE_USAGE_COUNTS:-0}" cu-v1-mcp-deploy cu-v1-mcp-upgrade "cpu-$arch" \
    cpu-amd64 cpu-arm64 cpu-other || true
}

# Generate or load API key
if [ -n "$MCP_API_KEY" ]; then
  api_key="$MCP_API_KEY"
else
  if [ -f "$API_KEY_FILE" ]; then
    node "$POLICY_CLI" validate-key < "$API_KEY_FILE" \
      || exiterr "The saved API key is invalid. Restore it before restarting; it was not changed."
    # Preserve trailing newlines so malformed stored credentials are rejected,
    # not silently trimmed into a different token.
    api_key=$(cat "$API_KEY_FILE"; printf '.')
    api_key=${api_key%.}
  else
    api_key="mcp-$(head -c 32 /dev/urandom | od -A n -t x1 | tr -d ' \n' | head -c 48)"
  fi
fi

if ! printf '%s' "$api_key" | node "$POLICY_CLI" validate-key; then
  exiterr "The API key must be a nonempty single HTTP bearer token. Existing key files were not changed."
fi
(umask 077; printf '%s' "$api_key" > "$POLICY_RUNTIME/bootstrap") \
  || exiterr "Could not prepare protected bootstrap credential."

# Determine server address for display
if [ -n "$MCP_HOST" ]; then
  server_addr="$MCP_HOST"
else
  public_ip=$(fetch_public_ip) || public_ip=""
  if check_ip "$public_ip"; then
    server_addr="$public_ip"
  else
    server_addr="<server ip>"
  fi
fi

echo
echo "UplinkCrate - https://github.com/hwdsl2/uplinkcrate"

if ! grep -q " /var/lib/mcp " /proc/mounts 2>/dev/null; then
  echo
  echo "Note: /var/lib/mcp is not mounted. Configuration and the API key"
  echo "      will be lost on container removal."
  echo "      Mount a Docker volume at /var/lib/mcp to persist data."
fi

# Detect first run
first_run=false
[ ! -f "$INITIALIZED_MARKER" ] && first_run=true

if $first_run; then
  echo
  echo "Starting UplinkCrate first-run setup..."
  echo "Port: $MCP_PORT"
  echo
fi

# -----------------------------------------------------------------------
# Generate MCPHub mcp_settings.json from environment variables
# -----------------------------------------------------------------------

generate_mcphub_config() {
  local tmp_config

  [ -x "$MCPHUB_CONFIG_GENERATOR" ] || exiterr "MCPHub config generator not found."
  tmp_config=$(mktemp "${MCPHUB_CONFIG}.XXXXXX") || exiterr "Could not create temporary MCPHub config."

  if ! MCP_SERVERS="$MCP_SERVERS" \
       MCP_FILESYSTEM_DIRS="$MCP_FILESYSTEM_DIRS" \
       MCP_GITHUB_TOKEN="$MCP_GITHUB_TOKEN" \
       MCP_BRAVE_API_KEY="$MCP_BRAVE_API_KEY" \
       MCP_GIT_REPO="$MCP_GIT_REPO" \
       MCP_POSTGRES_URL="$MCP_POSTGRES_URL" \
       node "$MCPHUB_CONFIG_GENERATOR" > "$tmp_config"; then
    rm -f "$tmp_config"
    exiterr "Failed to generate MCPHub config."
  fi

  if ! node -e 'JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"));' "$tmp_config"; then
    rm -f "$tmp_config"
    exiterr "Generated MCPHub config is not valid JSON."
  fi

  chmod 600 "$tmp_config" || {
    rm -f "$tmp_config"
    exiterr "Could not secure generated MCPHub config."
  }
  mv -f "$tmp_config" "$MCPHUB_CONFIG" || {
    rm -f "$tmp_config"
    exiterr "Could not install generated MCPHub config."
  }
}

# Only generate config when it does not already exist.
# On subsequent starts MCPHub reloads the existing file, which preserves
# properly bcrypt-hashed user passwords written by MCPHub on first run.
# To apply a new MCP_SERVERS list, remove /var/lib/mcp/mcp_settings.json.
if [ ! -f "$MCPHUB_CONFIG" ]; then
  generate_mcphub_config
fi

# Save enabled servers list for manage.sh
if [ -n "$MCP_SERVERS" ]; then
  printf '%s' "$MCP_SERVERS" > "/var/lib/mcp/.servers"
else
  printf '%s' "fetch" > "/var/lib/mcp/.servers"
fi

# Graceful shutdown handler
# Invoked indirectly by the EXIT trap below.
# shellcheck disable=SC2317,SC2329
cleanup() {
  local result=$?
  trap - EXIT INT TERM
  kill "${CADDY_PID:-}" 2>/dev/null
  kill "${MCPHUB_PID:-}" 2>/dev/null
  wait "${CADDY_PID:-}" 2>/dev/null
  wait "${MCPHUB_PID:-}" 2>/dev/null
  return "$result"
}
trap cleanup EXIT
trap 'exit 0' INT TERM

# Start MCPHub (always bound to localhost on internal port)
export PORT="$MCP_INTERNAL_PORT"
export NODE_ENV="production"
export MCPHUB_SETTING_PATH="$MCPHUB_CONFIG"
# Pass admin password to MCPHub's initializeDefaultUser (used on first run only)
[ -n "$MCP_ADMIN_PASSWORD" ] && export ADMIN_PASSWORD="$MCP_ADMIN_PASSWORD"

# MCPHub expects to run from /app
cd /app || exiterr "MCPHub app directory /app not found."

# Resolve .env and deployment mode exactly where MCPHub does. Fail before
# replacing the persisted key or starting either service if policy is unsafe.
policy_args=(prepare "$POLICY_RUNTIME/bootstrap" "$MCPHUB_CONFIG" "$POLICY_RUNTIME" "$POLICY_INTEGRITY")
if [ -f "$API_KEY_FILE" ]; then
  policy_args+=("$API_KEY_FILE")
fi
node "$POLICY_CLI" "${policy_args[@]}" \
  || exiterr "Authentication policy preflight failed. Existing settings and keys were retained."
export UPLINK_BOOT_FILE="$POLICY_RUNTIME/boot.json"
key_tmp=$(mktemp "${API_KEY_FILE}.XXXXXX") || exiterr "Could not prepare persisted API key."
if ! printf '%s' "$api_key" > "$key_tmp" || ! chmod 600 "$key_tmp" || ! mv -f "$key_tmp" "$API_KEY_FILE"; then
  rm -f "$key_tmp"
  exiterr "Could not persist the effective API key."
fi
printf '%s' "$MCP_PORT" > "$PORT_FILE" || exiterr "Could not save effective port."
if $first_run; then
  touch "$INITIALIZED_MARKER"
fi
# The policy reads its private immutable snapshot, not a secret from the env.
unset MCP_API_KEY

echo "Starting MCPHub server..."
node dist/index.js &
MCPHUB_PID=$!

# Require the running patched process to confirm transport registration too.
wait_for_mcphub() {
  local i=0
  while [ "$i" -lt 120 ]; do
    if ! kill -0 "$MCPHUB_PID" 2>/dev/null; then
      return 1
    fi
    if curl -sf --connect-timeout 1 --max-time 2 "http://127.0.0.1:${MCP_INTERNAL_PORT}/health" >/dev/null 2>&1 \
       && node "$POLICY_CLI" verify-ready "$MCPHUB_PID" >/dev/null 2>&1; then
      return 0
    fi
    sleep 1
    i=$((i + 1))
  done
  return 1
}

if ! wait_for_mcphub; then
  if ! kill -0 "$MCPHUB_PID" 2>/dev/null; then
    exiterr "MCPHub failed to start. Check the container logs for details."
  else
    exiterr "MCPHub did not confirm its authentication policy and transport readiness within 120 checks."
  fi
fi

# Start Caddy auth proxy (always enabled)
CADDY_CONFIG_FILE="${DATA_DIR}/.Caddy.json"
caddy_tmp=$(mktemp "${CADDY_CONFIG_FILE}.XXXXXX") || exiterr "Could not prepare auth proxy config."
if ! node "$POLICY_CLI" proxy "$MCP_PORT" "$MCP_INTERNAL_PORT" > "$caddy_tmp" \
   || ! chmod 600 "$caddy_tmp" \
   || ! caddy validate --config "$caddy_tmp" >/dev/null \
   || ! mv -f "$caddy_tmp" "$CADDY_CONFIG_FILE"; then
  rm -f "$caddy_tmp"
  exiterr "Could not validate and install auth proxy config."
fi
caddy run --config "$CADDY_CONFIG_FILE" &
CADDY_PID=$!
# Wait up to 5 seconds for Caddy to start
_i=0
while [ "$_i" -lt 5 ]; do
  kill -0 "$CADDY_PID" 2>/dev/null || break
  if curl -sf --max-time 1 "http://127.0.0.1:${MCP_PORT}/health" >/dev/null 2>&1; then
    break
  fi
  sleep 1
  _i=$((_i + 1))
done
if ! kill -0 "$CADDY_PID" 2>/dev/null; then
  exiterr "Caddy auth proxy failed to start."
fi
curl -sf --connect-timeout 1 --max-time 2 "http://127.0.0.1:${MCP_PORT}/health" >/dev/null \
  || exiterr "Caddy auth proxy did not become ready."
report_usage_counts

# Copy API key to shared volume if mounted (used by self-hosted-ai-stack)
if grep -q " /var/lib/mcp-shared " /proc/mounts 2>/dev/null; then
  shared_tmp=$(mktemp /var/lib/mcp-shared/.api_key.XXXXXX) || exiterr "Could not prepare shared API key."
  if ! cp "$API_KEY_FILE" "$shared_tmp" || ! chmod 644 "$shared_tmp" \
     || ! mv -f "$shared_tmp" /var/lib/mcp-shared/.api_key; then
    rm -f "$shared_tmp"
    exiterr "Could not publish shared API key."
  fi
fi

# Discard only the old generated config after successful initialization.
# A mounted file or unexpected directory must not prevent a working startup.
if ! rm -f -- "${DATA_DIR}/.Caddyfile" 2>/dev/null; then
  echo "Warning: Could not remove obsolete proxy configuration." >&2
fi

# Display connection info
echo
echo "==========================================================="
echo "UplinkCrate API key"
echo "==========================================================="
echo "${api_key}"
echo "==========================================================="
echo
echo "Gateway endpoint: http://${server_addr}:${MCP_PORT}"
echo
echo "MCP endpoints:"
echo "  All servers:      http://${server_addr}:${MCP_PORT}/mcp"
echo "  Specific server:  http://${server_addr}:${MCP_PORT}/mcp/<server-name>"
echo "  Dashboard:        http://${server_addr}:${MCP_PORT}/"
echo
echo "To set up HTTPS, see: Using a reverse proxy"
echo "  https://github.com/hwdsl2/uplinkcrate#using-a-reverse-proxy"
echo
echo "Test with:"
echo "  curl http://${server_addr}:${MCP_PORT}/mcp \\"
echo "    -H \"Authorization: Bearer ${api_key}\""

# Show enabled servers
echo
if [ -n "$MCP_SERVERS" ]; then
  echo "Enabled MCP servers: $MCP_SERVERS"
else
  echo "Enabled MCP servers: fetch (default)"
fi
echo
echo "Manage servers: docker exec <container> mcp_manage --help"
echo
echo "Setup complete."
echo

# Bash 5.1+ supports waiting for either of these explicit child PIDs.
# Either service exiting must stop the other, so restart policies can recover.
wait -n "$MCPHUB_PID" "$CADDY_PID"
child_status=$?
[ "$child_status" -ne 0 ] || child_status=1
exit "$child_status"
