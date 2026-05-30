#!/bin/bash
# ===================================================================
# Prismatic Platform — Comprehensive Security Scanning Suite
# ===================================================================
# Purpose: Unified interface for container, dependency, and code scanning
# Usage: ./security-scanning-suite.sh [image] [mode]
# Modes: full, trivy, grype, sbom, deps, cis, signature
# ===================================================================

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
IMAGE="${1:?Usage: $0 <image-ref> [mode]}"
MODE="${2:-full}"
SEVERITY="${TRIVY_SEVERITY:-HIGH,CRITICAL}"
REPORT_DIR="./security-reports"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

# Ensure report directory exists
mkdir -p "$REPORT_DIR"

# ===================================================================
# Helper Functions
# ===================================================================

log_header() {
    echo -e "${BLUE}=== $1 ===${NC}"
}

log_pass() {
    echo -e "${GREEN}✓ $1${NC}"
}

log_fail() {
    echo -e "${RED}✗ $1${NC}"
}

log_warn() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

check_tool() {
    if ! command -v "$1" &>/dev/null; then
        log_fail "$1 not found. Install with: $2"
        return 1
    fi
    log_pass "$1 available"
}

# ===================================================================
# SCAN 1: Trivy Container Scanning
# ===================================================================

scan_trivy() {
    log_header "Trivy Container Vulnerability Scanning"

    if ! check_tool trivy "apt install trivy"; then
        return 1
    fi

    local report="${REPORT_DIR}/trivy-${TIMESTAMP}.json"

    echo "Scanning image: $IMAGE"
    echo "Severity threshold: $SEVERITY"
    echo "Report: $report"
    echo ""

    if trivy image \
        --severity "$SEVERITY" \
        --format json \
        --output "$report" \
        --exit-code 0 \
        "$IMAGE"; then

        # Parse results
        VULN_COUNT=$(jq '.Results[].Vulnerabilities | length' "$report" 2>/dev/null | awk '{sum+=$1} END {print sum}')

        if [ "$VULN_COUNT" -gt 0 ]; then
            log_warn "Found $VULN_COUNT vulnerabilities"

            # Show summary by severity
            echo ""
            echo "Breakdown by severity:"
            jq '.Results[].Vulnerabilities | group_by(.Severity) | map({Severity: .[0].Severity, Count: length})' "$report"

            return 1
        else
            log_pass "No vulnerabilities found"
        fi
    else
        log_fail "Trivy scan failed"
        return 1
    fi
}

# ===================================================================
# SCAN 2: Grype Alternative Scanning
# ===================================================================

scan_grype() {
    log_header "Grype Vulnerability Scanning"

    if ! check_tool grype "curl -sSfL https://raw.githubusercontent.com/anchore/grype/main/install.sh | sh -s -- -b /usr/local/bin"; then
        return 1
    fi

    local report="${REPORT_DIR}/grype-${TIMESTAMP}.json"

    echo "Scanning image: $IMAGE"
    echo "Report: $report"
    echo ""

    if grype "$IMAGE" \
        -q \
        --fail-on high \
        --output json \
        --file "$report"; then
        log_pass "Grype scan passed"
    else
        log_fail "Grype scan found critical/high vulnerabilities"
        # Don't fail completely, just warn
    fi
}

# ===================================================================
# SCAN 3: SBOM Generation (Syft)
# ===================================================================

generate_sbom() {
    log_header "SBOM Generation (Software Bill of Materials)"

    if ! check_tool syft "curl -sSfL https://raw.githubusercontent.com/anchore/syft/main/install.sh | sh -s -- -b /usr/local/bin"; then
        return 1
    fi

    local report_json="${REPORT_DIR}/sbom-${TIMESTAMP}.spdx.json"
    local report_txt="${REPORT_DIR}/sbom-${TIMESTAMP}.txt"

    echo "Generating SBOM for: $IMAGE"
    echo ""

    # JSON format
    if syft "$IMAGE" -o spdx-json > "$report_json"; then
        log_pass "SBOM (JSON) generated: $report_json"

        # Count components
        COMPONENT_COUNT=$(jq '.packages | length' "$report_json")
        echo "  → Components: $COMPONENT_COUNT"
    else
        log_fail "SBOM generation failed"
        return 1
    fi

    # Text format (for human review)
    if syft "$IMAGE" -o text > "$report_txt"; then
        log_pass "SBOM (Text) generated: $report_txt"
    fi
}

# ===================================================================
# SCAN 4: Dependency Scanning (Elixir)
# ===================================================================

scan_dependencies() {
    log_header "Elixir Dependency Vulnerability Scanning"

    # Check if mix.exs exists
    if [ ! -f "mix.exs" ]; then
        log_warn "mix.exs not found in current directory"
        return 1
    fi

    local report="${REPORT_DIR}/deps-audit-${TIMESTAMP}.json"

    echo "Running mix deps.audit..."
    echo ""

    if mix deps.audit --format json > "$report"; then
        log_pass "Dependency audit passed"
    else
        log_fail "Dependency vulnerabilities found"
        jq . "$report" || cat "$report"
        return 1
    fi
}

# ===================================================================
# SCAN 5: CIS Docker Benchmark
# ===================================================================

scan_cis_docker() {
    log_header "CIS Docker Benchmark Assessment"

    if ! check_tool docker-bench-security "docker run aquasec/docker-bench-security"; then
        log_warn "docker-bench-security not installed, attempting to run..."
    fi

    local report="${REPORT_DIR}/cis-docker-${TIMESTAMP}.html"

    echo "Running CIS Docker Benchmark..."
    echo ""

    # Run benchmark (if Docker available)
    if command -v docker &>/dev/null; then
        docker run --rm --net host --pid host \
            -v /var/lib:/var/lib \
            -v /var/run/docker.sock:/var/run/docker.sock \
            -v "$(pwd):/output" \
            aquasec/docker-bench-security > "$report" 2>&1 || true

        log_pass "CIS Docker Benchmark report: $report"

        # Count PASS/FAIL/WARN
        PASS_COUNT=$(grep -c "PASS" "$report" || true)
        FAIL_COUNT=$(grep -c "FAIL" "$report" || true)
        WARN_COUNT=$(grep -c "WARN" "$report" || true)

        echo "Results:"
        echo "  PASS: $PASS_COUNT"
        echo "  FAIL: $FAIL_COUNT"
        echo "  WARN: $WARN_COUNT"
    else
        log_warn "Docker not available, skipping docker-bench-security"
    fi
}

# ===================================================================
# SCAN 6: Image Metadata Inspection
# ===================================================================

inspect_image() {
    log_header "Docker Image Metadata Inspection"

    if ! check_tool docker "apt install docker.io"; then
        return 1
    fi

    local report="${REPORT_DIR}/image-inspect-${TIMESTAMP}.json"

    echo "Inspecting image: $IMAGE"
    echo ""

    # Pull image metadata
    docker pull "$IMAGE" >/dev/null 2>&1 || true
    docker inspect "$IMAGE" > "$report"

    # Extract security-relevant fields
    echo "Image Metadata:"
    jq '.[0] | {
        Architecture,
        Author: .Config.Author // "N/A",
        User: .Config.User // "root",
        WorkingDir: .Config.WorkingDir // "/",
        Hostname: .Config.Hostname // "N/A",
        Healthcheck: .Config.Healthcheck != null,
        RootFS: .RootFS.Type
    }' "$report"

    # Check for non-root user
    USER=$(jq -r '.[0].Config.User // "root"' "$report")
    if [ "$USER" = "root" ] || [ -z "$USER" ]; then
        log_fail "Image runs as root user"
        return 1
    else
        log_pass "Image runs as non-root user: $USER"
    fi
}

# ===================================================================
# SCAN 7: Code Signing Verification
# ===================================================================

verify_signature() {
    log_header "Code Signature Verification"

    if ! check_tool cosign "curl -fsSLo cosign https://github.com/sigstore/cosign/releases/latest/download/cosign-linux-amd64 && chmod +x cosign && mv cosign /usr/local/bin/"; then
        return 1
    fi

    echo "Verifying image signature: $IMAGE"
    echo ""

    export COSIGN_EXPERIMENTAL=1

    if cosign verify "$IMAGE" \
        --certificate-identity-regexp ".*" \
        --certificate-oidc-issuer https://token.actions.githubusercontent.com; then
        log_pass "Image signature verification passed"
    else
        log_warn "Image signature verification failed (may not be signed)"
    fi
}

# ===================================================================
# COMBINED: Full Scan Mode
# ===================================================================

full_scan() {
    log_header "FULL SECURITY SCAN: $IMAGE"
    echo "Timestamp: $TIMESTAMP"
    echo "Report directory: $REPORT_DIR"
    echo ""

    FAILED=0

    # Run all scans
    scan_trivy || ((FAILED++))
    echo ""

    scan_grype || true  # Non-blocking
    echo ""

    generate_sbom || ((FAILED++))
    echo ""

    inspect_image || ((FAILED++))
    echo ""

    scan_cis_docker || true  # Non-blocking
    echo ""

    verify_signature || true  # Non-blocking
    echo ""

    if [ "$FAILED" -eq 0 ]; then
        log_pass "ALL SCANS PASSED"
        return 0
    else
        log_fail "$FAILED SCAN(S) FAILED"
        return 1
    fi
}

# ===================================================================
# GENERATE COMPLIANCE REPORT
# ===================================================================

generate_report() {
    log_header "Generating Compliance Report"

    local report_file="${REPORT_DIR}/compliance-report-${TIMESTAMP}.md"

    cat > "$report_file" <<EOF
# Prismatic Platform — Security Scan Report

**Image**: $IMAGE
**Timestamp**: $TIMESTAMP
**Severity Threshold**: $SEVERITY

## Summary

- Trivy Scan: [Result]
- Grype Scan: [Result]
- SBOM Generated: [Yes/No]
- Image Metadata: [Result]
- CIS Docker Benchmark: [Result]
- Code Signature: [Verified/Not Found]

## Detailed Findings

### Vulnerabilities

\`\`\`json
$(jq '.Results[].Vulnerabilities | map({CVE: .VulnerabilityID, Severity, Title})' "${REPORT_DIR}/trivy-${TIMESTAMP}.json" 2>/dev/null || echo "N/A")
\`\`\`

### Bill of Materials

$(jq '.packages | length' "${REPORT_DIR}/sbom-${TIMESTAMP}.spdx.json" 2>/dev/null || echo "N/A") components identified.

### Compliance Status

- CIS Docker Benchmark: [PASS/FAIL]
- OWASP Top 10: [Mitigated/Partial/Not Assessed]
- Image Metadata: [Valid]

## Recommendations

1. Address CRITICAL and HIGH severity vulnerabilities
2. Rotate secrets every 90 days
3. Keep dependencies updated
4. Sign all release artifacts
5. Monitor container registry access

## Sign-off

Report generated by security-scanning-suite.sh
For production deployment, all scans must PASS.

EOF

    log_pass "Report generated: $report_file"
}

# ===================================================================
# MAIN EXECUTION
# ===================================================================

main() {
    log_header "Prismatic Platform Security Scanning Suite"

    case "$MODE" in
        full)
            full_scan
            generate_report
            ;;
        trivy)
            scan_trivy
            ;;
        grype)
            scan_grype
            ;;
        sbom)
            generate_sbom
            ;;
        deps)
            scan_dependencies
            ;;
        cis)
            scan_cis_docker
            ;;
        inspect)
            inspect_image
            ;;
        signature)
            verify_signature
            ;;
        *)
            echo "Unknown mode: $MODE"
            echo "Available modes: full, trivy, grype, sbom, deps, cis, inspect, signature"
            exit 1
            ;;
    esac
}

main "$@"
exit $?
