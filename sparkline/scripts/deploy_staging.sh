#!/bin/bash
# Staging Deployment Script for Vision Processing
# Performs safety checks and gradual rollout

set -e  # Exit on error

# Color output for better readability
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}Starting Sparkline Vision Processing Staging Deployment${NC}"
echo "================================================"

# Configuration
STAGING_URL="${STAGING_URL:-https://sparkline-staging.fly.dev}"
API_KEY="${STAGING_API_KEY}"
ROLLOUT_STAGES=(0 5 25 50 100)
WAIT_TIMES=(0 30 60 120 300)  # Seconds to wait at each stage

# Check prerequisites
check_prerequisites() {
    echo -e "${YELLOW}Checking prerequisites...${NC}"

    # Check for required environment variables
    if [ -z "$API_KEY" ]; then
        echo -e "${RED}ERROR: STAGING_API_KEY environment variable not set${NC}"
        exit 1
    fi

    # Check Docker
    if ! docker --version > /dev/null 2>&1; then
        echo -e "${RED}ERROR: Docker not installed${NC}"
        exit 1
    fi

    # Check mix
    if ! mix --version > /dev/null 2>&1; then
        echo -e "${RED}ERROR: Mix not installed${NC}"
        exit 1
    fi

    echo -e "${GREEN}Prerequisites check passed${NC}"
}

# Run tests
run_tests() {
    echo -e "${YELLOW}Running test suite...${NC}"

    # Compile check
    mix compile --warnings-as-errors

    # Run tests
    mix test

    # Check Dialyzer
    mix dialyzer

    echo -e "${GREEN}All tests passed${NC}"
}

# Build Docker image
build_docker() {
    echo -e "${YELLOW}Building Docker image...${NC}"

    docker build -t sparkline:staging .

    # Verify libvips is installed
    echo "Verifying libvips installation..."
    docker run --rm sparkline:staging sh -c "vips --version"

    echo -e "${GREEN}Docker image built successfully${NC}"
}

# Deploy to staging
deploy_staging() {
    echo -e "${YELLOW}Deploying to staging environment...${NC}"

    # Tag image
    docker tag sparkline:staging registry.fly.io/sparkline-staging:latest

    # Push to registry
    docker push registry.fly.io/sparkline-staging:latest

    # Deploy using Fly
    fly deploy --app sparkline-staging --image registry.fly.io/sparkline-staging:latest

    echo -e "${GREEN}Deployment to staging complete${NC}"
}

# Health check
health_check() {
    local url=$1
    echo -e "${YELLOW}Running health check...${NC}"

    local response=$(curl -s -o /dev/null -w "%{http_code}" "$url/health")

    if [ "$response" == "200" ]; then
        echo -e "${GREEN}Health check passed${NC}"
        return 0
    else
        echo -e "${RED}Health check failed with status: $response${NC}"
        return 1
    fi
}

# Test vision API
test_vision_api() {
    local rollout=$1
    echo -e "${YELLOW}Testing vision API at $rollout% rollout...${NC}"

    # Test image analysis
    local response=$(curl -s -X POST "$STAGING_URL/api/v1/sparkline/analyze" \
        -H "Content-Type: application/json" \
        -H "Authorization: Bearer $API_KEY" \
        -d '{
            "image_url": "https://example.com/test.jpg",
            "traits": ["brand_safety", "virality"],
            "workspace_id": "test_workspace"
        }')

    if echo "$response" | grep -q "error"; then
        echo -e "${RED}Vision API test failed: $response${NC}"
        return 1
    else
        echo -e "${GREEN}Vision API test passed${NC}"
        return 0
    fi
}

# Monitor metrics
monitor_metrics() {
    local duration=$1
    echo -e "${YELLOW}Monitoring metrics for $duration seconds...${NC}"

    local end_time=$(($(date +%s) + duration))
    local error_count=0
    local request_count=0

    while [ $(date +%s) -lt $end_time ]; do
        # Get metrics from API
        local metrics=$(curl -s "$STAGING_URL/api/v1/metrics" \
            -H "Authorization: Bearer $API_KEY")

        local current_errors=$(echo "$metrics" | jq -r '.error_rate // 0')
        local current_requests=$(echo "$metrics" | jq -r '.total_requests // 0')

        echo "Metrics: Error rate: ${current_errors}%, Requests: $current_requests"

        # Check thresholds
        if (( $(echo "$current_errors > 5" | bc -l) )); then
            echo -e "${RED}Error rate too high: ${current_errors}%${NC}"
            return 1
        fi

        sleep 5
    done

    echo -e "${GREEN}Metrics monitoring passed${NC}"
    return 0
}

# Gradual rollout
gradual_rollout() {
    echo -e "${YELLOW}Starting gradual rollout...${NC}"

    for i in "${!ROLLOUT_STAGES[@]}"; do
        local rollout=${ROLLOUT_STAGES[$i]}
        local wait_time=${WAIT_TIMES[$i]}

        echo "================================================"
        echo -e "${YELLOW}Stage $((i+1)): Rolling out to $rollout%${NC}"

        # Set feature flags
        curl -X POST "$STAGING_URL/api/v1/feature_flags" \
            -H "Content-Type: application/json" \
            -H "Authorization: Bearer $API_KEY" \
            -d "{
                \"vision_processing\": {\"rollout_percentage\": $rollout},
                \"image_preflight\": {\"rollout_percentage\": $rollout}
            }"

        # Skip wait for 0% rollout
        if [ $rollout -eq 0 ]; then
            continue
        fi

        # Test at this rollout level
        if ! test_vision_api $rollout; then
            echo -e "${RED}Test failed at $rollout% rollout, rolling back...${NC}"
            rollback
            exit 1
        fi

        # Monitor for specified duration
        if ! monitor_metrics $wait_time; then
            echo -e "${RED}Metrics exceeded thresholds at $rollout% rollout, rolling back...${NC}"
            rollback
            exit 1
        fi

        echo -e "${GREEN}Stage $((i+1)) completed successfully${NC}"
    done

    echo -e "${GREEN}Gradual rollout completed successfully!${NC}"
}

# Rollback function
rollback() {
    echo -e "${RED}Initiating rollback...${NC}"

    # Disable feature flags
    curl -X POST "$STAGING_URL/api/v1/feature_flags/emergency_disable" \
        -H "Authorization: Bearer $API_KEY"

    # Wait for rollback to complete
    sleep 10

    # Verify health
    if health_check "$STAGING_URL"; then
        echo -e "${GREEN}Rollback completed successfully${NC}"
    else
        echo -e "${RED}Rollback may have issues, manual intervention required${NC}"
        exit 1
    fi
}

# Load test (optional)
load_test() {
    echo -e "${YELLOW}Running load test...${NC}"

    if ! command -v ab &> /dev/null; then
        echo "Apache Bench not installed, skipping load test"
        return 0
    fi

    # Run load test with 10 concurrent requests, 100 total
    ab -n 100 -c 10 -H "Authorization: Bearer $API_KEY" \
       "$STAGING_URL/api/v1/sparkline/analyze"

    echo -e "${GREEN}Load test completed${NC}"
}

# Main execution flow
main() {
    echo "Starting deployment at $(date)"

    # Pre-deployment checks
    check_prerequisites
    run_tests
    build_docker

    # Deploy
    deploy_staging

    # Wait for deployment to stabilize
    echo "Waiting for deployment to stabilize..."
    sleep 30

    # Post-deployment validation
    if ! health_check "$STAGING_URL"; then
        echo -e "${RED}Initial health check failed${NC}"
        exit 1
    fi

    # Gradual rollout with monitoring
    gradual_rollout

    # Optional load test
    read -p "Run load test? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        load_test
    fi

    echo "================================================"
    echo -e "${GREEN}Staging deployment completed successfully!${NC}"
    echo "Deployment finished at $(date)"

    # Summary
    echo -e "${GREEN}Summary:${NC}"
    echo "  - Docker image: sparkline:staging"
    echo "  - URL: $STAGING_URL"
    echo "  - Vision processing: 100% enabled"
    echo "  - Image preflight: 100% enabled"
    echo ""
    echo "Next steps:"
    echo "  1. Monitor staging for 24 hours"
    echo "  2. Review metrics and logs"
    echo "  3. If stable, proceed with production deployment"
}

# Trap errors and rollback
trap 'echo -e "${RED}Deployment failed!${NC}"; rollback' ERR

# Run main function
main "$@"