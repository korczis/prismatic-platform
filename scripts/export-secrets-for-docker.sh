#!/usr/bin/env bash
# Export secrets from macOS Keychain to a .env file for Docker
#
# Usage:
#   ./scripts/export-secrets-for-docker.sh                # writes to .env.docker
#   ./scripts/export-secrets-for-docker.sh --stdout       # prints to stdout
#   ./scripts/export-secrets-for-docker.sh --as-export    # prints as 'export X=Y' lines
#
# Docker usage:
#   docker run --env-file .env.docker prismatic:latest
#
# Or source into current shell:
#   source <(./scripts/export-secrets-for-docker.sh --as-export)

set -euo pipefail

OUTPUT_FILE=".env.docker"
FORMAT="dotenv"  # dotenv | stdout | export

case "${1:-}" in
  --stdout)     FORMAT="stdout" ;;
  --as-export)  FORMAT="export" ;;
  --help|-h)
    sed -n '2,12p' "$0" | sed 's/^# //;s/^#//'
    exit 0
    ;;
esac

# Map: ENV_VAR_NAME => keychain_service_name
declare -a SECRETS=(
  "ANTHROPIC_API_KEY=prismatic.anthropic-api-key"
  "GEMINI_API_KEY=prismatic.gemini-api-key"
  "OPENAI_API_KEY=prismatic.openai-api-key"
  "OPENROUTER_API_KEY=prismatic.openrouter-api-key"
  "GITLAB_TOKEN=prismatic.gitlab-token"
)

get_keychain_value() {
  local service="$1"
  security find-generic-password -s "$service" -w 2>/dev/null || echo ""
}

emit() {
  local var="$1"
  local val="$2"
  case "$FORMAT" in
    dotenv) echo "${var}=${val}" ;;
    stdout) echo "${var}=${val}" ;;
    export) echo "export ${var}=\"${val}\"" ;;
  esac
}

write_secrets() {
  for entry in "${SECRETS[@]}"; do
    local var="${entry%%=*}"
    local service="${entry#*=}"
    local value
    value="$(get_keychain_value "$service")"

    if [ -z "$value" ]; then
      echo "[WARN] ${var} not found in Keychain (service=${service})" >&2
      continue
    fi

    emit "$var" "$value"
  done
}

if [ "$FORMAT" = "dotenv" ]; then
  {
    echo "# Generated from macOS Keychain on $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "# DO NOT COMMIT — add .env.docker to .gitignore"
    echo ""
    write_secrets
  } > "$OUTPUT_FILE"

  chmod 600 "$OUTPUT_FILE"
  echo "Wrote secrets to: ${OUTPUT_FILE} (mode 0600)" >&2
  echo "Use with: docker run --env-file ${OUTPUT_FILE} ..." >&2
else
  write_secrets
fi
