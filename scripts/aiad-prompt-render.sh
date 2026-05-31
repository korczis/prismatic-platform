#!/usr/bin/env bash

# AIAD Prompt Template Renderer
# Vendor-neutral prompt generation from template system
# Version: 1.0.0
# Created: 2026-05-28

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
TEMPLATE_DIR="${PROJECT_ROOT}/.aiad/prompts"
OUTPUT_DIR="${PROJECT_ROOT}/tmp/prompts"
CACHE_DIR="${PROJECT_ROOT}/tmp/prompt-cache"

# Ensure output directories exist
mkdir -p "${OUTPUT_DIR}" "${CACHE_DIR}"

# Default values
TEMPLATE=""
ROUTE=""
GOAL=""
MODE="prompt-only"
QUALITY_LEVEL="production"
VENDOR="auto"
VALIDATE=false
SIMPLIFY=false
VERBOSE=false
OUTPUT_FILE=""
VARS=()

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Help function
show_help() {
    cat << EOF
AIAD Prompt Template Renderer v1.0.0

USAGE:
    $0 <template> [options]

TEMPLATES:
    route-align.prompt.md         Base route analysis template
    bug-fix.prompt.md            Bug diagnosis and remediation
    consistency.prompt.md        Pattern standardization
    component-extract.prompt.md  Code duplication elimination
    contract-unify.prompt.md     API contract standardization
    architecture-refactor.prompt.md  Large-scale architectural changes

REQUIRED OPTIONS:
    --route=ROUTE               Target route path (e.g., /admin/users/:id/edit)
    --goal=GOAL                 Analysis goal description

OPTIONAL PARAMETERS:
    --mode=MODE                 Generation mode: prompt-only|implementation|validation [default: prompt-only]
    --quality=LEVEL             Quality level: development|staging|production [default: production]
    --vendor=VENDOR             Target AI vendor: claude|chatgpt|openrouter|ollama|auto [default: auto]
    --vars="key=value,..."      Custom template variables

TEMPLATE-SPECIFIC VARIABLES:
    # Bug Fix Template
    --bug-description=DESC      Bug description
    --error-symptoms=SYMPTOMS   Observable error symptoms
    --severity=LEVEL            Severity: low|medium|high|critical

    # Consistency Template
    --primary-pattern=PATTERN   Primary pattern to align with
    --style-guide=GUIDE         Style guide reference
    --consistency-scope=SCOPE   Scope: surface|structural|behavioral|full

    # Component Extract Template
    --duplication-threshold=N   Threshold: 2+|3+|4+|custom
    --extraction-scope=SCOPE    Scope: file|module|template|component
    --reuse-pressure=LEVEL      Pressure: low|moderate|high|critical

    # Contract Unify Template
    --api-version=VERSION       API version to target
    --contract-format=FORMAT    Format: OpenAPI 2.0|OpenAPI 3.0|JSON Schema
    --validation-level=LEVEL    Level: loose|moderate|strict|paranoid

    # Architecture Refactor Template
    --target-architecture=ARCH  Target architecture description (REQUIRED)
    --migration-strategy=STRAT  Strategy: big-bang|incremental|parallel|phased
    --risk-tolerance=LEVEL      Tolerance: aggressive|moderate|conservative|minimal

FLAGS:
    --validate                  Validate template and variables
    --simplify                  Simplify for local models (Ollama)
    --verbose                   Enable verbose output
    --output=FILE               Write to specific file instead of stdout

EXAMPLES:
    # Basic route analysis
    $0 route-align.prompt.md \\
        --route="/admin/users/:id/edit" \\
        --goal="align with CRUD pattern consistency"

    # Bug fix analysis
    $0 bug-fix.prompt.md \\
        --route="/api/v1/reports" \\
        --bug-description="500 error on large datasets" \\
        --error-symptoms="timeout and memory exhaustion" \\
        --mode="implementation"

    # Component extraction for Ollama
    $0 component-extract.prompt.md \\
        --route="/dashboard/*" \\
        --goal="extract chart components for reuse" \\
        --vendor="ollama" \\
        --simplify

    # Architecture refactor with custom variables
    $0 architecture-refactor.prompt.md \\
        --route="/reports" \\
        --goal="migrate to event-driven architecture" \\
        --target-architecture="event-driven with async processing" \\
        --vars="timeline=flexible,resource_constraints=standard"

OUTPUT:
    Generated prompt written to stdout or specified output file.
    Includes metadata header with template info, variables, and quality metrics.

EOF
}

# Logging functions
log_info() {
    if [[ "${VERBOSE}" == "true" ]]; then
        echo -e "${BLUE}[INFO]${NC} $*" >&2
    fi
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $*" >&2
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $*" >&2
}

log_success() {
    if [[ "${VERBOSE}" == "true" ]]; then
        echo -e "${GREEN}[SUCCESS]${NC} $*" >&2
    fi
}

# Parse arguments
parse_args() {
    if [[ $# -eq 0 ]]; then
        show_help
        exit 1
    fi

    # First argument is template
    TEMPLATE="$1"
    shift

    # Parse remaining arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --route=*)
                ROUTE="${1#*=}"
                ;;
            --goal=*)
                GOAL="${1#*=}"
                ;;
            --mode=*)
                MODE="${1#*=}"
                ;;
            --quality=*)
                QUALITY_LEVEL="${1#*=}"
                ;;
            --vendor=*)
                VENDOR="${1#*=}"
                ;;
            --vars=*)
                IFS=',' read -ra VARS_ARRAY <<< "${1#*=}"
                VARS=("${VARS_ARRAY[@]}")
                ;;
            --output=*)
                OUTPUT_FILE="${1#*=}"
                ;;
            # Template-specific variables
            --bug-description=*)
                VARS+=("bug_description=${1#*=}")
                ;;
            --error-symptoms=*)
                VARS+=("error_symptoms=${1#*=}")
                ;;
            --severity=*)
                VARS+=("severity=${1#*=}")
                ;;
            --primary-pattern=*)
                VARS+=("primary_pattern=${1#*=}")
                ;;
            --style-guide=*)
                VARS+=("style_guide=${1#*=}")
                ;;
            --consistency-scope=*)
                VARS+=("consistency_scope=${1#*=}")
                ;;
            --duplication-threshold=*)
                VARS+=("duplication_threshold=${1#*=}")
                ;;
            --extraction-scope=*)
                VARS+=("extraction_scope=${1#*=}")
                ;;
            --reuse-pressure=*)
                VARS+=("reuse_pressure=${1#*=}")
                ;;
            --api-version=*)
                VARS+=("api_version=${1#*=}")
                ;;
            --contract-format=*)
                VARS+=("contract_format=${1#*=}")
                ;;
            --validation-level=*)
                VARS+=("validation_level=${1#*=}")
                ;;
            --target-architecture=*)
                VARS+=("target_architecture=${1#*=}")
                ;;
            --migration-strategy=*)
                VARS+=("migration_strategy=${1#*=}")
                ;;
            --risk-tolerance=*)
                VARS+=("risk_tolerance=${1#*=}")
                ;;
            --validate)
                VALIDATE=true
                ;;
            --simplify)
                SIMPLIFY=true
                ;;
            --verbose)
                VERBOSE=true
                ;;
            --help|-h)
                show_help
                exit 0
                ;;
            *)
                log_error "Unknown option: $1"
                echo "Use --help for usage information."
                exit 1
                ;;
        esac
        shift
    done
}

# Validate inputs
validate_inputs() {
    local errors=0

    # Check template exists
    local template_path="${TEMPLATE_DIR}/${TEMPLATE}"
    if [[ ! -f "${template_path}" ]]; then
        log_error "Template not found: ${template_path}"
        errors=$((errors + 1))
    fi

    # Check required parameters
    if [[ -z "${ROUTE}" ]]; then
        log_error "Route parameter is required (--route=...)"
        errors=$((errors + 1))
    fi

    if [[ -z "${GOAL}" ]]; then
        log_error "Goal parameter is required (--goal=...)"
        errors=$((errors + 1))
    fi

    # Validate mode
    if [[ ! "${MODE}" =~ ^(prompt-only|implementation|validation)$ ]]; then
        log_error "Invalid mode: ${MODE}. Must be: prompt-only|implementation|validation"
        errors=$((errors + 1))
    fi

    # Validate quality level
    if [[ ! "${QUALITY_LEVEL}" =~ ^(development|staging|production)$ ]]; then
        log_error "Invalid quality level: ${QUALITY_LEVEL}. Must be: development|staging|production"
        errors=$((errors + 1))
    fi

    # Validate vendor
    if [[ ! "${VENDOR}" =~ ^(claude|chatgpt|openrouter|ollama|auto)$ ]]; then
        log_error "Invalid vendor: ${VENDOR}. Must be: claude|chatgpt|openrouter|ollama|auto"
        errors=$((errors + 1))
    fi

    # Template-specific validation
    if [[ "${TEMPLATE}" == "architecture-refactor.prompt.md" ]]; then
        local has_target_arch=false
        for var in "${VARS[@]}"; do
            if [[ "${var}" == target_architecture=* ]]; then
                has_target_arch=true
                break
            fi
        done
        if [[ "${has_target_arch}" == "false" ]]; then
            log_error "Architecture refactor template requires --target-architecture parameter"
            errors=$((errors + 1))
        fi
    fi

    if [[ ${errors} -gt 0 ]]; then
        exit 1
    fi
}

# Generate metadata header
generate_metadata() {
    local template_name="$(basename "${TEMPLATE}" .prompt.md)"
    local timestamp="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"

    cat << EOF
<!--
AIAD Prompt Template Metadata
Generated: ${timestamp}
Template: ${template_name}
Version: 1.0.0
Vendor: ${VENDOR}
Quality Level: ${QUALITY_LEVEL}
Mode: ${MODE}

Variables:
  route: "${ROUTE}"
  goal: "${GOAL}"
  mode: "${MODE}"
  quality_level: "${QUALITY_LEVEL}"
EOF

    # Add custom variables
    for var in "${VARS[@]}"; do
        echo "  ${var}"
    done

    cat << EOF

Template Path: ${TEMPLATE_DIR}/${TEMPLATE}
Compliance: CZE, NMND, ZERO, DOCS pillars
-->

EOF
}

# Variable substitution function
substitute_variables() {
    local content="$1"

    # Core variables
    content="${content//\{\{route\}\}/${ROUTE}}"
    content="${content//\{\{goal\}\}/${GOAL}}"
    content="${content//\{\{mode\}\}/${MODE}}"
    content="${content//\{\{quality_level\}\}/${QUALITY_LEVEL}}"

    # Default substitutions
    content="${content//\{\{source_path | default: \"repository root\"\}\}/$(pwd)}"
    content="${content//\{\{platform_name | default: \"Phoenix application\"\}\}/Prismatic Platform Phoenix Application}"

    # Custom variables
    for var in "${VARS[@]}"; do
        local key="${var%%=*}"
        local value="${var#*=}"
        content="${content//\{\{${key}\}\}/${value}}"
    done

    # Handle default patterns for unsubstituted variables
    # {{variable | default: "value"}} -> "value" if variable not set
    content=$(echo "${content}" | sed -E 's/\{\{[^}]*\| default: "([^"]*)"\}\}/\1/g')

    echo "${content}"
}

# Vendor-specific optimizations
apply_vendor_optimizations() {
    local content="$1"

    case "${VENDOR}" in
        "claude")
            # Claude optimization: rich context awareness
            content="${content//You are performing/You are Claude, performing}"
            content="${content//## Enhanced/## Deep Analysis with}"
            ;;
        "chatgpt")
            # ChatGPT optimization: step-by-step clarity
            content="${content//### Phase/### Step}"
            content="${content//Systematically/Step by step, systematically}"
            ;;
        "openrouter")
            # OpenRouter optimization: model-agnostic
            content="${content//You are performing/You are an AI assistant performing}"
            ;;
        "ollama")
            # Ollama optimization: simplified for local models
            if [[ "${SIMPLIFY}" == "true" ]]; then
                # Remove complex sections and simplify language
                content=$(echo "${content}" | sed '/### Phase 3:/,$d')
                content="${content//comprehensive/thorough}"
                content="${content//systematically/carefully}"
            fi
            ;;
    esac

    echo "${content}"
}

# Quality scoring
calculate_quality_score() {
    local content="$1"
    local template_name="$(basename "${TEMPLATE}" .prompt.md)"

    # Simple heuristics for quality scoring
    local word_count=$(echo "${content}" | wc -w)
    local section_count=$(echo "${content}" | grep -c "^##" || true)
    local checklist_count=$(echo "${content}" | grep -c "^- \\[" || true)

    # Base scores by template complexity
    local base_score
    case "${template_name}" in
        "route-align") base_score=85 ;;
        "bug-fix") base_score=82 ;;
        "consistency") base_score=87 ;;
        "component-extract") base_score=80 ;;
        "contract-unify") base_score=83 ;;
        "architecture-refactor") base_score=78 ;;
        *) base_score=80 ;;
    esac

    # Adjust based on content characteristics
    if [[ ${word_count} -gt 2500 ]]; then
        base_score=$((base_score + 5))
    elif [[ ${word_count} -lt 1500 ]]; then
        base_score=$((base_score - 5))
    fi

    if [[ ${section_count} -gt 8 ]]; then
        base_score=$((base_score + 3))
    fi

    if [[ ${checklist_count} -gt 5 ]]; then
        base_score=$((base_score + 2))
    fi

    # Cap at 100
    if [[ ${base_score} -gt 100 ]]; then
        base_score=100
    fi

    echo "${base_score}"
}

# Main rendering function
render_template() {
    local template_path="${TEMPLATE_DIR}/${TEMPLATE}"

    log_info "Loading template: ${template_path}"

    # Read template content
    local content
    content=$(cat "${template_path}")

    log_info "Applying variable substitutions"
    content=$(substitute_variables "${content}")

    log_info "Applying vendor optimizations for: ${VENDOR}"
    content=$(apply_vendor_optimizations "${content}")

    # Generate output
    local output=""

    # Add metadata header
    output+=$(generate_metadata)

    # Add quality scoring if verbose
    if [[ "${VERBOSE}" == "true" ]]; then
        local quality_score
        quality_score=$(calculate_quality_score "${content}")
        output+="<!-- Quality Score: ${quality_score}/100 -->"$'\n'$'\n'
    fi

    # Add processed content
    output+="${content}"

    echo "${output}"
}

# Main execution
main() {
    parse_args "$@"
    validate_inputs

    log_info "AIAD Prompt Template Renderer v1.0.0"
    log_info "Template: ${TEMPLATE}"
    log_info "Route: ${ROUTE}"
    log_info "Goal: ${GOAL}"
    log_info "Vendor: ${VENDOR}"
    log_info "Quality: ${QUALITY_LEVEL}"

    if [[ "${VALIDATE}" == "true" ]]; then
        log_info "Validation mode - checking template and variables only"
        log_success "Template validation passed"
        exit 0
    fi

    # Render template
    local output
    output=$(render_template)

    # Write output
    if [[ -n "${OUTPUT_FILE}" ]]; then
        echo "${output}" > "${OUTPUT_FILE}"
        log_success "Prompt written to: ${OUTPUT_FILE}"
    else
        echo "${output}"
    fi

    log_success "Template rendering completed"
}

# Execute main function with all arguments
main "$@"