#!/usr/bin/env bash

# NLLB (No Link Left Behind) Validation Script
# Authority: ARCHER SUPREME (COSMIC CLEARANCE)
# Doctrine: 3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW+NLLB
# Version: 1.0.0
#
# Comprehensive link integrity validation across:
# - Zola promo site (content symlink, @/ links, section indexes)
# - Phoenix routes (controller/live module existence)
# - Cross-domain references (CLAUDE.md, AGENTS.md)

set -euo pipefail

readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly CYAN='\033[0;36m'
readonly MAGENTA='\033[0;35m'
readonly NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[FAIL]${NC} $1"; }

VIOLATIONS=0
WARNINGS=0
CHECKS=0

MODE="${1:-full}"  # full, zola, routes, xrefs, promo-templates

echo -e "${CYAN}🔗 NLLB (No Link Left Behind) Doctrine Validation${NC}"
echo -e "${CYAN}Authority: ARCHER SUPREME (COSMIC CLEARANCE)${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# ═══════════════════════════════════════════════════
# SECTION 1: Zola Infrastructure Integrity
# ═══════════════════════════════════════════════════
if [[ "$MODE" == "full" ]] || [[ "$MODE" == "zola" ]]; then
    echo -e "${MAGENTA}[1/4] Zola Infrastructure Integrity${NC}"
    echo "────────────────────────────────────────────────────"

    # Check 1.1: Content symlink
    CHECKS=$((CHECKS + 1))
    PROMO_CONTENT="sites/promo/content"
    if [[ -L "$PROMO_CONTENT" ]]; then
        LINK_TARGET=$(readlink "$PROMO_CONTENT" 2>/dev/null || true)
        RESOLVED=$(cd "$(dirname "$PROMO_CONTENT")" && realpath "$LINK_TARGET" 2>/dev/null || true)
        if [[ -d "$RESOLVED" ]]; then
            CONTENT_COUNT=$(find "$RESOLVED" -name "*.md" -type f 2>/dev/null | wc -l | tr -d ' ')
            log_success "Content symlink: $PROMO_CONTENT -> $LINK_TARGET ($CONTENT_COUNT .md files)"
        else
            log_error "Content symlink broken: $PROMO_CONTENT -> $LINK_TARGET (target not found)"
            VIOLATIONS=$((VIOLATIONS + 1))
        fi
    elif [[ -d "$PROMO_CONTENT" ]]; then
        CONTENT_COUNT=$(find "$PROMO_CONTENT" -name "*.md" -type f 2>/dev/null | wc -l | tr -d ' ')
        log_success "Content directory exists: $PROMO_CONTENT ($CONTENT_COUNT .md files)"
    else
        log_error "Content directory missing: $PROMO_CONTENT"
        log_error "  Fix: cd sites/promo && ln -sf ../../apps/prismatic_web/priv/content content"
        VIOLATIONS=$((VIOLATIONS + 1))
    fi

    # Check 1.2: Section indexes
    CHECKS=$((CHECKS + 1))
    CONTENT_BASE="apps/prismatic_web/priv/content"
    MISSING_INDEXES=0
    if [[ -d "$CONTENT_BASE" ]]; then
        for dir in "$CONTENT_BASE"/*/; do
            [[ ! -d "$dir" ]] && continue
            dirname_only=$(basename "$dir")
            if [[ ! -f "$dir/_index.md" ]]; then
                log_warning "Section without _index.md: $dir"
                MISSING_INDEXES=$((MISSING_INDEXES + 1))
            fi
        done
        if [[ $MISSING_INDEXES -eq 0 ]]; then
            SECTION_COUNT=$(find "$CONTENT_BASE" -maxdepth 1 -type d | tail -n +2 | wc -l | tr -d ' ')
            log_success "All $SECTION_COUNT sections have _index.md"
        else
            log_warning "$MISSING_INDEXES sections missing _index.md"
            WARNINGS=$((WARNINGS + MISSING_INDEXES))
        fi
    else
        log_error "Content base not found: $CONTENT_BASE"
        VIOLATIONS=$((VIOLATIONS + 1))
    fi

    # Check 1.3: Glossary entry count
    CHECKS=$((CHECKS + 1))
    GLOSSARY_DIR="$CONTENT_BASE/glossary"
    if [[ -d "$GLOSSARY_DIR" ]]; then
        GLOSSARY_COUNT=$(find "$GLOSSARY_DIR" -name "*.md" -not -name "_index.md" -type f 2>/dev/null | wc -l | tr -d ' ')
        log_success "Glossary entries: $GLOSSARY_COUNT terms"
    else
        log_error "Glossary directory missing: $GLOSSARY_DIR"
        VIOLATIONS=$((VIOLATIONS + 1))
    fi

    # Check 1.4: Zola config
    CHECKS=$((CHECKS + 1))
    if [[ -f "sites/promo/config.toml" ]]; then
        BASE_URL=$(grep "^base_url" sites/promo/config.toml 2>/dev/null | head -1 || true)
        log_success "Zola config present: $BASE_URL"
    else
        log_error "Zola config missing: sites/promo/config.toml"
        VIOLATIONS=$((VIOLATIONS + 1))
    fi

    echo ""
fi

# ═══════════════════════════════════════════════════
# SECTION 2: Internal @/ Link Validation
# ═══════════════════════════════════════════════════
if [[ "$MODE" == "full" ]] || [[ "$MODE" == "zola" ]]; then
    echo -e "${MAGENTA}[2/4] Internal @/ Link Validation${NC}"
    echo "────────────────────────────────────────────────────"

    CHECKS=$((CHECKS + 1))
    BROKEN_LINKS=0
    TOTAL_LINKS=0
    CONTENT_BASE="apps/prismatic_web/priv/content"

    if [[ -d "$CONTENT_BASE" ]]; then
        while IFS= read -r file; do
            while IFS= read -r link; do
                [[ -z "$link" ]] && continue
                TOTAL_LINKS=$((TOTAL_LINKS + 1))
                target="${link#@/}"
                if [[ ! -f "$CONTENT_BASE/$target" ]]; then
                    target_dir="${target%.md}"
                    if [[ ! -f "$CONTENT_BASE/$target_dir/_index.md" ]] && [[ ! -d "$CONTENT_BASE/$target_dir" ]]; then
                        if ! grep -q "NLLB:PLANNED_OK\|NLLB:EXEMPT" "$file" 2>/dev/null; then
                            BROKEN_LINKS=$((BROKEN_LINKS + 1))
                            if [[ $BROKEN_LINKS -le 20 ]]; then
                                log_error "Broken: $file -> @/$target"
                            fi
                        fi
                    fi
                fi
            done < <(grep -oE '@/[a-zA-Z0-9_/-]+\.md' "$file" 2>/dev/null | grep -v '@/path/file\.md' || true)
        done < <(find "$CONTENT_BASE" -name "*.md" -type f 2>/dev/null)

        if [[ $BROKEN_LINKS -eq 0 ]]; then
            log_success "All $TOTAL_LINKS @/ links resolve correctly"
        else
            if [[ $BROKEN_LINKS -gt 20 ]]; then
                log_error "... and $((BROKEN_LINKS - 20)) more broken links"
            fi
            log_error "$BROKEN_LINKS/$TOTAL_LINKS @/ links are broken"
            VIOLATIONS=$((VIOLATIONS + BROKEN_LINKS))
        fi
    fi

    echo ""
fi

# ═══════════════════════════════════════════════════
# SECTION 3: Phoenix Route Validation
# ═══════════════════════════════════════════════════
if [[ "$MODE" == "full" ]] || [[ "$MODE" == "routes" ]]; then
    echo -e "${MAGENTA}[3/4] Phoenix Route Validation${NC}"
    echo "────────────────────────────────────────────────────"

    CHECKS=$((CHECKS + 1))
    ROUTER_FILE="apps/prismatic_web/lib/prismatic_web/router.ex"
    if [[ -f "$ROUTER_FILE" ]]; then
        ROUTE_COUNT=$(grep -cE '^\s+(get|post|put|patch|delete|live|forward)\s' "$ROUTER_FILE" 2>/dev/null || echo "0")
        log_success "Router defined: $ROUTE_COUNT routes in $ROUTER_FILE"
    else
        log_warning "Router file not found at expected location"
        WARNINGS=$((WARNINGS + 1))
    fi

    # Check for LiveView modules referenced in router
    CHECKS=$((CHECKS + 1))
    ORPHAN_ROUTES=0
    if [[ -f "$ROUTER_FILE" ]]; then
        while IFS= read -r live_module; do
            [[ -z "$live_module" ]] && continue
            # Convert module name to file path pattern
            module_path=$(echo "$live_module" | sed 's/\./\//g' | sed 's/^//' | tr '[:upper:]' '[:lower:]')
            if ! find apps/ -name "*.ex" -path "*${module_path##*/}*" 2>/dev/null | grep -q .; then
                ORPHAN_ROUTES=$((ORPHAN_ROUTES + 1))
                if [[ $ORPHAN_ROUTES -le 10 ]]; then
                    log_warning "Route references module: $live_module (file not found via simple search)"
                fi
            fi
        done < <(grep -oE 'live\s+"/[^"]*",\s*([A-Z][A-Za-z0-9.]+)' "$ROUTER_FILE" 2>/dev/null | grep -oE '[A-Z][A-Za-z0-9.]+$' || true)
    fi
    if [[ $ORPHAN_ROUTES -eq 0 ]]; then
        log_success "No obviously orphaned routes detected"
    else
        log_warning "$ORPHAN_ROUTES routes may reference missing modules (verify manually)"
        WARNINGS=$((WARNINGS + ORPHAN_ROUTES))
    fi

    echo ""
fi

# ═══════════════════════════════════════════════════
# SECTION 4: Cross-Domain Reference Validation
# ═══════════════════════════════════════════════════
if [[ "$MODE" == "full" ]] || [[ "$MODE" == "xrefs" ]]; then
    echo -e "${MAGENTA}[4/4] Cross-Domain Reference Validation${NC}"
    echo "────────────────────────────────────────────────────"

    # Check CLAUDE.md module references
    CHECKS=$((CHECKS + 1))
    BROKEN_REFS=0
    if [[ -f "CLAUDE.md" ]]; then
        while IFS= read -r ref; do
            [[ -z "$ref" ]] && continue
            # Clean up the reference path
            clean_ref=$(echo "$ref" | sed 's/[)>].*$//' | sed 's/#.*$//')
            if [[ -n "$clean_ref" ]] && [[ ! -e "$clean_ref" ]]; then
                BROKEN_REFS=$((BROKEN_REFS + 1))
                if [[ $BROKEN_REFS -le 10 ]]; then
                    log_warning "CLAUDE.md broken ref: $clean_ref"
                fi
            fi
        done < <(grep -oE '\(\.claude/[^)#]+' CLAUDE.md 2>/dev/null | sed 's/^(//' || true)

        if [[ $BROKEN_REFS -eq 0 ]]; then
            log_success "All CLAUDE.md internal references resolve"
        else
            log_warning "$BROKEN_REFS CLAUDE.md references may be broken"
            WARNINGS=$((WARNINGS + BROKEN_REFS))
        fi
    fi

    echo ""
fi

# ═══════════════════════════════════════════════════
# SECTION 5: Promo Template Href Validation
# ═══════════════════════════════════════════════════
# Catches the "/agents/" vs "/promo/agents/" regression: any
# {{ config.base_url }}/<section>/ in promo templates produces a
# href whose value depends on whatever base_url Zola was given at build
# time. On the fly.dev deploy where promo is mounted under /promo, an
# empty or stripped base_url yields a root-relative href that 404s.
# Force absolute /promo/<section>/ literals so the rendered href is
# correct regardless of Zola's base_url at build time.
if [[ "$MODE" == "full" ]] || [[ "$MODE" == "zola" ]] || [[ "$MODE" == "promo-templates" ]]; then
    echo -e "${MAGENTA}[5/5] Promo Template Href Validation${NC}"
    echo "────────────────────────────────────────────────────"

    CHECKS=$((CHECKS + 1))
    PROMO_TEMPLATES="sites/promo/templates"
    PROMO_SECTIONS='dd|osint|lab|academy|api|agents|apps|applications|glossary|teams|about|architecture|commands|technologies|capabilities|registry|faq|executive|developers|hub|philosophy|kompendium|blog'
    BAD_HREFS=0

    if [[ -d "$PROMO_TEMPLATES" ]]; then
        while IFS=: read -r file line content; do
            [[ -z "$file" ]] && continue
            BAD_HREFS=$((BAD_HREFS + 1))
            if [[ $BAD_HREFS -le 10 ]]; then
                log_error "$file:$line — use /promo/<section>/ literal, not config.base_url"
            fi
        done < <(grep -rnE 'href="\{\{[[:space:]]*config\.base_url[[:space:]]*(\|[[:space:]]*safe[[:space:]]*)?\}\}/('"$PROMO_SECTIONS"')/' "$PROMO_TEMPLATES" 2>/dev/null || true)

        if [[ $BAD_HREFS -eq 0 ]]; then
            log_success "Promo templates: no config.base_url-derived section hrefs"
        else
            if [[ $BAD_HREFS -gt 10 ]]; then
                log_error "... and $((BAD_HREFS - 10)) more occurrences"
            fi
            log_error "$BAD_HREFS template href(s) use config.base_url for promo sections"
            log_error "  Fix: replace href=\"{{ config.base_url }}/<section>/\" with href=\"/promo/<section>/\""
            VIOLATIONS=$((VIOLATIONS + BAD_HREFS))
        fi
    else
        log_warning "Promo templates dir not found: $PROMO_TEMPLATES"
        WARNINGS=$((WARNINGS + 1))
    fi

    echo ""
fi

# ═══════════════════════════════════════════════════
# SUMMARY
# ═══════════════════════════════════════════════════
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo -e "${CYAN}NLLB Validation Summary${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  Checks run:  $CHECKS"
echo "  Violations:  $VIOLATIONS"
echo "  Warnings:    $WARNINGS"
echo ""

if [[ $VIOLATIONS -gt 0 ]]; then
    echo -e "${RED}🚨 NLLB DOCTRINE FAILED: $VIOLATIONS violation(s)${NC}"
    echo -e "${RED}Every link must resolve. No Link Left Behind.${NC}"
    exit 1
elif [[ $WARNINGS -gt 0 ]]; then
    echo -e "${YELLOW}⚠️  NLLB passed with $WARNINGS warning(s)${NC}"
    exit 0
else
    echo -e "${GREEN}✅ NLLB compliance validated - all links verified${NC}"
    exit 0
fi
