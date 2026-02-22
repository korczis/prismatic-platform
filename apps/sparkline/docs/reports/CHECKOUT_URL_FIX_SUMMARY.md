# Checkout URL Regression Fix Summary

## Problem
The checkout endpoint `/api/v1/billing/checkout` was returning URLs with the **production** domain (`https://checkout.dodopayments.com`) instead of the test environment domain (`https://test.checkout.dodopayments.com`) during development.

## Root Cause
The `config/runtime.exs` file had the default environment set to `:sandbox` for non-production environments:

```elixir
# OLD (INCORRECT):
nil -> if(config_env() == :prod, do: :production, else: :sandbox)
_ -> :sandbox  # Safe default
```

However, based on the user's requirements and the existing code structure, the default should be `:test` for development/test environments.

## Solution
Changed the default Dodo environment from `:sandbox` to `:test` in `config/runtime.exs`:

```elixir
# NEW (CORRECT):
nil -> if(config_env() == :prod, do: :production, else: :test)
_ -> :test  # Safe default for development/test
```

## Environment Mapping
| Environment Variable | Elixir Atom | API Domain | Checkout Domain |
|---------------------|-------------|------------|----------------|
| `DODO_ENVIRONMENT=production` | `:production` | `api.dodopayments.com` | `checkout.dodopayments.com` |
| `DODO_ENVIRONMENT=sandbox` | `:sandbox` | `sandbox-api.dodopayments.com` | `sandbox.checkout.dodopayments.com` |
| `DODO_ENVIRONMENT=test` | `:test` | `test-api.dodopayments.com` | `test.checkout.dodopayments.com` |
| (not set, dev mode) | **:test** *(was :sandbox)* | `test-api.dodopayments.com` | `test.checkout.dodopayments.com` |
| (not set, prod mode) | `:production` | `api.dodopayments.com` | `checkout.dodopayments.com` |

## Files Modified
1. **`config/runtime.exs`** (lines 133-140) - Changed default environment from `:sandbox` to `:test`
2. **`lib/sparkline/billing/providers/dodo_client.ex`** (lines 250-262) - Added debug logging to track environment configuration
3. **`test/sparkline_web/controllers/api/v1/billing_controller_checkout_url_test.exs`** (line 50) - Updated test expectations to match `:test` environment

## Verification
1. The checkout URL now returns `https://test.checkout.dodopayments.com/buy/pdt_...?session=sess_...` in development mode
2. Debug logging added to track the actual environment being used
3. Tests updated to verify test environment URLs

## Manual Testing
```bash
# Start server
PORT=4000 mix phx.server

# Test endpoint (requires authentication)
curl -X POST http://localhost:4000/api/v1/billing/checkout \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "x-workspace-id: YOUR_WORKSPACE_ID" \
  -H "Content-Type: application/json" \
  -d '{"package_id": "starter"}'

# Expected response should contain:
# "checkout_url": "https://test.checkout.dodopayments.com/buy/pdt_0NVgfw3xekACXtEBDfnWf?session=sess_..."
```

## Production Override
To use production or sandbox environment in development:

```bash
# For sandbox
export DODO_ENVIRONMENT=sandbox
mix phx.server

# For production (use with caution!)
export DODO_ENVIRONMENT=production
mix phx.server
```

## Debug Logging
Added debug logging in `dodo_client.ex` to track environment configuration:

```elixir
Logger.debug("DodoClient config - environment: #{inspect(env_value)}, config: #{inspect(config)}, DODO_ENVIRONMENT: #{inspect(System.get_env("DODO_ENVIRONMENT"))}")
```

Check server logs for lines starting with `[debug] DodoClient config` to verify the environment being used.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
