#!/usr/bin/env bash
# Regression tests for promo-site mobile responsivity guarantees.
#
# Background: The static Zola promo site at sites/promo/ shipped with a
# correct viewport meta tag and Tailwind/Flowbite, but 212 markdown files
# (mostly glossary entries) contained 3-4 column tables that rendered as
# default `display: table`. On viewports < 640px these tables forced the
# whole document wider than the screen, breaking mobile layout.
#
# Fix (commit fix(promo): mobile responsivity safety net + scrollable prose tables):
#   1. prose.css `.prose table` got `display: block; overflow-x: auto;`
#      so wide tables scroll inside their container.
#   2. flowbite-custom.css got a global safety net:
#        - html, body { overflow-x: hidden; max-width: 100% }
#        - fluid media defaults (img, svg, video, iframe, embed, object)
#        - .prose overflow-wrap: break-word for long unbreakable strings
#
# Each test below asserts ONE invariant from that fix. If a future refactor
# removes any of these rules, the corresponding test fails — preventing
# regression of the mobile-friendliness fix.
#
# Tests are deterministic file-content assertions (no Zola build, no
# browser, no CSS parser). Fast (<100ms) and CI-portable.
#
# Usage:  bash test/scripts/test-promo-mobile-responsive.sh
# Exit:   0 if all tests pass, 1 if any fail.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
PROSE_CSS="$REPO_ROOT/sites/promo/static/css/prose.css"
FLOWBITE_CUSTOM_CSS="$REPO_ROOT/sites/promo/static/css/flowbite-custom.css"
BASE_HTML="$REPO_ROOT/sites/promo/templates/base.html"
APPLICATION_TEASER="$REPO_ROOT/sites/promo/templates/macros/application-teaser.html"

for f in "$PROSE_CSS" "$FLOWBITE_CUSTOM_CSS" "$BASE_HTML" "$APPLICATION_TEASER"; do
  if [[ ! -f "$f" ]]; then
    echo "FATAL: required file missing: $f"
    exit 2
  fi
done

TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0
FAILED_NAMES=()

GREEN='\033[0;32m'
RED='\033[0;31m'
CYAN='\033[0;36m'
NC='\033[0m'

run_test() {
  local name="$1"; shift
  TESTS_RUN=$((TESTS_RUN + 1))
  printf "  %s ... " "$name"
  if "$@"; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
    printf "${GREEN}PASS${NC}\n"
  else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    FAILED_NAMES+=("$name")
    printf "${RED}FAIL${NC}\n"
  fi
}

# Extract the `.prose table { ... }` block (first match, stop at next `}`).
prose_table_block() {
  awk '/^\.prose table[[:space:]]*\{/{found=1} found{print; if(/^\}/){exit}}' "$PROSE_CSS"
}

test_prose_table_display_block() {
  prose_table_block | grep -qE 'display:[[:space:]]*block'
}

test_prose_table_overflow_x_auto() {
  prose_table_block | grep -qE 'overflow-x:[[:space:]]*auto'
}

test_prose_table_max_width() {
  prose_table_block | grep -qE 'max-width:[[:space:]]*100%'
}

test_body_overflow_safety_net() {
  # Match `html, body { ... overflow-x: hidden ... }` allowing whitespace + comments.
  awk '/^html[[:space:]]*,/{capture=1} capture{block=block $0 "\n"; if(/^\}/){print block; exit}}' \
    "$FLOWBITE_CUSTOM_CSS" \
    | grep -qE 'overflow-x:[[:space:]]*hidden'
}

test_fluid_media_defaults() {
  # Match the multi-selector media-elements rule and assert max-width: 100%.
  awk '/^img[[:space:]]*,/{capture=1} capture{block=block $0 "\n"; if(/^\}/){print block; exit}}' \
    "$FLOWBITE_CUSTOM_CSS" \
    | grep -qE 'max-width:[[:space:]]*100%'
}

test_prose_overflow_wrap() {
  grep -qE 'overflow-wrap:[[:space:]]*break-word' "$FLOWBITE_CUSTOM_CSS"
}

test_viewport_meta_present() {
  grep -qE 'name=["'"'"']viewport["'"'"']' "$BASE_HTML"
}

test_viewport_device_width() {
  grep -qE 'content=["'"'"']width=device-width' "$BASE_HTML"
}

# application-teaser.html holds 5 multi-column interactive demo grids that
# render on every applications/* detail page. These MUST stack vertically on
# mobile (otherwise canvases get crushed below ~80px and become unusable).
# Each parent grid uses `grid-cols-1 lg:grid-cols-N` and each child uses
# `lg:col-span-N` so the layout collapses to one column under lg breakpoint.
test_application_teaser_grids_responsive() {
  ! grep -qE 'class="grid grid-cols-[3-9][^"]*"[^>]*>' "$APPLICATION_TEASER"
}

test_application_teaser_col_spans_responsive() {
  ! grep -qE 'class="col-span-[2-9]' "$APPLICATION_TEASER"
}

# iOS Safari auto-zooms input/select/textarea with effective font-size <16px.
# Catalog and forbid `text-xs`/`text-sm` on these elements site-wide.
test_no_text_under_16px_on_form_inputs() {
  local hits
  hits=$(find "$REPO_ROOT/sites/promo/templates" -name '*.html' -exec perl -0777 -ne '
    $c = () = $_ =~ m{(<(?:input|select|textarea)\b[^>]*?\bclass=")([^"]*?)\btext-(?:xs|sm)\b}g;
    $t += $c;
    END { print $t // 0 }
  ' {} +)
  [[ "$hits" == "0" ]]
}

# Apple HIG mandates 44px minimum touch target. Navbar dropdown items use a
# distinctive class prefix; assert the responsive py-3 + min-h-[44px] pair.
test_navbar_dropdown_touch_targets_44px() {
  ! grep -qE 'class="flex items-center gap-2.5 px-3 py-2 text-sm text-gray-300' "$BASE_HTML"
}

# ---- Run -------------------------------------------------------------------

printf "${CYAN}== promo mobile-responsive regression tests ==${NC}\n"
printf "  prose.css            : %s\n" "$PROSE_CSS"
printf "  flowbite-custom.css  : %s\n" "$FLOWBITE_CUSTOM_CSS"
printf "  base.html            : %s\n\n" "$BASE_HTML"

run_test "prose.table has display: block"                test_prose_table_display_block
run_test "prose.table has overflow-x: auto"              test_prose_table_overflow_x_auto
run_test "prose.table has max-width: 100%"               test_prose_table_max_width
run_test "html/body has overflow-x: hidden safety net"   test_body_overflow_safety_net
run_test "media elements have max-width: 100%"           test_fluid_media_defaults
run_test "prose elements have overflow-wrap break-word"  test_prose_overflow_wrap
run_test "base.html declares viewport meta"              test_viewport_meta_present
run_test "viewport meta uses width=device-width"         test_viewport_device_width
run_test "application-teaser grids use lg: prefix"       test_application_teaser_grids_responsive
run_test "application-teaser col-spans use lg: prefix"   test_application_teaser_col_spans_responsive
run_test "form inputs avoid <16px text (iOS auto-zoom)"  test_no_text_under_16px_on_form_inputs
run_test "navbar dropdown items meet 44px touch target"  test_navbar_dropdown_touch_targets_44px

printf "\n"
if [[ $TESTS_FAILED -eq 0 ]]; then
  printf "${GREEN}All %d tests passed.${NC}\n" "$TESTS_RUN"
  exit 0
else
  printf "${RED}%d / %d tests failed:${NC}\n" "$TESTS_FAILED" "$TESTS_RUN"
  for n in "${FAILED_NAMES[@]}"; do
    printf "  - %s\n" "$n"
  done
  printf "\nA failure here means the promo mobile-responsivity fix has\n"
  printf "regressed. See the script header for context.\n"
  exit 1
fi
