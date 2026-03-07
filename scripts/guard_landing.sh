#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# BETON LANDING Guardian Script
# Fail fast if landing page regressions are detected

echo "🛡️  BETON LANDING Guardian - Protecting /hawkeye from regressions..."

ROUTER_FILE="apps/prismatic_web/lib/prismatic_web/router.ex"
CONTROLLER_FILE="apps/prismatic_web/lib/prismatic_web/controllers/hawkeye_landing_controller.ex"
TEMPLATE_FILE="apps/prismatic_web/lib/prismatic_web/controllers/hawkeye_landing_html/index.html.heex"
LIVEVIEW_FILE="apps/prismatic_web/lib/prismatic_web/live/hawkeye_landing_live.ex"

echo "📍 Checking for deprecated /users routes in landing templates..."

# GUARD 1: Fail if landing template contains deprecated routes
if grep -R "users/register\|users/log_in" apps/prismatic_web/lib/prismatic_web/controllers/hawkeye_landing_html/ 2>/dev/null; then
    echo "❌ FATAL: Deprecated /users routes found in landing template!"
    echo "   Landing page must only use /hawkeye/register and /login"
    exit 1
fi

echo "✅ No deprecated routes in landing template"

echo "📍 Checking router configuration..."

# GUARD 2: Router must map /hawkeye to HawkeyeLandingController
if ! grep -q 'get "/hawkeye", HawkeyeLandingController, :index' "$ROUTER_FILE"; then
    echo "❌ FATAL: Router does not map /hawkeye to HawkeyeLandingController!"
    echo "   Expected: get \"/hawkeye\", HawkeyeLandingController, :index"
    exit 1
fi

echo "✅ Router correctly maps /hawkeye to controller"

# GUARD 3: Router must NOT map /hawkeye to LiveView (we use controller now)
if grep -q 'live "/hawkeye"' "$ROUTER_FILE"; then
    echo "❌ FATAL: Router maps /hawkeye to LiveView!"
    echo "   Controller-based implementation should be used to avoid refresh loops"
    exit 1
fi

echo "✅ Router uses controller (not LiveView) for /hawkeye"

echo "📍 Checking controller implementation..."

# GUARD 4: Controller must use landing layout
if ! grep -q 'put_layout({PrismaticWeb.Layouts, :landing})' "$CONTROLLER_FILE"; then
    echo "❌ FATAL: Controller does not use landing layout!"
    echo "   Expected: put_layout({PrismaticWeb.Layouts, :landing})"
    exit 1
fi

echo "✅ Controller uses proper landing layout"

echo "📍 Checking for forbidden LiveView layout hacks..."

# GUARD 5: HawkeyeLandingLive.ex must not contain deprecated layout functions
if [ -f "$LIVEVIEW_FILE" ]; then
    if grep -q "def __live__\|put_layout" "$LIVEVIEW_FILE"; then
        echo "⚠️  WARNING: HawkeyeLandingLive.ex contains deprecated layout functions!"
        echo "   This file should be unused (controller handles landing now)"
        echo "   Consider removing deprecated layout functions or the entire file"
        # Don't exit - this is a warning, not a fatal error (file is unused)
    fi
fi

echo "📍 Checking template UI sanity markers..."

# GUARD 6: Template must contain required UI classes
if ! grep -q "max-w-6xl" "$TEMPLATE_FILE"; then
    echo "❌ FATAL: Landing template missing max-w-6xl container class!"
    exit 1
fi

if ! grep -q "max-h-\|w-12 h-12\|max-h-20 max-w-20" "$TEMPLATE_FILE"; then
    echo "❌ FATAL: Landing template missing logo constraint classes!"
    echo "   Should contain max-h-* or w-12 h-12 or max-h-20 max-w-20"
    exit 1
fi

echo "✅ Template contains required UI sanity markers"

echo "📍 Checking canonical CTA links..."

# GUARD 7: Template must contain correct CTA links
if ! grep -q 'href={~p"/hawkeye/register"}' "$TEMPLATE_FILE"; then
    echo "❌ FATAL: Landing template missing /hawkeye/register CTA link!"
    exit 1
fi

if ! grep -q 'href={~p"/login"}' "$TEMPLATE_FILE"; then
    echo "❌ FATAL: Landing template missing /login CTA link!"
    exit 1
fi

echo "✅ Template contains correct canonical CTA links"

echo "📍 Final validation..."

# GUARD 8: Template must NOT contain any deprecated auth routes
if grep -q "/users/register\|/users/log_in" "$TEMPLATE_FILE"; then
    echo "❌ FATAL: Landing template contains deprecated auth routes!"
    echo "   Use /hawkeye/register and /login instead"
    exit 1
fi

echo "✅ Template free of deprecated routes"

echo ""
echo "🏆 BETON LANDING Guardian: ALL CHECKS PASSED"
echo "   /hawkeye is protected from regressions!"
echo "   ✅ Controller-based implementation"
echo "   ✅ Canonical CTA links (/hawkeye/register, /login)"
echo "   ✅ Proper landing layout"
echo "   ✅ UI sanity markers preserved"
echo "   ✅ No deprecated routes"
echo ""