#!/bin/bash
set -e

echo "🚀 Sparkline Fly.io Quick Deploy Script"
echo "======================================="

# Check if flyctl is authenticated
if ! flyctl auth whoami &> /dev/null; then
    echo "❌ Not logged in to Fly.io"
    echo "Please run: flyctl auth login"
    exit 1
fi

echo "✅ Authenticated with Fly.io"

# Change to sparkline directory
cd "$(dirname "$0")"

# Check if app exists
if ! flyctl apps list | grep -q "sparkline"; then
    echo "📦 Creating Fly.io app..."
    flyctl launch --no-deploy --copy-config --name sparkline --region sjc
else
    echo "✅ App 'sparkline' already exists"
fi

# Check if database exists
if ! flyctl postgres list | grep -q "sparkline-db"; then
    echo "🗄️  Creating PostgreSQL database..."
    flyctl postgres create --name sparkline-db --region sjc --initial-cluster-size 1

    echo "🔗 Attaching database to app..."
    flyctl postgres attach sparkline-db --app sparkline
else
    echo "✅ Database 'sparkline-db' already exists"
fi

# Set secrets if not already set
echo "🔐 Setting secrets..."

# Generate SECRET_KEY_BASE if not exists
if ! flyctl secrets list -a sparkline | grep -q "SECRET_KEY_BASE"; then
    SECRET_KEY_BASE=$(openssl rand -base64 64 | tr -d '\n')
    flyctl secrets set SECRET_KEY_BASE="$SECRET_KEY_BASE" -a sparkline
fi

# Set GUARDIAN_SECRET_KEY if not exists
if ! flyctl secrets list -a sparkline | grep -q "GUARDIAN_SECRET_KEY"; then
    GUARDIAN_SECRET_KEY=$(openssl rand -base64 64 | tr -d '\n')
    flyctl secrets set GUARDIAN_SECRET_KEY="$GUARDIAN_SECRET_KEY" -a sparkline
fi

# Check for ANTHROPIC_API_KEY
if ! flyctl secrets list -a sparkline | grep -q "ANTHROPIC_API_KEY"; then
    echo "⚠️  ANTHROPIC_API_KEY not set"
    echo "Please set it manually:"
    echo "  flyctl secrets set ANTHROPIC_API_KEY='***REMOVED***' -a sparkline"
fi

echo "🚀 Deploying application..."
flyctl deploy

echo ""
echo "✅ Deployment complete!"
echo ""
echo "📍 Your app is available at: https://sparkline.fly.dev"
echo ""
echo "🔍 Verify deployment:"
echo "  - Health: https://sparkline.fly.dev/health"
echo "  - OpenAPI: https://sparkline.fly.dev/api/openapi"
echo "  - Swagger UI: https://sparkline.fly.dev/api/swaggerui"
echo ""
echo "📊 Monitor your app:"
echo "  flyctl status -a sparkline"
echo "  flyctl logs -a sparkline -f"
