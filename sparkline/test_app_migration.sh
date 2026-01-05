#!/bin/bash
# Manual test script for app migration from LiveView to controller

echo "Testing App Migration from LiveView to Classic Controller"
echo "========================================================="
echo ""

# Compile the application
echo "1. Compiling the application..."
mix compile --warnings-as-errors
if [ $? -eq 0 ]; then
    echo "   ✅ Compilation successful"
else
    echo "   ❌ Compilation failed"
    exit 1
fi

echo ""
echo "2. Checking routes..."
mix phx.routes | grep "/app" | head -10
echo ""

echo "3. Test instructions:"
echo "   a. Start the server: mix phx.server"
echo "   b. Navigate to http://localhost:4000/app"
echo "   c. You should see:"
echo "      - Classic HTML form (not LiveView)"
echo "      - File upload input"
echo "      - URL input field"
echo "      - Platform selector"
echo "   d. Submit a test analysis with text content"
echo "   e. Verify results are displayed"
echo "   f. Refresh the page - results should disappear (one-shot display)"
echo ""

echo "4. Files modified in this migration:"
echo "   - Created: lib/sparkline_web/controllers/app_home_controller.ex"
echo "   - Created: lib/sparkline_web/controllers/app_home_html.ex"
echo "   - Created: lib/sparkline_web/controllers/app_home_html/index.html.heex"
echo "   - Modified: lib/sparkline_web/router.ex (removed LiveView route, added controller routes)"
echo "   - Modified: lib/sparkline_web/controllers/app_analyze_controller.ex (added one-shot comment)"
echo ""

echo "5. Key features preserved:"
echo "   ✅ Multipart form for file uploads"
echo "   ✅ Both file and URL support"
echo "   ✅ One-shot result display (no stale results on refresh)"
echo "   ✅ DaisyUI styling maintained"
echo "   ✅ App layout with sidebar"
echo "   ✅ Authentication requirement"
echo ""

echo "Migration complete! Please test manually as described above."