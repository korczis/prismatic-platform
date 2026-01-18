#!/bin/bash

# ZERO-FRICTION STAGING SMOKE TEST WITH LLM INTERPRETATION
# Usage: ./scripts/smoke_with_interpret.sh "text to analyze" [options]
# Options: --image-url URL --platform PLATFORM --title TITLE --campaign CAMPAIGN --summary --interpret

set -e

# Hardcoded staging environment
BASE_URL="https://api.viral.expert"
CREDS_FILE="/Users/linhnguyen/dev/prismatic-platform/sparkline/staging_login.rtf"
RESPONSE_FILE="_last_engine_response.json"  # Legacy compatibility
SMOKE_RUNS_DIR="$(dirname "$0")/_smoke_runs"

# Colors for output (only for stderr messages and summary)
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Flag to control summary output
SHOW_SUMMARY=false
DEBUG_REQUEST=false
INTERPRET=false  # Default off for backward compatibility

# Check dependencies
check_dependencies() {
    local missing=()

    if ! command -v curl &> /dev/null; then
        missing+=("curl")
    fi

    if ! command -v jq &> /dev/null; then
        missing+=("jq")
    fi

    if ! command -v textutil &> /dev/null; then
        missing+=("textutil")
    fi

    if [ ${#missing[@]} -ne 0 ]; then
        echo -e "${RED}Error: Missing required tools: ${missing[*]}${NC}" >&2
        echo "Please install missing tools:" >&2
        for tool in "${missing[@]}"; do
            if [ "$tool" = "jq" ]; then
                echo "  brew install jq" >&2
            elif [ "$tool" = "curl" ]; then
                echo "  brew install curl" >&2
            elif [ "$tool" = "textutil" ]; then
                echo "  textutil is part of macOS, please check your system" >&2
            fi
        done
        exit 1
    fi
}

# Check if credentials file exists
if [ ! -f "$CREDS_FILE" ]; then
    echo -e "${RED}Error: Credentials file not found at $CREDS_FILE${NC}" >&2
    exit 1
fi

# Ensure smoke runs directory exists
mkdir -p "$SMOKE_RUNS_DIR"

# Check for required text argument
if [ $# -lt 1 ]; then
    echo -e "${YELLOW}Usage: $0 \"text to analyze\" [options]${NC}" >&2
    echo "Options:" >&2
    echo "  --image-url URL      Custom image URL (default: sample image)" >&2
    echo "  --platform PLATFORM  Platform (default: linkedin)" >&2
    echo "  --title TITLE        Analysis title (default: Product Launch Post Analysis)" >&2
    echo "  --campaign CAMPAIGN  Campaign name (default: Q1-2025-Launch)" >&2
    echo "  --interpret          Enable LLM interpretation (default: disabled)" >&2
    echo "  --summary            Show summary after JSON output" >&2
    echo "  --debug-request      Show request payload to stderr" >&2
    exit 1
fi

check_dependencies

# Parse arguments
CONTENT="$1"
shift

# Default values
IMAGE_URL="https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549606/syuitdaj127fksy219hr.jpg"
PLATFORM="linkedin"
TITLE="Product Launch Post Analysis"
CAMPAIGN="Q1-2025-Launch"

# Parse optional arguments
while [ $# -gt 0 ]; do
    case "$1" in
        --image-url)
            IMAGE_URL="$2"
            shift 2
            ;;
        --platform)
            PLATFORM="$2"
            shift 2
            ;;
        --title)
            TITLE="$2"
            shift 2
            ;;
        --campaign)
            CAMPAIGN="$2"
            shift 2
            ;;
        --interpret)
            INTERPRET=true
            shift
            ;;
        --summary)
            SHOW_SUMMARY=true
            shift
            ;;
        --debug-request)
            DEBUG_REQUEST=true
            shift
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}" >&2
            exit 1
            ;;
    esac
done

# Generate unique filename with timestamp and slug
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
SLUG=$(echo "$CONTENT" | cut -c 1-20 | tr ' ' '_' | tr -d '[:punct:]' | tr '[:upper:]' '[:lower:]')
OUTPUT_FILE="${SMOKE_RUNS_DIR}/${TIMESTAMP}__${SLUG}.json"
LATEST_FILE="${SMOKE_RUNS_DIR}/_last.json"

# Only show progress messages to stderr if not outputting pure JSON
if [ "$SHOW_SUMMARY" = true ]; then
    echo -e "${GREEN}🚀 Sparkline Staging Smoke Test${NC}" >&2
    if [ "$INTERPRET" = true ]; then
        echo -e "${BLUE}🧠 LLM Interpretation: ENABLED${NC}" >&2
    else
        echo -e "${YELLOW}📝 LLM Interpretation: DISABLED (use --interpret to enable)${NC}" >&2
    fi
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2
    echo "Target: $BASE_URL" >&2
    echo "Content: \"$CONTENT\"" >&2
    echo "Platform: $PLATFORM" >&2
    echo "" >&2
fi

# Extract credentials from RTF file
if [ "$SHOW_SUMMARY" = true ]; then
    echo -e "${YELLOW}📋 Reading credentials...${NC}" >&2
fi
CREDS_TEXT=$(textutil -convert txt -stdout "$CREDS_FILE" 2>/dev/null)
EMAIL=$(echo "$CREDS_TEXT" | head -n 1 | tr -d '[:space:]')
PASSWORD=$(echo "$CREDS_TEXT" | sed -n '2p' | tr -d '[:space:]')

if [ -z "$EMAIL" ] || [ -z "$PASSWORD" ]; then
    echo -e "${RED}Error: Failed to parse credentials from RTF file${NC}" >&2
    exit 1
fi

# Step 1: Login to get JWT token
if [ "$SHOW_SUMMARY" = true ]; then
    echo -e "${YELLOW}🔐 Authenticating...${NC}" >&2
fi
LOGIN_RESPONSE=$(curl -s -X POST \
    "$BASE_URL/api/v1/auth/login" \
    -H "Content-Type: application/json" \
    -d "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}" \
    2>/dev/null)

# Try different token locations
JWT_TOKEN=$(echo "$LOGIN_RESPONSE" | jq -r '.data.tokens.access_token // .access_token // .token // .data.access_token // empty' 2>/dev/null)

if [ -z "$JWT_TOKEN" ] || [ "$JWT_TOKEN" = "null" ]; then
    echo -e "${RED}Error: Failed to obtain JWT token${NC}" >&2
    echo "Login response:" >&2
    echo "$LOGIN_RESPONSE" | jq '.' 2>&1 >&2 || echo "$LOGIN_RESPONSE" >&2
    exit 1
fi

if [ "$SHOW_SUMMARY" = true ]; then
    echo -e "${GREEN}✅ Authentication successful${NC}" >&2
fi

# Step 2: Call analyze_jwt endpoint
if [ "$SHOW_SUMMARY" = true ]; then
    echo -e "${YELLOW}📊 Analyzing content...${NC}" >&2
fi

# Build payload with interpret flag
PAYLOAD=$(jq -n \
    --arg content "$CONTENT" \
    --arg image_url "$IMAGE_URL" \
    --arg platform "$PLATFORM" \
    --arg title "$TITLE" \
    --arg campaign "$CAMPAIGN" \
    --argjson interpret "$INTERPRET" \
    '{
        content: $content,
        image_url: $image_url,
        metadata: {
            campaign: $campaign
        },
        platform: $platform,
        title: $title,
        interpret: $interpret
    }')

# Debug output to stderr if requested
if [ "$DEBUG_REQUEST" = true ]; then
    echo -e "${YELLOW}DEBUG: Request payload:${NC}" >&2
    echo "$PAYLOAD" | jq '.' >&2
fi

ANALYSIS_RESPONSE=$(curl -s -X POST \
    "$BASE_URL/api/v1/analyze_jwt" \
    -H "Authorization: Bearer $JWT_TOKEN" \
    -H "Content-Type: application/json" \
    -d "$PAYLOAD" \
    2>/dev/null)

# Save full response to timestamped file
echo "$ANALYSIS_RESPONSE" | jq '.' > "$OUTPUT_FILE" 2>/dev/null || echo "$ANALYSIS_RESPONSE" > "$OUTPUT_FILE"

# Also save to legacy location for compatibility
echo "$ANALYSIS_RESPONSE" | jq '.' > "$RESPONSE_FILE" 2>/dev/null || echo "$ANALYSIS_RESPONSE" > "$RESPONSE_FILE"

# Create/update the _last.json symlink/copy
cp "$OUTPUT_FILE" "$LATEST_FILE" 2>/dev/null || echo "$ANALYSIS_RESPONSE" > "$LATEST_FILE"

# Check if response is valid JSON
if ! echo "$ANALYSIS_RESPONSE" | jq '.' > /dev/null 2>&1; then
    echo -e "${RED}Error: Invalid JSON response${NC}" >&2
    echo "Response saved to $OUTPUT_FILE" >&2
    exit 1
fi

# Check for error in response
ERROR_MSG=$(echo "$ANALYSIS_RESPONSE" | jq -r '.error // .message // empty' 2>/dev/null)
if [ -n "$ERROR_MSG" ] && [ "$ERROR_MSG" != "null" ]; then
    echo -e "${RED}Error from API: $ERROR_MSG${NC}" >&2
    echo "Full response saved to $OUTPUT_FILE" >&2
    exit 1
fi

# Output full JSON to stdout (pure JSON, no extra text)
echo "$ANALYSIS_RESPONSE" | jq '.'

# Only show summary if --summary flag was provided
if [ "$SHOW_SUMMARY" = true ]; then
    echo "" >&2
    echo -e "${GREEN}✅ Analysis complete${NC}" >&2
    echo "" >&2

    # Extract interpretation evidence
    INTERPRETATION_STATUS=$(echo "$ANALYSIS_RESPONSE" | \
        jq -r '.meta.warnings[]? | select(.code | startswith("interpretation")) | .code' 2>/dev/null | head -n 1)

    # Display interpretation status
    if [ "$INTERPRET" = true ]; then
        if [ "$INTERPRETATION_STATUS" = "interpretation_llm_used" ]; then
            echo -e "${GREEN}🧠 LLM Interpretation: SUCCESS${NC}" >&2
            LLM_PROVIDER=$(echo "$ANALYSIS_RESPONSE" | \
                jq -r '.meta.warnings[]? | select(.code == "interpretation_llm_used") | .details.provider' 2>/dev/null)
            echo -e "  Provider: ${BLUE}$LLM_PROVIDER${NC}" >&2
        elif [ "$INTERPRETATION_STATUS" = "interpretation_fallback" ]; then
            echo -e "${YELLOW}⚠️  LLM Interpretation: FALLBACK${NC}" >&2
            FALLBACK_REASON=$(echo "$ANALYSIS_RESPONSE" | \
                jq -r '.meta.warnings[]? | select(.code == "interpretation_fallback") | .details.reason' 2>/dev/null)
            echo -e "  Reason: $FALLBACK_REASON" >&2
        else
            echo -e "${YELLOW}❓ LLM Interpretation: NO EVIDENCE${NC}" >&2
        fi
    fi

    # Display results
    echo "" >&2
    echo -e "${GREEN}📈 ANALYSIS RESULTS${NC}" >&2
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2

    # Extract and display key fields
    WHY=$(echo "$ANALYSIS_RESPONSE" | jq -r '.explanations.why // "N/A"' 2>/dev/null)
    VIRAL_POTENTIAL=$(echo "$ANALYSIS_RESPONSE" | jq -r '.analysis_traits.virality_scores.viral_potential // "N/A"' 2>/dev/null)
    VIRAL_DETECTED=$(echo "$ANALYSIS_RESPONSE" | jq -r 'if .platform_intelligence.decision_gates_summary.viral_potential_detected != null then .platform_intelligence.decision_gates_summary.viral_potential_detected else "N/A" end' 2>/dev/null)
    VIRAL_THRESHOLD=$(echo "$ANALYSIS_RESPONSE" | jq -r '.platform_intelligence.decision_gates_summary.viral_detection_threshold // "N/A"' 2>/dev/null)
    WARNINGS=$(echo "$ANALYSIS_RESPONSE" | jq -r '.meta.warnings // empty' 2>/dev/null)
    INTERPRETATION=$(echo "$ANALYSIS_RESPONSE" | jq -r '.analysis.decision_label // "N/A"' 2>/dev/null)

    # Display interpretation if available
    if [ "$INTERPRET" = true ]; then
        HEADLINE=$(echo "$ANALYSIS_RESPONSE" | jq -r '.interpretation.headline // "N/A"' 2>/dev/null)
        WHAT_HAPPENING=$(echo "$ANALYSIS_RESPONSE" | jq -r '.interpretation.what_is_happening // "N/A"' 2>/dev/null)
        WHY_LIMITS=$(echo "$ANALYSIS_RESPONSE" | jq -r '.interpretation.why_this_limits // "N/A"' 2>/dev/null)
        SUMMARY=$(echo "$ANALYSIS_RESPONSE" | jq -r '.interpretation.summary // "N/A"' 2>/dev/null)

        echo -e "${BLUE}📝 INTERPRETATION${NC}" >&2
        echo -e "${YELLOW}Headline:${NC} $HEADLINE" >&2
        echo -e "${YELLOW}What's Happening:${NC} $WHAT_HAPPENING" >&2
        echo -e "${YELLOW}Why This Limits:${NC} $WHY_LIMITS" >&2
        echo -e "${YELLOW}Summary:${NC} $SUMMARY" >&2
        echo "" >&2
    fi

    echo -e "${YELLOW}Why it could go viral:${NC}" >&2
    echo "$WHY" | fold -s -w 70 >&2
    echo "" >&2

    echo -e "${YELLOW}Viral Potential:${NC} $VIRAL_POTENTIAL" >&2
    echo -e "${YELLOW}Viral Detected:${NC} $VIRAL_DETECTED" >&2
    echo -e "${YELLOW}Detection Threshold:${NC} $VIRAL_THRESHOLD" >&2
    echo -e "${YELLOW}Decision Type:${NC} $INTERPRETATION" >&2

    if [ -n "$WARNINGS" ] && [ "$WARNINGS" != "null" ]; then
        echo "" >&2
        echo -e "${YELLOW}⚠️  Warnings:${NC}" >&2
        echo "$WARNINGS" | jq -r '.[] | "  - \(.message)"' 2>/dev/null >&2
    fi

    echo "" >&2
    echo -e "${GREEN}💾 Response saved to:${NC}" >&2
    echo "  - $OUTPUT_FILE" >&2
    echo "  - $LATEST_FILE (latest)" >&2
    echo "  - $RESPONSE_FILE (legacy)" >&2
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2
fi