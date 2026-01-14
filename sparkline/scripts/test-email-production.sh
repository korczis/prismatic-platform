#!/bin/bash
# Test Email Functionality on Production
# This script tests if email is properly configured on Fly.io

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Get app name from fly.toml or use default
APP_NAME="${FLY_APP_NAME:-sparkline}"

echo -e "${BLUE}===============================${NC}"
echo -e "${BLUE}Production Email Testing Script${NC}"
echo -e "${BLUE}===============================${NC}"
echo

# Check if fly CLI is installed
if ! command -v fly &> /dev/null; then
    echo -e "${RED}Error: Fly CLI is not installed${NC}"
    exit 1
fi

# Get test email address
read -p "Enter email address to send test to: " TEST_EMAIL

if [[ -z "$TEST_EMAIL" ]]; then
    echo -e "${RED}Error: Email address is required${NC}"
    exit 1
fi

echo
echo -e "${YELLOW}Connecting to production console...${NC}"
echo

# Create temporary test script
cat > /tmp/test_email.exs << 'EOF'
# Test email script
test_email = System.argv() |> List.first()

if test_email do
  import Swoosh.Email

  # Get current mailer config
  config = Application.get_env(:sparkline, Sparkline.Mailer)
  IO.puts("\nCurrent Mailer Configuration:")
  IO.inspect(config, pretty: true)

  # Create test email
  email = new()
  |> to(test_email)
  |> from({"Sparkline", "noreply@sparkline.app"})
  |> subject("Test Email from Production")
  |> html_body("""
  <h2>Test Email Successfully Sent!</h2>
  <p>This is a test email from your Sparkline production deployment on Fly.io.</p>
  <p><strong>Timestamp:</strong> #{DateTime.utc_now() |> DateTime.to_string()}</p>
  <p>If you're seeing this email, your email configuration is working correctly!</p>
  <hr>
  <p><small>Configuration details:</small></p>
  <ul>
    <li>Adapter: #{inspect(config[:adapter])}</li>
    <li>Environment: Production</li>
    <li>Platform: Fly.io</li>
  </ul>
  """)
  |> text_body("""
  Test Email Successfully Sent!

  This is a test email from your Sparkline production deployment on Fly.io.

  Timestamp: #{DateTime.utc_now() |> DateTime.to_string()}

  If you're seeing this email, your email configuration is working correctly!

  Configuration:
  - Adapter: #{inspect(config[:adapter])}
  - Environment: Production
  - Platform: Fly.io
  """)

  IO.puts("\nSending test email to: #{test_email}")

  case Sparkline.Mailer.deliver(email) do
    {:ok, _metadata} ->
      IO.puts("✅ Email sent successfully!")
      IO.puts("\nPlease check your inbox (and spam folder) for the test email.")

    {:error, reason} ->
      IO.puts("❌ Failed to send email!")
      IO.puts("Error: #{inspect(reason)}")
      System.halt(1)
  end
else
  IO.puts("Error: No email address provided")
  System.halt(1)
end
EOF

echo -e "${BLUE}Running email test...${NC}"
echo

# Execute test on production
fly ssh console --app "$APP_NAME" --command "cd /app && ./bin/sparkline eval \"$(cat /tmp/test_email.exs)\" $TEST_EMAIL"

# Clean up
rm /tmp/test_email.exs

echo
echo -e "${GREEN}Test complete!${NC}"
echo
echo -e "${YELLOW}Next steps:${NC}"
echo "1. Check your inbox for the test email"
echo "2. Also check spam/junk folder"
echo "3. If email not received, check logs with:"
echo "   ${GREEN}fly logs --app $APP_NAME | grep -i mailer${NC}"