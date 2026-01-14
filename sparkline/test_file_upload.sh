#!/bin/bash
# Test file upload to /app/analyze endpoint

echo "Testing file upload to /app/analyze..."

# Create a test image file if it doesn't exist
if [ ! -f "test_image.png" ]; then
    echo "Creating test image..."
    # Create a 1x1 pixel PNG (smallest valid PNG)
    echo -n -e '\x89\x50\x4E\x47\x0D\x0A\x1A\x0A\x00\x00\x00\x0D\x49\x48\x44\x52\x00\x00\x00\x01\x00\x00\x00\x01\x08\x06\x00\x00\x00\x1F\x15\xC4\x89\x00\x00\x00\x0A\x49\x44\x41\x54\x78\x9C\x62\x00\x01\x00\x00\x05\x00\x01\x0D\x0A\x2D\xB4\x00\x00\x00\x00\x49\x45\x4E\x44\xAE\x42\x60\x82' > test_image.png
fi

echo "Attempting to upload file..."
echo ""
echo "NOTE: This will fail without authentication. Expected to see:"
echo "- Redirect to login page (302 status)"
echo "- But server logs should show the request hitting the controller"
echo ""

curl -X POST http://localhost:4000/app/analyze \
  -F "content=Test content for analysis" \
  -F "platform=x" \
  -F "image=@test_image.png" \
  -F "_csrf_token=test" \
  -v 2>&1 | grep -E "(< HTTP|< Location|Redirecting)"

echo ""
echo "Check server logs for:"
echo "- APP_ANALYZE request logs"
echo "- Authentication redirect"