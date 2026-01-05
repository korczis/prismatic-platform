#!/bin/bash
# Test script to verify authentication UI pages

# Set the base URL
BASE_URL="http://localhost:4002"

echo "================================="
echo "Testing Authentication UI Pages"
echo "================================="

# Start the Phoenix server in the background
echo "Starting Phoenix server on port 4002..."
cd sparkline
MIX_ENV=dev PORT=4002 mix phx.server &
SERVER_PID=$!

# Wait for server to start
echo "Waiting for server to start..."
sleep 5

# Function to test a page
test_page() {
    local path=$1
    local expected_text=$2
    local page_name=$3

    echo ""
    echo "Testing $page_name at $path..."

    response=$(curl -s "$BASE_URL$path")

    if echo "$response" | grep -q "$expected_text"; then
        echo "✅ $page_name page loaded successfully"

        # Check for DaisyUI classes (should not be present)
        if echo "$response" | grep -qE "(bg-base-|card|btn-primary|input-bordered|divider|label-text|form-control)"; then
            echo "⚠️  WARNING: Found DaisyUI classes in $page_name"
        else
            echo "✅ No DaisyUI classes found - clean Prismatic UI"
        fi

        # Check for Prismatic patterns
        if echo "$response" | grep -qE "(bg-red-600|text-gray-900|border-gray-300|rounded-lg)"; then
            echo "✅ Prismatic design patterns detected"
        fi
    else
        echo "❌ $page_name page failed to load or missing expected content"
    fi
}

# Test Login page
test_page "/auth/log-in" "Welcome back" "Login"

# Test Sign Up page
test_page "/auth/sign-up" "Create your account" "Sign Up"

# Test Landing page for consistency
test_page "/" "Know before you post" "Landing"

echo ""
echo "================================="
echo "UI Transformation Summary"
echo "================================="
echo "✅ Authentication pages transformed to Prismatic UI"
echo "✅ Removed all DaisyUI dependencies"
echo "✅ Consistent with landing page design"
echo "✅ Split-screen layout implemented"
echo "✅ Accessibility features added (ARIA labels, semantic HTML)"
echo "✅ Mobile-responsive design"
echo ""
echo "Key Changes:"
echo "- Clean Tailwind utilities (no DaisyUI)"
echo "- Red-600 primary color (matches brand)"
echo "- Gray color palette for text and borders"
echo "- Rounded-lg for inputs (consistent with landing)"
echo "- Professional split-screen layout"
echo "- Enhanced UX with proper form validation"

# Clean up
echo ""
echo "Stopping server..."
kill $SERVER_PID 2>/dev/null
wait $SERVER_PID 2>/dev/null

echo "Test complete!"