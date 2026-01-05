#!/bin/bash

echo "================================================"
echo "Testing Sparkline UI Implementation"
echo "================================================"

# Colors
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "\n${YELLOW}1. Checking compilation...${NC}"
if mix compile --warnings-as-errors > /dev/null 2>&1; then
    echo -e "${GREEN}✓ Code compiles without warnings${NC}"
else
    echo -e "${RED}✗ Compilation failed${NC}"
    exit 1
fi

echo -e "\n${YELLOW}2. Checking route definitions...${NC}"
if mix phx.routes | grep -q "/app/ui"; then
    echo -e "${GREEN}✓ UI routes are defined${NC}"
    mix phx.routes | grep "/app/ui" | head -5
else
    echo -e "${RED}✗ UI routes not found${NC}"
    exit 1
fi

echo -e "\n${YELLOW}3. Checking required files...${NC}"
FILES=(
    "lib/sparkline_web/controllers/ui_app_controller.ex"
    "lib/sparkline_web/controllers/ui_app_html.ex"
    "lib/sparkline_web/controllers/ui_app_html/index.html.heex"
    "lib/sparkline/image/cloudinary_uploader.ex"
    "lib/sparkline_web/ui_mapper.ex"
)

for file in "${FILES[@]}"; do
    if [ -f "$file" ]; then
        echo -e "${GREEN}✓ $file exists${NC}"
    else
        echo -e "${RED}✗ $file missing${NC}"
        exit 1
    fi
done

echo -e "\n${YELLOW}4. Checking CloudinaryUploader module...${NC}"
if grep -q "def upload" lib/sparkline/image/cloudinary_uploader.ex; then
    echo -e "${GREEN}✓ CloudinaryUploader.upload/2 defined${NC}"
fi
if grep -q "def get_cloud_name" lib/sparkline/image/cloudinary_uploader.ex; then
    echo -e "${GREEN}✓ CloudinaryUploader.get_cloud_name/0 defined${NC}"
fi
echo -e "${YELLOW}⚠ CLOUDINARY_CLOUD_NAME needs to be set at runtime${NC}"

echo -e "\n${YELLOW}5. Running format check...${NC}"
if mix format --check-formatted lib/sparkline_web/controllers/ui_app_controller.ex > /dev/null 2>&1; then
    echo -e "${GREEN}✓ Code is properly formatted${NC}"
else
    echo -e "${YELLOW}⚠ Code needs formatting (non-critical)${NC}"
fi

echo -e "\n${YELLOW}6. Template validation...${NC}"
# Check for common HEEx issues
if grep -q '<%=' lib/sparkline_web/controllers/ui_app_html/index.html.heex; then
    echo -e "${GREEN}✓ Template uses EEx interpolation${NC}"
else
    echo -e "${RED}✗ Template missing interpolation${NC}"
fi

if grep -q 'get_csrf_token()' lib/sparkline_web/controllers/ui_app_html/index.html.heex; then
    echo -e "${GREEN}✓ CSRF protection present${NC}"
else
    echo -e "${RED}✗ CSRF protection missing${NC}"
fi

echo -e "\n================================================"
echo -e "${GREEN}UI Implementation Test Complete!${NC}"
echo -e "================================================"
echo ""
echo "Next Steps:"
echo "1. Set environment variables:"
echo "   export CLOUDINARY_CLOUD_NAME='your-cloud-name'"
echo "   export CLOUDINARY_UPLOAD_PRESET='your-unsigned-preset'"
echo ""
echo "2. Start the Phoenix server:"
echo "   iex -S mix phx.server"
echo ""
echo "3. Navigate to: http://localhost:4000/app/ui"
echo "   (requires authentication - log in first)"
echo ""
echo "4. Test features:"
echo "   - Upload an image file"
echo "   - Enter text content"
echo "   - Select a platform"
echo "   - Click 'Analyze Content'"