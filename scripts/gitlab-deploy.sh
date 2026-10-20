#!/bin/bash
set -euo pipefail

# GitLab Deployment Automation Script
# Triggers and monitors GitLab CI/CD pipelines via API
#
# Usage:
#   ./scripts/gitlab-deploy.sh [environment] [action]
#
# Environment: staging, production
# Action: deploy, status, monitor, retry, cancel
#
# Required Environment Variables:
#   GITLAB_API_TOKEN   - GitLab personal or project access token
#   GITLAB_PROJECT_ID  - GitLab project ID (numeric)
#   GITLAB_API_URL     - GitLab API URL (default: https://gitlab.com/api/v4)

set -Eeuo pipefail

# Configuration
ENVIRONMENT="${1:-staging}"
ACTION="${2:-deploy}"
GITLAB_API_URL="${GITLAB_API_URL:-https://gitlab.com/api/v4}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions.
# They write to stderr: trigger_pipeline and get_latest_pipeline are called as
# `id=$(fn ...)`, and log lines on stdout were captured into the id (so a
# pipeline id read "[INFO] Triggering ...\n[SUCCESS] ...\n123") and an error
# message never reached the terminal (GitLab #2109).
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1" >&2
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1" >&2
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1" >&2
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1" >&2
}

# Validate configuration
validate_config() {
    log_info "Validating GitLab configuration..."

    if [ -z "${GITLAB_API_TOKEN:-}" ]; then
        log_error "GITLAB_API_TOKEN environment variable is not set"
        echo ""
        echo "To set it:"
        echo "  export GITLAB_API_TOKEN='your-gitlab-token'"
        echo ""
        echo "Get your token from: https://gitlab.com/-/profile/personal_access_tokens"
        echo "Required scopes: api, read_api, read_repository"
        exit 1
    fi

    if [ -z "${GITLAB_PROJECT_ID:-}" ]; then
        log_error "GITLAB_PROJECT_ID environment variable is not set"
        echo ""
        echo "To set it:"
        echo "  export GITLAB_PROJECT_ID='12345678'"
        echo ""
        echo "Find your project ID in GitLab project settings"
        exit 1
    fi

    log_success "Configuration validated"
}

# Make API request
api_request() {
    local method="$1"
    local endpoint="$2"
    local data="${3:-}"

    local url="${GITLAB_API_URL}${endpoint}"

    if [ "$method" = "GET" ]; then
        curl -s -H "PRIVATE-TOKEN: ${GITLAB_API_TOKEN}" "$url"
    elif [ "$method" = "POST" ]; then
        curl -s -X POST \
            -H "PRIVATE-TOKEN: ${GITLAB_API_TOKEN}" \
            -H "Content-Type: application/json" \
            -d "$data" \
            "$url"
    fi
}

# Get latest pipeline for branch
get_latest_pipeline() {
    local branch="$1"
    log_info "Getting latest pipeline for branch: $branch"

    local response
    response=$(api_request GET "/projects/${GITLAB_PROJECT_ID}/pipelines?ref=${branch}&per_page=1")

    # curl -s exits 0 on a 4xx, so an error body such as {"message": "401
    # Unauthorized"} arrives here. It is reported and fails the function;
    # only a list is read as "latest pipeline, or none".
    echo "$response" | python3 -c "
import sys, json
data = json.load(sys.stdin)
if not isinstance(data, list):
    sys.stderr.write('GitLab API error: %s\\n' % json.dumps(data))
    sys.exit(1)
print(data[0]['id'] if data else '')
"
}

# Print the id of the latest pipeline for a branch. Fails, with the reason
# logged, when the API call fails or the branch has no pipeline. Callers use
# `if ! id=$(latest_pipeline_or_fail ...)`: under `set -e` a bare assignment
# aborted before the "No pipeline found" branch could run (#2109).
latest_pipeline_or_fail() {
    local branch="$1"
    local pipeline_id

    if ! pipeline_id=$(get_latest_pipeline "$branch"); then
        log_error "Could not read the latest pipeline for branch: $branch"
        return 1
    fi
    if [ -z "$pipeline_id" ]; then
        log_warning "No pipeline found for branch: $branch"
        return 1
    fi
    echo "$pipeline_id"
}

# Get pipeline status
get_pipeline_status() {
    local pipeline_id="$1"

    local response
    response=$(api_request GET "/projects/${GITLAB_PROJECT_ID}/pipelines/${pipeline_id}")

    echo "$response"
}

# Trigger new pipeline
trigger_pipeline() {
    local branch="$1"
    local variables="${2:-{}}"

    log_info "Triggering pipeline on branch: $branch"

    local data
    data=$(cat <<EOF
{
  "ref": "$branch",
  "variables": $variables
}
EOF
)

    local response
    response=$(api_request POST "/projects/${GITLAB_PROJECT_ID}/pipeline" "$data")

    local pipeline_id
    pipeline_id=$(echo "$response" | python3 -c "import sys, json; print(json.load(sys.stdin).get('id', ''))")

    if [ -z "$pipeline_id" ]; then
        log_error "Failed to trigger pipeline"
        echo "$response" | python3 -m json.tool >&2 2>/dev/null || echo "$response" >&2
        return 1
    fi

    log_success "Pipeline triggered: #${pipeline_id}"
    echo "$pipeline_id"
}

# Monitor pipeline until completion
monitor_pipeline() {
    local pipeline_id="$1"
    local timeout="${2:-3600}"  # Default 1 hour
    local interval=10
    local elapsed=0

    log_info "Monitoring pipeline #${pipeline_id}..."

    while [ $elapsed -lt $timeout ]; do
        local response
        response=$(get_pipeline_status "$pipeline_id")

        local status
        status=$(echo "$response" | python3 -c "import sys, json; print(json.load(sys.stdin).get('status', 'unknown'))")

        case "$status" in
            "success")
                log_success "Pipeline #${pipeline_id} completed successfully!"
                return 0
                ;;
            "failed")
                log_error "Pipeline #${pipeline_id} failed!"
                show_failed_jobs "$pipeline_id"
                return 1
                ;;
            "canceled")
                log_warning "Pipeline #${pipeline_id} was canceled"
                return 2
                ;;
            "skipped")
                log_warning "Pipeline #${pipeline_id} was skipped"
                return 3
                ;;
            "running"|"pending"|"created")
                log_info "Status: $status (${elapsed}s elapsed)"
                sleep $interval
                elapsed=$((elapsed + interval))
                ;;
            *)
                log_warning "Unknown status: $status"
                sleep $interval
                elapsed=$((elapsed + interval))
                ;;
        esac
    done

    log_error "Pipeline monitoring timed out after ${timeout}s"
    return 4
}

# Show failed jobs
show_failed_jobs() {
    local pipeline_id="$1"

    log_info "Fetching failed jobs for pipeline #${pipeline_id}..."

    local response
    response=$(api_request GET "/projects/${GITLAB_PROJECT_ID}/pipelines/${pipeline_id}/jobs")

    echo "$response" | python3 -c "
import sys, json
jobs = json.load(sys.stdin)
failed = [j for j in jobs if j.get('status') == 'failed']
if failed:
    print('\nFailed jobs:')
    for job in failed:
        print(f\"  - {job['name']} (Stage: {job['stage']})\")
        print(f\"    URL: {job['web_url']}\")
"
}

# Retry pipeline
retry_pipeline() {
    local pipeline_id="$1"

    log_info "Retrying pipeline #${pipeline_id}..."

    local response
    response=$(api_request POST "/projects/${GITLAB_PROJECT_ID}/pipelines/${pipeline_id}/retry" "")

    local status
    status=$(echo "$response" | python3 -c "import sys, json; print(json.load(sys.stdin).get('status', 'unknown'))")

    log_success "Pipeline #${pipeline_id} retried. New status: $status"
}

# Cancel pipeline
cancel_pipeline() {
    local pipeline_id="$1"

    log_info "Canceling pipeline #${pipeline_id}..."

    local response
    response=$(api_request POST "/projects/${GITLAB_PROJECT_ID}/pipelines/${pipeline_id}/cancel" "")

    local status
    status=$(echo "$response" | python3 -c "import sys, json; print(json.load(sys.stdin).get('status', 'unknown'))")

    log_success "Pipeline #${pipeline_id} canceled. Status: $status"
}

# Show project info
show_project_info() {
    log_info "Fetching project information..."

    local response
    response=$(api_request GET "/projects/${GITLAB_PROJECT_ID}")

    echo "$response" | python3 -c "
import sys, json
project = json.load(sys.stdin)
print(f\"Project: {project.get('name_with_namespace', 'Unknown')}\")
print(f\"URL: {project.get('web_url', 'Unknown')}\")
print(f\"Default Branch: {project.get('default_branch', 'Unknown')}\")
print(f\"Visibility: {project.get('visibility', 'Unknown')}\")
"
}

# Deploy to environment
deploy() {
    local env="$1"

    case "$env" in
        "staging")
            local branch="develop"
            ;;
        "production")
            local branch="main"
            ;;
        *)
            log_error "Unknown environment: $env"
            echo "Supported environments: staging, production"
            return 1
            ;;
    esac

    log_info "Deploying to $env environment from branch: $branch"

    # Trigger pipeline with environment variable
    local variables='[{"key":"DEPLOY_ENV","value":"'$env'"}]'
    # Under `set -e` a failing `pipeline_id=$(...)` aborted the script at the
    # assignment, so the `$?` check that followed was unreachable (#2109).
    local pipeline_id
    if ! pipeline_id=$(trigger_pipeline "$branch" "$variables"); then
        log_error "Failed to trigger deployment pipeline"
        return 1
    fi

    # Monitor pipeline
    if monitor_pipeline "$pipeline_id" 3600; then
        log_success "Deployment to $env completed successfully!"
        return 0
    else
        log_error "Deployment to $env failed!"
        return 1
    fi
}

# Show status
show_status() {
    local env="${1:-staging}"

    case "$env" in
        "staging")
            local branch="develop"
            ;;
        "production")
            local branch="main"
            ;;
        *)
            local branch="$env"
            ;;
    esac

    log_info "Checking status for branch: $branch"

    local pipeline_id
    if ! pipeline_id=$(latest_pipeline_or_fail "$branch"); then
        return 1
    fi

    local response
    response=$(get_pipeline_status "$pipeline_id")

    echo "$response" | python3 -c "
import sys, json
pipeline = json.load(sys.stdin)
print(f\"Pipeline #${pipeline['id']}\")
print(f\"Status: {pipeline.get('status', 'unknown')}\")
print(f\"Branch: {pipeline.get('ref', 'unknown')}\")
print(f\"Created: {pipeline.get('created_at', 'unknown')}\")
print(f\"Updated: {pipeline.get('updated_at', 'unknown')}\")
print(f\"URL: {pipeline.get('web_url', 'unknown')}\")
"
}

# Main function
main() {
    echo "╔════════════════════════════════════════════════════════════╗"
    echo "║      GitLab Deployment Automation - Prismatic Platform     ║"
    echo "╚════════════════════════════════════════════════════════════╝"
    echo ""

    validate_config
    show_project_info
    echo ""

    case "$ACTION" in
        "deploy")
            deploy "$ENVIRONMENT"
            ;;
        "status")
            show_status "$ENVIRONMENT"
            ;;
        "monitor")
            local pipeline_id="${3:-}"
            if [ -z "$pipeline_id" ]; then
                pipeline_id=$(latest_pipeline_or_fail "${ENVIRONMENT}") || exit 1
            fi
            monitor_pipeline "$pipeline_id"
            ;;
        "retry")
            local pipeline_id="${3:-}"
            if [ -z "$pipeline_id" ]; then
                pipeline_id=$(latest_pipeline_or_fail "${ENVIRONMENT}") || exit 1
            fi
            retry_pipeline "$pipeline_id"
            ;;
        "cancel")
            local pipeline_id="${3:-}"
            if [ -z "$pipeline_id" ]; then
                pipeline_id=$(latest_pipeline_or_fail "${ENVIRONMENT}") || exit 1
            fi
            cancel_pipeline "$pipeline_id"
            ;;
        "trigger")
            local branch="${3:-develop}"
            trigger_pipeline "$branch"
            ;;
        *)
            echo "Usage: $0 [environment] [action] [options]"
            echo ""
            echo "Environment: staging, production (default: staging)"
            echo ""
            echo "Actions:"
            echo "  deploy     - Deploy to environment (default)"
            echo "  status     - Show latest pipeline status"
            echo "  monitor    - Monitor pipeline until completion [pipeline_id]"
            echo "  retry      - Retry failed pipeline [pipeline_id]"
            echo "  cancel     - Cancel running pipeline [pipeline_id]"
            echo "  trigger    - Trigger new pipeline [branch]"
            echo ""
            echo "Examples:"
            echo "  $0 staging deploy"
            echo "  $0 production status"
            echo "  $0 staging monitor 12345"
            echo "  $0 staging trigger develop"
            exit 1
            ;;
    esac
}

# Run main function
main "$@"
