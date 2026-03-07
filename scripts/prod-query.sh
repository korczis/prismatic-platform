#!/usr/bin/env bash
set -euo pipefail
# Production Database Query Helper

set -Eeuo pipefail

APP="prismatic-prod"

# Colors
R='\033[0;31m'
G='\033[0;32m'
Y='\033[1;33m'
B='\033[0;34m'
NC='\033[0m'

usage() {
  echo -e "${B}Production Query Helper${NC}\n"
  echo -e "${G}Commands:${NC}"
  echo -e "  ${Y}vet <ID>${NC}    - Get VET record"
  echo -e "  ${Y}console${NC}     - Interactive console"
  echo -e ""
  echo -e "${G}Examples:${NC}"
  echo -e "  ./scripts/prod-query.sh vet VET-20251207-915696"
  echo -e "  ./scripts/prod-query.sh console"
}

cmd_vet() {
  [ -z "$1" ] && { echo -e "${R}Error: VET ID required${NC}"; exit 1; }

  echo -e "${B}→ Fetching VET $1...${NC}" >&2

  fly ssh console --app "$APP" -C "/app/bin/prismatic rpc '
case PrismaticCer.Vetting.get_vetting_by_id(\"$1\") do
  {:ok, vet} ->
    IO.puts(\"\n\" <> String.duplicate(\"=\", 80))
    IO.puts(\"VET: $1\")
    IO.puts(String.duplicate(\"=\", 80))
    IO.puts(\"\nCompany: #{vet.company_name}\")
    IO.puts(\"ICO: #{vet.ico}\")
    IO.puts(\"Risk: #{vet.risk_level} (#{vet.risk_score})\")
    IO.puts(\"Compliant: #{vet.compliant}\")
    IO.puts(\"Vetted: #{vet.vetted_at}\")
    IO.puts(\"\nOwners: #{length(vet.beneficial_owners || [])}\")
    Enum.each(vet.beneficial_owners || [], fn o ->
      IO.puts(\"  - #{o.name} (#{o.ownership_percentage}%)\")
    end)
    IO.puts(\"\n\" <> String.duplicate(\"=\", 80) <> \"\n\")
    {:ok, :ok}
  {:error, :not_found} ->
    IO.puts(\"\n❌ VET not found: $1\n\")
    {:error, :not_found}
  {:error, r} ->
    IO.puts(\"\n❌ Error: #{inspect(r)}\n\")
    {:error, r}
end
'" 2>&1 | grep -v "Connecting"
}

cmd_console() {
  echo -e "${B}Opening production console...${NC}"
  echo -e "${Y}⚠️  PRODUCTION - Be careful!${NC}\n"
  fly ssh console --app "$APP" -C '/app/bin/prismatic remote'
}

case "${1:-help}" in
  vet) cmd_vet "$2" ;;
  console) cmd_console ;;
  *) usage ;;
esac
