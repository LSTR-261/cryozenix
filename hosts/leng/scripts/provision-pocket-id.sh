#!/usr/bin/env bash
set -euo pipefail

# Transparently pull in jq & curl via nix if not already in PATH
if ! command -v jq >/dev/null 2>&1 || ! command -v curl >/dev/null 2>&1; then
  exec nix shell nixpkgs#jq nixpkgs#curl -c "$0" "$@"
fi

if ! command -v agenix >/dev/null 2>&1; then
  echo "error: 'agenix' not found in PATH." >&2
  exit 1
fi

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd -P)"
LENG_SECRETS="${REPO_ROOT}/hosts/leng/secrets"
SIERPINSKI_SECRETS="${REPO_ROOT}/hosts/sierpinski/secrets"

# Optional filter arguments (e.g. `./provision-pocket-id.sh immich`); empty = all
TARGETS=("$@")
should_run() {
  local key="$1"
  if [[ ${#TARGETS[@]} -eq 0 ]]; then
    return 0
  fi
  local t
  for t in "${TARGETS[@]}"; do
    if [[ "${t,,}" == "${key,,}" ]]; then
      return 0
    fi
  done
  return 1
}

if [[ -n "${POCKET_ID_URL:-}" ]]; then
  BASE_URL="${POCKET_ID_URL%/}"
elif curl -fsS -m 2 "http://127.0.0.1:1411/.well-known/openid-configuration" >/dev/null 2>&1; then
  BASE_URL="http://127.0.0.1:1411"
else
  BASE_URL="https://auth.lstr-261.eu"
fi

echo "╔══════════════════════════════════════════════════════════════════════╗"
echo "║  AEON // POCKET ID OIDC CLIENT & AGENIX PROVISIONING                 ║"
echo "╚══════════════════════════════════════════════════════════════════════╝"
echo "Target Pocket ID API: ${BASE_URL}/api"
echo ""
echo "Create a temporary API key in Pocket ID:"
echo "  https://auth.lstr-261.eu  ->  My Account (bottom-left) -> Developers -> API Keys"
echo ""

API_KEY="${POCKET_ID_API_KEY:-}"
if [[ -z "${API_KEY}" ]]; then
  read -r -s -p "Paste Pocket ID API Key (input hidden): " API_KEY
  echo ""
fi

if [[ -z "${API_KEY}" ]]; then
  echo "error: API key cannot be empty." >&2
  exit 1
fi

api() {
  local method="$1"
  local path="$2"
  local body="${3:-}"
  if [[ -n "${body}" ]]; then
    curl -fsS -X "${method}" \
      -H "X-API-KEY: ${API_KEY}" \
      -H "Content-Type: application/json" \
      -d "${body}" \
      "${BASE_URL}/api${path}"
  else
    curl -fsS -X "${method}" \
      -H "X-API-KEY: ${API_KEY}" \
      "${BASE_URL}/api${path}"
  fi
}

echo "Verifying API key against Pocket ID..."
EXISTING_JSON="$(api GET "/oidc/clients?limit=100")"

# Upsert an OIDC client by name and emit "<client_id>\t<client_secret>"
provision_client() {
  local name="$1"
  local launch_url="$2"
  local callbacks_json="$3"

  local existing_id
  existing_id="$(jq -r --arg name "${name}" '
    (if type == "array" then . else (.data // []) end)
    | map(select(.name == $name))
    | .[0].id // empty
  ' <<<"${EXISTING_JSON}")"

  local payload
  payload="$(jq -nc \
    --arg name "${name}" \
    --arg launchURL "${launch_url}" \
    --argjson callbackURLs "${callbacks_json}" \
    '{
      name: $name,
      launchURL: $launchURL,
      callbackURLs: $callbackURLs,
      logoutCallbackURLs: [],
      isPublic: false,
      pkceEnabled: false,
      isGroupRestricted: false
    }')"

  local client_id=""
  local client_secret=""

  if [[ -n "${existing_id}" ]]; then
    echo "  • Updating existing client '${name}' (${existing_id})..." >&2
    api PUT "/oidc/clients/${existing_id}" "${payload}" >/dev/null
    client_id="${existing_id}"
  else
    echo "  • Creating new client '${name}'..." >&2
    local created
    created="$(api POST "/oidc/clients" "${payload}")"
    client_id="$(jq -r '.id' <<<"${created}")"
    client_secret="$(jq -r '.createdSecret.secret // empty' <<<"${created}")"
  fi

  if [[ -z "${client_secret}" ]]; then
    local sec_resp
    sec_resp="$(api POST "/oidc/clients/${client_id}/secrets" '{"expiresAt":null}')"
    client_secret="$(jq -r '.secret // empty' <<<"${sec_resp}")"
  fi

  if [[ -z "${client_id}" || -z "${client_secret}" ]]; then
    echo "error: Failed to obtain client ID or secret for '${name}'." >&2
    exit 1
  fi

  printf '%s\t%s\n' "${client_id}" "${client_secret}"
}

STAGED_FILES=()

write_age_secret() {
  local rules_file="$1"
  local secret_name="$2"
  local content="$3"
  local rel_dir="$4"

  printf '%s' "${content}" | AGENIX_RULES="${rules_file}" agenix -e "${secret_name}" >/dev/null
  STAGED_FILES+=("${rel_dir}/${secret_name}")
  echo "    ↳ Encrypted ${secret_name}"
}

echo ""

if should_run "tinyauth"; then
  echo "[Tinyauth] Provisioning JupyterLab Caddy forward-auth..."
  IFS=$'\t' read -r TA_ID TA_SECRET < <(provision_client \
    "Tinyauth" \
    "https://jupyter.lstr-261.eu/lab" \
    '["https://sso.lstr-261.eu/api/oauth/callback/pocketid"]')
  write_age_secret "${LENG_SECRETS}/agenix-rules.nix" "tinyauth-oidc.age" \
    "$(printf 'TINYAUTH_OAUTH_PROVIDERS_POCKETID_CLIENTID=%s\nTINYAUTH_OAUTH_PROVIDERS_POCKETID_CLIENTSECRET=%s\n' "${TA_ID}" "${TA_SECRET}")" \
    "hosts/leng/secrets"
fi

if should_run "forgejo"; then
  echo "[Forgejo] Provisioning Forgejo..."
  IFS=$'\t' read -r FORGEJO_ID FORGEJO_SECRET < <(provision_client \
    "Forgejo" \
    "https://git.lstr-261.eu" \
    '["https://git.lstr-261.eu/user/oauth2/PocketID/callback"]')
  write_age_secret "${LENG_SECRETS}/agenix-rules.nix" "forgejo-oidc-id.age" "${FORGEJO_ID}" "hosts/leng/secrets"
  write_age_secret "${LENG_SECRETS}/agenix-rules.nix" "forgejo-oidc-secret.age" "${FORGEJO_SECRET}" "hosts/leng/secrets"
fi

if should_run "immich"; then
  echo "[Immich] Provisioning Immich (web, account-link & mobile callbacks)..."
  IFS=$'\t' read -r IMMICH_ID IMMICH_SECRET < <(provision_client \
    "Immich" \
    "https://immich.lstr-261.eu" \
    '["https://immich.lstr-261.eu/auth/login","https://immich.lstr-261.eu/user-settings","app.immich:///oauth-callback"]')
  write_age_secret "${LENG_SECRETS}/agenix-rules.nix" "immich-oidc-id.age" "${IMMICH_ID}" "hosts/leng/secrets"
  write_age_secret "${LENG_SECRETS}/agenix-rules.nix" "immich-oidc-secret.age" "${IMMICH_SECRET}" "hosts/leng/secrets"
fi

if should_run "mealie"; then
  echo "[Mealie] Provisioning Mealie..."
  IFS=$'\t' read -r MEALIE_ID MEALIE_SECRET < <(provision_client \
    "Mealie" \
    "https://recipes.lstr-261.eu" \
    '["https://recipes.lstr-261.eu/login"]')
  write_age_secret "${LENG_SECRETS}/agenix-rules.nix" "mealie-oidc.age" \
    "$(printf 'OIDC_CLIENT_ID=%s\nOIDC_CLIENT_SECRET=%s\n' "${MEALIE_ID}" "${MEALIE_SECRET}")" \
    "hosts/leng/secrets"
fi

if should_run "stirling-pdf"; then
  echo "[Stirling-PDF] Provisioning Stirling-PDF..."
  IFS=$'\t' read -r PDF_ID PDF_SECRET < <(provision_client \
    "Stirling-PDF" \
    "https://pdf.lstr-261.eu" \
    '["https://pdf.lstr-261.eu/login/oauth2/code/pocket-id","https://pdf.lstr-261.eu/login/oauth2/code/oidc"]')
  write_age_secret "${LENG_SECRETS}/agenix-rules.nix" "stirling-pdf-oidc.age" \
    "$(printf 'SECURITY_OAUTH2_CLIENTID=%s\nSECURITY_OAUTH2_CLIENTSECRET=%s\n' "${PDF_ID}" "${PDF_SECRET}")" \
    "hosts/leng/secrets"
fi

if should_run "open-webui"; then
  echo "[Open WebUI] Provisioning Open WebUI (sierpinski)..."
  IFS=$'\t' read -r AI_ID AI_SECRET < <(provision_client \
    "Open WebUI" \
    "https://ai.lstr-261.eu" \
    '["https://ai.lstr-261.eu/oauth/oidc/callback"]')
  write_age_secret "${SIERPINSKI_SECRETS}/agenix-rules.nix" "open-webui-oidc.age" \
    "$(printf 'OAUTH_CLIENT_ID=%s\nOAUTH_CLIENT_SECRET=%s\n' "${AI_ID}" "${AI_SECRET}")" \
    "hosts/sierpinski/secrets"
fi

ABS_PROVISIONED=0
if should_run "audiobookshelf"; then
  echo "[Audiobookshelf] Provisioning Audiobookshelf..."
  IFS=$'\t' read -r ABS_ID ABS_SECRET < <(provision_client \
    "Audiobookshelf" \
    "https://audio.lstr-261.eu" \
    '["https://audio.lstr-261.eu/auth/openid/callback","https://audio.lstr-261.eu/auth/openid/mobile-redirect","https://audio.lstr-261.eu/audiobookshelf/auth/openid/callback","https://audio.lstr-261.eu/audiobookshelf/auth/openid/mobile-redirect","audiobookshelf://oauth"]')
  write_age_secret "${LENG_SECRETS}/agenix-rules.nix" "audiobookshelf-oidc.age" \
    "$(printf 'OIDC_ISSUER=https://auth.lstr-261.eu\nOIDC_CLIENT_ID=%s\nOIDC_CLIENT_SECRET=%s\n' "${ABS_ID}" "${ABS_SECRET}")" \
    "hosts/leng/secrets"
  ABS_PROVISIONED=1
fi

if [[ ${#STAGED_FILES[@]} -gt 0 ]]; then
  git -C "${REPO_ROOT}" add "${STAGED_FILES[@]}"
fi

echo ""
echo "✓ Provisioned ${#STAGED_FILES[@]} Agenix secret(s) and staged in git!"

if [[ "${ABS_PROVISIONED}" -eq 1 ]]; then
  echo ""
  read -r -p "Show Audiobookshelf Client ID & Secret now for its Web UI setup? [y/N] " SHOW_ABS
  if [[ "${SHOW_ABS}" =~ ^[Yy]$ ]]; then
    echo ""
    echo "── Audiobookshelf (https://audio.lstr-261.eu -> Settings -> Authentication) ──"
    echo "  1. Check 'OpenID Connect Authentication'"
    echo "  2. Issuer URL: https://auth.lstr-261.eu  (click 'Auto-populate')"
    echo "  3. Client ID:     ${ABS_ID}"
    echo "  4. Client Secret: ${ABS_SECRET}"
    echo "  5. Match Existing Users By: Match by email (or username) -> Save"
  else
    echo "  (You can view Audiobookshelf's credentials anytime via:"
    echo "   AGENIX_RULES=hosts/leng/secrets/agenix-rules.nix agenix -d audiobookshelf-oidc.age)"
  fi
fi

echo ""
echo "Next steps:"
echo "  1. Delete the temporary API key in Pocket ID (My Account -> Developers -> API Keys)"
echo "  2. Apply on leng:       rb"
echo "  3. Apply on sierpinski: sprb  (if open-webui was updated)"
