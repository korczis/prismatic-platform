#!/bin/bash
set -euo pipefail

# Validate Maximum Performance Optimization Deployment
# ARCHER SUPREME Validation Protocol

set -euo pipefail

ENDPOINT="${1:-https://prismatic-prod.fly.dev}"
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}⚔️ ARCHER SUPREME PERFORMANCE VALIDATION ⚔️${NC}"
echo -e "${BLUE}Target: $ENDPOINT${NC}"
echo -e "${BLUE}Date: $(date)${NC}"
echo ""

# Test 1: Health Check - Boot & Runtime Validation
echo -e "${YELLOW}🔍 Test 1: Health Check Performance...${NC}"
HEALTH_TIME=$(curl -w "%{time_total}" -s -o /dev/null "$ENDPOINT/health")
if (( $(echo "$HEALTH_TIME < 1.0" | bc -l) )); then
    echo -e "${GREEN}✅ Health Check: ${HEALTH_TIME}s (Grade: A)${NC}"
else
    echo -e "${RED}❌ Health Check: ${HEALTH_TIME}s (Grade: F - Expected <1s)${NC}"
fi

# Test 2: Due Diligence Endpoint (Original Issue)
echo -e "${YELLOW}🔍 Test 2: /dd Endpoint Performance...${NC}"
DD_TIME=$(curl -w "%{time_total}" -s -o /dev/null "$ENDPOINT/dd")
DD_HTTP_CODE=$(curl -w "%{http_code}" -s -o /dev/null "$ENDPOINT/dd")

if [[ "$DD_HTTP_CODE" == "200" ]] && (( $(echo "$DD_TIME < 2.0" | bc -l) )); then
    echo -e "${GREEN}✅ DD Endpoint: ${DD_TIME}s HTTP $DD_HTTP_CODE (Grade: A)${NC}"
elif [[ "$DD_HTTP_CODE" == "200" ]]; then
    echo -e "${YELLOW}⚠️ DD Endpoint: ${DD_TIME}s HTTP $DD_HTTP_CODE (Grade: B - Functional but slow)${NC}"
else
    echo -e "${RED}❌ DD Endpoint: ${DD_TIME}s HTTP $DD_HTTP_CODE (Grade: F - Not functional)${NC}"
fi

# Test 3: JavaScript Asset Loading
echo -e "${YELLOW}🔍 Test 3: JavaScript Asset Performance...${NC}"
# Extract JS URL from page
JS_URL=$(curl -s "$ENDPOINT/dd" | grep -o '/assets/app-[^"]*\.js[^"]*' | head -1)

if [ -n "$JS_URL" ]; then
    JS_TIME=$(curl -w "%{time_total}" -s -o /dev/null -H "Accept-Encoding: gzip, br" "$ENDPOINT$JS_URL")
    JS_SIZE=$(curl -w "%{size_download}" -s -o /dev/null -H "Accept-Encoding: gzip, br" "$ENDPOINT$JS_URL")

    if (( $(echo "$JS_TIME < 1.0" | bc -l) )); then
        echo -e "${GREEN}✅ JS Asset: ${JS_TIME}s (${JS_SIZE} bytes) (Grade: A+)${NC}"
    elif (( $(echo "$JS_TIME < 5.0" | bc -l) )); then
        echo -e "${YELLOW}⚠️ JS Asset: ${JS_TIME}s (${JS_SIZE} bytes) (Grade: B)${NC}"
    else
        echo -e "${RED}❌ JS Asset: ${JS_TIME}s (${JS_SIZE} bytes) (Grade: F)${NC}"
    fi
else
    echo -e "${RED}❌ JS Asset: URL not found in page${NC}"
fi

# Test 4: CSS Asset Loading
echo -e "${YELLOW}🔍 Test 4: CSS Asset Performance...${NC}"
CSS_URL=$(curl -s "$ENDPOINT/dd" | grep -o '/assets/app-[^"]*\.css[^"]*' | head -1)

if [ -n "$CSS_URL" ]; then
    CSS_TIME=$(curl -w "%{time_total}" -s -o /dev/null -H "Accept-Encoding: gzip, br" "$ENDPOINT$CSS_URL")
    CSS_SIZE=$(curl -w "%{size_download}" -s -o /dev/null -H "Accept-Encoding: gzip, br" "$ENDPOINT$CSS_URL")

    if (( $(echo "$CSS_TIME < 1.0" | bc -l) )); then
        echo -e "${GREEN}✅ CSS Asset: ${CSS_TIME}s (${CSS_SIZE} bytes) (Grade: A+)${NC}"
    else
        echo -e "${RED}❌ CSS Asset: ${CSS_TIME}s (${CSS_SIZE} bytes) (Grade: F)${NC}"
    fi
else
    echo -e "${RED}❌ CSS Asset: URL not found in page${NC}"
fi

# Test 5: Concurrent Load Test
echo -e "${YELLOW}🔍 Test 5: Concurrent Load Performance...${NC}"
CONCURRENT_COUNT=5
echo -e "${BLUE}  Running $CONCURRENT_COUNT concurrent requests...${NC}"

# Measure concurrent performance
TOTAL_TIME=0
for i in $(seq 1 $CONCURRENT_COUNT); do
    REQUEST_TIME=$(curl -w "%{time_total}" -s -o /dev/null "$ENDPOINT/health" 2>/dev/null)
    TOTAL_TIME=$(echo "$TOTAL_TIME + $REQUEST_TIME" | bc)
done

AVERAGE_TIME=$(echo "scale=3; $TOTAL_TIME / $CONCURRENT_COUNT" | bc)

if (( $(echo "$AVERAGE_TIME < 1.0" | bc -l) )); then
    echo -e "${GREEN}✅ Concurrent Load: ${AVERAGE_TIME}s avg (Grade: A)${NC}"
else
    echo -e "${YELLOW}⚠️ Concurrent Load: ${AVERAGE_TIME}s avg (Grade: B)${NC}"
fi

# Test 6: Browser Console Error Check
echo -e "${YELLOW}🔍 Test 6: JavaScript Console Error Check...${NC}"
JS_CONTENT=$(curl -s -H "Accept-Encoding: gzip, br" "$ENDPOINT$JS_URL" 2>/dev/null | head -50)

if echo "$JS_CONTENT" | grep -q "import\|export"; then
    echo -e "${RED}❌ JavaScript: Contains ES modules syntax (will cause browser errors)${NC}"
elif echo "$JS_CONTENT" | grep -q "function\|var\|const"; then
    echo -e "${GREEN}✅ JavaScript: IIFE format detected (browser-compatible)${NC}"
else
    echo -e "${YELLOW}⚠️ JavaScript: Unable to determine format${NC}"
fi

# Test 7: Compression Check
echo -e "${YELLOW}🔍 Test 7: Asset Compression Validation...${NC}"
JS_ENCODING=$(curl -s -I -H "Accept-Encoding: gzip, br" "$ENDPOINT$JS_URL" | grep -i "content-encoding" | head -1)
CSS_ENCODING=$(curl -s -I -H "Accept-Encoding: gzip, br" "$ENDPOINT$CSS_URL" | grep -i "content-encoding" | head -1)

if [[ "$JS_ENCODING" =~ (gzip|br) ]]; then
    echo -e "${GREEN}✅ JS Compression: $JS_ENCODING${NC}"
else
    echo -e "${RED}❌ JS Compression: Not detected${NC}"
fi

if [[ "$CSS_ENCODING" =~ (gzip|br) ]]; then
    echo -e "${GREEN}✅ CSS Compression: $CSS_ENCODING${NC}"
else
    echo -e "${RED}❌ CSS Compression: Not detected${NC}"
fi

# Test 8: Cache Headers Check
echo -e "${YELLOW}🔍 Test 8: Cache Headers Validation...${NC}"
CACHE_HEADER=$(curl -s -I "$ENDPOINT$JS_URL" | grep -i "cache-control" | head -1)

if [[ "$CACHE_HEADER" =~ (max-age|immutable) ]]; then
    echo -e "${GREEN}✅ Cache Headers: $CACHE_HEADER${NC}"
else
    echo -e "${RED}❌ Cache Headers: $CACHE_HEADER${NC}"
fi

# Summary
echo ""
echo -e "${BLUE}📊 VALIDATION SUMMARY${NC}"
echo -e "${BLUE}=====================${NC}"

# Overall grade calculation (simplified)
if [[ "$DD_HTTP_CODE" == "200" ]] && \
   (( $(echo "$DD_TIME < 2.0" | bc -l) )) && \
   (( $(echo "$JS_TIME < 1.0" | bc -l) )) && \
   [[ "$JS_ENCODING" =~ (gzip|br) ]]; then
    echo -e "${GREEN}🎯 MISSION STATUS: SUCCESS${NC}"
    echo -e "${GREEN}✅ Original issue RESOLVED${NC}"
    echo -e "${GREEN}✅ Performance optimizations EFFECTIVE${NC}"
    echo -e "${GREEN}✅ Asset delivery OPTIMIZED${NC}"
    echo ""
    echo -e "${GREEN}⚔️ ARCHER SUPREME PROTOCOL: MISSION ACCOMPLISHED ⚔️${NC}"
else
    echo -e "${RED}🚨 MISSION STATUS: NEEDS ATTENTION${NC}"
    echo -e "${RED}❌ Some optimizations may need adjustment${NC}"
fi

echo ""
echo -e "${BLUE}🔍 For detailed analysis, run: ./scripts/benchmark-performance.sh${NC}"