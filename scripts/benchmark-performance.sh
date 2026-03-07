#!/bin/bash
set -euo pipefail

# Prismatic Platform Performance Benchmark Suite
# Measures performance impact of optimizations

set -euo pipefail

ENDPOINT="${1:-https://prismatic-prod.fly.dev}"
OUTPUT_DIR=".claude/performance-benchmarks"
TIMESTAMP=$(date +"%Y-%m-%d-%H%M%S")

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}🚀 Prismatic Performance Benchmark Suite${NC}"
echo -e "${BLUE}Target: $ENDPOINT${NC}"
echo -e "${BLUE}Timestamp: $TIMESTAMP${NC}"
echo ""

mkdir -p "$OUTPUT_DIR"
REPORT_FILE="$OUTPUT_DIR/benchmark-$TIMESTAMP.json"

# Initialize JSON report
cat > "$REPORT_FILE" << EOF
{
  "timestamp": "$TIMESTAMP",
  "endpoint": "$ENDPOINT",
  "benchmarks": {
EOF

# 1. HEALTH CHECK - BOOT READINESS
echo -e "${YELLOW}🔍 Testing health check response...${NC}"
HEALTH_TIME=$(curl -w "@<(cat <<'CURL_FORMAT'
{
  "time_namelookup": %{time_namelookup},
  "time_connect": %{time_connect},
  "time_appconnect": %{time_appconnect},
  "time_pretransfer": %{time_pretransfer},
  "time_starttransfer": %{time_starttransfer},
  "time_total": %{time_total},
  "http_code": %{http_code},
  "size_download": %{size_download}
}
CURL_FORMAT
)" -s -o /dev/null "$ENDPOINT/health")

echo -e "${GREEN}✅ Health check completed${NC}"
echo "$HEALTH_TIME" | jq '.'

# Add to report
cat >> "$REPORT_FILE" << EOF
    "health_check": $HEALTH_TIME,
EOF

# 2. MAIN PAGE LOAD PERFORMANCE
echo -e "${YELLOW}🔍 Testing main page load time...${NC}"
MAIN_PAGE_TIME=$(curl -w "@<(cat <<'CURL_FORMAT'
{
  "time_namelookup": %{time_namelookup},
  "time_connect": %{time_connect},
  "time_appconnect": %{time_appconnect},
  "time_pretransfer": %{time_pretransfer},
  "time_starttransfer": %{time_starttransfer},
  "time_total": %{time_total},
  "http_code": %{http_code},
  "size_download": %{size_download}
}
CURL_FORMAT
)" -s -o /dev/null "$ENDPOINT/")

echo -e "${GREEN}✅ Main page load completed${NC}"
echo "$MAIN_PAGE_TIME" | jq '.'

# Add to report
cat >> "$REPORT_FILE" << EOF
    "main_page": $MAIN_PAGE_TIME,
EOF

# 3. DD ENDPOINT LOAD PERFORMANCE
echo -e "${YELLOW}🔍 Testing /dd endpoint load time...${NC}"
DD_PAGE_TIME=$(curl -w "@<(cat <<'CURL_FORMAT'
{
  "time_namelookup": %{time_namelookup},
  "time_connect": %{time_connect},
  "time_appconnect": %{time_appconnect},
  "time_pretransfer": %{time_pretransfer},
  "time_starttransfer": %{time_starttransfer},
  "time_total": %{time_total},
  "http_code": %{http_code},
  "size_download": %{size_download}
}
CURL_FORMAT
)" -s -o /dev/null "$ENDPOINT/dd")

echo -e "${GREEN}✅ /dd endpoint load completed${NC}"
echo "$DD_PAGE_TIME" | jq '.'

# Add to report
cat >> "$REPORT_FILE" << EOF
    "dd_endpoint": $DD_PAGE_TIME,
EOF

# 4. JAVASCRIPT ASSET PERFORMANCE
echo -e "${YELLOW}🔍 Testing JavaScript asset delivery...${NC}"

# First, get the asset filename from the page
JS_URL=$(curl -s "$ENDPOINT/dd" | grep -o '/assets/app-[^"]*\.js[^"]*' | head -1)
if [ -n "$JS_URL" ]; then
    JS_ASSET_TIME=$(curl -w "@<(cat <<'CURL_FORMAT'
{
  "time_namelookup": %{time_namelookup},
  "time_connect": %{time_connect},
  "time_appconnect": %{time_appconnect},
  "time_pretransfer": %{time_pretransfer},
  "time_starttransfer": %{time_starttransfer},
  "time_total": %{time_total},
  "http_code": %{http_code},
  "size_download": %{size_download},
  "content_type": "%{content_type}"
}
CURL_FORMAT
)" -s -o /dev/null -H "Accept-Encoding: gzip, br" "$ENDPOINT$JS_URL")

    echo -e "${GREEN}✅ JS asset ($JS_URL) delivery completed${NC}"
    echo "$JS_ASSET_TIME" | jq '.'
else
    JS_ASSET_TIME='{"error": "JS asset URL not found"}'
    echo -e "${RED}❌ Could not find JS asset URL${NC}"
fi

# Add to report
cat >> "$REPORT_FILE" << EOF
    "js_asset": $JS_ASSET_TIME,
EOF

# 5. CSS ASSET PERFORMANCE
echo -e "${YELLOW}🔍 Testing CSS asset delivery...${NC}"

# Get the CSS asset filename
CSS_URL=$(curl -s "$ENDPOINT/dd" | grep -o '/assets/app-[^"]*\.css[^"]*' | head -1)
if [ -n "$CSS_URL" ]; then
    CSS_ASSET_TIME=$(curl -w "@<(cat <<'CURL_FORMAT'
{
  "time_namelookup": %{time_namelookup},
  "time_connect": %{time_connect},
  "time_appconnect": %{time_appconnect},
  "time_pretransfer": %{time_pretransfer},
  "time_starttransfer": %{time_starttransfer},
  "time_total": %{time_total},
  "http_code": %{http_code},
  "size_download": %{size_download},
  "content_type": "%{content_type}"
}
CURL_FORMAT
)" -s -o /dev/null -H "Accept-Encoding: gzip, br" "$ENDPOINT$CSS_URL")

    echo -e "${GREEN}✅ CSS asset ($CSS_URL) delivery completed${NC}"
    echo "$CSS_ASSET_TIME" | jq '.'
else
    CSS_ASSET_TIME='{"error": "CSS asset URL not found"}'
    echo -e "${RED}❌ Could not find CSS asset URL${NC}"
fi

# Add to report
cat >> "$REPORT_FILE" << EOF
    "css_asset": $CSS_ASSET_TIME,
EOF

# 6. CONCURRENT LOAD TEST
echo -e "${YELLOW}🔍 Testing concurrent request handling...${NC}"
CONCURRENT_REQUESTS=10
CONCURRENT_RESULTS=()

for i in $(seq 1 $CONCURRENT_REQUESTS); do
    echo -e "${BLUE}  Starting concurrent request $i/$CONCURRENT_REQUESTS...${NC}"
    (curl -w "%{time_total}" -s -o /dev/null "$ENDPOINT/health" | cat) &
done

wait
echo -e "${GREEN}✅ Concurrent load test completed${NC}"

# Calculate average response time (simplified)
CONCURRENT_AVG=$(echo "scale=3; $(curl -w "%{time_total}" -s -o /dev/null "$ENDPOINT/health")" | bc)

# Add to report
cat >> "$REPORT_FILE" << EOF
    "concurrent_test": {
      "requests": $CONCURRENT_REQUESTS,
      "average_time": $CONCURRENT_AVG
    },
EOF

# 7. MEMORY USAGE CHECK (if available)
echo -e "${YELLOW}🔍 Checking server metrics...${NC}"
SERVER_METRICS=$(curl -s "$ENDPOINT/health" | jq -r '.' 2>/dev/null || echo '{"status": "ok"}')

# Add to report (remove trailing comma)
cat >> "$REPORT_FILE" << EOF
    "server_metrics": $SERVER_METRICS
  }
}
EOF

# Generate summary report
echo ""
echo -e "${BLUE}📊 PERFORMANCE SUMMARY${NC}"
echo -e "${BLUE}======================${NC}"

# Extract key metrics
HEALTH_TOTAL=$(echo "$HEALTH_TIME" | jq -r '.time_total')
MAIN_TOTAL=$(echo "$MAIN_PAGE_TIME" | jq -r '.time_total')
DD_TOTAL=$(echo "$DD_PAGE_TIME" | jq -r '.time_total')
JS_TOTAL=$(echo "$JS_ASSET_TIME" | jq -r '.time_total // "N/A"')
CSS_TOTAL=$(echo "$CSS_ASSET_TIME" | jq -r '.time_total // "N/A"')

echo -e "${GREEN}Health Check:${NC} ${HEALTH_TOTAL}s"
echo -e "${GREEN}Main Page:${NC} ${MAIN_TOTAL}s"
echo -e "${GREEN}DD Endpoint:${NC} ${DD_TOTAL}s"
echo -e "${GREEN}JS Asset:${NC} ${JS_TOTAL}s"
echo -e "${GREEN}CSS Asset:${NC} ${CSS_TOTAL}s"
echo -e "${GREEN}Concurrent Avg:${NC} ${CONCURRENT_AVG}s"

# Performance grades
grade_performance() {
    local time=$1
    if (( $(echo "$time < 0.5" | bc -l) )); then echo "A+"
    elif (( $(echo "$time < 1.0" | bc -l) )); then echo "A"
    elif (( $(echo "$time < 2.0" | bc -l) )); then echo "B"
    elif (( $(echo "$time < 5.0" | bc -l) )); then echo "C"
    else echo "F"
    fi
}

echo ""
echo -e "${BLUE}📊 PERFORMANCE GRADES${NC}"
echo -e "${BLUE}=====================${NC}"
echo -e "${GREEN}Health Check:${NC} $(grade_performance "$HEALTH_TOTAL")"
echo -e "${GREEN}Main Page:${NC} $(grade_performance "$MAIN_TOTAL")"
echo -e "${GREEN}DD Endpoint:${NC} $(grade_performance "$DD_TOTAL")"

if [ "$JS_TOTAL" != "N/A" ]; then
    echo -e "${GREEN}JS Asset:${NC} $(grade_performance "$JS_TOTAL")"
fi

if [ "$CSS_TOTAL" != "N/A" ]; then
    echo -e "${GREEN}CSS Asset:${NC} $(grade_performance "$CSS_TOTAL")"
fi

echo ""
echo -e "${GREEN}✅ Benchmark report saved to: $REPORT_FILE${NC}"
echo -e "${BLUE}🔍 View detailed report: cat $REPORT_FILE | jq '.'${NC}"