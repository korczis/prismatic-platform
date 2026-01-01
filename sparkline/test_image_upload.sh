#!/bin/bash

# Image Upload Test Script for /dev/sparkline_console/analyze
# Tests multipart upload functionality

echo "🧪 TESTING IMAGE UPLOAD IMPLEMENTATION"
echo "========================================"

BASE_URL="http://localhost:4000"
DEV_CONSOLE_URL="${BASE_URL}/dev/sparkline_console"

echo ""
echo "📋 MANUAL TEST INSTRUCTIONS:"
echo ""

echo "TEST 1: Valid Image Upload"
echo "-------------------------"
echo "1. Navigate to: ${DEV_CONSOLE_URL}"
echo "2. Register/Login with any credentials"
echo "3. Grant 100 credits"
echo "4. Go to 'Analyze Content' section"
echo "5. Upload a valid PNG/JPEG/WebP image (< 12MB)"
echo "6. Enter text: 'Testing image upload functionality'"
echo "7. Select platform: Instagram"
echo "8. Click 'Analyze'"
echo ""
echo "Expected Result:"
echo "✅ Analysis completes with vision results"
echo "✅ 'Vision Enhanced' label appears"
echo "✅ Vision Analysis section shows scene description"
echo "✅ Flash message: 'Analysis completed! Credits used: X'"
echo ""

echo "TEST 2: Invalid File Type"
echo "-------------------------"
echo "1. Same setup as Test 1"
echo "2. Try to upload a .txt, .pdf, or other non-image file"
echo "3. Enter text: 'Testing invalid file handling'"
echo "4. Click 'Analyze'"
echo ""
echo "Expected Result:"
echo "⚠️  Warning flash: 'Invalid image format: [type]. Only PNG, JPEG, and WebP are supported. Proceeding with text-only analysis. Analysis completed!'"
echo "✅ Text analysis still works"
echo "❌ No Vision Enhanced label"
echo ""

echo "CURL TEST: Multipart Upload"
echo "============================"

# Create a simple test image (1x1 PNG)
TEST_IMAGE="/tmp/test_image.png"
echo -e "\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01\x08\x02\x00\x00\x00\x90wS\xde\x00\x00\x00\tpHYs\x00\x00\x0b\x13\x00\x00\x0b\x13\x01\x00\x9a\x9c\x18\x00\x00\x00\nIDATx\x9cc\xf8\x00\x00\x00\x01\x00\x01\x00\x00\x00\x00IEND\xaeB\x60\x82" > "${TEST_IMAGE}"

echo ""
echo "Creating minimal test PNG: ${TEST_IMAGE}"

# Check if server is running
echo "Checking if server is running..."
if curl -s "${BASE_URL}" > /dev/null 2>&1; then
    echo "✅ Server is running"

    echo ""
    echo "📡 CURL MULTIPART TEST:"
    echo "curl -X POST \\"
    echo "  -H 'Content-Type: multipart/form-data' \\"
    echo "  -F 'content=Testing CURL multipart upload' \\"
    echo "  -F 'platform=linkedin' \\"
    echo "  -F 'image=@${TEST_IMAGE}' \\"
    echo "  '${DEV_CONSOLE_URL}/analyze'"
    echo ""

    echo "Note: CURL test requires valid session/CSRF token."
    echo "Run manual tests first to establish session, then use browser dev tools"
    echo "to copy CSRF token for CURL testing."

else
    echo "❌ Server not running. Start with:"
    echo "DEV_CONSOLE_ENABLED=true iex -S mix phx.server"
fi

echo ""
echo "🏁 TEST VERIFICATION CHECKLIST:"
echo "================================"
echo "□ Endpoint configured for 12MB uploads (/lib/sparkline_web/endpoint.ex)"
echo "□ Template has file input with correct accept types"
echo "□ Controller validates content types strictly (png, jpeg, webp - NO jpg)"
echo "□ Invalid uploads show flash warnings (not silent failures)"
echo "□ Image data reaches Vision.Analyzer pipeline"
echo "□ Text-only behavior identical when no image"
echo "□ Server restart required for endpoint changes"

echo ""
echo "📁 FILE PATHS MODIFIED:"
echo "========================"
echo "- /lib/sparkline_web/endpoint.ex (12MB body limit)"
echo "- /lib/sparkline_web/controllers/dev_sparkline_console_controller.ex (validation + forwarding)"
echo "- /lib/sparkline_web/controllers/dev_sparkline_console_html.ex (file input + accept types)"

echo ""
echo "🔄 RESTART REQUIREMENT:"
echo "========================"
echo "⚠️  YES - Server restart required for body limit change to take effect"

# Clean up
rm -f "${TEST_IMAGE}"

echo ""
echo "✅ Test script complete!"