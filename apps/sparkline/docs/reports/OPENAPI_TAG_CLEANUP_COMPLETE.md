# OpenAPI Spec Tag Cleanup - Complete

## Summary
Successfully cleaned up the OpenAPI specification to exclude legacy subscription/plan endpoints and reorganized tags for better clarity.

## Changes Made

### 1. Updated Tag Definitions in `api_spec.ex`
- **Removed Tags**: "Billing" (generic), "Lovable Integration", "Email Testing"
- **Added Tags**:
  - "Analyze" - Content analysis and processing with CORE engine
  - "Credits" - Credit management and purchase operations
  - "Payments" - Payment methods and checkout operations
  - "Invoices" - Invoice management and history
  - "Webhooks" - Webhook endpoints for payment processors

### 2. Endpoint Filtering
Added `filter_paths/1` function to exclude legacy subscription endpoints:
- `/api/v1/billing/subscription` - EXCLUDED
- `/api/v1/billing/plans` - EXCLUDED

### 3. Controller Tag Updates
- **BillingController**:
  - Invoice operations → "Invoices" tag
  - Payment method operations → "Payments" tag
  - Checkout/portal operations → "Payments" tag
  - Webhook operations → "Webhooks" tag
- **AnalysisController**: All operations → "Analyze" tag
- **CreditsController**: Already using "Credits" tag (no change needed)

## Current Endpoint Organization

### Analyze
- `/api/v1/analyze` - Main analysis endpoint
- `/api/v1/analyses` - List analyses
- `/api/v1/analyses/{id}` - Get/delete analysis
- `/api/v1/analyses/{id}/retry` - Retry analysis
- `/api/v1/analyses/stats` - Analysis statistics

### Credits
- `/api/v1/credits/balance` - Get credit balance
- `/api/v1/credits/packages` - List available packages
- `/api/v1/credits/purchase` - Purchase credits
- `/api/v1/credits/webhooks/credits` - Credits webhook

### Payments
- `/api/v1/billing/payment_methods` - List/add payment methods
- `/api/v1/billing/payment_methods/{id}` - Remove payment method
- `/api/v1/billing/payment_methods/{id}/default` - Set default
- `/api/v1/billing/checkout` - Create checkout session
- `/api/v1/billing/portal` - Create customer portal session

### Invoices
- `/api/v1/billing/invoices` - List invoices
- `/api/v1/billing/invoices/{id}` - Get specific invoice

### Webhooks
- `/api/v1/billing/webhooks/dodo` - Dodo payment webhook

## Testing
Run `mix sparkline.openapi.generate` to regenerate the OpenAPI spec.
View at: http://localhost:4000/api/swaggerui

## Files Modified
1. `/sparkline/lib/sparkline_web/api_spec.ex` - Updated tags and added filtering
2. `/sparkline/lib/sparkline_web/controllers/api/v1/billing_controller.ex` - Updated operation tags
3. `/sparkline/lib/sparkline_web/controllers/api/v1/analysis_controller.ex` - Updated operation tags

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
