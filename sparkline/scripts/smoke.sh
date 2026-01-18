#!/bin/bash

# ZERO-FRICTION STAGING SMOKE TEST
# Usage: ./scripts/smoke.sh "text to analyze" [options]
# Options: --image-url URL --platform PLATFORM --title TITLE --campaign CAMPAIGN --summary
# Batch mode: ./scripts/smoke.sh --bench <cases_directory>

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
NC='\033[0m' # No Color

# Flag to control summary output
SHOW_SUMMARY=false
DEBUG_REQUEST=false
BATCH_MODE=false
BATCH_DIR=""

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

# Check for required arguments
if [ $# -lt 1 ]; then
    echo -e "${YELLOW}Usage: $0 \"text to analyze\" [options]${NC}" >&2
    echo "       $0 --bench <cases_directory>" >&2
    echo "Options:" >&2
    echo "  --image-url URL      Custom image URL (default: sample image)" >&2
    echo "  --platform PLATFORM  Platform (default: linkedin)" >&2
    echo "  --title TITLE        Analysis title (default: Product Launch Post Analysis)" >&2
    echo "  --campaign CAMPAIGN  Campaign name (default: Q1-2025-Launch)" >&2
    echo "  --summary            Show summary after JSON output" >&2
    echo "  --debug-request      Show request payload to stderr" >&2
    echo "  --bench DIR          Batch benchmark mode - process all test cases in directory" >&2
    exit 1
fi

check_dependencies

# Parse arguments - check for batch mode first
if [ "$1" = "--bench" ]; then
    BATCH_MODE=true
    BATCH_DIR="$2"
    shift 2

    if [ -z "$BATCH_DIR" ]; then
        echo -e "${RED}Error: --bench requires a directory path${NC}" >&2
        exit 1
    fi

    if [ ! -d "$BATCH_DIR" ]; then
        echo -e "${RED}Error: Batch directory does not exist: $BATCH_DIR${NC}" >&2
        exit 1
    fi
else
    CONTENT="$1"
    shift
fi

# Default values
IMAGE_URL="https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549606/syuitdaj127fksy219hr.jpg"
PLATFORM="linkedin"
TITLE="Product Launch Post Analysis"
CAMPAIGN="Q1-2025-Launch"

# Parse optional arguments (only if not in batch mode)
if [ "$BATCH_MODE" = false ]; then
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
fi

# Function to perform authentication and get JWT token
authenticate() {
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
}

# Function to analyze a single case
analyze_case() {
    local content="$1"
    local image_url="$2"
    local platform="$3"
    local title="$4"
    local campaign="$5"
    local output_file="$6"

    if [ "$SHOW_SUMMARY" = true ]; then
        echo -e "${YELLOW}📊 Analyzing: $title${NC}" >&2
    fi

    PAYLOAD=$(jq -n \
        --arg content "$content" \
        --arg image_url "$image_url" \
        --arg platform "$platform" \
        --arg title "$title" \
        --arg campaign "$campaign" \
        '{
            content: $content,
            image_url: $image_url,
            metadata: {
                campaign: $campaign
            },
            platform: $platform,
            title: $title,
            interpret: true
        }')

    # Debug output to stderr if requested
    if [ "$DEBUG_REQUEST" = true ]; then
        echo -e "${YELLOW}DEBUG: Request payload for $title:${NC}" >&2
        echo "$PAYLOAD" | jq '.' >&2
    fi

    ANALYSIS_RESPONSE=$(curl -s -X POST \
        "$BASE_URL/api/v1/analyze_jwt" \
        -H "Authorization: Bearer $JWT_TOKEN" \
        -H "Content-Type: application/json" \
        -d "$PAYLOAD" \
        2>/dev/null)

    # Save response to specified file
    echo "$ANALYSIS_RESPONSE" | jq '.' > "$output_file" 2>/dev/null || echo "$ANALYSIS_RESPONSE" > "$output_file"

    # FINGERPRINT EXTRACTION: Extract deployment fingerprint from response
    if echo "$ANALYSIS_RESPONSE" | jq -e '.meta.build_sha' > /dev/null 2>&1; then
        BUILD_SHA=$(echo "$ANALYSIS_RESPONSE" | jq -r '.meta.build_sha // "unknown"')
        BUILD_TIME=$(echo "$ANALYSIS_RESPONSE" | jq -r '.meta.build_time_utc // "unknown"')
        RELEASE_ID=$(echo "$ANALYSIS_RESPONSE" | jq -r '.meta.release_id // "unknown"')
        APP_NAME=$(echo "$ANALYSIS_RESPONSE" | jq -r '.meta.app_name // "unknown"')
        ENV=$(echo "$ANALYSIS_RESPONSE" | jq -r '.meta.env // "unknown"')

        # Print fingerprint to stderr for visibility
        echo -e "${GREEN}FINGERPRINT: build_sha=$BUILD_SHA release_id=$RELEASE_ID build_time=$BUILD_TIME app=$APP_NAME env=$ENV${NC}" >&2

        # Store fingerprint in a dedicated file
        FINGERPRINT_FILE="${output_file%.json}.fingerprint.txt"
        echo "build_sha=$BUILD_SHA" > "$FINGERPRINT_FILE"
        echo "build_time_utc=$BUILD_TIME" >> "$FINGERPRINT_FILE"
        echo "release_id=$RELEASE_ID" >> "$FINGERPRINT_FILE"
        echo "app_name=$APP_NAME" >> "$FINGERPRINT_FILE"
        echo "env=$ENV" >> "$FINGERPRINT_FILE"
        echo "timestamp=$(date -u +"%Y-%m-%dT%H:%M:%SZ")" >> "$FINGERPRINT_FILE"
    else
        # Fallback: Try to extract from HTTP headers (not implemented in this phase)
        echo -e "${YELLOW}WARNING: No deployment fingerprint found in response metadata${NC}" >&2
    fi

    # Check if response is valid JSON
    if ! echo "$ANALYSIS_RESPONSE" | jq '.' > /dev/null 2>&1; then
        echo -e "${RED}Error: Invalid JSON response for $title${NC}" >&2
        return 1
    fi

    # Check for error in response
    ERROR_MSG=$(echo "$ANALYSIS_RESPONSE" | jq -r '.error // .message // empty' 2>/dev/null)
    if [ -n "$ERROR_MSG" ] && [ "$ERROR_MSG" != "null" ]; then
        echo -e "${RED}Error from API for $title: $ERROR_MSG${NC}" >&2
        return 1
    fi

    if [ "$SHOW_SUMMARY" = true ]; then
        echo -e "${GREEN}✅ Analysis complete for: $title${NC}" >&2
    fi

    return 0
}

# Generate unique filename with timestamp and slug
if [ "$BATCH_MODE" = false ]; then
    TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
    SLUG=$(echo "$CONTENT" | cut -c 1-20 | tr ' ' '_' | tr -d '[:punct:]' | tr '[:upper:]' '[:lower:]')
    OUTPUT_FILE="${SMOKE_RUNS_DIR}/${TIMESTAMP}__${SLUG}.json"
    LATEST_FILE="${SMOKE_RUNS_DIR}/_last.json"
fi

# Authenticate once
authenticate

if [ "$BATCH_MODE" = true ]; then
    # BATCH MODE: Process all JSON files in the specified directory
    BATCH_TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
    BATCH_OUTPUT_DIR="${SMOKE_RUNS_DIR}/bench/${BATCH_TIMESTAMP}"
    mkdir -p "$BATCH_OUTPUT_DIR"

    echo -e "${GREEN}🚀 Batch Benchmark Mode${NC}" >&2
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2
    echo "Source Directory: $BATCH_DIR" >&2
    echo "Output Directory: $BATCH_OUTPUT_DIR" >&2
    echo "" >&2

    # Find all JSON files in the batch directory
    CASE_FILES=$(find "$BATCH_DIR" -name "*.json" | sort)

    if [ -z "$CASE_FILES" ]; then
        echo -e "${RED}Error: No JSON files found in $BATCH_DIR${NC}" >&2
        exit 1
    fi

    CASE_COUNT=$(echo "$CASE_FILES" | wc -l | tr -d ' ')
    echo -e "${YELLOW}Found $CASE_COUNT test cases to process${NC}" >&2
    echo "" >&2

    SUCCESSFUL_CASES=0
    FAILED_CASES=0
    LAST_SUCCESSFUL_CASE=""

    # Process each case file
    while IFS= read -r case_file; do
        if [ -z "$case_file" ]; then continue; fi

        case_name=$(basename "$case_file" .json)
        echo -e "${YELLOW}Processing case: $case_name${NC}" >&2

        # Load test case data
        if ! jq '.' "$case_file" >/dev/null 2>&1; then
            echo -e "${RED}Error: Invalid JSON in $case_file${NC}" >&2
            FAILED_CASES=$((FAILED_CASES + 1))
            continue
        fi

        # Extract case parameters with defaults
        content=$(jq -r '.content // empty' "$case_file")
        image_url=$(jq -r --arg default "$IMAGE_URL" '.image_url // $default' "$case_file")
        platform=$(jq -r --arg default "$PLATFORM" '.platform // $default' "$case_file")
        title=$(jq -r --arg default "$TITLE" '.title // $default' "$case_file")
        campaign=$(jq -r --arg default "$CAMPAIGN" '.campaign // $default' "$case_file")

        if [ -z "$content" ] || [ "$content" = "null" ]; then
            echo -e "${RED}Error: Missing content field in $case_file${NC}" >&2
            FAILED_CASES=$((FAILED_CASES + 1))
            continue
        fi

        # Output file for this case
        output_file="${BATCH_OUTPUT_DIR}/${case_name}.json"

        # Analyze this case
        if analyze_case "$content" "$image_url" "$platform" "$title" "$campaign" "$output_file"; then
            SUCCESSFUL_CASES=$((SUCCESSFUL_CASES + 1))
            LAST_SUCCESSFUL_CASE="$output_file"
            echo -e "${GREEN}✅ $case_name completed${NC}" >&2
        else
            FAILED_CASES=$((FAILED_CASES + 1))
            echo -e "${RED}❌ $case_name failed${NC}" >&2
        fi

        echo "" >&2
    done <<< "$CASE_FILES"

    # Generate benchmark summary
    SUMMARY_FILE="${BATCH_OUTPUT_DIR}/BENCHMARK_SUMMARY.md"
    echo "# Benchmark Summary - $(date)" > "$SUMMARY_FILE"
    echo "" >> "$SUMMARY_FILE"

    # Extract deployment fingerprint from first successful case
    if [ -n "$LAST_SUCCESSFUL_CASE" ] && [ -f "$LAST_SUCCESSFUL_CASE" ]; then
        if jq -e '.meta.build_sha' "$LAST_SUCCESSFUL_CASE" > /dev/null 2>&1; then
            BUILD_SHA=$(jq -r '.meta.build_sha // "unknown"' "$LAST_SUCCESSFUL_CASE")
            BUILD_TIME=$(jq -r '.meta.build_time_utc // "unknown"' "$LAST_SUCCESSFUL_CASE")
            RELEASE_ID=$(jq -r '.meta.release_id // "unknown"' "$LAST_SUCCESSFUL_CASE")
            APP_NAME=$(jq -r '.meta.app_name // "unknown"' "$LAST_SUCCESSFUL_CASE")
            ENV=$(jq -r '.meta.env // "unknown"' "$LAST_SUCCESSFUL_CASE")

            echo "## Deployment Fingerprint" >> "$SUMMARY_FILE"
            echo "" >> "$SUMMARY_FILE"
            echo "- **Build SHA**: $BUILD_SHA" >> "$SUMMARY_FILE"
            echo "- **Build Time**: $BUILD_TIME" >> "$SUMMARY_FILE"
            echo "- **Release ID**: $RELEASE_ID" >> "$SUMMARY_FILE"
            echo "- **App Name**: $APP_NAME" >> "$SUMMARY_FILE"
            echo "- **Environment**: $ENV" >> "$SUMMARY_FILE"
            echo "" >> "$SUMMARY_FILE"
        fi
    fi

    echo "## Test Results" >> "$SUMMARY_FILE"
    echo "" >> "$SUMMARY_FILE"
    echo "**Batch Timestamp**: $BATCH_TIMESTAMP" >> "$SUMMARY_FILE"
    echo "**Total Cases**: $CASE_COUNT" >> "$SUMMARY_FILE"
    echo "**Successful**: $SUCCESSFUL_CASES" >> "$SUMMARY_FILE"
    echo "**Failed**: $FAILED_CASES" >> "$SUMMARY_FILE"
    echo "**Success Rate**: $(echo "scale=2; $SUCCESSFUL_CASES * 100 / $CASE_COUNT" | bc)%" >> "$SUMMARY_FILE"
    echo "" >> "$SUMMARY_FILE"

    # Add per-case results to summary
    echo "## Case Results" >> "$SUMMARY_FILE"
    echo "" >> "$SUMMARY_FILE"
    echo "| Case | Type | Viral Score | Decision | Modality | Processing (ms) | Vision | Warnings |" >> "$SUMMARY_FILE"
    echo "|------|------|-------------|----------|----------|----------------|--------|----------|" >> "$SUMMARY_FILE"

    for result_file in "${BATCH_OUTPUT_DIR}"/*.json; do
        if [[ "$result_file" == *"BENCHMARK_SUMMARY"* ]]; then continue; fi

        case_name=$(basename "$result_file" .json)
        if [ -f "$result_file" ] && jq '.' "$result_file" >/dev/null 2>&1; then
            # Extract input type
            input_type=$(jq -r '.meta.input_type // "unknown"' "$result_file")
            case "$input_type" in
                "text"|"0") type_label="Text" ;;
                "image"|"1") type_label="Image" ;;
                "combined"|"2") type_label="Combined" ;;
                *) type_label="Unknown" ;;
            esac

            viral_score=$(jq -r '.analysis_traits.virality_scores.viral_potential // "N/A"' "$result_file")
            decision=$(jq -r '.analysis.decision // "N/A"' "$result_file")

            # Extract dominant modality
            dominant_modality=$(jq -r '.analysis_traits.virality_scores.dominant_category // "N/A"' "$result_file")

            processing_time=$(jq -r '.meta.processing_time_ms // "N/A"' "$result_file")
            vision_status=$(jq -r '.meta.vision.status // "N/A"' "$result_file")
            warnings_count=$(jq -r '.meta.warnings | length' "$result_file")

            echo "| $case_name | $type_label | $viral_score | $decision | $dominant_modality | $processing_time | $vision_status | $warnings_count |" >> "$SUMMARY_FILE"
        else
            echo "| $case_name | ERROR | ERROR | ERROR | ERROR | ERROR | ERROR | ERROR |" >> "$SUMMARY_FILE"
        fi
    done

    # Copy last successful case to _last.json (if any)
    LATEST_FILE="${SMOKE_RUNS_DIR}/_last.json"
    if [ -n "$LAST_SUCCESSFUL_CASE" ]; then
        cp "$LAST_SUCCESSFUL_CASE" "$LATEST_FILE" 2>/dev/null
        # Output last successful case to stdout
        cat "$LAST_SUCCESSFUL_CASE"
    fi

    # Create convenience symlink to latest batch run
    LAST_BATCH_LINK="${SMOKE_RUNS_DIR}/bench/_last_run"
    rm -f "$LAST_BATCH_LINK"
    ln -s "$BATCH_OUTPUT_DIR" "$LAST_BATCH_LINK"

    echo "" >&2
    echo -e "${GREEN}🏁 Batch processing complete${NC}" >&2
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2
    echo -e "${GREEN}Results saved to: $BATCH_OUTPUT_DIR${NC}" >&2
    echo -e "${GREEN}Summary: $SUMMARY_FILE${NC}" >&2
    echo -e "${GREEN}Quick access: ${SMOKE_RUNS_DIR}/bench/_last_run${NC}" >&2
    echo -e "${GREEN}Successful cases: $SUCCESSFUL_CASES/$CASE_COUNT${NC}" >&2

    if [ $FAILED_CASES -gt 0 ]; then
        exit 1
    fi

else
    # SINGLE MODE: Process single content as before

    # Only show progress messages to stderr if summary is enabled
    if [ "$SHOW_SUMMARY" = true ]; then
        echo -e "${GREEN}🚀 Sparkline Staging Smoke Test${NC}" >&2
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2
        echo "Target: $BASE_URL" >&2
        echo "Content: \"$CONTENT\"" >&2
        echo "Platform: $PLATFORM" >&2
        echo "" >&2
    fi

    # Analyze single case
    if analyze_case "$CONTENT" "$IMAGE_URL" "$PLATFORM" "$TITLE" "$CAMPAIGN" "$OUTPUT_FILE"; then
        # Also save to legacy location for compatibility
        echo "$(cat "$OUTPUT_FILE")" > "$RESPONSE_FILE"

        # Create/update the _last.json symlink/copy
        cp "$OUTPUT_FILE" "$LATEST_FILE" 2>/dev/null

        # Output full JSON to stdout (pure JSON, no extra text)
        cat "$OUTPUT_FILE"

        # Only show summary if --summary flag was provided
        if [ "$SHOW_SUMMARY" = true ]; then
            ANALYSIS_RESPONSE=$(cat "$OUTPUT_FILE")

            echo "" >&2
            echo -e "${GREEN}✅ Analysis complete${NC}" >&2
            echo "" >&2

            # Display results
            echo -e "${GREEN}📈 ANALYSIS RESULTS${NC}" >&2
            echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2

            # Extract and display key fields
            WHY=$(echo "$ANALYSIS_RESPONSE" | jq -r '.explanations.why // "N/A"' 2>/dev/null)
            VIRAL_POTENTIAL=$(echo "$ANALYSIS_RESPONSE" | jq -r '.analysis_traits.virality_scores.viral_potential // "N/A"' 2>/dev/null)
            VIRAL_DETECTED=$(echo "$ANALYSIS_RESPONSE" | jq -r 'if .platform_intelligence.decision_gates_summary.viral_potential_detected != null then .platform_intelligence.decision_gates_summary.viral_potential_detected else "N/A" end' 2>/dev/null)
            VIRAL_THRESHOLD=$(echo "$ANALYSIS_RESPONSE" | jq -r '.platform_intelligence.decision_gates_summary.viral_detection_threshold // "N/A"' 2>/dev/null)
            WARNINGS=$(echo "$ANALYSIS_RESPONSE" | jq -r '.meta.warnings // empty' 2>/dev/null)
            INTERPRETATION=$(echo "$ANALYSIS_RESPONSE" | jq -r '.analysis.decision_label // "N/A"' 2>/dev/null)

            echo -e "${YELLOW}Why it could go viral:${NC}" >&2
            echo "$WHY" | fold -s -w 70 >&2
            echo "" >&2

            echo -e "${YELLOW}Viral Potential:${NC} $VIRAL_POTENTIAL" >&2
            echo -e "${YELLOW}Viral Detected:${NC} $VIRAL_DETECTED" >&2
            echo -e "${YELLOW}Detection Threshold:${NC} $VIRAL_THRESHOLD" >&2
            echo -e "${YELLOW}Interpretation Type:${NC} $INTERPRETATION" >&2

            if [ -n "$WARNINGS" ] && [ "$WARNINGS" != "null" ]; then
                echo "" >&2
                echo -e "${YELLOW}⚠️  Warnings:${NC}" >&2
                echo "$WARNINGS" >&2
            fi

            echo "" >&2
            echo -e "${GREEN}💾 Response saved to:${NC}" >&2
            echo "  - $OUTPUT_FILE" >&2
            echo "  - $LATEST_FILE (latest)" >&2
            echo "  - $RESPONSE_FILE (legacy)" >&2
            echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2
        fi
    else
        exit 1
    fi
fi