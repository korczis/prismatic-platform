#!/bin/bash
# Deployment Setup Verification Script
# Verifies all deployment files are present and configured correctly

set -e

echo "=================================================="
echo "Deployment Setup Verification"
echo "=================================================="
echo ""

ERRORS=0
WARNINGS=0

check_file() {
    local file=$1
    local description=$2

    if [ -f "$file" ]; then
        echo "✅ $description: $file"
    else
        echo "❌ MISSING: $description: $file"
        ((ERRORS++))
    fi
}

check_executable() {
    local file=$1
    local description=$2

    if [ -f "$file" ] && [ -x "$file" ]; then
        echo "✅ $description: $file (executable)"
    elif [ -f "$file" ]; then
        echo "⚠️  WARNING: $description exists but not executable: $file"
        ((WARNINGS++))
    else
        echo "❌ MISSING: $description: $file"
        ((ERRORS++))
    fi
}

echo "Checking Docker Configuration..."
check_file "Dockerfile" "Production Dockerfile"
check_file "Dockerfile.dev" "Development Dockerfile"
check_file "docker-compose.yml" "Docker Compose"
check_file ".dockerignore" "Docker ignore file"
echo ""

echo "Checking Fly.io Configuration..."
check_file "fly.staging.toml" "Fly.io Staging Config"
check_file "fly.production.toml" "Fly.io Production Config"
echo ""

echo "Checking Environment Configuration..."
check_file ".env.example" "Environment Template"
echo ""

echo "Checking Release Configuration..."
check_file "lib/prismatic_ir_pvm/release.ex" "Release Module"
check_executable "rel/overlays/bin/migrate" "Migration Script"
check_executable "rel/overlays/bin/server" "Server Script"
echo ""

echo "Checking Helper Scripts..."
check_executable "scripts/healthcheck.sh" "Health Check Script"
check_executable "scripts/dev/docker-up.sh" "Docker Up Script"
check_executable "scripts/dev/docker-reset.sh" "Docker Reset Script"
echo ""

echo "Checking CI/CD Configuration..."
check_file ".github/workflows/deploy-staging.yml" "Staging Deploy Workflow"
check_file ".github/workflows/deploy-production.yml" "Production Deploy Workflow"
echo ""

echo "Checking Documentation..."
check_file "README.md" "Main README"
check_file "docs/DEPLOYMENT.md" "Deployment Guide"
check_file "DEPLOYMENT_MISSION_COMPLETE.md" "Mission Report"
echo ""

echo "Checking Mix Configuration..."
if grep -q "releases:" mix.exs; then
    echo "✅ Release configuration found in mix.exs"
else
    echo "❌ Release configuration missing in mix.exs"
    ((ERRORS++))
fi
echo ""

echo "Checking Application Module..."
if [ -f "lib/prismatic_ir_pvm/application.ex" ]; then
    echo "✅ Application module exists"
else
    echo "❌ Application module missing"
    ((ERRORS++))
fi
echo ""

echo "Checking Compilation..."
if mix compile > /dev/null 2>&1; then
    echo "✅ Application compiles successfully"
else
    echo "❌ Compilation errors detected"
    ((ERRORS++))
fi
echo ""

echo "Checking Docker Compose Configuration..."
if docker-compose config > /dev/null 2>&1; then
    echo "✅ Docker Compose configuration valid"
else
    echo "❌ Docker Compose configuration invalid"
    ((ERRORS++))
fi
echo ""

echo "=================================================="
echo "Verification Summary"
echo "=================================================="
echo ""

if [ $ERRORS -eq 0 ] && [ $WARNINGS -eq 0 ]; then
    echo "🎉 ALL CHECKS PASSED!"
    echo ""
    echo "Deployment setup is complete and ready!"
    echo ""
    echo "Next steps:"
    echo "  1. Copy .env.example to .env and configure"
    echo "  2. Run: ./scripts/dev/docker-up.sh"
    echo "  3. Deploy to staging: flyctl deploy --config fly.staging.toml"
    exit 0
elif [ $ERRORS -eq 0 ]; then
    echo "⚠️  VERIFICATION PASSED WITH WARNINGS"
    echo ""
    echo "Warnings: $WARNINGS"
    echo "Please review the warnings above."
    exit 0
else
    echo "❌ VERIFICATION FAILED"
    echo ""
    echo "Errors: $ERRORS"
    echo "Warnings: $WARNINGS"
    echo ""
    echo "Please fix the errors above before deploying."
    exit 1
fi
