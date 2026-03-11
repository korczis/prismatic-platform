#!/bin/bash
# =============================================================================
# Infrastructure as Code Validator - Enterprise Grade
# =============================================================================
#
# MISSION: Validate infrastructure configurations and deployment readiness
# with comprehensive checks for Terraform, Docker, and Kubernetes manifests.
#
# AUTHORITY: SUPREME COMMAND | NO MERCY, NO DOUBTS | NO WAY BACK
#
# Usage: ./infrastructure-validator.sh [mode] [scope]
# Modes: validate, plan, apply, destroy, drift-detect
# Scopes: all, terraform, docker, kubernetes, security
#
# =============================================================================

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
INFRA_DIR="${PROJECT_ROOT}/terraform"
DOCKER_DIR="${PROJECT_ROOT}"
K8S_DIR="${PROJECT_ROOT}/k8s"
REPORTS_DIR="${PROJECT_ROOT}/.aiad/infrastructure-validation"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

log() {
    echo -e "${CYAN}[$(date +'%H:%M:%S')]${NC} $*"
}

error() {
    echo -e "${RED}❌ ERROR:${NC} $*" >&2
}

warning() {
    echo -e "${YELLOW}⚠️ WARNING:${NC} $*"
}

success() {
    echo -e "${GREEN}✅ SUCCESS:${NC} $*"
}

info() {
    echo -e "${BLUE}ℹ️ INFO:${NC} $*"
}

critical() {
    echo -e "${PURPLE}🚨 CRITICAL:${NC} $*"
}

# =============================================================================
# Setup and Initialization
# =============================================================================

setup_validation_environment() {
    log "Setting up infrastructure validation environment..."

    # Create reports directory
    mkdir -p "$REPORTS_DIR"

    # Initialize validation report
    cat > "$REPORTS_DIR/validation_report.json" <<EOF
{
    "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "pipeline_id": "${CI_PIPELINE_ID:-local}",
    "commit_sha": "${CI_COMMIT_SHA:-$(git rev-parse HEAD 2>/dev/null || echo 'unknown')}",
    "validation_results": {
        "terraform": {},
        "docker": {},
        "kubernetes": {},
        "security": {}
    },
    "overall_status": "unknown",
    "deployment_ready": false
}
EOF

    # Ensure we're in the project root
    cd "$PROJECT_ROOT"

    success "Validation environment initialized"
}

# =============================================================================
# Terraform Infrastructure Validation
# =============================================================================

validate_terraform() {
    log "🏗️ Validating Terraform infrastructure configuration..."

    local terraform_report="$REPORTS_DIR/terraform_validation.json"
    local validation_errors=0

    # Initialize Terraform report
    cat > "$terraform_report" <<EOF
{
    "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "validation": {
        "syntax": {"status": "unknown", "errors": []},
        "format": {"status": "unknown", "errors": []},
        "security": {"status": "unknown", "errors": []},
        "plan": {"status": "unknown", "errors": []}
    },
    "summary": {
        "total_errors": 0,
        "blocking": false,
        "deployment_ready": false
    }
}
EOF

    if [[ ! -d "$INFRA_DIR" ]]; then
        warning "Terraform directory not found: $INFRA_DIR"
        jq '.validation.syntax = {"status": "skipped", "message": "No Terraform configuration found"}' \
           "$terraform_report" > "$terraform_report.tmp" && mv "$terraform_report.tmp" "$terraform_report"
        return 0
    fi

    cd "$INFRA_DIR"

    # Check if terraform is available
    if ! command -v terraform >/dev/null 2>&1; then
        error "Terraform is not installed or not in PATH"
        return 1
    fi

    # Terraform format validation
    info "Validating Terraform formatting..."
    if terraform fmt -check -recursive -diff 2>&1 | tee "$REPORTS_DIR/terraform_fmt.log"; then
        success "Terraform formatting: PASSED"
        jq '.validation.format = {"status": "passed", "errors": []}' \
           "$terraform_report" > "$terraform_report.tmp" && mv "$terraform_report.tmp" "$terraform_report"
    else
        error "Terraform formatting: FAILED"
        ((validation_errors++))

        # Extract formatting errors
        local fmt_errors
        fmt_errors=$(cat "$REPORTS_DIR/terraform_fmt.log" | jq -R . | jq -s .)
        jq --argjson errors "$fmt_errors" '.validation.format = {"status": "failed", "errors": $errors}' \
           "$terraform_report" > "$terraform_report.tmp" && mv "$terraform_report.tmp" "$terraform_report"
    fi

    # Terraform initialization
    info "Initializing Terraform..."
    if terraform init -backend=false -no-color 2>&1 | tee "$REPORTS_DIR/terraform_init.log"; then
        success "Terraform initialization: PASSED"
    else
        error "Terraform initialization: FAILED"
        ((validation_errors++))
        return 1
    fi

    # Terraform syntax validation
    info "Validating Terraform syntax..."
    if terraform validate -no-color 2>&1 | tee "$REPORTS_DIR/terraform_validate.log"; then
        success "Terraform syntax validation: PASSED"
        jq '.validation.syntax = {"status": "passed", "errors": []}' \
           "$terraform_report" > "$terraform_report.tmp" && mv "$terraform_report.tmp" "$terraform_report"
    else
        error "Terraform syntax validation: FAILED"
        ((validation_errors++))

        local validate_errors
        validate_errors=$(cat "$REPORTS_DIR/terraform_validate.log" | jq -R . | jq -s .)
        jq --argjson errors "$validate_errors" '.validation.syntax = {"status": "failed", "errors": $errors}' \
           "$terraform_report" > "$terraform_report.tmp" && mv "$terraform_report.tmp" "$terraform_report"
    fi

    # Terraform security validation (if tfsec is available)
    if command -v tfsec >/dev/null 2>&1; then
        info "Running Terraform security analysis..."
        if tfsec --format json --out "$REPORTS_DIR/tfsec_results.json" . 2>&1; then
            local security_issues
            security_issues=$(jq '.results | length' "$REPORTS_DIR/tfsec_results.json" 2>/dev/null || echo "0")

            if [ "$security_issues" -eq 0 ]; then
                success "Terraform security analysis: PASSED"
                jq '.validation.security = {"status": "passed", "issues": 0}' \
                   "$terraform_report" > "$terraform_report.tmp" && mv "$terraform_report.tmp" "$terraform_report"
            else
                warning "Terraform security analysis: $security_issues issues found"
                jq --argjson issues "$security_issues" '.validation.security = {"status": "warning", "issues": $issues}' \
                   "$terraform_report" > "$terraform_report.tmp" && mv "$terraform_report.tmp" "$terraform_report"
            fi
        else
            warning "Terraform security analysis failed to run"
            jq '.validation.security = {"status": "error", "message": "tfsec failed to run"}' \
               "$terraform_report" > "$terraform_report.tmp" && mv "$terraform_report.tmp" "$terraform_report"
        fi
    else
        info "tfsec not available, skipping Terraform security analysis"
        jq '.validation.security = {"status": "skipped", "message": "tfsec not available"}' \
           "$terraform_report" > "$terraform_report.tmp" && mv "$terraform_report.tmp" "$terraform_report"
    fi

    # Terraform plan validation (if not in CI or if explicitly requested)
    if [[ "${TERRAFORM_PLAN_VALIDATION:-false}" == "true" ]]; then
        info "Generating Terraform plan..."
        if terraform plan -out=tfplan -no-color 2>&1 | tee "$REPORTS_DIR/terraform_plan.log"; then
            success "Terraform plan generation: PASSED"

            # Analyze plan for changes
            if terraform show -json tfplan > "$REPORTS_DIR/terraform_plan.json" 2>/dev/null; then
                local resource_changes
                resource_changes=$(jq '.resource_changes | length' "$REPORTS_DIR/terraform_plan.json" 2>/dev/null || echo "0")
                info "Terraform plan: $resource_changes resource changes detected"

                jq --argjson changes "$resource_changes" '.validation.plan = {"status": "passed", "resource_changes": $changes}' \
                   "$terraform_report" > "$terraform_report.tmp" && mv "$terraform_report.tmp" "$terraform_report"
            fi

            # Cleanup plan file
            rm -f tfplan
        else
            error "Terraform plan generation: FAILED"
            ((validation_errors++))

            local plan_errors
            plan_errors=$(cat "$REPORTS_DIR/terraform_plan.log" | jq -R . | jq -s .)
            jq --argjson errors "$plan_errors" '.validation.plan = {"status": "failed", "errors": $errors}' \
               "$terraform_report" > "$terraform_report.tmp" && mv "$terraform_report.tmp" "$terraform_report"
        fi
    else
        info "Terraform plan validation skipped (set TERRAFORM_PLAN_VALIDATION=true to enable)"
        jq '.validation.plan = {"status": "skipped", "message": "Plan validation not requested"}' \
           "$terraform_report" > "$terraform_report.tmp" && mv "$terraform_report.tmp" "$terraform_report"
    fi

    # Update summary
    local deployment_ready
    deployment_ready=$([ $validation_errors -eq 0 ] && echo "true" || echo "false")

    jq --argjson errors "$validation_errors" --argjson ready "$deployment_ready" \
       '.summary = {
           "total_errors": $errors,
           "blocking": ($errors > 0),
           "deployment_ready": $ready
       }' "$terraform_report" > "$terraform_report.tmp" && mv "$terraform_report.tmp" "$terraform_report"

    # Update main validation report
    jq --slurpfile terraform "$terraform_report" '.validation_results.terraform = $terraform[0]' \
       "$REPORTS_DIR/validation_report.json" > "$REPORTS_DIR/validation_report.json.tmp" && \
       mv "$REPORTS_DIR/validation_report.json.tmp" "$REPORTS_DIR/validation_report.json"

    cd "$PROJECT_ROOT"

    if [ $validation_errors -eq 0 ]; then
        success "Terraform validation: PASSED"
        return 0
    else
        error "Terraform validation: FAILED ($validation_errors errors)"
        return 1
    fi
}

# =============================================================================
# Docker Configuration Validation
# =============================================================================

validate_docker() {
    log "🐳 Validating Docker configuration..."

    local docker_report="$REPORTS_DIR/docker_validation.json"
    local validation_errors=0

    # Initialize Docker report
    cat > "$docker_report" <<EOF
{
    "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "validation": {
        "dockerfile_syntax": {"status": "unknown", "errors": []},
        "compose_syntax": {"status": "unknown", "errors": []},
        "security": {"status": "unknown", "errors": []},
        "build_test": {"status": "unknown", "errors": []}
    },
    "summary": {
        "total_errors": 0,
        "blocking": false,
        "deployment_ready": false
    }
}
EOF

    # Find Dockerfiles
    local dockerfiles
    dockerfiles=$(find "$PROJECT_ROOT" -name "Dockerfile*" -type f | head -10)

    if [[ -z "$dockerfiles" ]]; then
        warning "No Dockerfiles found"
        jq '.validation.dockerfile_syntax = {"status": "skipped", "message": "No Dockerfiles found"}' \
           "$docker_report" > "$docker_report.tmp" && mv "$docker_report.tmp" "$docker_report"
    else
        info "Found Dockerfiles: $(echo "$dockerfiles" | wc -l)"

        # Validate Dockerfile syntax (using hadolint if available)
        if command -v hadolint >/dev/null 2>&1; then
            info "Running Dockerfile linting..."
            local hadolint_errors=0

            while IFS= read -r dockerfile; do
                info "Linting: $dockerfile"
                if hadolint "$dockerfile" 2>&1 | tee -a "$REPORTS_DIR/hadolint.log"; then
                    success "Dockerfile lint: $dockerfile PASSED"
                else
                    error "Dockerfile lint: $dockerfile FAILED"
                    ((hadolint_errors++))
                fi
            done <<< "$dockerfiles"

            if [ $hadolint_errors -eq 0 ]; then
                jq '.validation.dockerfile_syntax = {"status": "passed", "errors": []}' \
                   "$docker_report" > "$docker_report.tmp" && mv "$docker_report.tmp" "$docker_report"
            else
                ((validation_errors++))
                local lint_errors
                lint_errors=$(cat "$REPORTS_DIR/hadolint.log" | jq -R . | jq -s .)
                jq --argjson errors "$lint_errors" '.validation.dockerfile_syntax = {"status": "failed", "errors": $errors}' \
                   "$docker_report" > "$docker_report.tmp" && mv "$docker_report.tmp" "$docker_report"
            fi
        else
            info "hadolint not available, skipping Dockerfile linting"
            jq '.validation.dockerfile_syntax = {"status": "skipped", "message": "hadolint not available"}' \
               "$docker_report" > "$docker_report.tmp" && mv "$docker_report.tmp" "$docker_report"
        fi

        # Basic Dockerfile security checks
        info "Running basic Dockerfile security checks..."
        local security_issues=0

        while IFS= read -r dockerfile; do
            # Check for running as root
            if grep -q "USER root" "$dockerfile" || ! grep -q "USER " "$dockerfile"; then
                warning "Security issue in $dockerfile: Container may run as root"
                ((security_issues++))
            fi

            # Check for COPY without specific ownership
            if grep -q "COPY.*--chown" "$dockerfile"; then
                info "Good practice: $dockerfile uses --chown with COPY"
            else
                warning "Security suggestion for $dockerfile: Consider using --chown with COPY"
            fi

            # Check for latest tag usage
            if grep -q "FROM.*:latest" "$dockerfile"; then
                warning "Security issue in $dockerfile: Using :latest tag is not recommended"
                ((security_issues++))
            fi
        done <<< "$dockerfiles"

        if [ $security_issues -eq 0 ]; then
            success "Dockerfile security check: PASSED"
            jq '.validation.security = {"status": "passed", "issues": 0}' \
               "$docker_report" > "$docker_report.tmp" && mv "$docker_report.tmp" "$docker_report"
        else
            warning "Dockerfile security check: $security_issues issues found"
            jq --argjson issues "$security_issues" '.validation.security = {"status": "warning", "issues": $issues}' \
               "$docker_report" > "$docker_report.tmp" && mv "$docker_report.tmp" "$docker_report"
        fi
    fi

    # Docker Compose validation
    local compose_files
    compose_files=$(find "$PROJECT_ROOT" -name "docker-compose*.yml" -type f | head -5)

    if [[ -n "$compose_files" ]]; then
        info "Validating Docker Compose files..."

        if command -v docker-compose >/dev/null 2>&1; then
            local compose_errors=0

            while IFS= read -r compose_file; do
                info "Validating: $compose_file"
                if docker-compose -f "$compose_file" config --quiet 2>&1 | tee -a "$REPORTS_DIR/compose_validation.log"; then
                    success "Docker Compose validation: $compose_file PASSED"
                else
                    error "Docker Compose validation: $compose_file FAILED"
                    ((compose_errors++))
                fi
            done <<< "$compose_files"

            if [ $compose_errors -eq 0 ]; then
                jq '.validation.compose_syntax = {"status": "passed", "errors": []}' \
                   "$docker_report" > "$docker_report.tmp" && mv "$docker_report.tmp" "$docker_report"
            else
                ((validation_errors++))
                local compose_errors_json
                compose_errors_json=$(cat "$REPORTS_DIR/compose_validation.log" | jq -R . | jq -s .)
                jq --argjson errors "$compose_errors_json" '.validation.compose_syntax = {"status": "failed", "errors": $errors}' \
                   "$docker_report" > "$docker_report.tmp" && mv "$docker_report.tmp" "$docker_report"
            fi
        else
            warning "docker-compose not available, skipping validation"
            jq '.validation.compose_syntax = {"status": "skipped", "message": "docker-compose not available"}' \
               "$docker_report" > "$docker_report.tmp" && mv "$docker_report.tmp" "$docker_report"
        fi
    else
        info "No Docker Compose files found"
        jq '.validation.compose_syntax = {"status": "skipped", "message": "No Docker Compose files found"}' \
           "$docker_report" > "$docker_report.tmp" && mv "$docker_report.tmp" "$docker_report"
    fi

    # Update summary
    local deployment_ready
    deployment_ready=$([ $validation_errors -eq 0 ] && echo "true" || echo "false")

    jq --argjson errors "$validation_errors" --argjson ready "$deployment_ready" \
       '.summary = {
           "total_errors": $errors,
           "blocking": ($errors > 0),
           "deployment_ready": $ready
       }' "$docker_report" > "$docker_report.tmp" && mv "$docker_report.tmp" "$docker_report"

    # Update main validation report
    jq --slurpfile docker "$docker_report" '.validation_results.docker = $docker[0]' \
       "$REPORTS_DIR/validation_report.json" > "$REPORTS_DIR/validation_report.json.tmp" && \
       mv "$REPORTS_DIR/validation_report.json.tmp" "$REPORTS_DIR/validation_report.json"

    if [ $validation_errors -eq 0 ]; then
        success "Docker validation: PASSED"
        return 0
    else
        error "Docker validation: FAILED ($validation_errors errors)"
        return 1
    fi
}

# =============================================================================
# Kubernetes Manifest Validation
# =============================================================================

validate_kubernetes() {
    log "☸️ Validating Kubernetes configurations..."

    local k8s_report="$REPORTS_DIR/kubernetes_validation.json"
    local validation_errors=0

    # Initialize Kubernetes report
    cat > "$k8s_report" <<EOF
{
    "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "validation": {
        "manifest_syntax": {"status": "unknown", "errors": []},
        "security": {"status": "unknown", "errors": []},
        "best_practices": {"status": "unknown", "errors": []}
    },
    "summary": {
        "total_errors": 0,
        "blocking": false,
        "deployment_ready": false
    }
}
EOF

    # Look for Kubernetes manifests
    local k8s_manifests
    if [[ -d "$K8S_DIR" ]]; then
        k8s_manifests=$(find "$K8S_DIR" -name "*.yaml" -o -name "*.yml" | head -20)
    else
        k8s_manifests=$(find "$PROJECT_ROOT" -path "*/k8s/*" -name "*.yaml" -o -path "*/k8s/*" -name "*.yml" 2>/dev/null | head -20)
    fi

    if [[ -z "$k8s_manifests" ]]; then
        info "No Kubernetes manifests found"
        jq '.validation.manifest_syntax = {"status": "skipped", "message": "No Kubernetes manifests found"}' \
           "$k8s_report" > "$k8s_report.tmp" && mv "$k8s_report.tmp" "$k8s_report"
    else
        info "Found Kubernetes manifests: $(echo "$k8s_manifests" | wc -l)"

        # Validate manifest syntax using kubectl
        if command -v kubectl >/dev/null 2>&1; then
            info "Validating Kubernetes manifest syntax..."
            local kubectl_errors=0

            while IFS= read -r manifest; do
                info "Validating: $manifest"
                if kubectl --dry-run=client apply -f "$manifest" 2>&1 | tee -a "$REPORTS_DIR/kubectl_validation.log"; then
                    success "Kubernetes manifest validation: $manifest PASSED"
                else
                    error "Kubernetes manifest validation: $manifest FAILED"
                    ((kubectl_errors++))
                fi
            done <<< "$k8s_manifests"

            if [ $kubectl_errors -eq 0 ]; then
                jq '.validation.manifest_syntax = {"status": "passed", "errors": []}' \
                   "$k8s_report" > "$k8s_report.tmp" && mv "$k8s_report.tmp" "$k8s_report"
            else
                ((validation_errors++))
                local kubectl_errors_json
                kubectl_errors_json=$(cat "$REPORTS_DIR/kubectl_validation.log" | jq -R . | jq -s .)
                jq --argjson errors "$kubectl_errors_json" '.validation.manifest_syntax = {"status": "failed", "errors": $errors}' \
                   "$k8s_report" > "$k8s_report.tmp" && mv "$k8s_report.tmp" "$k8s_report"
            fi

            # Basic security checks for Kubernetes manifests
            info "Running Kubernetes security checks..."
            local security_issues=0

            while IFS= read -r manifest; do
                # Check for privileged containers
                if grep -q "privileged.*true" "$manifest"; then
                    warning "Security issue in $manifest: Privileged container detected"
                    ((security_issues++))
                fi

                # Check for runAsRoot
                if grep -q "runAsUser.*0" "$manifest"; then
                    warning "Security issue in $manifest: Container running as root (UID 0)"
                    ((security_issues++))
                fi

                # Check for hostNetwork
                if grep -q "hostNetwork.*true" "$manifest"; then
                    warning "Security issue in $manifest: hostNetwork enabled"
                    ((security_issues++))
                fi

                # Check for resource limits
                if ! grep -q "limits:" "$manifest"; then
                    warning "Best practice issue in $manifest: No resource limits specified"
                fi
            done <<< "$k8s_manifests"

            if [ $security_issues -eq 0 ]; then
                success "Kubernetes security check: PASSED"
                jq '.validation.security = {"status": "passed", "issues": 0}' \
                   "$k8s_report" > "$k8s_report.tmp" && mv "$k8s_report.tmp" "$k8s_report"
            else
                warning "Kubernetes security check: $security_issues issues found"
                jq --argjson issues "$security_issues" '.validation.security = {"status": "warning", "issues": $issues}' \
                   "$k8s_report" > "$k8s_report.tmp" && mv "$k8s_report.tmp" "$k8s_report"
            fi
        else
            warning "kubectl not available, skipping Kubernetes validation"
            jq '.validation.manifest_syntax = {"status": "skipped", "message": "kubectl not available"}' \
               "$k8s_report" > "$k8s_report.tmp" && mv "$k8s_report.tmp" "$k8s_report"
        fi
    fi

    # Update summary
    local deployment_ready
    deployment_ready=$([ $validation_errors -eq 0 ] && echo "true" || echo "false")

    jq --argjson errors "$validation_errors" --argjson ready "$deployment_ready" \
       '.summary = {
           "total_errors": $errors,
           "blocking": ($errors > 0),
           "deployment_ready": $ready
       }' "$k8s_report" > "$k8s_report.tmp" && mv "$k8s_report.tmp" "$k8s_report"

    # Update main validation report
    jq --slurpfile k8s "$k8s_report" '.validation_results.kubernetes = $k8s[0]' \
       "$REPORTS_DIR/validation_report.json" > "$REPORTS_DIR/validation_report.json.tmp" && \
       mv "$REPORTS_DIR/validation_report.json.tmp" "$REPORTS_DIR/validation_report.json"

    if [ $validation_errors -eq 0 ]; then
        success "Kubernetes validation: PASSED"
        return 0
    else
        error "Kubernetes validation: FAILED ($validation_errors errors)"
        return 1
    fi
}

# =============================================================================
# Final Report Generation
# =============================================================================

generate_infrastructure_report() {
    log "📋 Generating comprehensive infrastructure validation report..."

    # Calculate overall status
    local terraform_ready docker_ready k8s_ready overall_ready
    terraform_ready=$(jq -r '.validation_results.terraform.summary.deployment_ready // false' "$REPORTS_DIR/validation_report.json")
    docker_ready=$(jq -r '.validation_results.docker.summary.deployment_ready // false' "$REPORTS_DIR/validation_report.json")
    k8s_ready=$(jq -r '.validation_results.kubernetes.summary.deployment_ready // false' "$REPORTS_DIR/validation_report.json")

    # Overall readiness requires all enabled components to be ready
    if [[ "$terraform_ready" == "true" && "$docker_ready" == "true" && "$k8s_ready" == "true" ]]; then
        overall_ready="true"
        overall_status="READY"
    else
        overall_ready="false"
        overall_status="NOT_READY"
    fi

    # Update main report with summary
    jq --arg status "$overall_status" --argjson ready "$overall_ready" \
       '. + {
           "overall_status": $status,
           "deployment_ready": $ready,
           "summary": {
               "terraform_ready": (.validation_results.terraform.summary.deployment_ready // false),
               "docker_ready": (.validation_results.docker.summary.deployment_ready // false),
               "kubernetes_ready": (.validation_results.kubernetes.summary.deployment_ready // false),
               "total_errors": (
                   (.validation_results.terraform.summary.total_errors // 0) +
                   (.validation_results.docker.summary.total_errors // 0) +
                   (.validation_results.kubernetes.summary.total_errors // 0)
               )
           }
       }' "$REPORTS_DIR/validation_report.json" > "$REPORTS_DIR/validation_report.json.tmp" && \
       mv "$REPORTS_DIR/validation_report.json.tmp" "$REPORTS_DIR/validation_report.json"

    # Generate markdown summary
    local summary_report="$REPORTS_DIR/infrastructure_summary.md"
    cat > "$summary_report" <<EOF
# Infrastructure Validation Report

**Generated**: $(date -u +%Y-%m-%dT%H:%M:%SZ)
**Pipeline**: ${CI_PIPELINE_ID:-local}
**Commit**: ${CI_COMMIT_SHA:-$(git rev-parse HEAD 2>/dev/null | head -c 8 || echo 'unknown')}

## Overall Status: **$overall_status**

### Component Validation Summary

| Component | Status | Errors | Deployment Ready |
|-----------|--------|--------|------------------|
| Terraform | $(jq -r '.validation_results.terraform.summary.blocking // false' "$REPORTS_DIR/validation_report.json" | sed 's/true/❌ FAILED/g' | sed 's/false/✅ PASSED/g') | $(jq -r '.validation_results.terraform.summary.total_errors // 0' "$REPORTS_DIR/validation_report.json") | $terraform_ready |
| Docker | $(jq -r '.validation_results.docker.summary.blocking // false' "$REPORTS_DIR/validation_report.json" | sed 's/true/❌ FAILED/g' | sed 's/false/✅ PASSED/g') | $(jq -r '.validation_results.docker.summary.total_errors // 0' "$REPORTS_DIR/validation_report.json") | $docker_ready |
| Kubernetes | $(jq -r '.validation_results.kubernetes.summary.blocking // false' "$REPORTS_DIR/validation_report.json" | sed 's/true/❌ FAILED/g' | sed 's/false/✅ PASSED/g') | $(jq -r '.validation_results.kubernetes.summary.total_errors // 0' "$REPORTS_DIR/validation_report.json") | $k8s_ready |

### Deployment Decision

EOF

    if [[ "$overall_ready" == "true" ]]; then
        echo "✅ **INFRASTRUCTURE READY** - All components validated successfully" >> "$summary_report"
        echo "" >> "$summary_report"
        echo "The infrastructure configuration is ready for deployment." >> "$summary_report"
    else
        echo "❌ **INFRASTRUCTURE NOT READY** - Issues found in infrastructure configuration" >> "$summary_report"
        echo "" >> "$summary_report"
        echo "The following issues must be resolved before deployment:" >> "$summary_report"
        echo "" >> "$summary_report"

        [[ "$terraform_ready" == "false" ]] && echo "- Terraform configuration issues" >> "$summary_report"
        [[ "$docker_ready" == "false" ]] && echo "- Docker configuration issues" >> "$summary_report"
        [[ "$k8s_ready" == "false" ]] && echo "- Kubernetes manifest issues" >> "$summary_report"
    fi

    info "Infrastructure validation report generated: $REPORTS_DIR/validation_report.json"
    info "Summary available: $summary_report"

    if [[ "$overall_ready" == "true" ]]; then
        success "🎉 Infrastructure Validation: ALL COMPONENTS READY"
        return 0
    else
        error "💥 Infrastructure Validation: DEPLOYMENT BLOCKED"
        return 1
    fi
}

# =============================================================================
# Main Execution
# =============================================================================

main() {
    local mode="${1:-validate}"
    local scope="${2:-all}"

    case "$mode" in
        "validate")
            setup_validation_environment
            case "$scope" in
                "all")
                    validate_terraform || true
                    validate_docker || true
                    validate_kubernetes || true
                    generate_infrastructure_report || return 1
                    ;;
                "terraform")
                    validate_terraform || return 1
                    ;;
                "docker")
                    validate_docker || return 1
                    ;;
                "kubernetes")
                    validate_kubernetes || return 1
                    ;;
                *)
                    error "Unknown scope: $scope"
                    return 1
                    ;;
            esac
            ;;
        "plan")
            if [[ -d "$INFRA_DIR" ]]; then
                cd "$INFRA_DIR"
                TERRAFORM_PLAN_VALIDATION=true validate_terraform || return 1
            else
                warning "No Terraform configuration found for planning"
            fi
            ;;
        *)
            error "Unknown mode: $mode"
            echo "Usage: $0 [validate|plan] [all|terraform|docker|kubernetes]"
            return 1
            ;;
    esac

    success "Infrastructure validation completed successfully"
}

# Execute main function with all arguments
main "$@"