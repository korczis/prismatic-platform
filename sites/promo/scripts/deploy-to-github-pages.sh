#!/bin/bash
# GitHub Pages Deployment Script
# Handles the complete build and deploy cycle for the promo site.
#
# Target resolution: TARGET env var picks the deploy preset (github|canonical|
# fly|gitlab|local). BASE_URL env var still overrides for ad-hoc builds.
# See targets.sh for the canonical URL per target.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROMO_DIR="$(dirname "$SCRIPT_DIR")"

# shellcheck source=targets.sh
source "$SCRIPT_DIR/targets.sh"

TARGET="${TARGET:-github}"
DEPLOY_DIR="${DEPLOY_DIR:-/private/tmp/prismatic-promo-fresh}"
GITHUB_REPO="${GITHUB_REPO:-$(resolve_deploy_repo "$TARGET")}"
GITHUB_REPO="${GITHUB_REPO:-git@github.com:prismatic-reality-com/prismatic-promo.git}"
BASE_URL="${BASE_URL:-$(resolve_base_url "$TARGET")}"

# Per-stage timing report. In CI ($GITHUB_RUN_ID set), write canonical path
# under sites/promo/scripts/ for actions/upload-artifact. Locally, write to
# the same path but it's gitignored — developer-readable, not committed.
TIMING_OUTPUT_PATH="${TIMING_OUTPUT_PATH:-$SCRIPT_DIR/last_build_timing.json}"
TIMING_STAGES_JSON=""

record_stage_timing() {
    local stage_name="$1"
    local start_seconds="$2"
    local end_seconds="$3"
    local duration=$((end_seconds - start_seconds))
    local entry
    entry=$(printf '"%s": {"duration_seconds": %d}' "$stage_name" "$duration")
    if [[ -z "$TIMING_STAGES_JSON" ]]; then
        TIMING_STAGES_JSON="$entry"
    else
        TIMING_STAGES_JSON="$TIMING_STAGES_JSON, $entry"
    fi
    echo "⏱  ${stage_name}: ${duration}s"
}

emit_timing_json() {
    local total_start="$1"
    local total_end="$2"
    local total=$((total_end - total_start))
    local timestamp
    timestamp="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    local commit
    commit="$(git -C "$PROMO_DIR/../.." rev-parse --short HEAD 2>/dev/null || echo unknown)"
    local run_id="${GITHUB_RUN_ID:-local}"

    cat > "$TIMING_OUTPUT_PATH" <<JSON
{
  "workflow": {
    "run_id": "$run_id",
    "timestamp": "$timestamp",
    "target": "$TARGET",
    "commit": "$commit"
  },
  "stages": { $TIMING_STAGES_JSON },
  "summary": {
    "total_duration_seconds": $total,
    "outcome": "success"
  }
}
JSON
    echo "📊 Timing report written to: $TIMING_OUTPUT_PATH"
}

echo "🚀 SUPREME COORDINATOR - GitHub Pages Deployment"
echo "================================================================"
echo "Source: $PROMO_DIR"
echo "Target: $TARGET"
echo "Deploy: $DEPLOY_DIR"
echo "Repo:   $GITHUB_REPO"
echo "URL:    $BASE_URL"
echo ""

# Function to ensure deploy directory exists (pre-build step: just mkdir).
# Git initialization runs AFTER the build because memory-efficient-build.sh
# starts with `rm -rf "$OUTPUT_DIR"` which would otherwise wipe the .git
# directory created here. Fix for the `fatal: not a git repository` race.
prepare_deploy_directory() {
    echo "📁 Preparing deployment directory..."
    mkdir -p "$DEPLOY_DIR"
    echo "✅ Deploy directory ready: $DEPLOY_DIR"
}

# Initialize git inside the freshly-built directory (post-build step).
# Pulls the remote's current main so we produce a normal commit history
# instead of an orphan tree that force-push rewrites every deploy.
initialize_git_in_build() {
    echo "🔧 Initializing git inside fresh build..."
    cd "$DEPLOY_DIR"

    if [[ ! -d ".git" ]]; then
        git init -q
        git remote add origin "$GITHUB_REPO"
    fi

    # Best-effort fetch; continue if remote unreachable (first deploy).
    git fetch origin main --depth=1 2>/dev/null || true

    # Attach to main without discarding the working tree we just built.
    if git rev-parse --verify --quiet refs/remotes/origin/main >/dev/null; then
        git reset --soft refs/remotes/origin/main 2>/dev/null || git checkout -B main
    else
        git checkout -B main
    fi

    echo "✅ Git ready"
}

# Function to build the site
build_site() {
    echo "🔨 Building site with memory-efficient strategy..."

    cd "$PROMO_DIR"

    # Ensure TailwindCSS is built
    echo "   Building TailwindCSS..."
    local tw_start=$SECONDS
    npx tailwindcss -i static/css/tailwind-input.css -o static/css/tailwind.css --minify
    record_stage_timing "asset-build" "$tw_start" "$SECONDS"

    # Use memory-efficient build strategy
    echo "   Running memory-efficient Zola build..."
    local zola_start=$SECONDS
    STRATEGY=fast ./scripts/memory-efficient-build.sh "$DEPLOY_DIR" "$BASE_URL"
    record_stage_timing "static-site-build" "$zola_start" "$SECONDS"

    echo "✅ Site built successfully"
}

# Function to deploy to GitHub Pages
deploy_to_github() {
    echo "🚀 Deploying to GitHub Pages..."

    # NDA gate at the push itself: whatever built $DEPLOY_DIR, nothing naming an investigated
    # subject or carrying a case dashboard reaches the public repository. Fails closed.
    node "$SCRIPT_DIR/nda-scan-output.mjs" "$DEPLOY_DIR" --require || {
        echo "❌ NDA gate refused the deploy (see findings above)" >&2
        exit 8
    }

    cd "$DEPLOY_DIR"

    # Add all files
    git add .

    # Check if there are changes to commit
    if git diff --staged --quiet; then
        echo "   No changes to deploy"
        return 0
    fi

    # Create deployment commit
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    local page_count
    page_count=$(find . -name "*.html" | wc -l)
    local file_count
    file_count=$(find . -type f | wc -l)

    git commit -m "deploy: $page_count pages, $file_count files - $timestamp

🚀 Automated deployment via memory-efficient build strategy
📊 Statistics:
   - HTML pages: $page_count
   - Total files: $file_count
   - Build time: $(date)
   - Strategy: Memory-efficient (no external link checking)

🎯 SUPREME COORDINATOR deployment complete"

    # Push to GitHub
    echo "   Pushing to GitHub..."
    local push_start=$SECONDS
    git push origin main --force-with-lease
    record_stage_timing "deploy-publish" "$push_start" "$SECONDS"

    echo "✅ Deployed successfully to GitHub Pages"
    echo "🌐 Site will be available at: $BASE_URL"
}

# Function to verify deployment
verify_deployment() {
    echo "🔍 Verifying deployment..."

    local max_attempts=30
    local attempt=1

    while [[ $attempt -le $max_attempts ]]; do
        echo "   Attempt $attempt/$max_attempts - checking $BASE_URL"

        if curl -s -f "$BASE_URL" >/dev/null; then
            echo "✅ Site is live and responding"
            return 0
        fi

        echo "   Site not ready yet, waiting 10 seconds..."
        sleep 10
        attempt=$((attempt + 1))
    done

    echo "⚠️  Site verification timed out, but deployment may still succeed"
    echo "   Check manually: $BASE_URL"
    return 1
}

# Main execution
main() {
    echo "🎯 Starting deployment process..."
    echo ""

    local total_start=$SECONDS

    # Check prerequisites
    if ! command -v zola >/dev/null 2>&1; then
        echo "❌ Error: Zola not installed"
        echo "   Install: https://www.getzola.org/documentation/getting-started/installation/"
        exit 1
    fi

    if ! command -v npx >/dev/null 2>&1; then
        echo "❌ Error: Node.js/npm not installed"
        exit 1
    fi

    # Execute deployment steps
    # Order: mkdir deploy dir → build into it → init git → commit+push → verify
    # (Git init is AFTER build because memory-efficient-build.sh wipes the
    # output dir at its start, which would destroy a pre-initialized .git.)
    prepare_deploy_directory
    echo ""

    build_site
    echo ""

    initialize_git_in_build
    echo ""

    deploy_to_github
    echo ""

    verify_deployment
    echo ""

    emit_timing_json "$total_start" "$SECONDS"
    echo ""

    echo "🎉 SUPREME COORDINATOR - Deployment Mission Complete"
    echo "================================================================"
    echo "✅ Site deployed successfully"
    echo "🌐 Live at: $BASE_URL"
    echo "📊 GitHub Pages: https://github.com/korczis/prismatic-promo"
    echo ""
    echo "📈 Deployment statistics:"
    cd "$DEPLOY_DIR"
    echo "   HTML pages: $(find . -name '*.html' | wc -l)"
    echo "   Total files: $(find . -type f | wc -l)"
    echo "   Repository size: $(du -sh .)"
}

# Handle script arguments
case "${1:-}" in
    "--help"|"-h")
        echo "GitHub Pages Deployment Script"
        echo ""
        echo "Usage: $0 [command]"
        echo ""
        echo "Commands:"
        echo "  deploy (default)  Complete build and deployment"
        echo "  build-only        Build site without deployment"
        echo "  deploy-only       Deploy existing build"
        echo ""
        echo "Environment variables:"
        echo "  DEPLOY_DIR        Deployment directory (default: /private/tmp/prismatic-promo-fresh)"
        echo "  GITHUB_REPO       GitHub repository (default: git@github.com:korczis/prismatic-promo.git)"
        echo "  BASE_URL          Site base URL (default: https://prismatic-reality-com.github.io/prismatic-promo)"
        exit 0
        ;;
    "build-only")
        build_site
        ;;
    "deploy-only")
        # deploy-only assumes a previously-built tree already exists in $DEPLOY_DIR.
        # Skip mkdir (dir is there), skip build, just init git + push.
        initialize_git_in_build
        deploy_to_github
        verify_deployment
        ;;
    "deploy"|*)
        main
        ;;
esac