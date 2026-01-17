#!/usr/bin/env bash
# ============================================================================
# ARCHER SUPREME - Final Analysis Output Automation Script
# ============================================================================
# Purpose: Automatically fetch final analysis output from Sparkline API
# No manual JWT handling, no Swagger UI, just results
#
# Usage:
#   BASE_URL=https://sparkline.fly.dev \
#   EMAIL=user@example.com \
#   PASSWORD=yourpassword \
#   TEXT="Your content to analyze" \
#   ./scripts/fetch_analysis_output.sh
#
# Optional:
#   IMAGE_URL="https://example.com/image.jpg"  # For image analysis
#   PLATFORM="linkedin"                         # Default: twitter
#
# Output files created:
#   - out/[timestamp]_login.json        # Login response
#   - out/[timestamp]_create.json       # Analysis creation response
#   - out/[timestamp]_poll_[N].json    # Each polling response
#   - out/[timestamp]_final.json       # FINAL RESULT (what you want)
# ============================================================================

set -euo pipefail

# ============================================================================
# CONFIGURATION
# ============================================================================

# Environment detection
if [[ -z "${BASE_URL:-}" ]]; then
    echo "❌ BASE_URL environment variable required"
    echo "Example: BASE_URL=https://sparkline.fly.dev"
    exit 1
fi

if [[ -z "${EMAIL:-}" ]]; then
    echo "❌ EMAIL environment variable required"
    exit 1
fi

if [[ -z "${PASSWORD:-}" ]]; then
    echo "❌ PASSWORD environment variable required"
    exit 1
fi

# Support both TEXT and TEXT_FILE (file takes precedence)
if [[ -n "${TEXT_FILE:-}" ]]; then
    if [[ ! -f "$TEXT_FILE" ]]; then
        echo "❌ TEXT_FILE specified but file not found: $TEXT_FILE"
        exit 1
    fi
    TEXT=$(cat "$TEXT_FILE")
    echo "ℹ️  Loaded content from file: $TEXT_FILE"
elif [[ -z "${TEXT:-}" ]]; then
    echo "❌ TEXT or TEXT_FILE environment variable required"
    echo "Example: TEXT='This is my content to analyze'"
    echo "    or:  TEXT_FILE='/path/to/content.txt'"
    exit 1
fi

# Optional parameters
PLATFORM="${PLATFORM:-twitter}"
IMAGE_URL="${IMAGE_URL:-}"
INTERPRET="${INTERPRET:-false}"

# Timestamp for file naming
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

# Environment name for file prefix
ENV_NAME="unknown"
if [[ "$BASE_URL" == *"sparkline.fly.dev"* ]]; then
    ENV_NAME="prod"
elif [[ "$BASE_URL" == *"viral.expert"* ]]; then
    ENV_NAME="staging"
elif [[ "$BASE_URL" == *"localhost"* ]]; then
    ENV_NAME="local"
fi

# Output directory
OUT_DIR="out"
mkdir -p "$OUT_DIR"

# ============================================================================
# COLORS & FORMATTING
# ============================================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# ============================================================================
# HELPER FUNCTIONS
# ============================================================================

log_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

log_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

log_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

log_error() {
    echo -e "${RED}❌ $1${NC}"
}

log_progress() {
    echo -e "${CYAN}⏳ $1${NC}"
}

# Save response and check status
save_response() {
    local response="$1"
    local filename="$2"
    local expected_status="$3"

    # Save full response
    echo "$response" > "$OUT_DIR/${filename}"

    # Extract HTTP status code (last 3 digits after final newline)
    local http_status=$(echo "$response" | tail -n 1)

    # Extract body (everything except last line)
    local body=$(echo "$response" | sed '$d')

    # Save just the body for easier reading
    echo "$body" > "$OUT_DIR/${filename%.json}_body.json"

    # Validate status
    if [[ "$http_status" != "$expected_status" ]]; then
        log_error "Expected HTTP $expected_status but got $http_status"
        log_error "Response saved to: $OUT_DIR/${filename}"
        echo "$body" | jq -r '.error.message // .message // .' 2>/dev/null || echo "$body"
        exit 1
    fi

    echo "$body"
}

# ============================================================================
# MAIN WORKFLOW
# ============================================================================

echo "============================================================================"
echo "🏹 ARCHER SUPREME - Final Analysis Output Automation"
echo "============================================================================"
echo "Environment: $ENV_NAME ($BASE_URL)"
echo "User: $EMAIL"
echo "Platform: $PLATFORM"
if [[ -n "$IMAGE_URL" ]]; then
    echo "Image: $IMAGE_URL"
fi
echo "============================================================================"
echo ""

# ============================================================================
# STEP 1: LOGIN
# ============================================================================

log_progress "Logging in..."

LOGIN_RESPONSE=$(curl -s -w "\n%{http_code}" -X POST \
    "${BASE_URL}/api/v1/auth/login" \
    -H "Content-Type: application/json" \
    -H "Accept: application/json" \
    -d '{
        "email": "'"$EMAIL"'",
        "password": "'"$PASSWORD"'"
    }')

LOGIN_BODY=$(save_response "$LOGIN_RESPONSE" "${ENV_NAME}_${TIMESTAMP}_login.json" "200")

# Extract JWT token
JWT_TOKEN=$(echo "$LOGIN_BODY" | jq -r '.data.tokens.access_token // .data.access_token // empty')

if [[ -z "$JWT_TOKEN" ]]; then
    log_error "Failed to extract JWT token from login response"
    exit 1
fi

log_success "Logged in successfully"
# Redact token for security (only show first 20 chars)
log_info "JWT Token: ${JWT_TOKEN:0:20}..."

# Handle workspace ID - try multiple approaches
# 1. Try to extract from login response (may not exist in current API)
WORKSPACE_ID=$(echo "$LOGIN_BODY" | jq -r '.data.user.default_workspace_id // .data.workspace_id // empty')

if [[ -z "$WORKSPACE_ID" ]]; then
    # 2. Check for environment variable override
    if [[ -n "${OVERRIDE_WORKSPACE_ID:-}" ]]; then
        WORKSPACE_ID="$OVERRIDE_WORKSPACE_ID"
        log_info "Using workspace ID from environment: $WORKSPACE_ID"
    else
        # 3. Try to fetch user's workspaces
        log_progress "Fetching user workspaces..."

        WORKSPACES_RESPONSE=$(curl -s -w "\n%{http_code}" -X GET \
            "${BASE_URL}/api/v1/workspaces" \
            -H "Authorization: Bearer ${JWT_TOKEN}" \
            -H "Accept: application/json")

        # Check if request succeeded
        HTTP_STATUS=$(echo "$WORKSPACES_RESPONSE" | tail -n 1)
        if [[ "$HTTP_STATUS" == "200" ]]; then
            WORKSPACES_BODY=$(echo "$WORKSPACES_RESPONSE" | sed '$d')
            # Save workspaces for debugging
            echo "$WORKSPACES_BODY" > "$OUT_DIR/${ENV_NAME}_${TIMESTAMP}_workspaces.json"

            # Extract first workspace ID as default
            WORKSPACE_ID=$(echo "$WORKSPACES_BODY" | jq -r '.data[0].id // empty')

            if [[ -n "$WORKSPACE_ID" ]]; then
                log_success "Using first workspace: $WORKSPACE_ID"
            fi
        else
            log_warning "Could not fetch workspaces (HTTP $HTTP_STATUS)"
        fi

        # Final check
        if [[ -z "$WORKSPACE_ID" ]]; then
            log_error "Failed to determine workspace ID"
            log_warning "Set OVERRIDE_WORKSPACE_ID environment variable with your workspace UUID"
            log_info "Example: OVERRIDE_WORKSPACE_ID=550e8400-e29b-41d4-a716-446655440000"
            exit 1
        fi
    fi
fi

log_info "Workspace ID: $WORKSPACE_ID"
echo ""

# ============================================================================
# STEP 2: CREATE ANALYSIS
# ============================================================================

log_progress "Creating analysis..."

# Build request body SAFELY using jq to handle escaping
if command -v jq &> /dev/null; then
    # Primary method: Use jq for safe JSON construction
    if [[ -n "$IMAGE_URL" ]]; then
        CREATE_BODY=$(jq -n \
            --arg content "$TEXT" \
            --arg platform "$PLATFORM" \
            --arg image_url "$IMAGE_URL" \
            '{content: $content, platform: $platform, image_url: $image_url}')
    else
        CREATE_BODY=$(jq -n \
            --arg content "$TEXT" \
            --arg platform "$PLATFORM" \
            '{content: $content, platform: $platform}')
    fi
elif command -v python3 &> /dev/null || command -v python &> /dev/null; then
    # Fallback method: Use Python for JSON construction
    PYTHON_CMD=$(command -v python3 || command -v python)
    if [[ -n "$IMAGE_URL" ]]; then
        CREATE_BODY=$(TEXT="$TEXT" PLATFORM="$PLATFORM" IMAGE_URL="$IMAGE_URL" $PYTHON_CMD -c '
import json, os
print(json.dumps({
    "content": os.environ["TEXT"],
    "platform": os.environ["PLATFORM"],
    "image_url": os.environ["IMAGE_URL"]
}))')
    else
        CREATE_BODY=$(TEXT="$TEXT" PLATFORM="$PLATFORM" $PYTHON_CMD -c '
import json, os
print(json.dumps({
    "content": os.environ["TEXT"],
    "platform": os.environ["PLATFORM"]
}))')
    fi
else
    log_error "Neither jq nor python found. Cannot safely construct JSON."
    log_error "Please install jq: brew install jq (macOS) or apt-get install jq (Linux)"
    exit 1
fi

# Create analysis using JWT endpoint
CREATE_RESPONSE=$(curl -s -w "\n%{http_code}" -X POST \
    "${BASE_URL}/api/v1/analyze_jwt?interpret=${INTERPRET}" \
    -H "Authorization: Bearer ${JWT_TOKEN}" \
    -H "X-Workspace-ID: ${WORKSPACE_ID}" \
    -H "Content-Type: application/json" \
    -H "Accept: application/json" \
    -d "$CREATE_BODY")

CREATE_BODY=$(save_response "$CREATE_RESPONSE" "${ENV_NAME}_${TIMESTAMP}_create.json" "202")

# Extract analysis ID and permalink
ANALYSIS_ID=$(echo "$CREATE_BODY" | jq -r '.data.id // empty')
PERMALINK=$(echo "$CREATE_BODY" | jq -r '.data.permalink // empty')

if [[ -z "$ANALYSIS_ID" ]]; then
    log_error "Failed to extract analysis ID from creation response"
    exit 1
fi

log_success "Analysis created"
log_info "Analysis ID: $ANALYSIS_ID"
log_info "Permalink: $PERMALINK"
echo ""

# ============================================================================
# STEP 3: POLL FOR COMPLETION
# ============================================================================

log_progress "Polling for analysis completion..."

MAX_ATTEMPTS=30  # 60 seconds total (2 seconds per attempt)
POLL_INTERVAL=2
ATTEMPT=0

while [[ $ATTEMPT -lt $MAX_ATTEMPTS ]]; do
    ATTEMPT=$((ATTEMPT + 1))

    # Poll using canonical format for complete data
    POLL_RESPONSE=$(curl -s -w "\n%{http_code}" -X GET \
        "${BASE_URL}/api/v1/analyses/${ANALYSIS_ID}?format=canonical" \
        -H "Authorization: Bearer ${JWT_TOKEN}" \
        -H "X-Workspace-ID: ${WORKSPACE_ID}" \
        -H "Accept: application/json")

    POLL_BODY=$(save_response "$POLL_RESPONSE" "${ENV_NAME}_${TIMESTAMP}_poll_${ATTEMPT}.json" "200")

    # Check if we have the analysis result (canonical format check)
    HAS_META=$(echo "$POLL_BODY" | jq -r 'has("meta")')
    HAS_ANALYSIS=$(echo "$POLL_BODY" | jq -r 'has("analysis")')

    if [[ "$HAS_META" == "true" && "$HAS_ANALYSIS" == "true" ]]; then
        # We have the final result in canonical format
        log_success "Analysis completed!"

        # Save final result
        echo "$POLL_BODY" > "$OUT_DIR/${ENV_NAME}_${TIMESTAMP}_final.json"
        echo "$POLL_BODY" > "$OUT_DIR/${ENV_NAME}_final.json"  # Also save without timestamp for convenience

        # Pretty print for display
        echo ""
        echo "============================================================================"
        echo "📊 ANALYSIS COMPLETE"
        echo "============================================================================"

        # Extract key metrics
        VIRALITY_SCORE=$(echo "$POLL_BODY" | jq -r '.analysis.virality_score.total // "N/A"')
        CONFIDENCE=$(echo "$POLL_BODY" | jq -r '.analysis.confidence.overall // "N/A"')
        PLATFORMS=$(echo "$POLL_BODY" | jq -r '.analysis.platforms | keys | join(", ")' 2>/dev/null || echo "N/A")

        echo "Virality Score: $VIRALITY_SCORE"
        echo "Confidence: $CONFIDENCE"
        echo "Platforms Analyzed: $PLATFORMS"
        echo ""
        echo "============================================================================"
        echo "📁 OUTPUT FILES CREATED:"
        echo "============================================================================"
        echo "✅ Final Result:    $OUT_DIR/${ENV_NAME}_final.json"
        echo "✅ Timestamped:     $OUT_DIR/${ENV_NAME}_${TIMESTAMP}_final.json"
        echo "📄 Login Response:  $OUT_DIR/${ENV_NAME}_${TIMESTAMP}_login.json"
        echo "📄 Create Response: $OUT_DIR/${ENV_NAME}_${TIMESTAMP}_create.json"
        echo "📄 Poll Attempts:   $OUT_DIR/${ENV_NAME}_${TIMESTAMP}_poll_*.json"
        echo ""
        echo "============================================================================"
        log_success "Mission Accomplished! Send ${ENV_NAME}_final.json to your team."
        echo "============================================================================"
        exit 0
    else
        # Still processing or in wrapper format
        STATUS=$(echo "$POLL_BODY" | jq -r '.data.status // "unknown"' 2>/dev/null || echo "pending")

        if [[ "$STATUS" == "failed" || "$STATUS" == "error" ]]; then
            log_error "Analysis failed with status: $STATUS"
            ERROR_MSG=$(echo "$POLL_BODY" | jq -r '.data.error.message // .data.error // "Unknown error"')
            log_error "Error: $ERROR_MSG"
            exit 1
        fi

        echo -ne "\r${CYAN}⏳ Attempt $ATTEMPT/$MAX_ATTEMPTS - Status: $STATUS ${NC}"
        sleep $POLL_INTERVAL
    fi
done

echo ""
log_warning "Analysis still pending after $((MAX_ATTEMPTS * POLL_INTERVAL)) seconds"
log_info "Last response saved to: $OUT_DIR/${ENV_NAME}_${TIMESTAMP}_poll_${ATTEMPT}.json"
log_info "The analysis might still be processing. Try running the script again in a minute."
exit 1