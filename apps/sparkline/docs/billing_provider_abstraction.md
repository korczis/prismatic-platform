# Billing Provider Abstraction Layer

## Overview

The Sparkline billing system implements a provider-agnostic abstraction layer that supports multiple payment providers without vendor lock-in. This design allows for runtime provider selection, regional provider preferences, and seamless provider switching.

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                     Application Layer                        │
│                   (Sparkline.Billing)                       │
└────────────────────────┬────────────────────────────────────┘
                         │
┌────────────────────────▼────────────────────────────────────┐
│                  Provider Manager                            │
│            (Sparkline.Billing.ProviderManager)              │
│  • Provider Selection                                        │
│  • Configuration Management                                  │
│  • Webhook Routing                                          │
│  • Health Monitoring                                        │
└────────────────────────┬────────────────────────────────────┘
                         │
┌────────────────────────▼────────────────────────────────────┐
│                  Provider Behavior                           │
│            (Sparkline.Billing.Provider)                     │
│  • Standard Interface Definition                            │
│  • Callback Specifications                                  │
└────────────────────────┬────────────────────────────────────┘
                         │
        ┌────────────────┼────────────────┐
        │                │                │
┌───────▼──────┐ ┌───────▼──────┐ ┌──────▼───────┐
│    Stripe    │ │ LemonSqueezy │ │     Dodo     │
│   Provider   │ │   Provider   │ │   Provider   │
└──────────────┘ └──────────────┘ └──────────────┘
```

## Supported Providers

### Stripe
- **Status**: Stub implementation (ready for integration)
- **Capabilities**: Full-featured payment processing
- **Best For**: US/EU markets, complex billing scenarios
- **Features**:
  - Subscriptions with trials
  - Usage-based billing
  - Multiple payment methods
  - Tax calculation
  - Customer portal
  - Comprehensive webhook support

### Lemon Squeezy
- **Status**: Stub implementation (ready for integration)
- **Capabilities**: Merchant of record model
- **Best For**: Global SaaS, simplified tax compliance
- **Features**:
  - Global tax handling
  - Simplified compliance
  - Built-in checkout
  - Subscription management
  - Digital product delivery

### Dodo
- **Status**: Stub implementation (ready for integration)
- **Capabilities**: Alternative payment provider
- **Best For**: Specific regional markets
- **Features**:
  - Basic subscription management
  - Simple payment processing
  - Regional payment methods

## Provider Selection Strategy

The system selects providers based on a priority hierarchy:

1. **Workspace Preference**: Check `workspace.metadata.billing_provider`
2. **Regional Availability**: Check provider availability for workspace region
3. **Default Provider**: Fall back to configured default (Stripe)
4. **Error Handling**: Return error if no provider available

### Performance Targets
- Provider selection: <1ms
- Adapter initialization: <10ms
- Configuration loading: <5ms

## Configuration

### Environment Variables

```bash
# Stripe
export STRIPE_API_KEY="sk_test_..."
export STRIPE_WEBHOOK_SECRET="whsec_..."
export STRIPE_PUBLISHABLE_KEY="pk_test_..."

# Lemon Squeezy
export LEMONSQUEEZY_API_KEY="ls_api_..."
export LEMONSQUEEZY_STORE_ID="store_..."
export LEMONSQUEEZY_WEBHOOK_SECRET="ls_webhook_..."

# Dodo
export DODO_API_KEY="dodo_api_..."
export DODO_WEBHOOK_SECRET="dodo_webhook_..."
```

### Application Configuration

```elixir
# config/config.exs or config/billing_providers.exs
config :sparkline, Sparkline.Billing.ProviderManager,
  default_provider: :stripe,
  providers: [
    stripe: Sparkline.Billing.Providers.Stripe,
    lemon_squeezy: Sparkline.Billing.Providers.LemonSqueezy,
    dodo: Sparkline.Billing.Providers.Dodo
  ]
```

## Usage Examples

### Creating a Subscription

```elixir
# Provider is automatically selected based on workspace
{:ok, subscription} = Sparkline.Billing.create_subscription(
  workspace,
  "price_professional",
  "pm_payment_method_id"
)
```

### Setting Workspace Provider

```elixir
# Explicitly set provider for a workspace
{:ok, workspace} = Sparkline.Billing.set_provider(workspace, :lemon_squeezy)
```

### Checking Provider Capabilities

```elixir
# Check if provider supports specific features
if Sparkline.Billing.ProviderManager.provider_supports?(:stripe, :usage_based_billing) do
  # Enable usage-based billing features
end
```

### Processing Webhooks

```elixir
# Webhook routing is automatic based on headers/payload
{:ok, result} = Sparkline.Billing.process_webhook(headers, payload)
```

## Provider Interface

All providers must implement the `Sparkline.Billing.Provider` behavior:

```elixir
# Subscription Management
@callback create_subscription(workspace, plan_id, payment_method_id) :: {:ok, Subscription.t()} | {:error, term()}
@callback update_subscription(subscription, new_plan_id) :: {:ok, Subscription.t()} | {:error, term()}
@callback cancel_subscription(subscription, immediate) :: {:ok, Subscription.t()} | {:error, term()}
@callback reactivate_subscription(subscription) :: {:ok, Subscription.t()} | {:error, term()}
@callback pause_subscription(subscription) :: {:ok, Subscription.t()} | {:error, term()}
@callback resume_subscription(subscription) :: {:ok, Subscription.t()} | {:error, term()}

# Payment Method Management
@callback create_payment_method(workspace, payment_details) :: {:ok, PaymentMethod.t()} | {:error, term()}
@callback delete_payment_method(payment_method) :: {:ok, PaymentMethod.t()} | {:error, term()}
@callback set_default_payment_method(workspace, payment_method) :: {:ok, PaymentMethod.t()} | {:error, term()}
@callback list_payment_methods(workspace) :: {:ok, [PaymentMethod.t()]} | {:error, term()}

# ... and more (see Provider behavior for full interface)
```

## Testing

### Unit Tests

```bash
# Test provider manager
mix test test/sparkline/billing/provider_manager_test.exs

# Test individual providers
mix test test/sparkline/billing/providers/stripe_test.exs
mix test test/sparkline/billing/providers/lemon_squeezy_test.exs
mix test test/sparkline/billing/providers/dodo_test.exs
```

### Integration Testing

```elixir
# Test with specific provider
Application.put_env(:sparkline, :default_provider, :lemon_squeezy)
{:ok, subscription} = Billing.create_subscription(workspace, "plan_id")
```

## Implementation Status

| Component | Status | Notes |
|-----------|--------|-------|
| Provider Behavior | ✅ Complete | Full interface defined |
| Provider Manager | ✅ Complete | Selection, routing, health monitoring |
| Stripe Adapter | 🟨 Stub | Ready for Stripity Stripe integration |
| LemonSqueezy Adapter | 🟨 Stub | Ready for API client implementation |
| Dodo Adapter | 🟨 Stub | Awaiting API documentation |
| Webhook Routing | ✅ Complete | Automatic provider detection |
| Configuration | ✅ Complete | Environment-based configuration |
| Testing | ✅ Complete | Unit tests for all components |

## Migration Guide

### From Single Provider to Multi-Provider

1. **Update Configuration**:
   ```elixir
   # Before
   config :sparkline, :billing_provider, Sparkline.Billing.Providers.Dodo

   # After
   config :sparkline, Sparkline.Billing.ProviderManager,
     default_provider: :dodo
   ```

2. **Update Code**:
   ```elixir
   # Before
   provider().create_subscription(...)

   # After
   {:ok, provider} = ProviderManager.get_provider(workspace)
   provider.create_subscription(...)
   ```

3. **Set Workspace Preferences**:
   ```elixir
   # Allow workspaces to choose their provider
   Billing.set_provider(workspace, :stripe)
   ```

## Security Considerations

- **API Keys**: Store in environment variables, never in code
- **Webhook Verification**: Each provider must verify webhook signatures
- **PCI Compliance**: Never store card details directly
- **Audit Logging**: All billing operations are logged
- **Idempotency**: Implement idempotency keys for critical operations

## Future Enhancements

- [ ] Load balancing across providers
- [ ] Automatic failover on provider errors
- [ ] Provider cost optimization (route based on fees)
- [ ] A/B testing different providers
- [ ] Provider-specific feature flags
- [ ] Real-time provider health monitoring
- [ ] Webhook replay mechanism
- [ ] Provider migration tools

## Support

For questions or issues with the billing provider abstraction:
1. Check this documentation
2. Review provider-specific documentation
3. Check test files for usage examples
4. Contact the platform team for assistance

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
