# Product Mapping Setup Guide

This guide explains how to configure and manage the database-backed product mapping system for payment providers.

## Overview

The product mapping system provides a flexible, database-driven way to map external product IDs (from Dodo, Stripe, etc.) to internal package IDs. This eliminates hardcoded mappings and enables:

- Environment-specific configurations (test/staging/production)
- Multi-provider support
- Workspace-specific pricing
- Dynamic updates without code changes

## Architecture

```
External Product ID (Dodo/Stripe) → Database Mapping → Internal Package ID → Credits
```

### Key Components

1. **Migration**: `create_provider_product_mappings` - Creates the database table
2. **Schema**: `ProviderProductMapping` - Ecto schema and business logic
3. **Seeder**: `ProductMappingSeeder` - Auto-seeds on startup
4. **Mix Task**: `mix billing.seed_product_mappings` - Manual seeding
5. **Webhook Handler**: Uses DB lookups for product resolution

## Setup Instructions

### 1. Run Database Migration

```bash
# Run the migration to create the table
mix ecto.migrate
```

### 2. Configure Environment Variables

Set these environment variables before deployment:

```bash
# Dodo Product IDs (Required for Production)
export DODO_STARTER_PRODUCT_ID="pdt_0NVgfw3xekACXtEBDfnWf"
export DODO_PRO_PRODUCT_ID="pdt_0NW0UkePdYk623AZeRwpZ"
export DODO_ENTERPRISE_PRODUCT_ID="pdt_enterprise_id"  # Optional

# Control auto-seeding (default: true)
export AUTO_SEED_PRODUCT_MAPPINGS="true"

# Provider configuration
export BILLING_PROVIDER="dodo"  # or "stripe", "lemonsqueezy"
```

### 3. Fly.io Production Setup

```bash
# Set secrets for production
fly secrets set DODO_STARTER_PRODUCT_ID="pdt_production_starter"
fly secrets set DODO_PRO_PRODUCT_ID="pdt_production_pro"
fly secrets set DODO_WEBHOOK_SECRET="whsec_production_secret"

# Verify secrets are set
fly secrets list

# Deploy with migrations
fly deploy --strategy=rolling
```

### 4. Manual Seeding (if needed)

```bash
# Seed with current environment variables
fly ssh console -C "bin/sparkline eval 'Mix.Tasks.Billing.SeedProductMappings.run([])'"

# Or use the remote console
fly ssh console
> Mix.Tasks.Billing.SeedProductMappings.run([])

# Dry run to preview without changes
> Mix.Tasks.Billing.SeedProductMappings.run(["--dry-run"])
```

## Product Mapping Configuration

### Default Mappings

| Package | Credits | Price | Description |
|---------|---------|-------|-------------|
| Starter | 6 | $10 | Perfect for trying out the platform |
| Pro | 25 | $30 | For power users and small teams |
| Enterprise | 100 | $100 | For large teams and organizations |

### Database Schema

```elixir
%ProviderProductMapping{
  provider: "dodo",                          # Payment provider
  environment: "production",                 # Environment (test/staging/production)
  external_product_id: "pdt_xxx",           # Provider's product ID
  internal_package_id: "starter",           # Our package ID
  credits: 6,                               # Credits included
  price_cents: 1000,                        # Price in cents
  currency: "USD",                          # Currency code
  enabled: true,                            # Active/inactive flag
  priority: 100,                            # Resolution priority
  workspace_id: nil,                        # Optional workspace override
  metadata: %{}                             # Additional data
}
```

## Testing

### Verify Product Mappings

```elixir
# In production console
alias Sparkline.Billing.ProviderProductMapping

# List all mappings
ProviderProductMapping.list_mappings("dodo", "production")

# Test product lookup
ProviderProductMapping.get_by_product_id("pdt_xxx", "dodo", "production")

# Get package details
ProviderProductMapping.get_product_details("pdt_xxx", "dodo", "production")
```

### Test Webhook Processing

```bash
# Send test webhook
curl -X POST https://your-app.fly.dev/api/v1/billing/webhooks/dodo \
  -H "Content-Type: application/json" \
  -H "webhook-id: test_msg" \
  -H "webhook-timestamp: $(date +%s)" \
  -H "webhook-signature: test_signature" \
  -d '{
    "type": "payment.succeeded",
    "data": {
      "payment_id": "test_payment",
      "product_cart": [{"product_id": "pdt_0NVgfw3xekACXtEBDfnWf"}],
      "metadata": {"workspace_id": "workspace_uuid"}
    }
  }'
```

## Common Operations

### Update Product Mapping

```elixir
# Update credits for a product
mapping = ProviderProductMapping.get_by_product_id("pdt_xxx", "dodo", "production")
ProviderProductMapping.upsert_mapping(%{
  provider: mapping.provider,
  environment: mapping.environment,
  external_product_id: mapping.external_product_id,
  internal_package_id: mapping.internal_package_id,
  credits: 10,  # New credit amount
  price_cents: mapping.price_cents
})
```

### Disable a Product

```elixir
# Find and disable
mapping = ProviderProductMapping.get_by_product_id("pdt_xxx", "dodo", "production")
ProviderProductMapping.toggle_mapping(mapping.id, false)
```

### Add Workspace-Specific Pricing

```elixir
# Create workspace override with different pricing
ProviderProductMapping.upsert_mapping(%{
  provider: "dodo",
  environment: "production",
  external_product_id: "pdt_xxx",
  internal_package_id: "starter",
  credits: 10,  # More credits for this workspace
  price_cents: 1000,  # Same price
  workspace_id: "workspace_uuid"
})
```

## Monitoring

### Check Product Resolution

```elixir
# In logs
Logger.info("Product mapping lookup",
  product_id: "pdt_xxx",
  found: not is_nil(mapping),
  package: mapping && mapping.internal_package_id
)
```

### Database Queries

```sql
-- View all mappings
SELECT * FROM provider_product_mappings
WHERE provider = 'dodo' AND environment = 'production';

-- Check for duplicates
SELECT external_product_id, COUNT(*)
FROM provider_product_mappings
WHERE provider = 'dodo' AND environment = 'production'
GROUP BY external_product_id
HAVING COUNT(*) > 1;
```

## Troubleshooting

### Issue: Webhook returns "invalid_product"

**Cause**: Product ID not found in database
**Solution**:
1. Check if product mapping exists
2. Verify environment matches (test vs production)
3. Ensure mapping is enabled
4. Re-run seeding if needed

### Issue: Wrong credits applied

**Cause**: Multiple mappings or wrong priority
**Solution**:
1. Check for duplicate mappings
2. Verify priority settings
3. Check for workspace-specific overrides

### Issue: Auto-seeding not working

**Cause**: Missing environment variables or disabled
**Solution**:
1. Verify `AUTO_SEED_PRODUCT_MAPPINGS=true`
2. Check product ID environment variables are set
3. Review application logs for seeding errors

## Migration from Hardcoded Mappings

The system maintains backward compatibility:

1. **Database First**: Checks database for mapping
2. **Fallback**: Uses hardcoded values if database empty
3. **Gradual Migration**: Can run both systems in parallel

This ensures zero downtime during migration.

## Security Considerations

1. **Environment Isolation**: Test products can't be used in production
2. **Webhook Validation**: All webhooks verified before processing
3. **Idempotency**: Duplicate payments automatically rejected
4. **Audit Trail**: All credit transactions logged

## Future Enhancements

- [ ] Admin UI for managing mappings
- [ ] Bulk import/export functionality
- [ ] A/B testing different price points
- [ ] Time-based pricing (promotions)
- [ ] Geographic pricing variations

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
