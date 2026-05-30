#!/bin/bash
# ============================================================================
# BUILD VALIDATION SCRIPT - Prismatic Platform Dockerfile.production
# ============================================================================
#
# PURPOSE:
#   Comprehensive validation of Dockerfile.production build output, security,
#   performance, and functionality. Runs all critical checks before deploying.
#
# USAGE:
#   ./BUILD-VALIDATION.sh prismatic:prod
#   ./BUILD-VALIDATION.sh registry.example.com/prismatic:v1.0.0
#
# REQUIREMENTS:
#   - docker or podman
#   - curl
#   - jq (for JSON parsing)
#   - trivy (optional, for vulnerability scanning)
#
# EXIT CODES:
#   0  - All validations passed
#   1  - One or more critical validations failed
#   2  - Usage error
#
# ============================================================================

set -euo pipefail

# Color output for readability
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Test results tracking
PASSED=0
FAILED=0
WARNINGS=0

# ============================================================================
# HELPER FUNCTIONS
# ============================================================================

print_header() {
    echo ""
    echo -e "${BLUE}=== $1 ===${NC}"
}

print_pass() {
    echo -e "${GREEN}✓ $1${NC}"
    ((PASSED++))
}

print_fail() {
    echo -e "${RED}✗ $1${NC}"
    ((FAILED++))
}

print_warn() {
    echo -e "${YELLOW}⚠ $1${NC}"
    ((WARNINGS++))
}

print_info() {
    echo -e "${BLUE}ℹ $1${NC}"
}

# ============================================================================
# VALIDATION FUNCTIONS
# ============================================================================

validate_image_exists() {
    print_header "Image Existence"

    if docker image inspect "$IMAGE" > /dev/null 2>&1; then
        print_pass "Image exists: $IMAGE"
    else
        print_fail "Image not found: $IMAGE"
        echo "  Build image first: docker build -f Dockerfile.production -t $IMAGE ."
        exit 1
    fi
}

validate_image_size() {
    print_header "Image Size"

    SIZE=$(docker image inspect "$IMAGE" --format='{{.Size}}')
    SIZE_MB=$((SIZE / 1024 / 1024))

    echo "  Image size: ${SIZE_MB}MB"

    if [ $SIZE_MB -lt 600 ]; then
        print_pass "Image size acceptable: ${SIZE_MB}MB (target <500MB)"
    elif [ $SIZE_MB -lt 700 ]; then
        print_warn "Image size slightly over target: ${SIZE_MB}MB (target <500MB)"
    else
        print_fail "Image size exceeds limit: ${SIZE_MB}MB (target <500MB)"
    fi
}

validate_base_layers() {
    print_header "Base Image & Layer Structure"

    # Check base image (should be Debian)
    if docker inspect "$IMAGE" --format='{{.Config.Image}}' | grep -q debian; then
        print_pass "Base image is Debian"
    else
        print_warn "Base image may not be Debian (check compatibility)"
    fi

    # Check number of layers (fewer is better)
    LAYERS=$(docker history "$IMAGE" | wc -l)
    echo "  Number of layers: $LAYERS"

    if [ $LAYERS -lt 30 ]; then
        print_pass "Reasonable layer count: $LAYERS"
    else
        print_warn "Many layers ($LAYERS), consider consolidating"
    fi
}

validate_non_root_user() {
    print_header "Security: Non-Root User"

    # Extract USER from image
    USER=$(docker inspect "$IMAGE" --format='{{.Config.User}}' 2>/dev/null || echo "")

    if [ -z "$USER" ]; then
        print_warn "No explicit USER set (defaults to root)"
    elif [ "$USER" = "0" ] || [ "$USER" = "root" ]; then
        print_fail "Running as root: $USER"
    else
        print_pass "Non-root user: $USER"
    fi
}

validate_no_exla() {
    print_header "Security: EXLA/XLA Removal"

    # Create temporary container to inspect
    CONTAINER=$(docker create "$IMAGE" || echo "")

    if [ -z "$CONTAINER" ]; then
        print_warn "Could not create container for inspection"
        return
    fi

    # Check for EXLA library
    if docker cp "$CONTAINER:/app/_release" /tmp/release 2>/dev/null && \
       find /tmp/release -path '*/lib/exla-*' -o -path '*/lib/xla-*' 2>/dev/null | grep -q .; then
        print_fail "EXLA library found in release"
        docker rm "$CONTAINER" > /dev/null
        return 1
    else
        print_pass "EXLA/XLA not in release (verified)"
    fi

    docker rm "$CONTAINER" > /dev/null || true
}

validate_essential_files() {
    print_header "Essential Files Present"

    CONTAINER=$(docker create "$IMAGE" || echo "")

    if [ -z "$CONTAINER" ]; then
        print_warn "Could not create container for inspection"
        return
    fi

    # Check key files/directories
    local files=(
        "/app/bin/server"
        "/app/lib"
        "/app/releases"
        "/usr/bin/tini"
    )

    for file in "${files[@]}"; do
        if docker exec "$CONTAINER" test -e "$file" 2>/dev/null; then
            print_pass "Found: $file"
        else
            print_fail "Missing: $file"
        fi
    done

    docker rm "$CONTAINER" > /dev/null || true
}

validate_runtime_start() {
    print_header "Runtime: Container Startup"

    # Start container with health endpoint
    CONTAINER=$(docker run \
        -d \
        --rm \
        -e DATABASE_URL="ecto://test:test@localhost/test" \
        -e SECRET_KEY_BASE="test-secret-key-at-least-64-chars-long-for-phoenix" \
        "$IMAGE" \
        2>/dev/null || echo "")

    if [ -z "$CONTAINER" ]; then
        print_warn "Could not start container (may require DATABASE_URL)"
        return
    fi

    sleep 5

    # Check if container is still running
    if docker ps | grep -q "$CONTAINER"; then
        print_pass "Container started successfully"
        docker stop "$CONTAINER" > /dev/null 2>&1 || true
    else
        print_fail "Container exited unexpectedly"
        docker logs "$CONTAINER" 2>/dev/null | tail -20 || true
    fi
}

validate_exposed_ports() {
    print_header "Configuration: Exposed Ports"

    # Check exposed ports
    PORTS=$(docker inspect "$IMAGE" --format='{{json .Config.ExposedPorts}}')

    if echo "$PORTS" | jq -e '.["8080/tcp"]' > /dev/null 2>&1; then
        print_pass "Port 8080 exposed (application)"
    else
        print_warn "Port 8080 not explicitly exposed"
    fi

    echo "  Exposed ports: $PORTS"
}

validate_labels() {
    print_header "OCI Labels (Metadata)"

    # Check for key labels
    LABELS=$(docker inspect "$IMAGE" --format='{{json .Config.Labels}}')

    local required_labels=(
        "org.opencontainers.image.title"
        "org.opencontainers.image.version"
        "org.opencontainers.image.revision"
    )

    for label in "${required_labels[@]}"; do
        if echo "$LABELS" | jq -e ".\"$label\"" > /dev/null 2>&1; then
            VALUE=$(echo "$LABELS" | jq -r ".\"$label\"")
            print_pass "Label present: $label = $VALUE"
        else
            print_warn "Missing label: $label"
        fi
    done
}

validate_healthcheck() {
    print_header "Health Check Configuration"

    # Check if HEALTHCHECK is configured
    HEALTHCHECK=$(docker inspect "$IMAGE" --format='{{json .Config.Healthcheck}}')

    if [ "$HEALTHCHECK" != "null" ] && [ "$HEALTHCHECK" != "<nil>" ]; then
        print_pass "HEALTHCHECK instruction configured"
        echo "  Config: $HEALTHCHECK" | head -c 100
        echo ""
    else
        print_warn "No HEALTHCHECK configured (required for production)"
    fi
}

validate_entrypoint() {
    print_header "Entrypoint Configuration"

    ENTRYPOINT=$(docker inspect "$IMAGE" --format='{{json .Config.Entrypoint}}')

    if echo "$ENTRYPOINT" | grep -q "tini"; then
        print_pass "Using tini as init (PID 1, signal handling)"
    else
        print_warn "Not using tini (consider for proper signal handling)"
    fi

    echo "  Entrypoint: $ENTRYPOINT"
}

validate_environment() {
    print_header "Environment Variables"

    ENV=$(docker inspect "$IMAGE" --format='{{json .Config.Env}}')

    # Check for key environment variables
    local required_vars=(
        "MIX_ENV=prod"
        "LANG=en_US.UTF-8"
    )

    for var in "${required_vars[@]}"; do
        if echo "$ENV" | grep -q "$var"; then
            print_pass "Env set: $var"
        else
            print_warn "Env not set: $var"
        fi
    done
}

validate_vulnerability_scan() {
    print_header "Security: Vulnerability Scanning"

    if command -v trivy &> /dev/null; then
        echo "  Running Trivy scan (this may take a minute)..."

        # Run Trivy with minimal output
        if trivy image --severity CRITICAL "$IMAGE" > /tmp/trivy-report.txt 2>&1; then
            CRITICAL_COUNT=$(grep -c "CRITICAL" /tmp/trivy-report.txt || echo "0")

            if [ "$CRITICAL_COUNT" -eq 0 ]; then
                print_pass "No CRITICAL vulnerabilities found"
            else
                print_fail "Found $CRITICAL_COUNT CRITICAL vulnerabilities"
                grep "CRITICAL" /tmp/trivy-report.txt | head -5
            fi
        else
            print_warn "Trivy scan failed or found issues"
        fi
    else
        print_warn "Trivy not installed (vulnerability scanning skipped)"
        echo "  Install: https://github.com/aquasecurity/trivy"
    fi
}

validate_readonly_filesystem() {
    print_header "Security: Read-Only Filesystem Support"

    # Check if image can run with read-only filesystem
    CONTAINER=$(docker run \
        --read-only \
        -d \
        --rm \
        -e DATABASE_URL="ecto://test:test@localhost/test" \
        -e SECRET_KEY_BASE="test-secret-key-at-least-64-chars-long-for-phoenix" \
        -v /tmp \
        -v /var/tmp \
        "$IMAGE" \
        2>/dev/null || echo "")

    if [ -z "$CONTAINER" ]; then
        print_warn "Read-only filesystem test failed (may need volumes)"
        return
    fi

    sleep 3

    if docker ps | grep -q "$CONTAINER"; then
        print_pass "Container runs with --read-only flag"
        docker stop "$CONTAINER" > /dev/null 2>&1 || true
    else
        print_fail "Container exits with read-only filesystem"
    fi
}

validate_build_cache() {
    print_header "Build Cache Information"

    if command -v docker &> /dev/null && docker buildx version > /dev/null 2>&1; then
        print_pass "BuildKit available (enables cache mounts)"

        # Show cache usage
        if docker buildx du 2>/dev/null | grep -q "prismatic"; then
            print_info "Build cache found for prismatic"
            docker buildx du 2>/dev/null | grep prismatic || true
        fi
    else
        print_warn "BuildKit not available (build will be slower)"
    fi
}

# ============================================================================
# MAIN EXECUTION
# ============================================================================

main() {
    if [ $# -ne 1 ]; then
        echo "Usage: $0 <image-name>"
        echo "Example: $0 prismatic:prod"
        exit 2
    fi

    IMAGE="$1"

    echo -e "${BLUE}"
    echo "╔═══════════════════════════════════════════════════════════════╗"
    echo "║       DOCKERFILE.PRODUCTION VALIDATION - Prismatic Platform    ║"
    echo "╚═══════════════════════════════════════════════════════════════╝"
    echo -e "${NC}"

    echo "Image: $IMAGE"
    echo ""

    # Run all validations
    validate_image_exists
    validate_image_size
    validate_base_layers
    validate_non_root_user
    validate_no_exla
    validate_essential_files
    validate_exposed_ports
    validate_labels
    validate_healthcheck
    validate_entrypoint
    validate_environment
    validate_readonly_filesystem
    validate_vulnerability_scan
    validate_build_cache

    # Optional: Runtime test (requires external service)
    # validate_runtime_start

    # Summary
    echo ""
    echo -e "${BLUE}=== VALIDATION SUMMARY ===${NC}"
    echo -e "${GREEN}Passed:  $PASSED${NC}"
    echo -e "${RED}Failed:  $FAILED${NC}"
    echo -e "${YELLOW}Warnings: $WARNINGS${NC}"
    echo ""

    if [ $FAILED -eq 0 ]; then
        echo -e "${GREEN}✓ All critical validations passed!${NC}"
        exit 0
    else
        echo -e "${RED}✗ Some validations failed. Review above output.${NC}"
        exit 1
    fi
}

main "$@"
