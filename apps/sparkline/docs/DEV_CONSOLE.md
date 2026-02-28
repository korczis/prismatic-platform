# Sparkline Dev Console

## Overview

The Sparkline Dev Console is a **DEV-ONLY** LiveView interface for manual testing of:
1. Authentication flows (register/login)
2. Credit ledger operations (grant credits, view balance/transactions)
3. Sparkline CORE analysis (with before/after credits tracking)

## Security

⚠️ **WARNING: This console is ONLY available in development mode with explicit environment variable.**

The console has TWO layers of protection:
1. **Compile-time guard**: Only included in router when `dev_routes` is enabled
2. **Runtime guard**: Requires `DEV_CONSOLE_ENABLED=true` environment variable

## Setup

### Prerequisites
- Elixir/Phoenix development environment
- PostgreSQL running locally
- Sparkline application configured

### Quick Start

```bash
# Navigate to sparkline directory
cd sparkline

# Run the provided script (sets up everything)
./scripts/test_dev_console.sh
```

Or manually:

```bash
# Set required environment variable
export DEV_CONSOLE_ENABLED=true

# Ensure dev environment
unset MIX_ENV  # or export MIX_ENV=dev

# Setup database
mix ecto.create
mix ecto.migrate

# Start server
mix phx.server
```

### Access the Console

Once the server is running, navigate to:
```
http://localhost:4002/dev/sparkline_console
```

## Usage Guide

### 1. Authentication Section

#### Register New User
- Enter email and password
- Password is hashed and stored securely
- User is auto-confirmed for dev testing

#### Login Existing User
- Enter email
- Password verification is DISABLED in dev console (any password works)
- This allows testing with seeded users without knowing passwords

### 2. Credits Section

**Prerequisites**: Must be logged in

#### Grant Credits
- Enter amount (default: 100)
- Add optional description
- Credits are immediately added to user's balance

#### View Balance
- Shows current credit balance
- Auto-refreshes after operations
- Manual refresh button available

#### Transaction History
- Shows last 10 transactions
- Displays amount, description, and timestamp
- Color-coded (green for credits, red for debits)

### 3. Analysis Section

**Prerequisites**: Must be logged in with credits

#### Perform Analysis
- Enter text to analyze
- Submits to Sparkline CORE engine
- Shows:
  - Credits before analysis
  - Credits used
  - Credits after
  - Full analysis results including:
    - Confidence score
    - Sentiment analysis
    - Topic extraction
    - Entity recognition
    - Raw JSON response (collapsible)

## Testing Workflow

### Complete Test Flow

1. **Register User**
   ```
   Email: test@example.com
   Password: test123
   ```

2. **Grant Credits**
   ```
   Amount: 1000
   Description: Initial test credits
   ```

3. **Run Analysis**
   ```
   Text: "The quick brown fox jumps over the lazy dog."
   ```
   - Observe credit deduction (usually 10 credits)
   - Review analysis results
   - Check transaction history

4. **Multiple Analyses**
   - Run several analyses
   - Watch credit balance decrease
   - Test with 0 credits (should fail)

### Testing Edge Cases

#### Insufficient Credits
1. Login/register user
2. Don't grant credits (or use them all)
3. Try to analyze - should show error

#### Duplicate Registration
1. Register user with email
2. Try registering again with same email
3. Should show validation error

#### Invalid Analysis
1. Login and grant credits
2. Submit empty text for analysis
3. Should show validation error

## Troubleshooting

### Console Not Available

**Error**: 404 Not Found at `/dev/sparkline_console`

**Solutions**:
1. Check `DEV_CONSOLE_ENABLED` environment variable:
   ```bash
   echo $DEV_CONSOLE_ENABLED  # Should output: true
   ```

2. Verify you're in dev mode:
   ```bash
   echo $MIX_ENV  # Should be empty or "dev"
   ```

3. Restart server after setting environment:
   ```bash
   export DEV_CONSOLE_ENABLED=true
   mix phx.server
   ```

### Database Errors

**Error**: PostgreSQL connection errors

**Solution**:
```bash
# Ensure PostgreSQL is running
pg_ctl status  # or systemctl status postgresql

# Create/migrate database
mix ecto.create
mix ecto.migrate
```

### Credit Operations Failing

**Error**: Cannot grant credits or balance shows 0

**Check**:
1. User is logged in (green banner shows user info)
2. Database migrations are up to date
3. Check server logs for detailed errors

## Development Notes

### Key Modules Used

- **Auth**: `Sparkline.Accounts.PostgresUserRepository`
- **Credits**: `Sparkline.Billing.CreditLedgerRepository`
- **Analysis**: `SparklineWeb.SparklineAnalyzeController`

### LiveView Location

```
lib/sparkline_web/live/sparkline_console_live.ex
```

### Router Configuration

The route is conditionally compiled in `lib/sparkline_web/router.ex`:

```elixir
if Application.compile_env(:sparkline, :dev_routes) do
  scope "/dev" do
    if Mix.env() == :dev and System.get_env("DEV_CONSOLE_ENABLED") == "true" do
      live "/sparkline_console", SparklineWeb.SparklineConsoleLive, :index
    end
  end
end
```

## Security Considerations

⚠️ **NEVER enable this in production!**

The dev console:
- Bypasses password verification for login
- Shows sensitive data (user IDs, transaction details)
- Has no rate limiting or audit logging
- Allows unlimited credit grants

It's protected by:
1. Compile-time environment check (`Mix.env() == :dev`)
2. Runtime environment variable (`DEV_CONSOLE_ENABLED=true`)
3. Only available on localhost by default

## Future Enhancements

Potential improvements (PRs welcome):
- [ ] Add password verification toggle
- [ ] Include more analysis options
- [ ] Add bulk operations for testing
- [ ] Export/import test data
- [ ] Add performance metrics display
- [ ] Include webhook testing interface

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
