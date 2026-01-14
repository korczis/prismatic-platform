#!/bin/bash

# Sparkline Health Check Script
# Comprehensive health checking for production monitoring

set -euo pipefail

# Configuration
API_BASE="${API_BASE:-http://localhost:4000}"
TIMEOUT="${TIMEOUT:-5}"
VERBOSE="${VERBOSE:-false}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Health check results
TOTAL_CHECKS=0
PASSED_CHECKS=0
FAILED_CHECKS=0
WARNINGS=0

log() {
    if [ "$VERBOSE" == "true" ]; then
        echo -e "$1"
    fi
}

check_endpoint() {
    local endpoint=$1
    local expected_status=${2:-200}
    local description=$3

    TOTAL_CHECKS=$((TOTAL_CHECKS + 1))

    log "Checking: $description"

    response=$(curl -s -o /dev/null -w "%{http_code}" \
        --max-time "$TIMEOUT" \
        "$API_BASE$endpoint" || echo "000")

    if [ "$response" == "$expected_status" ]; then
        PASSED_CHECKS=$((PASSED_CHECKS + 1))
        echo -e "${GREEN}✓${NC} $description"
        return 0
    else
        FAILED_CHECKS=$((FAILED_CHECKS + 1))
        echo -e "${RED}✗${NC} $description (got $response, expected $expected_status)"
        return 1
    fi
}

check_json_health() {
    local endpoint=$1
    local description=$2

    TOTAL_CHECKS=$((TOTAL_CHECKS + 1))

    log "Checking: $description"

    response=$(curl -s --max-time "$TIMEOUT" "$API_BASE$endpoint")
    http_code=$(curl -s -o /dev/null -w "%{http_code}" --max-time "$TIMEOUT" "$API_BASE$endpoint")

    if [ "$http_code" == "200" ]; then
        # Parse JSON response
        status=$(echo "$response" | grep -o '"status":"[^"]*"' | cut -d'"' -f4 || echo "unknown")

        if [ "$status" == "healthy" ] || [ "$status" == "ok" ]; then
            PASSED_CHECKS=$((PASSED_CHECKS + 1))
            echo -e "${GREEN}✓${NC} $description"
            return 0
        else
            WARNINGS=$((WARNINGS + 1))
            echo -e "${YELLOW}⚠${NC} $description (status: $status)"
            return 1
        fi
    else
        FAILED_CHECKS=$((FAILED_CHECKS + 1))
        echo -e "${RED}✗${NC} $description (HTTP $http_code)"
        return 1
    fi
}

check_database() {
    TOTAL_CHECKS=$((TOTAL_CHECKS + 1))

    if [ -n "${DATABASE_URL:-}" ]; then
        if pg_isready -d "$DATABASE_URL" -t "$TIMEOUT" > /dev/null 2>&1; then
            PASSED_CHECKS=$((PASSED_CHECKS + 1))
            echo -e "${GREEN}✓${NC} Database connection"
            return 0
        else
            FAILED_CHECKS=$((FAILED_CHECKS + 1))
            echo -e "${RED}✗${NC} Database connection"
            return 1
        fi
    else
        log "Skipping database check (DATABASE_URL not set)"
        WARNINGS=$((WARNINGS + 1))
        echo -e "${YELLOW}⚠${NC} Database check skipped"
    fi
}

check_redis() {
    TOTAL_CHECKS=$((TOTAL_CHECKS + 1))

    if [ -n "${REDIS_URL:-}" ]; then
        if redis-cli -u "$REDIS_URL" ping > /dev/null 2>&1; then
            PASSED_CHECKS=$((PASSED_CHECKS + 1))
            echo -e "${GREEN}✓${NC} Redis connection"
            return 0
        else
            FAILED_CHECKS=$((FAILED_CHECKS + 1))
            echo -e "${RED}✗${NC} Redis connection"
            return 1
        fi
    else
        log "Skipping Redis check (REDIS_URL not set)"
        WARNINGS=$((WARNINGS + 1))
        echo -e "${YELLOW}⚠${NC} Redis check skipped"
    fi
}

check_disk_space() {
    TOTAL_CHECKS=$((TOTAL_CHECKS + 1))

    disk_usage=$(df -h / | awk 'NR==2 {print $5}' | sed 's/%//')

    if [ "$disk_usage" -lt 80 ]; then
        PASSED_CHECKS=$((PASSED_CHECKS + 1))
        echo -e "${GREEN}✓${NC} Disk space (${disk_usage}% used)"
        return 0
    elif [ "$disk_usage" -lt 90 ]; then
        WARNINGS=$((WARNINGS + 1))
        echo -e "${YELLOW}⚠${NC} Disk space warning (${disk_usage}% used)"
        return 0
    else
        FAILED_CHECKS=$((FAILED_CHECKS + 1))
        echo -e "${RED}✗${NC} Disk space critical (${disk_usage}% used)"
        return 1
    fi
}

check_memory() {
    TOTAL_CHECKS=$((TOTAL_CHECKS + 1))

    if command -v free > /dev/null 2>&1; then
        memory_usage=$(free | grep Mem | awk '{print int($3/$2 * 100)}')

        if [ "$memory_usage" -lt 80 ]; then
            PASSED_CHECKS=$((PASSED_CHECKS + 1))
            echo -e "${GREEN}✓${NC} Memory usage (${memory_usage}%)"
            return 0
        elif [ "$memory_usage" -lt 90 ]; then
            WARNINGS=$((WARNINGS + 1))
            echo -e "${YELLOW}⚠${NC} Memory usage warning (${memory_usage}%)"
            return 0
        else
            FAILED_CHECKS=$((FAILED_CHECKS + 1))
            echo -e "${RED}✗${NC} Memory usage critical (${memory_usage}%)"
            return 1
        fi
    else
        log "Skipping memory check (free command not available)"
        WARNINGS=$((WARNINGS + 1))
        echo -e "${YELLOW}⚠${NC} Memory check skipped"
    fi
}

check_api_response_time() {
    local endpoint=$1
    local max_time=${2:-1000} # milliseconds
    local description=$3

    TOTAL_CHECKS=$((TOTAL_CHECKS + 1))

    log "Checking response time: $description"

    response_time=$(curl -s -o /dev/null -w "%{time_total}" --max-time "$TIMEOUT" "$API_BASE$endpoint" || echo "999")
    response_time_ms=$(echo "$response_time * 1000" | bc | cut -d'.' -f1)

    if [ "$response_time_ms" -lt "$max_time" ]; then
        PASSED_CHECKS=$((PASSED_CHECKS + 1))
        echo -e "${GREEN}✓${NC} $description (${response_time_ms}ms)"
        return 0
    else
        FAILED_CHECKS=$((FAILED_CHECKS + 1))
        echo -e "${RED}✗${NC} $description (${response_time_ms}ms > ${max_time}ms)"
        return 1
    fi
}

# Main health checks
echo "======================================"
echo "Sparkline Health Check"
echo "API Base: $API_BASE"
echo "======================================"

# Basic health endpoints
check_endpoint "/health" 200 "Basic health endpoint"
check_json_health "/health/ready" "Readiness check"
check_endpoint "/health/live" 200 "Liveness probe"

# API endpoints
check_endpoint "/api/openapi" 200 "OpenAPI specification"
check_endpoint "/api/sparkline/versions" 200 "Version discovery"

# Response time checks
check_api_response_time "/health" 100 "Health endpoint response time"
check_api_response_time "/api/openapi" 500 "OpenAPI spec response time"

# System checks
check_database
check_redis
check_disk_space
check_memory

# Summary
echo "======================================"
echo "Health Check Summary"
echo "======================================"
echo -e "Total Checks: $TOTAL_CHECKS"
echo -e "${GREEN}Passed: $PASSED_CHECKS${NC}"
echo -e "${YELLOW}Warnings: $WARNINGS${NC}"
echo -e "${RED}Failed: $FAILED_CHECKS${NC}"

# Exit codes
if [ "$FAILED_CHECKS" -gt 0 ]; then
    echo -e "\n${RED}Health check FAILED${NC}"
    exit 1
elif [ "$WARNINGS" -gt 0 ]; then
    echo -e "\n${YELLOW}Health check passed with warnings${NC}"
    exit 0
else
    echo -e "\n${GREEN}Health check PASSED${NC}"
    exit 0
fi