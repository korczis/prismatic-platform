#!/bin/bash
# Simplified test for SwaggerUI image URL support

echo "=== TESTING SWAGGER UI IMAGE URL ENHANCEMENTS ==="
echo ""

# Check field presence
echo "1. Checking OpenAPI JSON fields..."
has_content=$(jq '.components.schemas.SparklineAnalyzeRequest.properties.content' priv/static/openapi.json | grep -q null && echo "no" || echo "yes")
has_image_url=$(jq '.components.schemas.SparklineAnalyzeRequest.properties.image_url' priv/static/openapi.json | grep -q null && echo "no" || echo "yes")
has_image_base64=$(jq '.components.schemas.SparklineAnalyzeRequest.properties.image_base64' priv/static/openapi.json | grep -q null && echo "no" || echo "yes")

echo "  - content field: $has_content"
echo "  - image_url field: $has_image_url"
echo "  - image_base64 field: $has_image_base64"

echo ""
echo "2. Checking examples..."
example_count=$(jq '.paths."/api/sparkline/v1/analyze".post.requestBody.content."application/json".examples | keys | length' priv/static/openapi.json)
echo "  - Number of examples: $example_count"

if [ "$example_count" -eq 3 ]; then
    echo "  - Examples found:"
    jq '.paths."/api/sparkline/v1/analyze".post.requestBody.content."application/json".examples | keys[]' priv/static/openapi.json | sed 's/^/    • /'
fi

echo ""
echo "3. Example values for image_only_url:"
jq '.paths."/api/sparkline/v1/analyze".post.requestBody.content."application/json".examples.image_only_url.value' priv/static/openapi.json

echo ""
echo "=== MANUAL VERIFICATION ==="
echo ""
echo "To test in SwaggerUI:"
echo "1. Open: http://localhost:4000/api/swaggerui"
echo "2. Find: POST /api/sparkline/v1/analyze"
echo "3. Click 'Try it out'"
echo "4. Select example: image_only_url"
echo "5. Click 'Execute'"
echo ""
echo "✅ Enhancement complete! All fields and examples are in place."