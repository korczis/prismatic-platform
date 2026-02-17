# Hawkeye API Testing Documentation

## Overview

This document provides comprehensive testing instructions for all Hawkeye backend endpoints using
curl commands, Postman, and automated testing scripts. Everything is testable without UI access.

## Table of Contents

1. [Setup](#setup)
1. [Authentication](#authentication)
1. [Beacon Ingestion Testing](#beacon-ingestion-testing)
1. [IP Enrichment Testing](#ip-enrichment-testing)
1. [Health Check Testing](#health-check-testing)
1. [Rate Limiting Testing](#rate-limiting-testing)
1. [Error Scenarios](#error-scenarios)
1. [Load Testing](#load-testing)
1. [Postman Collection](#postman-collection)
1. [Automated Test Scripts](#automated-test-scripts)

## Setup

### Environment Variables

```bash
# Development
export HAWKEYE_API_URL="http://localhost:4000"
export HAWKEYE_AUTH_TOKEN="your-bearer-token-here"
export WORKSPACE_ID="workspace_123"

# Staging
export HAWKEYE_API_URL="https://staging-api.hawkeye.io"

# Production
export HAWKEYE_API_URL="https://api.hawkeye.io"
```

### Generate Test Session ID

```bash
# Generate random session ID for testing
export SESSION_ID="sess_$(openssl rand -hex 8)"
echo "Using session ID: $SESSION_ID"
```

## Authentication

### Get Bearer Token (if using authenticated endpoints)

```bash
# Login and get token (adjust endpoint as per your auth implementation)
curl -X POST "$HAWKEYE_API_URL/api/auth/login" \
  -H "Content-Type: application/json" \
  -d '{
    "email": "test@example.com",
    "password": "your-password"
  }' | jq -r '.token'

# Store the token
export HAWKEYE_AUTH_TOKEN="<token-from-above>"
```

## Beacon Ingestion Testing

### 1. Basic Pageview Event

```bash
# Send a pageview event
curl -X POST "$HAWKEYE_API_URL/api/v1/beacon" \
  -H "Content-Type: application/json" \
  -d '{
    "session_id": "'$SESSION_ID'",
    "page_url": "https://example.com/products",
    "timestamp": "'$(date -u +"%Y-%m-%dT%H:%M:%SZ")'",
    "event_type": "pageview",
    "page_title": "Products - Example Store",
    "user_agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)",
    "screen_width": 1920,
    "screen_height": 1080,
    "referrer": "https://google.com"
  }'

# Expected response:
# {"status":"ok","event_id":"evt_k3j4h5g6f7d8s9a0"}
```

### 2. Click Event with UTM Parameters

```bash
curl -X POST "$HAWKEYE_API_URL/api/v1/beacon" \
  -H "Content-Type: application/json" \
  -d '{
    "session_id": "'$SESSION_ID'",
    "page_url": "https://example.com/products/widget?utm_source=google&utm_medium=cpc&utm_campaign=summer_sale",
    "timestamp": "'$(date -u +"%Y-%m-%dT%H:%M:%SZ")'",
    "event_type": "click",
    "utm_source": "google",
    "utm_medium": "cpc",
    "utm_campaign": "summer_sale",
    "metadata": {
      "element_id": "buy-now-button",
      "element_text": "Buy Now",
      "product_id": "widget_123"
    }
  }'
```

### 3. Scroll Event

```bash
curl -X POST "$HAWKEYE_API_URL/api/v1/beacon" \
  -H "Content-Type: application/json" \
  -d '{
    "session_id": "'$SESSION_ID'",
    "page_url": "https://example.com/blog/article",
    "timestamp": "'$(date -u +"%Y-%m-%dT%H:%M:%SZ")'",
    "event_type": "scroll",
    "time_on_page_seconds": 45.2,
    "metadata": {
      "scroll_depth": 75,
      "max_scroll_depth": 85
    }
  }'
```

### 4. Test CORS Preflight

```bash
# Send OPTIONS request for CORS preflight
curl -X OPTIONS "$HAWKEYE_API_URL/api/v1/beacon" \
  -H "Origin: https://example.com" \
  -H "Access-Control-Request-Method: POST" \
  -H "Access-Control-Request-Headers: content-type" \
  -v

# Should return:
# < HTTP/1.1 204 No Content
# < Access-Control-Allow-Origin: *
# < Access-Control-Allow-Methods: POST, OPTIONS
# < Access-Control-Allow-Headers: content-type
```

### 5. Get Beacon JavaScript Library

```bash
# Download beacon.js
curl -X GET "$HAWKEYE_API_URL/api/v1/beacon.js" \
  -H "Accept: application/javascript" \
  -o beacon.js

# Verify content
head -20 beacon.js
```

### 6. Tracking Pixel Test

```bash
# Request tracking pixel
curl -X GET "$HAWKEYE_API_URL/api/v1/beacon/pixel?sid=$SESSION_ID&url=https://example.com/email-landing&ref=https://gmail.com" \
  -o pixel.gif

# Verify it's a valid GIF
file pixel.gif
# Should output: pixel.gif: GIF image data, version 89a, 1 x 1
```

### 7. Batch Events Test

```bash
# Send multiple events in rapid succession
for i in {1..10}; do
  curl -X POST "$HAWKEYE_API_URL/api/v1/beacon" \
    -H "Content-Type: application/json" \
    -d '{
      "session_id": "'$SESSION_ID'",
      "page_url": "https://example.com/page-'$i'",
      "timestamp": "'$(date -u +"%Y-%m-%dT%H:%M:%SZ")'",
      "event_type": "pageview",
      "metadata": {"sequence": '$i'}
    }' &
done
wait
```

## IP Enrichment Testing

### 1. Basic IP Enrichment Request

```bash
# Enrich Google DNS IP
curl -X POST "$HAWKEYE_API_URL/api/enrichment/ip" \
  -H "Authorization: Bearer $HAWKEYE_AUTH_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "ip_address": "8.8.8.8",
    "workspace_id": "'$WORKSPACE_ID'"
  }' | jq '.'

# Expected response with full enrichment data
```

### 2. Test Different IPs

```bash
# Test various IP addresses
IPS=("8.8.8.8" "1.1.1.1" "208.67.222.222" "156.146.56.136" "13.107.42.14")

for IP in "${IPS[@]}"; do
  echo "Testing IP: $IP"
  curl -s -X POST "$HAWKEYE_API_URL/api/enrichment/ip" \
    -H "Authorization: Bearer $HAWKEYE_AUTH_TOKEN" \
    -H "Content-Type: application/json" \
    -d '{
      "ip_address": "'$IP'",
      "workspace_id": "'$WORKSPACE_ID'"
    }' | jq '.data | {ip, city, country, org}'
  echo "---"
done
```

### 3. Check Usage Statistics

```bash
curl -X GET "$HAWKEYE_API_URL/api/enrichment/usage?workspace_id=$WORKSPACE_ID" \
  -H "Authorization: Bearer $HAWKEYE_AUTH_TOKEN" | jq '.'

# Shows current month usage vs limits
```

### 4. Pre-check Entitlements

```bash
# Check if IP enrichment is allowed before making request
curl -X GET "$HAWKEYE_API_URL/api/enrichment/entitlements?workspace_id=$WORKSPACE_ID&enrichment_type=ip_info" \
  -H "Authorization: Bearer $HAWKEYE_AUTH_TOKEN" | jq '.'

# Returns allowed/denied status with usage details
```

## Health Check Testing

### 1. Basic Health Check

```bash
curl -X GET "$HAWKEYE_API_URL/health.json" | jq '.'

# Expected healthy response:
# {
#   "status": "ok",
#   "checked_at": "2025-12-28T10:30:00Z",
#   "components": [...]
# }
```

### 2. Monitor Health Status

```bash
# Check health every 5 seconds
while true; do
  STATUS=$(curl -s "$HAWKEYE_API_URL/health.json" | jq -r '.status')
  TIMESTAMP=$(date +"%Y-%m-%d %H:%M:%S")
  echo "[$TIMESTAMP] Health Status: $STATUS"

  if [ "$STATUS" != "ok" ]; then
    echo "WARNING: System not healthy!"
    curl -s "$HAWKEYE_API_URL/health.json" | jq '.components[] | select(.status != "ok")'
  fi

  sleep 5
done
```

### 3. Component-Specific Health

```bash
# Extract specific component health
curl -s "$HAWKEYE_API_URL/health.json" | jq '.components[] | select(.name == "database")'
curl -s "$HAWKEYE_API_URL/health.json" | jq '.components[] | select(.name == "broadway_pipeline")'
curl -s "$HAWKEYE_API_URL/health.json" | jq '.components[] | select(.name == "enrichment_api")'
```

## Rate Limiting Testing

### 1. Test Rate Limits on Beacon Endpoint

```bash
# Send 100 requests rapidly to test rate limiting
for i in {1..100}; do
  echo -n "$i: "
  curl -s -o /dev/null -w "%{http_code}\n" -X POST "$HAWKEYE_API_URL/api/v1/beacon" \
    -H "Content-Type: application/json" \
    -d '{
      "session_id": "sess_test_'$i'",
      "page_url": "https://example.com/test",
      "timestamp": "'$(date -u +"%Y-%m-%dT%H:%M:%SZ")'"
    }' &
done
wait

# Should see 429 status codes after rate limit exceeded
```

### 2. Test Enrichment API Rate Limits

```bash
# Test authenticated endpoint rate limiting
for i in {1..50}; do
  STATUS=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$HAWKEYE_API_URL/api/enrichment/ip" \
    -H "Authorization: Bearer $HAWKEYE_AUTH_TOKEN" \
    -H "Content-Type: application/json" \
    -d '{
      "ip_address": "8.8.8.8",
      "workspace_id": "'$WORKSPACE_ID'"
    }')

  echo "Request $i: HTTP $STATUS"

  if [ "$STATUS" = "429" ]; then
    echo "Rate limit hit at request $i"
    break
  fi
done
```

## Error Scenarios

### 1. Invalid Beacon Data

```bash
# Missing required field (session_id)
curl -X POST "$HAWKEYE_API_URL/api/v1/beacon" \
  -H "Content-Type: application/json" \
  -d '{
    "page_url": "https://example.com/test",
    "timestamp": "'$(date -u +"%Y-%m-%dT%H:%M:%SZ")'"
  }'

# Expected: 400 Bad Request with error details
```

### 2. Invalid IP Address Format

```bash
curl -X POST "$HAWKEYE_API_URL/api/enrichment/ip" \
  -H "Authorization: Bearer $HAWKEYE_AUTH_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "ip_address": "not-an-ip",
    "workspace_id": "'$WORKSPACE_ID'"
  }'

# Expected: 400 Bad Request
```

### 3. Missing Authentication

```bash
curl -X POST "$HAWKEYE_API_URL/api/enrichment/ip" \
  -H "Content-Type: application/json" \
  -d '{
    "ip_address": "8.8.8.8",
    "workspace_id": "'$WORKSPACE_ID'"
  }'

# Expected: 401 Unauthorized
```

### 4. Exceeded Usage Limit

```bash
# Simulate hitting usage limit (adjust based on your limits)
# This would need to be run after exhausting monthly quota
curl -X POST "$HAWKEYE_API_URL/api/enrichment/ip" \
  -H "Authorization: Bearer $HAWKEYE_AUTH_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "ip_address": "8.8.8.8",
    "workspace_id": "'$WORKSPACE_ID'"
  }'

# Expected: 403 Forbidden with usage limit details
```

## Load Testing

### 1. Simple Load Test with Apache Bench

```bash
# Test beacon endpoint with 1000 requests, 10 concurrent
ab -n 1000 -c 10 -p beacon_data.json -T application/json \
  "$HAWKEYE_API_URL/api/v1/beacon"

# Create beacon_data.json first:
cat > beacon_data.json << EOF
{
  "session_id": "sess_loadtest",
  "page_url": "https://example.com/test",
  "timestamp": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
}
EOF
```

### 2. Load Test with wrk

```bash
# Install wrk if not available: brew install wrk (macOS) or apt-get install wrk (Linux)

# Create wrk script
cat > beacon_load.lua << 'EOF'
wrk.method = "POST"
wrk.body   = '{"session_id":"sess_load","page_url":"https://example.com/test","timestamp":"2025-12-28T10:30:00Z"}'
wrk.headers["Content-Type"] = "application/json"
EOF

# Run 30-second load test with 10 connections, 2 threads
wrk -t2 -c10 -d30s --script=beacon_load.lua "$HAWKEYE_API_URL/api/v1/beacon"
```

### 3. Sustained Load Test

```bash
# Run sustained load for 5 minutes
START_TIME=$(date +%s)
END_TIME=$((START_TIME + 300))  # 5 minutes
REQUEST_COUNT=0

while [ $(date +%s) -lt $END_TIME ]; do
  curl -s -X POST "$HAWKEYE_API_URL/api/v1/beacon" \
    -H "Content-Type: application/json" \
    -d '{
      "session_id": "sess_sustained_'$RANDOM'",
      "page_url": "https://example.com/page",
      "timestamp": "'$(date -u +"%Y-%m-%dT%H:%M:%SZ")'"
    }' > /dev/null &

  REQUEST_COUNT=$((REQUEST_COUNT + 1))

  # Control rate - 10 requests per second
  if [ $((REQUEST_COUNT % 10)) -eq 0 ]; then
    sleep 1
    echo "Sent $REQUEST_COUNT requests..."
  fi
done

echo "Total requests sent: $REQUEST_COUNT"
```

## Postman Collection

### Import the OpenAPI Spec

1. Open Postman
1. Click "Import" → "File"
1. Select `hawkeye-openapi.yaml`
1. Postman will auto-generate all endpoints

### Environment Setup in Postman

```json
{
  "name": "Hawkeye Development",
  "values": [
    {
      "key": "base_url",
      "value": "http://localhost:4000",
      "enabled": true
    },
    {
      "key": "auth_token",
      "value": "your-bearer-token",
      "enabled": true
    },
    {
      "key": "workspace_id",
      "value": "workspace_123",
      "enabled": true
    },
    {
      "key": "session_id",
      "value": "{{$randomUUID}}",
      "enabled": true
    }
  ]
}
```

### Pre-request Script for Dynamic Data

```javascript
// Add to collection pre-request scripts
pm.variables.set("timestamp", new Date().toISOString());
pm.variables.set("random_session", "sess_" + pm.variables.replaceIn("{{$randomUUID}}"));
pm.variables.set("random_ip",
  Math.floor(Math.random() * 255) + "." +
  Math.floor(Math.random() * 255) + "." +
  Math.floor(Math.random() * 255) + "." +
  Math.floor(Math.random() * 255)
);
```

### Test Scripts

```javascript
// Add to beacon endpoint tests
pm.test("Status code is 200", function () {
    pm.response.to.have.status(200);
});

pm.test("Response has event_id", function () {
    var jsonData = pm.response.json();
    pm.expect(jsonData).to.have.property('event_id');
    pm.expect(jsonData.event_id).to.match(/^evt_/);
});

pm.test("Response time is less than 200ms", function () {
    pm.expect(pm.response.responseTime).to.be.below(200);
});
```

## Automated Test Scripts

### 1. Comprehensive Test Suite (bash)

```bash
#!/bin/bash
# save as test_hawkeye_api.sh

set -e

echo "=== Hawkeye API Test Suite ==="

# Configuration
API_URL="${HAWKEYE_API_URL:-http://localhost:4000}"
AUTH_TOKEN="${HAWKEYE_AUTH_TOKEN:-test-token}"
WORKSPACE_ID="${WORKSPACE_ID:-workspace_123}"

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'

# Test counter
TESTS_PASSED=0
TESTS_FAILED=0

# Test function
run_test() {
    local test_name=$1
    local response
    local status

    echo -n "Testing: $test_name ... "

    # Run the test command (passed as remaining arguments)
    shift
    if response=$("$@" 2>&1); then
        echo -e "${GREEN}PASSED${NC}"
        TESTS_PASSED=$((TESTS_PASSED + 1))
    else
        echo -e "${RED}FAILED${NC}"
        echo "  Error: $response"
        TESTS_FAILED=$((TESTS_FAILED + 1))
    fi
}

# Test 1: Health Check
test_health() {
    curl -s -f "$API_URL/health.json" > /dev/null
}
run_test "Health Check" test_health

# Test 2: Beacon Ingestion
test_beacon() {
    curl -s -f -X POST "$API_URL/api/v1/beacon" \
        -H "Content-Type: application/json" \
        -d '{
            "session_id": "sess_test",
            "page_url": "https://example.com/test",
            "timestamp": "'$(date -u +"%Y-%m-%dT%H:%M:%SZ")'"
        }' > /dev/null
}
run_test "Beacon Ingestion" test_beacon

# Test 3: CORS Preflight
test_cors() {
    curl -s -f -X OPTIONS "$API_URL/api/v1/beacon" \
        -H "Origin: https://example.com" > /dev/null
}
run_test "CORS Preflight" test_cors

# Test 4: Beacon JavaScript
test_beacon_js() {
    curl -s -f "$API_URL/api/v1/beacon.js" > /dev/null
}
run_test "Beacon JavaScript" test_beacon_js

# Test 5: Tracking Pixel
test_pixel() {
    curl -s -f "$API_URL/api/v1/beacon/pixel?sid=test&url=https://test.com" > /dev/null
}
run_test "Tracking Pixel" test_pixel

# Test 6: IP Enrichment (if authenticated)
if [ -n "$AUTH_TOKEN" ]; then
    test_enrichment() {
        curl -s -f -X POST "$API_URL/api/enrichment/ip" \
            -H "Authorization: Bearer $AUTH_TOKEN" \
            -H "Content-Type: application/json" \
            -d '{
                "ip_address": "8.8.8.8",
                "workspace_id": "'$WORKSPACE_ID'"
            }' > /dev/null
    }
    run_test "IP Enrichment" test_enrichment

    test_usage() {
        curl -s -f "$API_URL/api/enrichment/usage?workspace_id=$WORKSPACE_ID" \
            -H "Authorization: Bearer $AUTH_TOKEN" > /dev/null
    }
    run_test "Usage Statistics" test_usage

    test_entitlements() {
        curl -s -f "$API_URL/api/enrichment/entitlements?workspace_id=$WORKSPACE_ID&enrichment_type=ip_info" \
            -H "Authorization: Bearer $AUTH_TOKEN" > /dev/null
    }
    run_test "Entitlements Check" test_entitlements
fi

# Summary
echo ""
echo "=== Test Summary ==="
echo -e "Passed: ${GREEN}$TESTS_PASSED${NC}"
echo -e "Failed: ${RED}$TESTS_FAILED${NC}"

if [ $TESTS_FAILED -eq 0 ]; then
    echo -e "${GREEN}All tests passed!${NC}"
    exit 0
else
    echo -e "${RED}Some tests failed!${NC}"
    exit 1
fi
```

### 2. Python Test Script

```python
#!/usr/bin/env python3
# save as test_hawkeye.py

import requests
import json
import time
import sys
from datetime import datetime
import os

# Configuration
API_URL = os.getenv('HAWKEYE_API_URL', 'http://localhost:4000')
AUTH_TOKEN = os.getenv('HAWKEYE_AUTH_TOKEN', '')
WORKSPACE_ID = os.getenv('WORKSPACE_ID', 'workspace_123')

class HawkeyeAPITester:
    def __init__(self):
        self.session = requests.Session()
        self.tests_passed = 0
        self.tests_failed = 0

    def test_health_check(self):
        """Test health endpoint"""
        try:
            response = self.session.get(f"{API_URL}/health.json")
            response.raise_for_status()
            data = response.json()
            assert data['status'] in ['ok', 'degraded', 'down']
            print("✓ Health check passed")
            self.tests_passed += 1
        except Exception as e:
            print(f"✗ Health check failed: {e}")
            self.tests_failed += 1

    def test_beacon_ingestion(self):
        """Test beacon data ingestion"""
        try:
            payload = {
                "session_id": f"sess_test_{int(time.time())}",
                "page_url": "https://example.com/test",
                "timestamp": datetime.utcnow().isoformat() + "Z",
                "event_type": "pageview",
                "metadata": {"test": True}
            }
            response = self.session.post(
                f"{API_URL}/api/v1/beacon",
                json=payload
            )
            response.raise_for_status()
            data = response.json()
            assert data['status'] == 'ok'
            assert 'event_id' in data
            print("✓ Beacon ingestion passed")
            self.tests_passed += 1
        except Exception as e:
            print(f"✗ Beacon ingestion failed: {e}")
            self.tests_failed += 1

    def test_cors_preflight(self):
        """Test CORS preflight request"""
        try:
            response = self.session.options(
                f"{API_URL}/api/v1/beacon",
                headers={'Origin': 'https://example.com'}
            )
            assert response.status_code == 204
            assert 'access-control-allow-origin' in response.headers
            print("✓ CORS preflight passed")
            self.tests_passed += 1
        except Exception as e:
            print(f"✗ CORS preflight failed: {e}")
            self.tests_failed += 1

    def test_beacon_script(self):
        """Test beacon JavaScript delivery"""
        try:
            response = self.session.get(f"{API_URL}/api/v1/beacon.js")
            response.raise_for_status()
            assert 'application/javascript' in response.headers.get('content-type', '')
            print("✓ Beacon script passed")
            self.tests_passed += 1
        except Exception as e:
            print(f"✗ Beacon script failed: {e}")
            self.tests_failed += 1

    def test_tracking_pixel(self):
        """Test tracking pixel endpoint"""
        try:
            response = self.session.get(
                f"{API_URL}/api/v1/beacon/pixel",
                params={'sid': 'test_session', 'url': 'https://test.com'}
            )
            response.raise_for_status()
            assert response.headers.get('content-type') == 'image/gif'
            print("✓ Tracking pixel passed")
            self.tests_passed += 1
        except Exception as e:
            print(f"✗ Tracking pixel failed: {e}")
            self.tests_failed += 1

    def test_ip_enrichment(self):
        """Test IP enrichment endpoint"""
        if not AUTH_TOKEN:
            print("⚠ Skipping IP enrichment test (no auth token)")
            return

        try:
            headers = {'Authorization': f'Bearer {AUTH_TOKEN}'}
            payload = {
                "ip_address": "8.8.8.8",
                "workspace_id": WORKSPACE_ID
            }
            response = self.session.post(
                f"{API_URL}/api/enrichment/ip",
                json=payload,
                headers=headers
            )
            response.raise_for_status()
            data = response.json()
            assert 'data' in data
            assert data['data']['ip'] == "8.8.8.8"
            print("✓ IP enrichment passed")
            self.tests_passed += 1
        except Exception as e:
            print(f"✗ IP enrichment failed: {e}")
            self.tests_failed += 1

    def test_usage_stats(self):
        """Test usage statistics endpoint"""
        if not AUTH_TOKEN:
            print("⚠ Skipping usage stats test (no auth token)")
            return

        try:
            headers = {'Authorization': f'Bearer {AUTH_TOKEN}'}
            response = self.session.get(
                f"{API_URL}/api/enrichment/usage",
                params={'workspace_id': WORKSPACE_ID},
                headers=headers
            )
            response.raise_for_status()
            data = response.json()
            assert 'data' in data
            print("✓ Usage statistics passed")
            self.tests_passed += 1
        except Exception as e:
            print(f"✗ Usage statistics failed: {e}")
            self.tests_failed += 1

    def run_all_tests(self):
        """Run all tests"""
        print(f"\n=== Hawkeye API Test Suite ===")
        print(f"API URL: {API_URL}\n")

        self.test_health_check()
        self.test_beacon_ingestion()
        self.test_cors_preflight()
        self.test_beacon_script()
        self.test_tracking_pixel()
        self.test_ip_enrichment()
        self.test_usage_stats()

        print(f"\n=== Test Summary ===")
        print(f"✓ Passed: {self.tests_passed}")
        print(f"✗ Failed: {self.tests_failed}")

        if self.tests_failed == 0:
            print("\n✓ All tests passed!")
            return 0
        else:
            print(f"\n✗ {self.tests_failed} test(s) failed!")
            return 1

if __name__ == "__main__":
    tester = HawkeyeAPITester()
    sys.exit(tester.run_all_tests())
```

## Continuous Monitoring

### Health Check Monitor

```bash
#!/bin/bash
# save as monitor_hawkeye.sh

# Monitor health and alert on issues
while true; do
    RESPONSE=$(curl -s "$HAWKEYE_API_URL/health.json")
    STATUS=$(echo "$RESPONSE" | jq -r '.status')

    if [ "$STATUS" != "ok" ]; then
        echo "ALERT: System status is $STATUS"
        echo "$RESPONSE" | jq '.components[] | select(.status != "ok")'

        # Send alert (implement your alerting mechanism)
        # send_alert "Hawkeye system degraded: $STATUS"
    fi

    sleep 30
done
```

## Performance Benchmarking

### Benchmark Script

```bash
#!/bin/bash
# save as benchmark_hawkeye.sh

echo "=== Hawkeye Performance Benchmark ==="

# Beacon endpoint latency
echo -e "\n1. Beacon Endpoint Latency (10 requests):"
for i in {1..10}; do
    TIME=$(curl -s -o /dev/null -w "%{time_total}" -X POST "$HAWKEYE_API_URL/api/v1/beacon" \
        -H "Content-Type: application/json" \
        -d '{
            "session_id": "sess_bench_'$i'",
            "page_url": "https://example.com/test",
            "timestamp": "'$(date -u +"%Y-%m-%dT%H:%M:%SZ")'"
        }')
    echo "Request $i: ${TIME}s"
done

# Health check latency
echo -e "\n2. Health Check Latency (10 requests):"
for i in {1..10}; do
    TIME=$(curl -s -o /dev/null -w "%{time_total}" "$HAWKEYE_API_URL/health.json")
    echo "Request $i: ${TIME}s"
done

# Throughput test
echo -e "\n3. Throughput Test (100 concurrent requests):"
time {
    for i in {1..100}; do
        curl -s -X POST "$HAWKEYE_API_URL/api/v1/beacon" \
            -H "Content-Type: application/json" \
            -d '{
                "session_id": "sess_throughput_'$i'",
                "page_url": "https://example.com/test",
                "timestamp": "'$(date -u +"%Y-%m-%dT%H:%M:%SZ")'"
            }' > /dev/null &
    done
    wait
}
```

## Troubleshooting

### Common Issues and Solutions

1. **401 Unauthorized on enrichment endpoints**
  - Verify auth token is valid: `curl -H "Authorization: Bearer $HAWKEYE_AUTH_TOKEN" ...`
  - Check token expiration
1. **429 Rate Limit Exceeded**
  - Implement exponential backoff
  - Check rate limit headers in response
1. **403 Forbidden - Usage Limit**
  - Check usage with `/api/enrichment/usage`
  - Verify subscription status
  - Consider upgrading plan
1. **CORS Issues**
  - Verify OPTIONS request returns proper headers
  - Check Origin header is being sent
1. **Invalid Session ID**
  - Ensure session_id is at least 10 characters
  - Use consistent format: `sess_<identifier>`

## Summary

All Hawkeye backend functionality is fully exposed and testable through the OpenAPI specification.
This documentation provides:

- ✅ Complete curl examples for all endpoints
- ✅ Authentication and authorization testing
- ✅ Error scenario coverage
- ✅ Load and performance testing
- ✅ Automated test scripts in bash and Python
- ✅ Postman collection setup
- ✅ Continuous monitoring scripts

Everything can be tested without UI access, making the backend fully verifiable through automated
testing and CI/CD pipelines.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
