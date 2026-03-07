#!/bin/bash
set -euo pipefail
# =============================================================================
# Vercel Deployment Script for Prismatic Platform
# =============================================================================
# Deploys static/frontend components of Prismatic Platform to Vercel,
# primarily the promo site and any standalone frontend applications.
#
# Usage:
#   ./scripts/deploy/vercel-deploy.sh [environment] [options]
#
# Environments: development, staging, production
# Options: --dry-run, --verbose, --rollback, --no-health-check, --skip-tests, --skip-build
#
# Vercel Resources:
# - Static site deployment
# - CDN distribution
# - Custom domains
# - Environment variables
# - Build optimization
# - Preview deployments
# =============================================================================

set -Eeuo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')

# Vercel Configuration
VERCEL_PROJECT=""
VERCEL_TEAM=""
VERCEL_DOMAIN=""
DEPLOY_TARGET=""

# Application Configuration
APP_NAME="prismatic"
ENVIRONMENT="${1:-development}"
DRY_RUN=false
VERBOSE=false
ROLLBACK=false
HEALTH_CHECK=true
RUN_TESTS=true
SKIP_BUILD=false

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m' # No Color

# Logging functions
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

print_step() {
    echo -e "${BLUE}==>${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_info() {
    echo -e "${CYAN}[INFO]${NC} $1"
}

print_header() {
    echo ""
    echo -e "${MAGENTA}=============================================================================${NC}"
    echo -e "${MAGENTA} $1${NC}"
    echo -e "${MAGENTA}=============================================================================${NC}"
    echo ""
}

# Parse command line options
parse_options() {
    while [[ $# -gt 1 ]]; do
        case $2 in
            --dry-run)
                DRY_RUN=true
                shift
                ;;
            --verbose)
                VERBOSE=true
                shift
                ;;
            --rollback)
                ROLLBACK=true
                shift
                ;;
            --no-health-check)
                HEALTH_CHECK=false
                shift
                ;;
            --skip-tests)
                RUN_TESTS=false
                shift
                ;;
            --skip-build)
                SKIP_BUILD=true
                shift
                ;;
            --help)
                show_help
                exit 0
                ;;
            *)
                print_warning "Unknown option: $2"
                shift
                ;;
        esac
    done
}

# Show help information
show_help() {
    cat << 'EOF'
Vercel Deployment Script for Prismatic Platform
===============================================

USAGE:
  ./scripts/deploy/vercel-deploy.sh [environment] [options]

ENVIRONMENTS:
  development Preview deployment
  staging     Staging deployment with custom domain
  production  Production deployment

OPTIONS:
  --dry-run          Show what would be deployed without executing
  --verbose          Enable verbose vercel CLI output
  --rollback         Rollback to previous deployment
  --no-health-check  Skip post-deployment health checks
  --skip-tests       Skip test suite execution
  --skip-build       Skip build process (use existing build)
  --help             Show this help information

PREREQUISITES:
  - Vercel CLI installed and authenticated
  - Node.js and npm installed
  - Zola static site generator (for promo site)

EXAMPLES:
  ./scripts/deploy/vercel-deploy.sh staging
  ./scripts/deploy/vercel-deploy.sh production --verbose
  ./scripts/deploy/vercel-deploy.sh development --dry-run

VERCEL RESOURCES:
  - Project: prismatic-promo (or configured project)
  - Domains: Custom domains for staging/production
  - Build: Static site generation and optimization
  - CDN: Global content delivery network
EOF
}

# Initialize Vercel configuration
initialize_vercel_config() {
    print_step "Initializing Vercel configuration..."

    # Default to promo site deployment
    DEPLOY_TARGET="$PROJECT_ROOT/sites/promo"

    # Set configuration based on environment
    case "$ENVIRONMENT" in
        production)
            VERCEL_PROJECT="prismatic-promo"
            VERCEL_DOMAIN="prismatic.com"
            ;;
        staging)
            VERCEL_PROJECT="prismatic-promo-staging"
            VERCEL_DOMAIN="staging.prismatic.com"
            ;;
        development|preview)
            VERCEL_PROJECT="prismatic-promo-dev"
            VERCEL_DOMAIN=""  # Use Vercel-generated URL
            ;;
        *)
            print_error "Unknown environment: $ENVIRONMENT"
            return 1
            ;;
    esac

    # Check if promo site exists
    if [[ ! -d "$DEPLOY_TARGET" ]]; then
        print_error "Promo site not found at: $DEPLOY_TARGET"
        print_info "This script is designed to deploy the promo site to Vercel"
        return 1
    fi

    print_info "Deploy Target: $DEPLOY_TARGET"
    print_info "Vercel Project: $VERCEL_PROJECT"
    print_info "Vercel Domain: ${VERCEL_DOMAIN:-auto-generated}"

    print_success "Vercel configuration initialized"
}

# Check Vercel prerequisites
check_vercel_prerequisites() {
    print_step "Checking Vercel prerequisites..."

    # Check Vercel CLI
    if ! command -v vercel &> /dev/null; then
        print_error "Vercel CLI not installed"
        print_info "Install with: npm install -g vercel"
        return 1
    fi

    # Check authentication
    if ! vercel whoami &> /dev/null; then
        print_error "Not authenticated with Vercel"
        print_info "Run: vercel login"
        return 1
    fi

    # Check Node.js and npm
    if ! command -v node &> /dev/null; then
        print_error "Node.js not installed"
        return 1
    fi

    if ! command -v npm &> /dev/null; then
        print_error "npm not installed"
        return 1
    fi

    # Check Zola for promo site
    if [[ "$DEPLOY_TARGET" == *"promo"* ]] && ! command -v zola &> /dev/null; then
        print_error "Zola not installed (required for promo site)"
        print_info "Install from: https://www.getzola.org/documentation/getting-started/installation/"
        return 1
    fi

    print_success "Vercel prerequisites check passed"
}

# Setup Vercel project configuration
setup_vercel_project() {
    print_step "Setting up Vercel project configuration..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would setup Vercel project"
        return 0
    fi

    cd "$DEPLOY_TARGET"

    # Create vercel.json if it doesn't exist
    if [[ ! -f "vercel.json" ]]; then
        print_step "Creating vercel.json configuration..."

        cat > vercel.json << EOF
{
  "version": 2,
  "name": "$VERCEL_PROJECT",
  "builds": [
    {
      "src": "package.json",
      "use": "@vercel/static-build",
      "config": {
        "distDir": "public"
      }
    }
  ],
  "routes": [
    {
      "src": "/(.*)",
      "dest": "/\$1"
    }
  ],
  "headers": [
    {
      "source": "/(.*)",
      "headers": [
        {
          "key": "X-Content-Type-Options",
          "value": "nosniff"
        },
        {
          "key": "X-Frame-Options",
          "value": "DENY"
        },
        {
          "key": "X-XSS-Protection",
          "value": "1; mode=block"
        }
      ]
    },
    {
      "source": "/static/(.*)",
      "headers": [
        {
          "key": "Cache-Control",
          "value": "public, max-age=31536000, immutable"
        }
      ]
    }
  ],
  "cleanUrls": true,
  "trailingSlash": false
}
EOF
    fi

    # Create package.json if it doesn't exist
    if [[ ! -f "package.json" ]]; then
        print_step "Creating package.json for build process..."

        cat > package.json << EOF
{
  "name": "prismatic-promo",
  "version": "1.0.0",
  "description": "Prismatic Platform promotional site",
  "scripts": {
    "build": "npm run css:build && zola build",
    "css:build": "npx tailwindcss -i static/css/tailwind-input.css -o static/css/tailwind.css --minify",
    "dev": "zola serve",
    "vercel-build": "npm run build"
  },
  "devDependencies": {
    "tailwindcss": "^3.4.0",
    "@tailwindcss/typography": "^0.5.0",
    "@tailwindcss/forms": "^0.5.0"
  },
  "keywords": [
    "prismatic",
    "ai",
    "platform",
    "zola",
    "static-site"
  ],
  "author": "Tomáš Korcak",
  "license": "GHL"
}
EOF
    fi

    # Install dependencies if package.json was created or missing node_modules
    if [[ ! -d "node_modules" ]]; then
        print_step "Installing dependencies..."
        npm install
    fi

    print_success "Vercel project configuration completed"
}

# Build the site
build_site() {
    if [[ "$SKIP_BUILD" == "true" ]]; then
        print_info "Skipping site build"
        return 0
    fi

    print_step "Building site..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would build site"
        return 0
    fi

    cd "$DEPLOY_TARGET"

    # Clean previous builds
    rm -rf public/

    # Build CSS
    print_step "Building TailwindCSS..."
    npm run css:build

    # Build site with Zola
    print_step "Building site with Zola..."
    zola build

    # Validate build output
    if [[ ! -d "public" ]]; then
        print_error "Build failed - no public directory created"
        return 1
    fi

    local page_count
    page_count=$(find public -name "*.html" | wc -l)
    print_info "Generated $page_count HTML pages"

    print_success "Site build completed"
}

# Deploy to Vercel
deploy_to_vercel() {
    print_step "Deploying to Vercel..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would deploy to Vercel"
        return 0
    fi

    cd "$DEPLOY_TARGET"

    local deploy_options=()

    # Set deployment target
    case "$ENVIRONMENT" in
        production)
            deploy_options+=("--prod")
            print_warning "Deploying to PRODUCTION!"
            read -p "Press ENTER to continue or Ctrl+C to abort..." -r
            ;;
        staging)
            deploy_options+=("--target" "staging")
            ;;
        development|preview)
            # Preview deployment (default)
            ;;
    esac

    # Add verbose flag if requested
    if [[ "$VERBOSE" == "true" ]]; then
        deploy_options+=("--debug")
    fi

    # Add project name if configured
    if [[ -n "$VERCEL_PROJECT" ]]; then
        deploy_options+=("--name" "$VERCEL_PROJECT")
    fi

    # Execute deployment
    print_step "Executing Vercel deployment..."
    local deployment_url
    deployment_url=$(vercel "${deploy_options[@]}" --confirm)

    if [[ -n "$deployment_url" ]]; then
        print_success "Deployment completed: $deployment_url"
        export DEPLOYMENT_URL="$deployment_url"
    else
        print_error "Deployment failed - no URL returned"
        return 1
    fi

    # Assign custom domain for staging/production
    if [[ -n "$VERCEL_DOMAIN" && "$ENVIRONMENT" != "development" ]]; then
        print_step "Assigning custom domain..."
        vercel domains add "$VERCEL_DOMAIN" --confirm || {
            print_warning "Custom domain assignment failed or already exists"
        }

        vercel alias set "$deployment_url" "$VERCEL_DOMAIN" --confirm || {
            print_warning "Domain alias failed"
        }
    fi
}

# Perform health checks
perform_health_checks() {
    if [[ "$HEALTH_CHECK" == "false" ]]; then
        print_info "Health checks skipped"
        return 0
    fi

    print_step "Performing health checks..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would perform health checks"
        return 0
    fi

    local check_url=""

    # Determine URL to check
    if [[ -n "$VERCEL_DOMAIN" && "$ENVIRONMENT" != "development" ]]; then
        check_url="https://$VERCEL_DOMAIN"
    elif [[ -n "${DEPLOYMENT_URL:-}" ]]; then
        check_url="$DEPLOYMENT_URL"
    else
        print_warning "No URL available for health check"
        return 0
    fi

    print_info "Health check URL: $check_url"

    local max_attempts=20
    local attempt=1

    while [[ $attempt -le $max_attempts ]]; do
        local http_code
        http_code=$(curl -s -o /dev/null -w "%{http_code}" "$check_url" || echo "000")

        if [[ "$http_code" == "200" ]]; then
            print_success "Health check passed"

            # Additional checks for promo site
            if [[ "$DEPLOY_TARGET" == *"promo"* ]]; then
                print_step "Checking promo site specific endpoints..."

                local endpoints=("/" "/agents/" "/commands/" "/glossary/")
                local failed_endpoints=()

                for endpoint in "${endpoints[@]}"; do
                    local endpoint_url="$check_url$endpoint"
                    local endpoint_code
                    endpoint_code=$(curl -s -o /dev/null -w "%{http_code}" "$endpoint_url" || echo "000")

                    if [[ "$endpoint_code" != "200" ]]; then
                        failed_endpoints+=("$endpoint ($endpoint_code)")
                    fi
                done

                if [[ ${#failed_endpoints[@]} -eq 0 ]]; then
                    print_success "All promo site endpoints accessible"
                else
                    print_warning "Some endpoints failed: ${failed_endpoints[*]}"
                fi
            fi

            return 0
        fi

        print_info "Health check attempt $attempt/$max_attempts failed (HTTP $http_code), waiting..."
        sleep 15
        ((attempt++))
    done

    print_error "Health checks failed after $max_attempts attempts"
    return 1
}

# Rollback deployment
rollback_deployment() {
    print_header "Rolling back Vercel deployment"

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would perform rollback"
        return 0
    fi

    cd "$DEPLOY_TARGET"

    print_step "Getting deployment history..."
    vercel ls

    echo ""
    read -p "Enter deployment URL to rollback to: " ROLLBACK_URL

    if [[ -z "$ROLLBACK_URL" ]]; then
        print_error "No deployment URL specified"
        return 1
    fi

    print_warning "You are about to rollback to: $ROLLBACK_URL"
    read -p "Press ENTER to continue or Ctrl+C to abort..." -r

    # Promote the specified deployment
    if [[ -n "$VERCEL_DOMAIN" ]]; then
        vercel alias set "$ROLLBACK_URL" "$VERCEL_DOMAIN" --confirm
    fi

    print_success "Rollback completed successfully"
}

# Show deployment information
show_deployment_info() {
    print_header "Vercel Deployment Information"

    echo "Environment: $ENVIRONMENT"
    echo "Deploy Target: $DEPLOY_TARGET"
    echo "Vercel Project: $VERCEL_PROJECT"

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN mode - no actual deployment performed"
        return 0
    fi

    if [[ -n "${DEPLOYMENT_URL:-}" ]]; then
        echo "Deployment URL: $DEPLOYMENT_URL"
    fi

    if [[ -n "$VERCEL_DOMAIN" ]]; then
        echo "Custom Domain: https://$VERCEL_DOMAIN"
    fi

    # Show deployment details
    cd "$DEPLOY_TARGET"

    echo ""
    echo "=== Recent Deployments ==="
    vercel ls --limit 5 2>/dev/null || true

    echo ""
    echo "=== Domain Information ==="
    if [[ -n "$VERCEL_DOMAIN" ]]; then
        vercel domains ls | grep "$VERCEL_DOMAIN" || true
    fi

    echo ""
    echo "Useful commands:"
    echo "  View deployments: vercel ls"
    echo "  View domains: vercel domains ls"
    echo "  View logs: vercel logs [deployment-url]"
    echo "  Rollback: $0 $ENVIRONMENT --rollback"
    echo ""
}

# Run tests specific to static site
run_static_site_tests() {
    if [[ "$RUN_TESTS" == "false" ]]; then
        print_info "Skipping tests"
        return 0
    fi

    print_step "Running static site tests..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would run tests"
        return 0
    fi

    cd "$DEPLOY_TARGET"

    # Check if build directory exists
    if [[ ! -d "public" ]]; then
        print_error "No build output found. Run build first."
        return 1
    fi

    # Basic validation tests
    local tests_passed=0
    local tests_total=0

    # Test 1: Check for index.html
    ((tests_total++))
    if [[ -f "public/index.html" ]]; then
        ((tests_passed++))
        print_info "✓ Index page exists"
    else
        print_error "✗ Index page missing"
    fi

    # Test 2: Check for CSS files
    ((tests_total++))
    if find public -name "*.css" | grep -q .; then
        ((tests_passed++))
        print_info "✓ CSS files found"
    else
        print_error "✗ No CSS files found"
    fi

    # Test 3: Check for HTML pages
    ((tests_total++))
    local html_count
    html_count=$(find public -name "*.html" | wc -l)
    if [[ $html_count -gt 10 ]]; then
        ((tests_passed++))
        print_info "✓ Multiple HTML pages found ($html_count pages)"
    else
        print_warning "✗ Few HTML pages found ($html_count pages)"
    fi

    # Test 4: Check for broken internal links (basic)
    ((tests_total++))
    if ! grep -r 'href="[^"]*"' public/*.html | grep -q 'href="404"'; then
        ((tests_passed++))
        print_info "✓ No obvious broken links"
    else
        print_warning "✗ Potential broken links found"
    fi

    print_info "Tests: $tests_passed/$tests_total passed"

    if [[ $tests_passed -eq $tests_total ]]; then
        print_success "All static site tests passed"
    else
        print_warning "Some tests failed, but continuing with deployment"
    fi
}

# Main execution function
main() {
    print_header "Vercel Deployment for Prismatic Platform"

    # Parse options
    parse_options "$@"

    # Initialize configuration
    initialize_vercel_config

    # Check prerequisites
    check_vercel_prerequisites

    if [[ "$ROLLBACK" == "true" ]]; then
        rollback_deployment
        show_deployment_info
        exit 0
    fi

    # Setup and build
    setup_vercel_project
    build_site
    run_static_site_tests

    # Deploy
    deploy_to_vercel
    perform_health_checks

    # Show deployment info
    show_deployment_info

    print_success "Vercel deployment completed successfully!"
}

# Error handling
cleanup_on_error() {
    local exit_code=$?
    print_error "Vercel deployment failed with exit code: $exit_code"

    if [[ "$DRY_RUN" == "false" ]]; then
        print_info "Check deployment logs with: vercel logs"
        print_info "Check deployment status with: vercel ls"
        print_info "Rollback with: $0 $ENVIRONMENT --rollback"
    fi

    exit $exit_code
}

trap cleanup_on_error ERR

# Execute main function with all arguments
main "$@"