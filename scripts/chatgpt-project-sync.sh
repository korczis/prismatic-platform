#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# 🤖 ChatGPT Project Sync - Full Automation Suite
# ═══════════════════════════════════════════════════════════════════════════════
#
# Automatically syncs Prismatic Platform source archive to ChatGPT ecosystem.
# Supports multiple upload methods with intelligent fallback.
#
# METHODS (in priority order):
#   1. OpenAI Assistants API - Create/update Assistant with project files
#   2. Playwright automation - Upload to ChatGPT Projects UI (requires browser)
#   3. S3 backup - Store archive for manual retrieval
#
# USAGE:
#   ./scripts/chatgpt-project-sync.sh [OPTIONS]
#
# OPTIONS:
#   --archive FILE       Use existing archive instead of creating new one
#   --method METHOD      Force specific method: assistants|playwright|s3|all
#   --assistant-id ID    Update existing assistant instead of creating new
#   --project-name NAME  ChatGPT project name (default: prismatic)
#   --notify             Send notification on completion
#   --dry-run            Show what would be done without executing
#   --verbose            Verbose output
#   --help               Show this help
#
# ENVIRONMENT VARIABLES:
#   OPENAI_API_KEY       Required for Assistants API
#   CHATGPT_SESSION      Session token for Playwright (optional)
#   SLACK_WEBHOOK_URL    Slack notification webhook (optional)
#   AWS_S3_BUCKET        S3 bucket for backup (optional)
#   PRISMATIC_ASSISTANT_ID  Existing assistant to update (optional)
#
# ═══════════════════════════════════════════════════════════════════════════════
set -Eeuo pipefail

# Script setup
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_ROOT"

# Colors
if [[ -t 1 ]]; then
  RED='\033[0;31m' GREEN='\033[0;32m' YELLOW='\033[1;33m'
  BLUE='\033[0;34m' CYAN='\033[0;36m' MAGENTA='\033[0;35m'
  NC='\033[0m' BOLD='\033[1m'
else
  RED='' GREEN='' YELLOW='' BLUE='' CYAN='' MAGENTA='' NC='' BOLD=''
fi

# Logging functions
log() { echo -e "${CYAN}▸${NC} $1"; }
log_success() { echo -e "${GREEN}✓${NC} $1"; }
log_warn() { echo -e "${YELLOW}⚠${NC} $1"; }
log_error() { echo -e "${RED}✗${NC} $1"; }
log_header() { echo -e "\n${BOLD}${BLUE}═══ $1 ═══${NC}\n"; }
log_step() { echo -e "${MAGENTA}→${NC} $1"; }

# Configuration
ARCHIVE_FILE=""
METHOD="auto"
ASSISTANT_ID="${PRISMATIC_ASSISTANT_ID:-}"
PROJECT_NAME="prismatic"
NOTIFY=false
DRY_RUN=false
VERBOSE=false
TIMESTAMP=$(date +%Y%m%d-%H%M%S)

# Results tracking
declare -A RESULTS
RESULTS[assistants]="skipped"
RESULTS[playwright]="skipped"
RESULTS[s3]="skipped"

# ═══════════════════════════════════════════════════════════════════════════════
# Help
# ═══════════════════════════════════════════════════════════════════════════════

show_help() {
  cat << 'EOF'
╔══════════════════════════════════════════════════════════════════════════════╗
║  🤖 ChatGPT Project Sync - Full Automation Suite                             ║
║  Syncs Prismatic Platform to ChatGPT ecosystem                               ║
╚══════════════════════════════════════════════════════════════════════════════╝

USAGE:
  ./scripts/chatgpt-project-sync.sh [OPTIONS]

OPTIONS:
  --archive FILE       Use existing archive instead of creating new one
  --method METHOD      Force specific method: assistants|playwright|s3|all
  --assistant-id ID    Update existing assistant instead of creating new
  --project-name NAME  ChatGPT project name (default: prismatic)
  --notify             Send notification on completion
  --dry-run            Show what would be done without executing
  --verbose, -v        Verbose output
  -h, --help           Show this help

METHODS:
  assistants   OpenAI Assistants API (recommended, fully automated)
  playwright   Browser automation for ChatGPT Projects UI
  s3           Upload to S3 for backup/retrieval
  all          Try all methods

ENVIRONMENT VARIABLES:
  OPENAI_API_KEY          Required for Assistants API
  CHATGPT_SESSION         Session token for Playwright automation
  SLACK_WEBHOOK_URL       Slack webhook for notifications
  AWS_S3_BUCKET           S3 bucket name
  AWS_ACCESS_KEY_ID       AWS credentials
  AWS_SECRET_ACCESS_KEY   AWS credentials
  PRISMATIC_ASSISTANT_ID  Existing assistant ID to update

EXAMPLES:
  # Auto-detect best method and sync
  ./scripts/chatgpt-project-sync.sh

  # Use existing archive
  ./scripts/chatgpt-project-sync.sh --archive prismatic-platform-full-20260121.zip

  # Force Assistants API and notify
  ./scripts/chatgpt-project-sync.sh --method assistants --notify

  # Update existing assistant
  ./scripts/chatgpt-project-sync.sh --assistant-id asst_abc123

  # Dry run to see what would happen
  ./scripts/chatgpt-project-sync.sh --dry-run --verbose

EOF
  exit 0
}

# ═══════════════════════════════════════════════════════════════════════════════
# Argument parsing
# ═══════════════════════════════════════════════════════════════════════════════

while [[ $# -gt 0 ]]; do
  case $1 in
    --archive)
      ARCHIVE_FILE="$2"
      shift 2
      ;;
    --method)
      METHOD="$2"
      shift 2
      ;;
    --assistant-id)
      ASSISTANT_ID="$2"
      shift 2
      ;;
    --project-name)
      PROJECT_NAME="$2"
      shift 2
      ;;
    --notify)
      NOTIFY=true
      shift
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    --verbose|-v)
      VERBOSE=true
      shift
      ;;
    -h|--help)
      show_help
      ;;
    *)
      log_error "Unknown option: $1"
      exit 1
      ;;
  esac
done

# ═══════════════════════════════════════════════════════════════════════════════
# Utility functions
# ═══════════════════════════════════════════════════════════════════════════════

human_size() {
  local bytes="${1:-0}"
  if [ "$bytes" -gt 1073741824 ]; then
    printf "%.1fGB" "$(echo "scale=1; $bytes / 1073741824" | bc)"
  elif [ "$bytes" -gt 1048576 ]; then
    printf "%.1fMB" "$(echo "scale=1; $bytes / 1048576" | bc)"
  elif [ "$bytes" -gt 1024 ]; then
    printf "%.1fKB" "$(echo "scale=1; $bytes / 1024" | bc)"
  else
    echo "${bytes}B"
  fi
}

check_command() {
  command -v "$1" &>/dev/null
}

# ═══════════════════════════════════════════════════════════════════════════════
# Create archive if needed
# ═══════════════════════════════════════════════════════════════════════════════

create_archive() {
  log_header "Creating Source Archive"

  if [[ -n "$ARCHIVE_FILE" ]] && [[ -f "$ARCHIVE_FILE" ]]; then
    log "Using existing archive: $ARCHIVE_FILE"
    return 0
  fi

  log "Running pack-sources.sh..."

  local pack_args=("--manifest")

  if $VERBOSE; then
    pack_args+=("--verbose")
  fi

  if $DRY_RUN; then
    log_warn "DRY RUN: Would create archive with: ./scripts/pack-sources.sh ${pack_args[*]}"
    ARCHIVE_FILE="prismatic-platform-full-${TIMESTAMP}.zip"
    return 0
  fi

  if ! ./scripts/pack-sources.sh "${pack_args[@]}"; then
    log_error "Failed to create archive"
    return 1
  fi

  # Find the created archive
  ARCHIVE_FILE=$(ls -t prismatic-platform-*.zip 2>/dev/null | head -1)

  if [[ -z "$ARCHIVE_FILE" ]]; then
    log_error "Archive not found after creation"
    return 1
  fi

  local size
  size=$(stat -f%z "$ARCHIVE_FILE" 2>/dev/null || stat -c%s "$ARCHIVE_FILE" 2>/dev/null)
  log_success "Archive created: $ARCHIVE_FILE ($(human_size "$size"))"
}

# ═══════════════════════════════════════════════════════════════════════════════
# Method 1: OpenAI Assistants API
# ═══════════════════════════════════════════════════════════════════════════════

sync_via_assistants() {
  log_header "Method 1: OpenAI Assistants API"

  if [[ -z "${OPENAI_API_KEY:-}" ]]; then
    log_warn "OPENAI_API_KEY not set, skipping Assistants API"
    RESULTS[assistants]="skipped:no_api_key"
    return 1
  fi

  if $DRY_RUN; then
    log_warn "DRY RUN: Would upload $ARCHIVE_FILE to OpenAI and create/update assistant"
    RESULTS[assistants]="dry_run"
    return 0
  fi

  log_step "Uploading file to OpenAI..."

  # Upload file
  local upload_response
  upload_response=$(curl -s -X POST "https://api.openai.com/v1/files" \
    -H "Authorization: Bearer ${OPENAI_API_KEY}" \
    -F "purpose=assistants" \
    -F "file=@${ARCHIVE_FILE}" 2>&1)

  if ! echo "$upload_response" | grep -q '"id"'; then
    local error_msg
    error_msg=$(echo "$upload_response" | grep -o '"message": "[^"]*"' | cut -d'"' -f4 || echo "Unknown error")
    log_error "File upload failed: $error_msg"
    RESULTS[assistants]="failed:upload"
    return 1
  fi

  local file_id
  file_id=$(echo "$upload_response" | grep -o '"id": "file-[^"]*"' | cut -d'"' -f4)
  log_success "File uploaded: $file_id"

  # Create or update assistant
  if [[ -n "$ASSISTANT_ID" ]]; then
    log_step "Updating existing assistant: $ASSISTANT_ID"

    local update_response
    update_response=$(curl -s -X POST "https://api.openai.com/v1/assistants/${ASSISTANT_ID}" \
      -H "Authorization: Bearer ${OPENAI_API_KEY}" \
      -H "Content-Type: application/json" \
      -H "OpenAI-Beta: assistants=v2" \
      -d "{
        \"tool_resources\": {
          \"code_interpreter\": {
            \"file_ids\": [\"$file_id\"]
          }
        }
      }" 2>&1)

    if echo "$update_response" | grep -q '"id"'; then
      log_success "Assistant updated successfully"
      RESULTS[assistants]="success:updated:${ASSISTANT_ID}"
    else
      log_error "Failed to update assistant"
      RESULTS[assistants]="failed:update"
      return 1
    fi
  else
    log_step "Creating new assistant..."

    local create_response
    create_response=$(curl -s -X POST "https://api.openai.com/v1/assistants" \
      -H "Authorization: Bearer ${OPENAI_API_KEY}" \
      -H "Content-Type: application/json" \
      -H "OpenAI-Beta: assistants=v2" \
      -d "{
        \"name\": \"Prismatic Platform Assistant\",
        \"description\": \"AI assistant for Prismatic Platform development. Synced automatically from GitLab main branch.\",
        \"model\": \"gpt-4-turbo\",
        \"instructions\": \"You are an expert Elixir/Phoenix developer helping with the Prismatic Platform. Use the uploaded source archive to understand the codebase structure, patterns, and conventions. Follow the CLAUDE.md guidelines for all recommendations.\",
        \"tools\": [{\"type\": \"code_interpreter\"}, {\"type\": \"file_search\"}],
        \"tool_resources\": {
          \"code_interpreter\": {
            \"file_ids\": [\"$file_id\"]
          }
        }
      }" 2>&1)

    if echo "$create_response" | grep -q '"id"'; then
      local new_assistant_id
      new_assistant_id=$(echo "$create_response" | grep -o '"id": "asst_[^"]*"' | cut -d'"' -f4)
      log_success "Assistant created: $new_assistant_id"
      RESULTS[assistants]="success:created:${new_assistant_id}"

      # Save for future use
      echo "$new_assistant_id" > ".chatgpt-assistant-id"
      log "Assistant ID saved to .chatgpt-assistant-id"
    else
      log_error "Failed to create assistant"
      RESULTS[assistants]="failed:create"
      return 1
    fi
  fi

  return 0
}

# ═══════════════════════════════════════════════════════════════════════════════
# Method 2: Playwright Browser Automation
# ═══════════════════════════════════════════════════════════════════════════════

sync_via_playwright() {
  log_header "Method 2: Playwright Browser Automation"

  # Check if playwright is available
  if ! check_command npx; then
    log_warn "npx not available, skipping Playwright"
    RESULTS[playwright]="skipped:no_npx"
    return 1
  fi

  if [[ -z "${CHATGPT_SESSION:-}" ]]; then
    log_warn "CHATGPT_SESSION not set, skipping Playwright"
    log "To enable: export CHATGPT_SESSION='your-session-token'"
    RESULTS[playwright]="skipped:no_session"
    return 1
  fi

  if $DRY_RUN; then
    log_warn "DRY RUN: Would use Playwright to upload to ChatGPT Projects"
    RESULTS[playwright]="dry_run"
    return 0
  fi

  # Create Playwright script
  local playwright_script="$PROJECT_ROOT/.tmp/chatgpt-upload.mjs"
  mkdir -p "$PROJECT_ROOT/.tmp"

  cat > "$playwright_script" << 'PLAYWRIGHT_EOF'
import { chromium } from 'playwright';
import path from 'path';
import fs from 'fs';

const SESSION_TOKEN = process.env.CHATGPT_SESSION;
const PROJECT_NAME = process.env.PROJECT_NAME || 'prismatic';
const ARCHIVE_FILE = process.env.ARCHIVE_FILE;

if (!SESSION_TOKEN || !ARCHIVE_FILE) {
  console.error('Missing CHATGPT_SESSION or ARCHIVE_FILE');
  process.exit(1);
}

async function uploadToProject() {
  const browser = await chromium.launch({ headless: true });
  const context = await browser.newContext();

  // Set session cookie
  await context.addCookies([{
    name: '__Secure-next-auth.session-token',
    value: SESSION_TOKEN,
    domain: 'chat.openai.com',
    path: '/',
    secure: true,
    httpOnly: true
  }]);

  const page = await context.newPage();

  try {
    console.log('Navigating to ChatGPT...');
    await page.goto('https://chat.openai.com/', { waitUntil: 'networkidle' });

    // Wait for page to load
    await page.waitForTimeout(3000);

    // Navigate to projects
    console.log('Looking for projects...');
    await page.click('text=Projects');
    await page.waitForTimeout(2000);

    // Find or create project
    const projectSelector = `text=${PROJECT_NAME}`;
    const projectExists = await page.$(projectSelector);

    if (projectExists) {
      console.log(`Opening existing project: ${PROJECT_NAME}`);
      await page.click(projectSelector);
    } else {
      console.log(`Creating new project: ${PROJECT_NAME}`);
      await page.click('text=New project');
      await page.fill('input[placeholder*="name"]', PROJECT_NAME);
      await page.click('text=Create');
    }

    await page.waitForTimeout(2000);

    // Upload file
    console.log('Uploading file...');
    const fileInput = await page.$('input[type="file"]');
    if (fileInput) {
      await fileInput.setInputFiles(ARCHIVE_FILE);
      console.log('File upload initiated');
      await page.waitForTimeout(5000);  // Wait for upload
      console.log('Upload complete!');
    } else {
      // Try alternative upload button
      await page.click('text=Upload');
      const fileChooserPromise = page.waitForEvent('filechooser');
      await page.click('text=Upload file');
      const fileChooser = await fileChooserPromise;
      await fileChooser.setFiles(ARCHIVE_FILE);
      console.log('Upload complete!');
    }

    await page.waitForTimeout(3000);
    console.log('SUCCESS: File uploaded to ChatGPT Projects');

  } catch (error) {
    console.error('ERROR:', error.message);
    process.exit(1);
  } finally {
    await browser.close();
  }
}

uploadToProject();
PLAYWRIGHT_EOF

  log_step "Running Playwright upload..."

  export PROJECT_NAME ARCHIVE_FILE
  if npx playwright install chromium &>/dev/null && node "$playwright_script"; then
    log_success "Playwright upload successful"
    RESULTS[playwright]="success"
    rm -f "$playwright_script"
    return 0
  else
    log_error "Playwright upload failed"
    RESULTS[playwright]="failed"
    rm -f "$playwright_script"
    return 1
  fi
}

# ═══════════════════════════════════════════════════════════════════════════════
# Method 3: S3 Backup
# ═══════════════════════════════════════════════════════════════════════════════

sync_via_s3() {
  log_header "Method 3: S3 Backup"

  if [[ -z "${AWS_S3_BUCKET:-}" ]]; then
    log_warn "AWS_S3_BUCKET not set, skipping S3 backup"
    RESULTS[s3]="skipped:no_bucket"
    return 1
  fi

  if ! check_command aws; then
    log_warn "AWS CLI not available, skipping S3"
    RESULTS[s3]="skipped:no_aws_cli"
    return 1
  fi

  if $DRY_RUN; then
    log_warn "DRY RUN: Would upload to s3://${AWS_S3_BUCKET}/chatgpt-sync/"
    RESULTS[s3]="dry_run"
    return 0
  fi

  log_step "Uploading to S3..."

  local s3_path="s3://${AWS_S3_BUCKET}/chatgpt-sync/${TIMESTAMP}/$(basename "$ARCHIVE_FILE")"

  if aws s3 cp "$ARCHIVE_FILE" "$s3_path" --quiet; then
    log_success "Uploaded to: $s3_path"

    # Create latest symlink
    aws s3 cp "$ARCHIVE_FILE" "s3://${AWS_S3_BUCKET}/chatgpt-sync/latest.zip" --quiet
    log_success "Updated latest.zip symlink"

    # Generate presigned URL (valid 7 days)
    local presigned_url
    presigned_url=$(aws s3 presign "$s3_path" --expires-in 604800 2>/dev/null || echo "")

    if [[ -n "$presigned_url" ]]; then
      echo "$presigned_url" > ".chatgpt-s3-url"
      log "Presigned URL saved to .chatgpt-s3-url (valid 7 days)"
    fi

    RESULTS[s3]="success:${s3_path}"
    return 0
  else
    log_error "S3 upload failed"
    RESULTS[s3]="failed"
    return 1
  fi
}

# ═══════════════════════════════════════════════════════════════════════════════
# Notifications
# ═══════════════════════════════════════════════════════════════════════════════

send_notification() {
  if ! $NOTIFY; then
    return 0
  fi

  log_header "Sending Notifications"

  local status_emoji="✅"
  local status_text="Success"

  # Check if any method succeeded
  local success=false
  for method in assistants playwright s3; do
    if [[ "${RESULTS[$method]}" == success* ]]; then
      success=true
      break
    fi
  done

  if ! $success; then
    status_emoji="❌"
    status_text="Failed"
  fi

  # Slack notification
  if [[ -n "${SLACK_WEBHOOK_URL:-}" ]]; then
    log_step "Sending Slack notification..."

    local message="$status_emoji *ChatGPT Project Sync* - $status_text

*Archive:* \`$(basename "$ARCHIVE_FILE")\`
*Branch:* \`$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo 'unknown')\`
*Commit:* \`$(git rev-parse --short HEAD 2>/dev/null || echo 'unknown')\`

*Results:*
• Assistants API: ${RESULTS[assistants]}
• Playwright: ${RESULTS[playwright]}
• S3 Backup: ${RESULTS[s3]}"

    if $DRY_RUN; then
      log_warn "DRY RUN: Would send Slack notification"
    else
      curl -s -X POST "$SLACK_WEBHOOK_URL" \
        -H "Content-Type: application/json" \
        -d "{\"text\": \"$message\"}" >/dev/null && \
        log_success "Slack notification sent" || \
        log_warn "Slack notification failed"
    fi
  fi

  # GitLab comment (if in CI)
  if [[ -n "${CI_MERGE_REQUEST_IID:-}" ]] && [[ -n "${GITLAB_TOKEN:-}" ]]; then
    log_step "Adding GitLab MR comment..."

    local comment="## 🤖 ChatGPT Project Sync - $status_text

| Method | Result |
|--------|--------|
| Assistants API | ${RESULTS[assistants]} |
| Playwright | ${RESULTS[playwright]} |
| S3 Backup | ${RESULTS[s3]} |

**Archive:** \`$(basename "$ARCHIVE_FILE")\`"

    if ! $DRY_RUN; then
      curl -s --request POST \
        --header "PRIVATE-TOKEN: ${GITLAB_TOKEN}" \
        --header "Content-Type: application/json" \
        --data "{\"body\": \"$comment\"}" \
        "${CI_API_V4_URL}/projects/${CI_PROJECT_ID}/merge_requests/${CI_MERGE_REQUEST_IID}/notes" >/dev/null && \
        log_success "GitLab comment added" || \
        log_warn "GitLab comment failed"
    fi
  fi
}

# ═══════════════════════════════════════════════════════════════════════════════
# Generate report
# ═══════════════════════════════════════════════════════════════════════════════

generate_report() {
  log_header "Sync Report"

  echo -e "${BOLD}Archive:${NC}"
  echo -e "  File:   ${CYAN}$(basename "$ARCHIVE_FILE")${NC}"
  if [[ -f "$ARCHIVE_FILE" ]]; then
    local size
    size=$(stat -f%z "$ARCHIVE_FILE" 2>/dev/null || stat -c%s "$ARCHIVE_FILE" 2>/dev/null)
    echo -e "  Size:   ${CYAN}$(human_size "$size")${NC}"
  fi
  echo ""

  echo -e "${BOLD}Results:${NC}"
  for method in assistants playwright s3; do
    local result="${RESULTS[$method]}"
    local color="$YELLOW"
    local icon="○"

    if [[ "$result" == success* ]]; then
      color="$GREEN"
      icon="✓"
    elif [[ "$result" == failed* ]]; then
      color="$RED"
      icon="✗"
    elif [[ "$result" == dry_run ]]; then
      color="$BLUE"
      icon="◌"
    fi

    printf "  ${color}${icon}${NC} %-12s %s\n" "$method:" "$result"
  done
  echo ""

  # Overall status
  local success=false
  for method in assistants playwright s3; do
    if [[ "${RESULTS[$method]}" == success* ]]; then
      success=true
      break
    fi
  done

  if $success; then
    echo -e "${GREEN}${BOLD}✓ Sync completed successfully${NC}"
  elif $DRY_RUN; then
    echo -e "${BLUE}${BOLD}◌ Dry run completed${NC}"
  else
    echo -e "${RED}${BOLD}✗ All methods failed${NC}"
    return 1
  fi
}

# ═══════════════════════════════════════════════════════════════════════════════
# Main
# ═══════════════════════════════════════════════════════════════════════════════

main() {
  log_header "ChatGPT Project Sync"

  echo -e "${BOLD}Configuration:${NC}"
  echo -e "  Method:   ${CYAN}$METHOD${NC}"
  echo -e "  Project:  ${CYAN}$PROJECT_NAME${NC}"
  [[ -n "$ASSISTANT_ID" ]] && echo -e "  Assistant: ${CYAN}$ASSISTANT_ID${NC}"
  $DRY_RUN && echo -e "  Mode:     ${YELLOW}DRY RUN${NC}"
  $NOTIFY && echo -e "  Notify:   ${GREEN}enabled${NC}"
  echo ""

  # Create archive
  create_archive || exit 1

  # Run sync methods
  case "$METHOD" in
    assistants)
      sync_via_assistants
      ;;
    playwright)
      sync_via_playwright
      ;;
    s3)
      sync_via_s3
      ;;
    all)
      sync_via_assistants || true
      sync_via_playwright || true
      sync_via_s3 || true
      ;;
    auto|*)
      # Try methods in priority order, stop on first success
      if sync_via_assistants; then
        log "Assistants API succeeded, skipping other methods"
      elif sync_via_playwright; then
        log "Playwright succeeded"
      elif sync_via_s3; then
        log "S3 backup succeeded"
      fi
      ;;
  esac

  # Send notifications
  send_notification

  # Generate report
  generate_report
}

main "$@"
