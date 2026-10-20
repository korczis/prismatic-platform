#!/usr/bin/env bash
# Regression (GitLab #2109): scripts/validate-navbar-routes.sh runs under
# `set -euo pipefail`, and three `var=$(grep ... | ...)` assignments aborted it
# whenever grep matched nothing (exit 1):
#   - NAVBAR_LINKS on a navigation.ex without navigate= links: exit 1 instead
#     of the "no links" warning (exit 0);
#   - ROUTER_ROUTES on a router without `live "` lines: exit 1 instead of
#     validating against the built-in route list;
#   - SIMILAR for a broken link with no similar route: exit 1 at the first
#     such violation, before the summary that reports the violations.
#
# Making the "no links" branch reachable must not turn --strict into a gate that
# passes after validating nothing. The live navigation.ex writes every link as
# navigate={~p"/path"} and the router uses live("/path", ...), neither of which
# the extractors read, so strict mode fails on zero links and both forms are
# parsed (cases 1 and 4).
#
# Runs on fixture files in a sandbox project root; `mix` is a failing stub so
# the script falls back to its file-based route extraction.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TARGET="$PROJECT_ROOT/scripts/validate-navbar-routes.sh"

PASS=0
FAIL=0
pass() { printf '  ok   %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  FAIL %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT

make_project() {
  local root="$1" nav="$2" router="$3"
  local web="$root/apps/prismatic_web/lib/prismatic_web"
  mkdir -p "$root/scripts" "$root/bin" "$web/components"
  cp "$TARGET" "$root/scripts/validate-navbar-routes.sh"
  printf '#!/usr/bin/env bash\nexit 1\n' > "$root/bin/mix"
  chmod +x "$root/bin/mix"
  printf '%s\n' "$nav" > "$web/components/navigation.ex"
  printf '%s\n' "$router" > "$web/router.ex"
}

run_target() {
  local root="$1"
  shift
  env PATH="$root/bin:$PATH" bash "$root/scripts/validate-navbar-routes.sh" "$@" 2>&1
}

printf '\nset -e assignment: validate-navbar-routes.sh\n\n'

# ── 1. navigation.ex without links ──────────────────────────────────────────
printf 'No navigation links\n'
P1="$SANDBOX/no-links"
make_project "$P1" '<nav><span>empty</span></nav>' '  live "/dashboard", DashboardLive'
out="$(run_target "$P1")" && rc=0 || rc=$?
if [[ "$rc" -eq 0 && "$out" == *"No navigation links found"* ]]; then
  pass "report mode reaches the no-links warning and exits 0"
else
  fail "expected the warning and exit 0; rc=$rc tail: $(tail -2 <<<"$out")"
fi
out="$(run_target "$P1" --strict)" && rc=0 || rc=$?
if [[ "$rc" -eq 1 && "$out" == *"strict mode validated 0 links"* ]]; then
  pass "strict mode fails when it validated 0 links"
else
  fail "strict mode passed on 0 links; rc=$rc tail: $(tail -2 <<<"$out")"
fi

# ── 2. A broken link with no similar route ──────────────────────────────────
printf 'Broken link without a similar route\n'
P2="$SANDBOX/broken"
make_project "$P2" '<.link navigate="/zzz-nowhere-qqq">x</.link>' \
  '  live "/dashboard", DashboardLive'
out="$(run_target "$P2")" && rc=0 || rc=$?
if [[ "$out" == *"Found 1 navbar routing violations"* && "$rc" -eq 0 ]]; then
  pass "report mode prints the violation summary and exits 0"
else
  fail "violation summary unreachable; rc=$rc tail: $(tail -2 <<<"$out")"
fi
out="$(run_target "$P2" --strict)" && rc=0 || rc=$?
if [[ "$out" == *"Found 1 navbar routing violations"* && "$rc" -eq 1 ]]; then
  pass "strict mode prints the summary and exits 1"
else
  fail "strict mode: rc=$rc tail: $(tail -2 <<<"$out")"
fi

# ── 3. Router without live routes; link in the built-in list ────────────────
printf 'Router without live routes\n'
P3="$SANDBOX/no-live"
make_project "$P3" '<.link navigate="/dashboard">x</.link>' \
  '  get "/health", HealthController, :index'
out="$(run_target "$P3" --strict)" && rc=0 || rc=$?
if [[ "$rc" -eq 0 && "$out" == *"SUCCESS: All navbar links point to valid LiveView routes"* ]]; then
  pass "falls back to the built-in route list"
else
  fail "aborted on a router without live routes; rc=$rc tail: $(tail -2 <<<"$out")"
fi

# ── 4. Verified-route links and parenthesised live routes ──────────────────
printf 'Verified-route form\n'
P4="$SANDBOX/verified"
make_project "$P4" \
  '<.link navigate={~p"/hub/reports"}>a</.link> <.link navigate={item.href}>b</.link>' \
  "$(printf '  scope "/hub", PrismaticWeb do\n    live("/reports", ReportsLive, :index)\n  end')"
out="$(run_target "$P4" --strict)" && rc=0 || rc=$?
if [[ "$rc" -eq 0 && "$out" == *"Links validated: 1"* ]]; then
  pass "reads navigate={~p\"...\"} and a scoped live(\"...\") route"
else
  fail "verified-route link not validated; rc=$rc tail: $(tail -2 <<<"$out")"
fi
P5="$SANDBOX/verified-broken"
make_project "$P5" '<.link navigate={~p"/hub/zzz-nowhere-qqq"}>a</.link>' \
  "$(printf '  scope "/hub", PrismaticWeb do\n    live("/reports", ReportsLive, :index)\n    keep_alive("/hub/zzz-nowhere-qqq")\n  end')"
out="$(run_target "$P5" --strict)" && rc=0 || rc=$?
if [[ "$rc" -eq 1 && "$out" == *"Found 1 navbar routing violations"* ]]; then
  pass "a broken verified-route link fails strict mode"
else
  fail "broken verified-route link passed; rc=$rc tail: $(tail -2 <<<"$out")"
fi

# ── 5. Query strings and interpolated paths ─────────────────────────────────
printf 'Query string and interpolation\n'
P6="$SANDBOX/dynamic"
make_project "$P6" \
  '<.link navigate={~p"/hub/reports?tab=1"}>a</.link> <.link navigate={~p"/hub/cases/#{@id}"}>b</.link>' \
  "$(printf '  scope "/hub", PrismaticWeb do\n    live("/reports", ReportsLive, :index)\n  end')"
out="$(run_target "$P6" --strict)" && rc=0 || rc=$?
if [[ "$rc" -eq 0 && "$out" == *"Links validated: 1"* \
   && "$out" == *"Skipped 1 interpolated link(s)"* ]]; then
  pass "a query string is dropped and an interpolated path is skipped, not failed"
else
  fail "dynamic links misjudged; rc=$rc tail: $(tail -2 <<<"$out")"
fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
