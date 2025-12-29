#!/bin/bash

echo "🚀 Quick Backend Test (Dev Bypass Mode)"
echo "========================================"
echo ""

# Test that bypass is enabled
echo "1. Checking bypass configuration..."
SPARKLINE_DEV_BYPASS_AUTH=true MIX_ENV=dev mix run -e 'IO.puts("Dev bypass enabled: #{Application.get_env(:sparkline, :dev_api_bypass)}")' 2>/dev/null | grep "Dev bypass enabled"
echo ""

echo "2. Starting server with bypass enabled..."
echo "   Run this command in your terminal:"
echo ""
echo "   SPARKLINE_DEV_BYPASS_AUTH=true PORT=4000 mix phx.server"
echo ""
echo "3. Once server is running, test with this curl command:"
echo ""
echo "curl -X POST http://localhost:4000/api/v1/analyze \\"
echo "  -H 'Content-Type: application/json' \\"
echo "  -d '{\"content\": \"Test AI content analysis\", \"mode\": \"pro\"}'"
echo ""
echo "Expected result: Analysis JSON response with status 202 (Accepted)"
echo ""
echo "You should see an 'x-dev-bypass: true' header in the response."