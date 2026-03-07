# Test Support Modules

This directory contains fake/mock implementations that are ONLY used for testing and development.

## CRITICAL SECURITY NOTICE

**These modules MUST NEVER be used in production.** They contain fake implementations that return mock data:

- **FakeStripeClient**: Returns fake Stripe session IDs, fake customer data, and fake webhook events
- **MockProvider**: Returns hardcoded intelligence data including fake email addresses and mock geolocation

## Compile-Time Safety

All modules in this directory are protected with compile-time guards:

```elixir
if Mix.env() in [:test, :dev] do
  defmodule MyMockModule do
    # Implementation only compiled in test/dev environments
  end
end
```

This ensures they cannot be accidentally loaded in production builds.

## Available Modules

### FakeStripeClient

**Purpose**: Fake Stripe API implementation for testing billing flows
**Location**: `test/support/fake_stripe_client.ex`
**Environment**: `:test`, `:dev` only

**Usage**:
```elixir
# config/test.exs
config :prismatic_web, :stripe_client, PrismaticWeb.Billing.FakeStripeClient

# In tests
event = FakeStripeClient.simulate_webhook_event("checkout.session.completed", %{
  session_id: "cs_test_123",
  customer_email: "test@example.com"
})
```

### MockProvider

**Purpose**: Mock enrichment provider for testing intelligence pipeline
**Location**: `test/support/mock_provider.ex`
**Environment**: `:test`, `:dev` only

**Usage**:
```elixir
# In enrichment tests
{:ok, result} = MockProvider.enrich_ip("192.168.1.1", [])
# Returns fake geolocation data for testing
```

## Migration History

**2026-03-07**: Moved fake/mock clients from production lib/ directories to test/support/
- **Before**: `apps/prismatic_web/lib/prismatic_web/billing/fake_stripe_client.ex`
- **After**: `apps/prismatic_web/test/support/fake_stripe_client.ex`
- **Before**: `lib/hawkeye/enrichment/providers/mock_provider.ex`
- **After**: `test/support/mock_provider.ex`

**Security Improvement**: Added compile-time guards to prevent production usage.