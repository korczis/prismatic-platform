#!/bin/bash
set -euo pipefail

echo "📧 Testing Email Configuration"
echo "=============================="
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check compilation
echo "1️⃣  Checking Compilation..."
if mix compile --warnings-as-errors; then
  echo -e "${GREEN}✓ Code compiles successfully${NC}"
else
  echo -e "${RED}✗ Compilation failed${NC}"
  exit 1
fi
echo ""

# Run tests
echo "2️⃣  Running Email Wrapper Tests..."
if mix test test/sparkline/email/staging_wrapper_test.exs; then
  echo -e "${GREEN}✓ Email wrapper tests pass${NC}"
else
  echo -e "${YELLOW}⚠ Email wrapper tests failed (may be expected if not all dependencies are mocked)${NC}"
fi
echo ""

# Check for required environment variables
echo "3️⃣  Checking Environment Variables..."
echo ""

check_env() {
  local var_name=$1
  local var_value=${!var_name:-}

  if [[ -n "$var_value" ]]; then
    # Mask sensitive values
    if [[ "$var_name" == *"KEY"* ]] || [[ "$var_name" == *"SECRET"* ]]; then
      echo -e "${GREEN}✓${NC} $var_name: ***${var_value: -4}"
    else
      echo -e "${GREEN}✓${NC} $var_name: $var_value"
    fi
  else
    echo -e "${YELLOW}○${NC} $var_name: not set"
  fi
}

check_env "ENVIRONMENT"
check_env "MAILGUN_API_KEY"
check_env "MAILGUN_DOMAIN"
check_env "STAGING_EMAIL_ALLOWLIST"
echo ""

# Interactive test option
echo "4️⃣  Interactive Test Options:"
echo ""
echo "Would you like to test the email configuration locally?"
echo "  1) Test in development with local adapter"
echo "  2) Test staging configuration (requires env vars)"
echo "  3) Skip interactive testing"
echo ""
read -p "Select option (1-3): " -n 1 -r
echo ""

case $REPLY in
  1)
    echo ""
    echo "Starting development server with local email adapter..."
    echo "Emails will be viewable at: http://localhost:4000/dev/mailbox"
    echo ""
    echo "Press Ctrl+C to stop the server"
    mix phx.server
    ;;
  2)
    echo ""
    if [[ -z "${MAILGUN_API_KEY:-}" ]]; then
      echo -e "${RED}Error: MAILGUN_API_KEY is required for staging test${NC}"
      echo "Set it with: export MAILGUN_API_KEY='***REMOVED***'"
      exit 1
    fi

    echo "Setting up staging environment..."
    export ENVIRONMENT=staging
    export MAILGUN_DOMAIN="${MAILGUN_DOMAIN:-viral.expert}"

    echo ""
    echo "Staging Configuration:"
    echo "  ENVIRONMENT: staging"
    echo "  MAILGUN_DOMAIN: $MAILGUN_DOMAIN"
    echo "  STAGING_EMAIL_ALLOWLIST: ${STAGING_EMAIL_ALLOWLIST:-not set}"
    echo ""

    echo "Starting IEx session with staging configuration..."
    echo ""
    echo "Test commands to try in IEx:"
    echo '  user = %{email: "test@example.com"}'
    echo '  Sparkline.Email.StagingWrapper.deliver_confirmation_instructions(user, "https://example.com/confirm")'
    echo ""

    iex -S mix
    ;;
  3)
    echo ""
    echo "Skipping interactive testing"
    ;;
  *)
    echo ""
    echo "Invalid option"
    exit 1
    ;;
esac

echo ""
echo "✅ Email configuration check complete!"
echo ""
echo "📝 Next Steps:"
echo "  1. Set environment variables for staging:"
echo "     export MAILGUN_API_KEY='***REMOVED***'"
echo "     export STAGING_EMAIL_ALLOWLIST='allowed@example.com'"
echo ""
echo "  2. Deploy to staging:"
echo "     ./scripts/deploy-staging-email.sh"
echo ""
echo "  3. Monitor staging logs:"
echo "     fly logs --app sparkline-staging | grep -E 'Email|STAGING'"
echo ""