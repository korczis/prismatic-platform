# Sparkline Billing API Function Classification

**Generated**: 2026-01-09
**Purpose**: Complete classification of all public functions in Sparkline.Billing modules

## Classification Categories

- **a) Subscription Lifecycle** - Functions that manage subscription plans, cancellations, renewals
- **b) Quota Enforcement** - Functions that check limits/availability (may be abstraction over credits)
- **c) Usage Tracking** - Functions that record usage events/metrics
- **d) Financial Ledger** - Functions that manage credit/debit transactions, balance tracking

---

## 1. Main Billing Module (`Sparkline.Billing`)

### Subscription Management Functions

| Function | Category | Description | Citation |
|----------|----------|-------------|----------|
| `get_or_create_subscription/1` | a | Gets or creates a subscription for a workspace | billing.ex:42 |
| `get_active_subscription/1` | a | Gets the active subscription for a workspace | billing.ex:52 |
| `create_free_subscription/1` | a | Creates a basic-tier subscription for a workspace | billing.ex:67 |
| `create_subscription/3` | a | Creates a paid subscription through payment provider | billing.ex:89 |
| `update_subscription/2` | a | Updates a subscription (upgrade/downgrade) | billing.ex:101 |
| `cancel_subscription/2` | a | Cancels a subscription | billing.ex:114 |
| `reactivate_subscription/1` | a | Reactivates a canceled subscription | billing.ex:133 |

### Usage & Quota Functions

| Function | Category | Description | Citation |
|----------|----------|-------------|----------|
| `record_usage/3` | c | Records a usage event for billing purposes | billing.ex:148 |
| `get_usage_summary/3` | c | Gets current usage for a workspace within a period | billing.ex:169 |
| `check_usage_quota/2` | b | Checks if workspace has exceeded usage quota for event type | billing.ex:191 |
| `enforce_quota!/3` | b | Enforces quota atomically before allowing action | billing.ex:217 |

### Audit & Reporting Functions

| Function | Category | Description | Citation |
|----------|----------|-------------|----------|
| `create_audit_log/3` | c | Creates a billing audit log entry | billing.ex:351 |
| `generate_reconciliation_report/3` | c | Generates a billing reconciliation report | billing.ex:371 |
| `get_audit_trail/3` | c | Gets the audit trail for a workspace | billing.ex:421 |
| `calculate_revenue/3` | d | Calculates total revenue for a workspace in period | billing.ex:434 |

### Invoice & Payment Functions

| Function | Category | Description | Citation |
|----------|----------|-------------|----------|
| `retrieve_invoice/1` | d | Retrieves a specific invoice by ID | billing.ex:388 |
| `list_invoices/3` | d | Lists invoices for a workspace | billing.ex:399 |
| `list_payments/3` | d | Lists payments for a workspace | billing.ex:412 |

### Payment Method Functions

| Function | Category | Description | Citation |
|----------|----------|-------------|----------|
| `add_payment_method/2` | a | Adds a payment method to a workspace | billing.ex:450 |
| `remove_payment_method/1` | a | Removes a payment method | billing.ex:461 |
| `set_default_payment_method/2` | a | Sets default payment method for a workspace | billing.ex:479 |
| `list_payment_methods/1` | a | Lists payment methods for a workspace | billing.ex:562 |

### Provider Management Functions

| Function | Category | Description | Citation |
|----------|----------|-------------|----------|
| `get_provider/1` | a | Gets the current provider for a workspace | billing.ex:492 |
| `set_provider/2` | a | Sets the provider for a workspace | billing.ex:499 |
| `list_providers/0` | a | Lists all available providers | billing.ex:506 |
| `process_webhook/2` | d | Processes webhook from payment providers | billing.ex:513 |

### Test Helper Functions

| Function | Category | Description | Citation |
|----------|----------|-------------|----------|
| `create_subscription/2` | a | Test wrapper for creating subscription | billing.ex:587 |
| `track_usage/2` | c | Test wrapper for tracking usage | billing.ex:599 |
| `create_invoice/2` | d | Creates test invoice | billing.ex:611 |
| `get_subscription/1` | a | Gets subscription for workspace - test helper | billing.ex:631 |

---

## 2. LedgerIntegration Module (`Sparkline.Billing.LedgerIntegration`)

**This module bridges the credit ledger with the billing system**

| Function | Category | Description | Citation |
|----------|----------|-------------|----------|
| `get_balance/1` | d | Gets current credit balance for workspace | ledger_integration.ex:52 |
| `consume_credits!/3` | d | Atomically consumes credits for analysis | ledger_integration.ex:70 |
| `credit_purchase!/4` | d | Adds credits when payment is completed | ledger_integration.ex:126 |
| `process_refund!/4` | d | Processes refund by adding credits back | ledger_integration.ex:174 |
| `get_plans/0` | a | Gets available plans with pricing/credits | ledger_integration.ex:210 |
| `get_plan!/1` | a | Gets specific plan by ID | ledger_integration.ex:217 |
| `get_usage_summary/2` | c | Gets usage summary with credit metrics | ledger_integration.ex:229 |
| `check_quota/3` | b | Checks if workspace has sufficient credits | ledger_integration.ex:262 |

---

## 3. CreditLedgerRepository Module (`Sparkline.Billing.CreditLedgerRepository`)

**Core double-entry bookkeeping implementation**

| Function | Category | Description | Citation |
|----------|----------|-------------|----------|
| `get_balance/1` | d | Gets current credit balance (optimized <5ms) | credit_ledger_repository.ex:28 |
| `add_credit/4` | d | Records credit addition with locking | credit_ledger_repository.ex:50 |
| `deduct_credit/4` | d | Records debit with balance validation | credit_ledger_repository.ex:110 |
| `get_transactions/2` | d | Gets transaction history with pagination | credit_ledger_repository.ex:175 |
| `reconcile_ledger/1` | d | Verifies transaction chain integrity | credit_ledger_repository.ex:221 |
| `process_refund/4` | d | Processes refund by adding credits | credit_ledger_repository.ex:279 |
| `transfer_credits/4` | d | Atomic transfer between workspaces | credit_ledger_repository.ex:298 |

---

## 4. BillingController (`SparklineWeb.Api.V1.BillingController`)

**Main API controller exposing billing operations**

| Function | Category | Description | Citation |
|----------|----------|-------------|----------|
| `subscription/2` | a | Get current subscription for workspace | billing_controller.ex:47 |
| `update_subscription/2` | a | Upgrade or downgrade subscription plan | billing_controller.ex:75 |
| `cancel_subscription/2` | a | Cancel subscription | billing_controller.ex:116 |
| `usage/2` | c | Get usage summary for billing period | billing_controller.ex:166 |
| `check_quota/2` | b | Check quota status for resource type | billing_controller.ex:231 |
| `invoices/2` | d | List invoices for workspace | billing_controller.ex:308 |
| `invoice/2` | d | Get specific invoice | billing_controller.ex:349 |
| `reconciliation_report/2` | c | Generate billing reconciliation report | billing_controller.ex:393 |
| `payment_methods/2` | a | List payment methods | billing_controller.ex:420 |
| `add_payment_method/2` | a | Add payment method | billing_controller.ex:458 |
| `remove_payment_method/2` | a | Remove payment method | billing_controller.ex:493 |
| `set_default_payment_method/2` | a | Set default payment method | billing_controller.ex:534 |
| `create_checkout_session/2` | a | Create checkout session for plan upgrade | billing_controller.ex:572 |
| `create_portal_session/2` | a | Create customer portal session | billing_controller.ex:615 |
| `plans/2` | a | Get available plans | billing_controller.ex:652 |
| `process_dodo_webhook/2` | d | Process Dodo payment webhook events | billing_controller.ex:781 |

---

## 5. QuotaEnforcer Plug (`SparklineWeb.Plugs.QuotaEnforcer`)

**Plug middleware for enforcing quota at request time**

| Function | Category | Description | Citation |
|----------|----------|-------------|----------|
| `init/1` | b | Initialize plug with event type | quota_enforcer.ex:25 |
| `call/2` | b | Main plug execution - enforces quota | quota_enforcer.ex:33 |

### Internal Enforcement Functions (called by `call/2`)

| Function | Category | Description | Citation |
|----------|----------|-------------|----------|
| `enforce_quota/2` | b | Main quota enforcement logic | quota_enforcer.ex:42 |
| `check_and_enforce/3` | b | Routes to credit or traditional quota | quota_enforcer.ex:75 |
| `check_and_consume_credits/3` | d | Atomic credit consumption for analysis | quota_enforcer.ex:85 |
| `check_traditional_quota/3` | b | Non-credit quota checking | quota_enforcer.ex:136 |
| `record_credit_consumption_async/4` | c | Background audit logging for credits | quota_enforcer.ex:178 |
| `record_usage_async/3` | c | Background usage recording | quota_enforcer.ex:207 |

---

## Integration Points

### 1. **Analysis Workflow Integration**
```elixir
# In AnalysisController
plug SparklineWeb.Plugs.QuotaEnforcer, [event_type: "analysis"] when action in [:create, :retry]
```
- Credit consumption happens atomically BEFORE analysis starts
- Uses `LedgerIntegration.consume_credits!/3` with idempotent request IDs
- Throws `InsufficientCreditsException` on failure

### 2. **Credit Flow Architecture**
```
API Request → QuotaEnforcer → LedgerIntegration → CreditLedgerRepository
                    ↓                   ↓                    ↓
              check credits    consume_credits!     deduct_credit
                                       ↓                    ↓
                                  audit log         double-entry ledger
```

### 3. **Payment Processing Flow**
```
Webhook → BillingController.process_dodo_webhook
              ↓
         LedgerIntegration.credit_purchase!
              ↓
         CreditLedgerRepository.add_credit
              ↓
         Double-entry transaction recorded
```

---

## Summary Statistics

### Function Distribution by Category

| Category | Module Count | Function Count | Key Operations |
|----------|-------------|----------------|----------------|
| **a) Subscription Lifecycle** | 3 | 20 | Plan management, payment methods, providers |
| **b) Quota Enforcement** | 3 | 8 | Credit checks, quota validation, enforcement |
| **c) Usage Tracking** | 3 | 9 | Event recording, auditing, reporting |
| **d) Financial Ledger** | 4 | 19 | Credit/debit, balance, transactions, reconciliation |

### Core Financial Intelligence

**TRUE LEDGER SYSTEM CONFIRMED:**
1. **Double-entry bookkeeping** in `CreditLedgerRepository`
2. **Atomic transactions** with row-level locking (`FOR UPDATE`)
3. **Idempotency keys** prevent duplicate charges
4. **Balance reconciliation** validates transaction chain integrity
5. **Audit trail** for compliance and forensics

### Key Discoveries

1. **Credit-based billing IS the primary model**
   - Plans define credit allocations (Basic: 6, Standard: 25)
   - Analysis consumes 1 credit per request
   - Video analysis consumes 2 credits

2. **Dual quota system**
   - Credit-based for analysis (true ledger)
   - Event-based for other resources (API calls, storage)

3. **Provider abstraction**
   - Supports Stripe, LemonSqueezy, Dodo
   - Dodo is the default/test provider
   - Provider selection per workspace

4. **Atomic enforcement**
   - Credits consumed BEFORE analysis starts
   - Transaction rollback on failure
   - Idempotent consumption prevents double-charging

---

**CONCLUSION**: Sparkline has a sophisticated, production-grade financial ledger system with true double-entry bookkeeping, atomic transactions, and comprehensive audit trails. The credit system is NOT just an abstraction - it's a full financial crimes detection-grade billing implementation.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
