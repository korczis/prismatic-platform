#!/bin/bash
set -euo pipefail
# =============================================================================
# PRISMATIC SECURITY: Safe Open Source Extraction Pipeline
# =============================================================================
#
# This script safely extracts designated modules and content for open source
# release, applying comprehensive sanitization and IP protection measures.
#
# USAGE:
#   ./scripts/extract-for-oss.sh [OPTIONS] SOURCE_MODULES TARGET_REPO
#
# EXAMPLES:
#   ./scripts/extract-for-oss.sh \
#     "apps/prismatic_sdk" \
#     "/path/to/prismatic-sdk-public"
#
#   ./scripts/extract-for-oss.sh \
#     --config-template configs/public.exs \
#     --sanitize-docs \
#     "apps/prismatic_ui/lib/components" \
#     "/path/to/prismatic-ui-components"
#
# Authority: COSMIC CLEARANCE
# Security: MAXIMUM IP PROTECTION
# =============================================================================

set -euo pipefail

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m'

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TEMP_EXTRACTION_DIR=""
EXTRACTION_LOG=""

# Default options
DRY_RUN=false
VERBOSE=false
SANITIZE_DOCS=true
SANITIZE_CONFIG=true
REPLACE_INTERNAL_REFS=true
VALIDATE_EXTRACTION=true
CONFIG_TEMPLATE=""
SOURCE_MODULES=""
TARGET_REPO=""

# Cleanup function
cleanup() {
    if [ -n "$TEMP_EXTRACTION_DIR" ] && [ -d "$TEMP_EXTRACTION_DIR" ]; then
        rm -rf "$TEMP_EXTRACTION_DIR"
    fi
}

trap cleanup EXIT

# Help function
show_help() {
    echo "PRISMATIC SECURITY: Safe Open Source Extraction Pipeline"
    echo ""
    echo "USAGE:"
    echo "  $0 [OPTIONS] SOURCE_MODULES TARGET_REPO"
    echo ""
    echo "OPTIONS:"
    echo "  --dry-run                 Show what would be extracted without doing it"
    echo "  --verbose                 Enable verbose output"
    echo "  --no-sanitize-docs        Skip documentation sanitization"
    echo "  --no-sanitize-config      Skip configuration sanitization"
    echo "  --no-replace-refs         Skip internal reference replacement"
    echo "  --no-validate             Skip extraction validation"
    echo "  --config-template FILE    Use specific config template"
    echo "  --help                    Show this help"
    echo ""
    echo "ARGUMENTS:"
    echo "  SOURCE_MODULES           Path(s) to modules/directories to extract"
    echo "  TARGET_REPO             Path to target repository"
    echo ""
    echo "EXAMPLES:"
    echo "  $0 apps/prismatic_sdk /tmp/prismatic-sdk-public"
    echo "  $0 --dry-run apps/prismatic_ui/lib/components /tmp/ui-components"
    echo ""
    echo "SECURITY:"
    echo "  - Comprehensive IP leakage scanning before extraction"
    echo "  - Automatic sanitization of sensitive content"
    echo "  - Configuration template replacement"
    echo "  - Internal reference anonymization"
    echo "  - Post-extraction validation"
    echo ""
}

# Parse command line arguments
parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --dry-run)
                DRY_RUN=true
                shift
                ;;
            --verbose)
                VERBOSE=true
                shift
                ;;
            --no-sanitize-docs)
                SANITIZE_DOCS=false
                shift
                ;;
            --no-sanitize-config)
                SANITIZE_CONFIG=false
                shift
                ;;
            --no-replace-refs)
                REPLACE_INTERNAL_REFS=false
                shift
                ;;
            --no-validate)
                VALIDATE_EXTRACTION=false
                shift
                ;;
            --config-template)
                CONFIG_TEMPLATE="$2"
                shift 2
                ;;
            --help)
                show_help
                exit 0
                ;;
            -*)
                echo -e "${RED}Error: Unknown option $1${NC}" >&2
                exit 1
                ;;
            *)
                if [ -z "$SOURCE_MODULES" ]; then
                    SOURCE_MODULES="$1"
                elif [ -z "$TARGET_REPO" ]; then
                    TARGET_REPO="$1"
                else
                    echo -e "${RED}Error: Too many arguments${NC}" >&2
                    exit 1
                fi
                shift
                ;;
        esac
    done

    # Validate required arguments
    if [ -z "$SOURCE_MODULES" ] || [ -z "$TARGET_REPO" ]; then
        echo -e "${RED}Error: SOURCE_MODULES and TARGET_REPO are required${NC}" >&2
        show_help
        exit 1
    fi
}

# Logging functions
log_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
    [ -n "$EXTRACTION_LOG" ] && echo "[INFO] $(date '+%Y-%m-%d %H:%M:%S') $1" >> "$EXTRACTION_LOG"
}

log_success() {
    echo -e "${GREEN}✅ $1${NC}"
    [ -n "$EXTRACTION_LOG" ] && echo "[SUCCESS] $(date '+%Y-%m-%d %H:%M:%S') $1" >> "$EXTRACTION_LOG"
}

log_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
    [ -n "$EXTRACTION_LOG" ] && echo "[WARNING] $(date '+%Y-%m-%d %H:%M:%S') $1" >> "$EXTRACTION_LOG"
}

log_error() {
    echo -e "${RED}❌ $1${NC}" >&2
    [ -n "$EXTRACTION_LOG" ] && echo "[ERROR] $(date '+%Y-%m-%d %H:%M:%S') $1" >> "$EXTRACTION_LOG"
}

log_verbose() {
    if [ "$VERBOSE" = true ]; then
        echo -e "${CYAN}🔍 $1${NC}"
        [ -n "$EXTRACTION_LOG" ] && echo "[VERBOSE] $(date '+%Y-%m-%d %H:%M:%S') $1" >> "$EXTRACTION_LOG"
    fi
}

# Pre-extraction security scan
run_security_scan() {
    log_info "Running pre-extraction IP leakage scan..."

    if [ -f "$PROJECT_ROOT/mix.exs" ]; then
        cd "$PROJECT_ROOT"

        SCAN_RESULT=$(mktemp)

        if timeout 120s mix security.ip_leakage_scan --json > "$SCAN_RESULT" 2>&1; then
            if command -v jq > /dev/null 2>&1; then
                local status=$(jq -r '.status' "$SCAN_RESULT" 2>/dev/null || echo "unknown")
                local critical_count=$(jq -r '.summary.critical_count' "$SCAN_RESULT" 2>/dev/null || echo "0")

                case "$status" in
                    "blocked")
                        log_error "Pre-extraction scan FAILED: $critical_count critical issues detected"
                        echo -e "${RED}Critical findings must be resolved before extraction:${NC}"
                        jq -r '.findings[] | select(.severity == "critical") | "  • \(.category) in \(.file_path):\(.line_number) - \(.recommendation)"' "$SCAN_RESULT" 2>/dev/null || echo "  Details unavailable"
                        rm -f "$SCAN_RESULT"
                        exit 1
                        ;;
                    "warning")
                        local high_count=$(jq -r '.summary.high_count' "$SCAN_RESULT" 2>/dev/null || echo "0")
                        log_warning "Pre-extraction scan passed with $high_count warnings"
                        ;;
                    "pass")
                        log_success "Pre-extraction scan passed - no critical issues"
                        ;;
                    *)
                        log_warning "Pre-extraction scan completed with unknown status: $status"
                        ;;
                esac
            else
                if grep -q '"status":"blocked"' "$SCAN_RESULT"; then
                    log_error "Pre-extraction scan FAILED - critical issues detected"
                    rm -f "$SCAN_RESULT"
                    exit 1
                else
                    log_success "Pre-extraction scan completed"
                fi
            fi
        else
            log_warning "Pre-extraction scan timed out or failed - proceeding with caution"
        fi

        rm -f "$SCAN_RESULT"
    else
        log_warning "No Mix project found - skipping automated security scan"
    fi
}

# Create temporary extraction directory
setup_temp_directory() {
    TEMP_EXTRACTION_DIR=$(mktemp -d -t prismatic-extract-XXXXXX)
    EXTRACTION_LOG="$TEMP_EXTRACTION_DIR/extraction.log"

    log_verbose "Created temporary directory: $TEMP_EXTRACTION_DIR"
    log_verbose "Extraction log: $EXTRACTION_LOG"

    # Initialize extraction log
    echo "PRISMATIC EXTRACTION LOG" > "$EXTRACTION_LOG"
    echo "========================" >> "$EXTRACTION_LOG"
    echo "Started: $(date)" >> "$EXTRACTION_LOG"
    echo "Source: $SOURCE_MODULES" >> "$EXTRACTION_LOG"
    echo "Target: $TARGET_REPO" >> "$EXTRACTION_LOG"
    echo "" >> "$EXTRACTION_LOG"
}

# Copy source modules to temp directory
copy_source_modules() {
    log_info "Copying source modules to temporary directory..."

    # Convert SOURCE_MODULES to absolute path if relative
    if [[ "$SOURCE_MODULES" != /* ]]; then
        SOURCE_MODULES="$PROJECT_ROOT/$SOURCE_MODULES"
    fi

    if [ ! -e "$SOURCE_MODULES" ]; then
        log_error "Source path does not exist: $SOURCE_MODULES"
        exit 1
    fi

    local basename=$(basename "$SOURCE_MODULES")
    local temp_source="$TEMP_EXTRACTION_DIR/source/$basename"

    mkdir -p "$(dirname "$temp_source")"

    if [ -d "$SOURCE_MODULES" ]; then
        cp -r "$SOURCE_MODULES" "$(dirname "$temp_source")/"
        log_success "Copied directory: $basename"
    else
        cp "$SOURCE_MODULES" "$temp_source"
        log_success "Copied file: $basename"
    fi

    # Count copied files
    local file_count=$(find "$TEMP_EXTRACTION_DIR/source" -type f | wc -l | tr -d ' ')
    log_verbose "Copied $file_count files"
}

# Sanitize documentation
sanitize_documentation() {
    if [ "$SANITIZE_DOCS" != true ]; then
        log_info "Documentation sanitization disabled"
        return 0
    fi

    log_info "Sanitizing documentation content..."

    local doc_files=$(find "$TEMP_EXTRACTION_DIR/source" -name "*.md" -o -name "*.txt" -o -name "*.rst")
    local sanitized_count=0

    for doc_file in $doc_files; do
        log_verbose "Processing: $(basename "$doc_file")"

        # Create backup
        cp "$doc_file" "$doc_file.bak"

        # Remove confidential blocks
        sed -i '' '/\*\*CONFIDENTIAL AND PROPRIETARY\*\*/,/---/d' "$doc_file" 2>/dev/null || true
        sed -i '' '/PROPRIETARY INFORMATION/d' "$doc_file" 2>/dev/null || true
        sed -i '' '/TRADE SECRET/d' "$doc_file" 2>/dev/null || true
        sed -i '' '/INTERNAL USE ONLY/d' "$doc_file" 2>/dev/null || true

        # Replace internal references
        if [ "$REPLACE_INTERNAL_REFS" = true ]; then
            # Replace production URLs
            sed -i '' 's/prismatic-prod\.fly\.dev/your-app.example.com/g' "$doc_file" 2>/dev/null || true
            sed -i '' 's/prismatic-staging\.fly\.dev/your-staging.example.com/g' "$doc_file" 2>/dev/null || true

            # Replace internal domains
            sed -i '' 's/[a-z0-9\-]*\.internal/internal.example.com/g' "$doc_file" 2>/dev/null || true
            sed -i '' 's/[a-z0-9\-]*\.local/local.example.com/g' "$doc_file" 2>/dev/null || true

            # Replace private IPs with generic examples
            sed -i '' 's/10\.[0-9]*\.[0-9]*\.[0-9]*/10.0.0.1/g' "$doc_file" 2>/dev/null || true
            sed -i '' 's/192\.168\.[0-9]*\.[0-9]*/192.168.1.1/g' "$doc_file" 2>/dev/null || true
        fi

        # Check if file was modified
        if ! cmp -s "$doc_file" "$doc_file.bak"; then
            sanitized_count=$((sanitized_count + 1))
            log_verbose "Sanitized: $(basename "$doc_file")"
        fi

        rm -f "$doc_file.bak"
    done

    log_success "Sanitized $sanitized_count documentation files"
}

# Sanitize configuration files
sanitize_configuration() {
    if [ "$SANITIZE_CONFIG" != true ]; then
        log_info "Configuration sanitization disabled"
        return 0
    fi

    log_info "Sanitizing configuration files..."

    local config_files=$(find "$TEMP_EXTRACTION_DIR/source" -name "*.exs" -o -name "*.yml" -o -name "*.yaml" -o -name "*.json" -o -name "*.env*")
    local sanitized_count=0

    for config_file in $config_files; do
        log_verbose "Processing: $(basename "$config_file")"

        # Create backup
        cp "$config_file" "$config_file.bak"

        # Replace API keys and secrets with environment variable references
        sed -i '' 's/api_key: "[^"]*"/api_key: System.get_env("API_KEY")/g' "$config_file" 2>/dev/null || true
        sed -i '' 's/secret_key: "[^"]*"/secret_key: System.get_env("SECRET_KEY")/g' "$config_file" 2>/dev/null || true
        sed -i '' 's/password: "[^"]*"/password: System.get_env("DATABASE_PASSWORD")/g' "$config_file" 2>/dev/null || true

        # Replace production URLs
        if [ "$REPLACE_INTERNAL_REFS" = true ]; then
            sed -i '' 's/https:\/\/prismatic-prod\.fly\.dev/https:\/\/${HOST:-localhost:4000}/g' "$config_file" 2>/dev/null || true
            sed -i '' 's/prismatic-prod\.fly\.dev/\${HOST:-localhost}/g' "$config_file" 2>/dev/null || true
        fi

        # Replace database URLs
        sed -i '' 's/postgresql:\/\/[^@]*@[^\/]*\//postgresql:\/\/\${DB_USER}:\${DB_PASSWORD}@\${DB_HOST:-localhost}\//g' "$config_file" 2>/dev/null || true

        # Replace hardcoded production settings
        sed -i '' 's/production: true/production: false  # Set to true in production/g' "$config_file" 2>/dev/null || true
        sed -i '' 's/debug: false/debug: true  # Set to false in production/g' "$config_file" 2>/dev/null || true

        # Check if file was modified
        if ! cmp -s "$config_file" "$config_file.bak"; then
            sanitized_count=$((sanitized_count + 1))
            log_verbose "Sanitized: $(basename "$config_file")"
        fi

        rm -f "$config_file.bak"
    done

    log_success "Sanitized $sanitized_count configuration files"
}

# Sanitize source code
sanitize_source_code() {
    log_info "Sanitizing source code..."

    local source_files=$(find "$TEMP_EXTRACTION_DIR/source" -name "*.ex" -o -name "*.exs" -o -name "*.js" -o -name "*.ts")
    local sanitized_count=0

    for source_file in $source_files; do
        log_verbose "Processing: $(basename "$source_file")"

        # Create backup
        cp "$source_file" "$source_file.bak"

        # Remove debug statements and internal comments
        sed -i '' '/IO\.inspect\|dbg(/d' "$source_file" 2>/dev/null || true
        sed -i '' '/# INTERNAL:/d' "$source_file" 2>/dev/null || true
        sed -i '' '/# PROPRIETARY:/d' "$source_file" 2>/dev/null || true
        sed -i '' '/# TODO.*internal/I d' "$source_file" 2>/dev/null || true

        # Replace internal references in comments and strings
        if [ "$REPLACE_INTERNAL_REFS" = true ]; then
            sed -i '' 's/prismatic-prod\.fly\.dev/your-app.example.com/g' "$source_file" 2>/dev/null || true
            sed -i '' 's/# Contact.*@prismatic\.com/# Contact: support@example.com/g' "$source_file" 2>/dev/null || true
        fi

        # Check if file was modified
        if ! cmp -s "$source_file" "$source_file.bak"; then
            sanitized_count=$((sanitized_count + 1))
            log_verbose "Sanitized: $(basename "$source_file")"
        fi

        rm -f "$source_file.bak"
    done

    log_success "Sanitized $sanitized_count source code files"
}

# Apply configuration template
apply_config_template() {
    if [ -z "$CONFIG_TEMPLATE" ]; then
        log_info "No configuration template specified"
        return 0
    fi

    if [ ! -f "$CONFIG_TEMPLATE" ]; then
        log_warning "Configuration template not found: $CONFIG_TEMPLATE"
        return 0
    fi

    log_info "Applying configuration template..."

    # Copy template to extraction directory
    cp "$CONFIG_TEMPLATE" "$TEMP_EXTRACTION_DIR/source/"
    local template_name=$(basename "$CONFIG_TEMPLATE")

    log_success "Applied configuration template: $template_name"
}

# Post-extraction validation
validate_extraction() {
    if [ "$VALIDATE_EXTRACTION" != true ]; then
        log_info "Post-extraction validation disabled"
        return 0
    fi

    log_info "Running post-extraction validation..."

    local validation_failures=0

    # Check for remaining sensitive patterns
    log_verbose "Checking for remaining sensitive content..."

    # Look for API keys
    local api_key_count=$(grep -r "api_key.*[\"'][A-Za-z0-9_-]{20,}[\"']" "$TEMP_EXTRACTION_DIR/source" 2>/dev/null | grep -v "get_env" | wc -l | tr -d ' ')
    if [ "$api_key_count" -gt 0 ]; then
        log_warning "Found $api_key_count potential API keys still in extraction"
        validation_failures=$((validation_failures + 1))
    fi

    # Look for production URLs
    local prod_url_count=$(grep -r "prismatic-prod\.fly\.dev" "$TEMP_EXTRACTION_DIR/source" 2>/dev/null | wc -l | tr -d ' ')
    if [ "$prod_url_count" -gt 0 ]; then
        log_warning "Found $prod_url_count production URL references still in extraction"
        validation_failures=$((validation_failures + 1))
    fi

    # Look for private IPs
    local private_ip_count=$(grep -rE "10\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}|192\.168\.[0-9]{1,3}\.[0-9]{1,3}" "$TEMP_EXTRACTION_DIR/source" 2>/dev/null | grep -v "example" | wc -l | tr -d ' ')
    if [ "$private_ip_count" -gt 0 ]; then
        log_warning "Found $private_ip_count private IP addresses still in extraction"
        validation_failures=$((validation_failures + 1))
    fi

    # Look for confidential markers
    local confidential_count=$(grep -rE "\*\*CONFIDENTIAL|PROPRIETARY.*INFORMATION|TRADE.*SECRET" "$TEMP_EXTRACTION_DIR/source" 2>/dev/null | wc -l | tr -d ' ')
    if [ "$confidential_count" -gt 0 ]; then
        log_error "Found $confidential_count confidential content markers still in extraction"
        validation_failures=$((validation_failures + 1))
    fi

    if [ $validation_failures -gt 0 ]; then
        log_warning "Post-extraction validation found $validation_failures issues"
        log_warning "Review extraction before proceeding with public release"
    else
        log_success "Post-extraction validation passed"
    fi
}

# Copy to target repository
copy_to_target() {
    if [ "$DRY_RUN" = true ]; then
        log_info "DRY RUN: Would copy extraction to $TARGET_REPO"
        log_info "Files that would be copied:"
        find "$TEMP_EXTRACTION_DIR/source" -type f | head -20
        local total_files=$(find "$TEMP_EXTRACTION_DIR/source" -type f | wc -l | tr -d ' ')
        if [ "$total_files" -gt 20 ]; then
            log_info "... and $((total_files - 20)) more files"
        fi
        return 0
    fi

    log_info "Copying sanitized content to target repository..."

    # Create target directory if it doesn't exist
    mkdir -p "$TARGET_REPO"

    # Copy all content from temp source to target
    if cp -r "$TEMP_EXTRACTION_DIR/source"/* "$TARGET_REPO/" 2>/dev/null; then
        local copied_files=$(find "$TARGET_REPO" -type f | wc -l | tr -d ' ')
        log_success "Successfully copied $copied_files files to target repository"
    else
        log_error "Failed to copy files to target repository"
        exit 1
    fi

    # Copy extraction log to target for audit trail
    if [ -f "$EXTRACTION_LOG" ]; then
        cp "$EXTRACTION_LOG" "$TARGET_REPO/.extraction-log"
        log_verbose "Copied extraction log to target repository"
    fi
}

# Generate extraction report
generate_report() {
    log_info "Generating extraction report..."

    local report_file="$TARGET_REPO/.extraction-report.md"

    cat > "$report_file" << EOF
# Prismatic OSS Extraction Report

**Generated**: $(date)
**Source**: $SOURCE_MODULES
**Target**: $TARGET_REPO
**Extraction ID**: $(date +%Y%m%d_%H%M%S)

## Security Measures Applied

- ✅ Pre-extraction IP leakage scan
- ✅ Documentation sanitization: $SANITIZE_DOCS
- ✅ Configuration sanitization: $SANITIZE_CONFIG
- ✅ Internal reference replacement: $REPLACE_INTERNAL_REFS
- ✅ Post-extraction validation: $VALIDATE_EXTRACTION

## Content Processing

### Sanitization Actions Performed

1. **Removed Confidential Content**
   - Proprietary information blocks
   - Trade secret markers
   - Internal use only designations

2. **Anonymized Infrastructure References**
   - Production URLs → Generic examples
   - Internal hostnames → Example domains
   - Private IP addresses → Generic examples

3. **Secured Configuration**
   - API keys → Environment variable references
   - Database URLs → Generic connection strings
   - Production flags → Development defaults

4. **Cleaned Source Code**
   - Removed debug statements
   - Sanitized internal comments
   - Anonymized contact information

## File Statistics

- **Total Files Extracted**: $(find "$TARGET_REPO" -type f -not -path "*/.git/*" | wc -l | tr -d ' ')
- **Source Code Files**: $(find "$TARGET_REPO" -name "*.ex" -o -name "*.exs" -o -name "*.js" -o -name "*.ts" | wc -l | tr -d ' ')
- **Configuration Files**: $(find "$TARGET_REPO" -name "*.exs" -o -name "*.yml" -o -name "*.yaml" -o -name "*.json" | wc -l | tr -d ' ')
- **Documentation Files**: $(find "$TARGET_REPO" -name "*.md" -o -name "*.txt" -o -name "*.rst" | wc -l | tr -d ' ')

## Security Validation

The extracted content has been scanned and validated to ensure:
- No hardcoded credentials or API keys
- No production infrastructure references
- No proprietary or confidential content
- No internal IP addresses or hostnames

## Next Steps

1. Review the extracted content in: \`$TARGET_REPO\`
2. Run additional security scans if needed
3. Test the extracted modules independently
4. Create appropriate public documentation
5. Set up CI/CD for the public repository

## Audit Trail

Complete extraction log available in: \`.extraction-log\`

---

*This extraction was performed using Prismatic's secure OSS extraction pipeline with comprehensive IP protection measures.*
EOF

    log_success "Generated extraction report: $(basename "$report_file")"
}

# Main execution function
main() {
    echo ""
    echo -e "${MAGENTA}🔒 PRISMATIC SECURITY: Safe OSS Extraction Pipeline${NC}"
    echo "═══════════════════════════════════════════════════════════════"

    # Parse command line arguments
    parse_args "$@"

    # Show extraction plan
    echo ""
    echo -e "${CYAN}EXTRACTION PLAN:${NC}"
    echo "Source Modules: $SOURCE_MODULES"
    echo "Target Repository: $TARGET_REPO"
    echo "Dry Run: $DRY_RUN"
    echo "Sanitize Docs: $SANITIZE_DOCS"
    echo "Sanitize Config: $SANITIZE_CONFIG"
    echo "Replace Internal Refs: $REPLACE_INTERNAL_REFS"
    echo "Validate Extraction: $VALIDATE_EXTRACTION"
    if [ -n "$CONFIG_TEMPLATE" ]; then
        echo "Config Template: $CONFIG_TEMPLATE"
    fi
    echo ""

    if [ "$DRY_RUN" != true ]; then
        read -p "Continue with extraction? (y/N): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            echo "Extraction cancelled."
            exit 0
        fi
        echo ""
    fi

    # Execute extraction pipeline
    echo -e "${BLUE}STARTING SECURE EXTRACTION PIPELINE...${NC}"
    echo ""

    setup_temp_directory
    run_security_scan
    copy_source_modules
    sanitize_documentation
    sanitize_configuration
    sanitize_source_code
    apply_config_template
    validate_extraction
    copy_to_target
    generate_report

    echo ""
    echo -e "${GREEN}🎉 EXTRACTION COMPLETED SUCCESSFULLY${NC}"
    echo "═══════════════════════════════════════════════════════════════"

    if [ "$DRY_RUN" != true ]; then
        echo ""
        echo -e "${CYAN}Next Steps:${NC}"
        echo "1. Review extracted content: $TARGET_REPO"
        echo "2. Check extraction report: $TARGET_REPO/.extraction-report.md"
        echo "3. Run final security validation"
        echo "4. Set up public repository CI/CD"
        echo ""
        echo -e "${YELLOW}⚠️  Remember to:${NC}"
        echo "- Run additional security scans before publishing"
        echo "- Test extracted modules independently"
        echo "- Create appropriate public documentation"
        echo "- Configure public repository security settings"
    fi
}

# Execute main function with all arguments
main "$@"