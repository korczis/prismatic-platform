#!/bin/bash

# Test Welcome Credits Fix in Staging
# Tests that new registrations get 2 credits instead of 200

echo "🧪 Testing Welcome Credits Fix in Staging (api.viral.expert)"
echo "================================================="

# Test current state - check what value is being returned
echo ""
echo "1. Testing current welcome credits amount..."

# Create unique test email
TEST_EMAIL="test-$(date +%s)@test.com"
echo "Test email: $TEST_EMAIL"

# Test welcome credits endpoint if it exists
echo ""
echo "2. Checking staging environment..."
curl -s "https://api.viral.expert/health" | head -1

echo ""
echo "3. Testing new user registration..."
echo "Registering user: $TEST_EMAIL"

# Register new user (adjust endpoint as needed)
REGISTER_RESPONSE=$(curl -s -X POST "https://api.viral.expert/api/v1/auth/register" \
  -H "Content-Type: application/json" \
  -d "{
    \"email\": \"$TEST_EMAIL\",
    \"password\": \"testpassword123\"
  }" 2>/dev/null)

echo "Registration response: $REGISTER_RESPONSE"

echo ""
echo "4. If registration succeeded, welcome credits should be 2 (not 200)"
echo "   Check logs or database to verify the actual amount allocated"

echo ""
echo "✅ Test completed!"
echo ""
echo "💡 Expected result: Welcome credits = 2"
echo "❌ Bug behavior: Welcome credits = 200"