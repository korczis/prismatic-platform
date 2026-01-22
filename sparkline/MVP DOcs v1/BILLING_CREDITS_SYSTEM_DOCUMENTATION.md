# Sparkline Billing & Credits System Documentation

## Executive Summary

Sparkline operates a **prepaid credit-based billing system** where users purchase credit packages and each analysis consumes 1 credit. The system ensures financial integrity through atomic operations, idempotency checks, and comprehensive audit logging.

## Credit Model Architecture

### When Credits are Granted

Credits are **ONLY** added to a workspace in these scenarios:

1. **Purchase Completion** (`checkout.session.completed` webhook)
   - File: `/lib/sparkline/billing/providers/dodo.ex:649-745`
   - Credits granted based on package mapping in database
   - Idempotent processing prevents double-crediting

2. **Manual Admin Grant** (staging/dev only)
   - File: `/lib/sparkline_web/controllers/api/v1/dev/credits_controller.ex`
   - Protected by environment checks
   - Used for testing workflows

3. **Welcome Credits** (new workspace creation)
   - File: `/lib/sparkline/billing/welcome_credits.ex`
   - Configurable initial credit grant
   - One-time per workspace

### When Credits are Charged/Deducted

Credits are **atomically deducted** at specific points:

1. **Analysis Request** (primary consumption path)
   - File: `/lib/sparkline_web/controllers/sparkline_analyze_controller.ex:169-210`
   - **Two-phase commit pattern**:
     - Phase 1: Check quota (line 170)
     - Phase 2: Charge after preflight validation (line 210)
   - **Critical**: Credits charged AFTER validity gates pass
   - 1 credit per analysis, regardless of content type

2. **Refund Processing** (credit reversal)
   - File: `/lib/sparkline/billing/ledger_integration.ex:179-214`
   - Negative deduction (effectively adds credits back)
   - Maintains audit trail with original payment reference

### Analysis → Credit Deduction Flow

```mermaid
sequenceDiagram
    participant User
    participant API
    participant ValidityGate
    participant CreditLedger
    participant Analyzer

    User->>API: POST /api/sparkline/v1/analyze
    API->>CreditLedger: check_quota(workspace_id, 1)

    alt Insufficient Credits
        CreditLedger-->>API: quota_exceeded
        API-->>User: 402 Payment Required
    else Sufficient Credits
        CreditLedger-->>API: within_quota
        API->>ValidityGate: validate_content()

        alt Invalid Content
            ValidityGate-->>API: technical_rejection
            API-->>User: 400 Bad Request (no charge)
        else Valid Content
            ValidityGate-->>API: valid
            API->>CreditLedger: consume_credits!(workspace_id, 1)
            CreditLedger-->>API: credits_deducted
            API->>Analyzer: analyze_core()
            Analyzer-->>API: analysis_result
            API-->>User: 200 OK (analysis complete)
        end
    end
```

**Evidence**: `/lib/sparkline_web/controllers/sparkline_analyze_controller.ex:169-250`

### Credit Ledger Implementation

The credit system uses **double-entry bookkeeping** with atomic operations:

#### Core Repository
- File: `/lib/sparkline/billing/credit_ledger_repository.ex`
- **Balance queries**: <5ms target latency (line 29)
- **Transaction recording**: <10ms target (line 50)
- **Ledger reconciliation**: <50ms target (line 221)

#### Key Operations

1. **add_credit** (lines 50-100)
   - Locks current balance with `FOR UPDATE`
   - Calculates new balance atomically
   - Records transaction with idempotency key
   - Handles duplicate requests gracefully

2. **deduct_credit** (lines 110-166)
   - Verifies sufficient balance before deduction
   - Atomic balance update
   - Returns `insufficient_credits` error when balance too low
   - Idempotency prevents double-charging

3. **reconcile_ledger** (lines 221-270)
   - Verifies transaction chain integrity
   - Detects balance mismatches
   - Ensures no credits created or destroyed

## Payment Provider Integration

### Supported Providers

1. **Dodo** (Primary)
   - File: `/lib/sparkline/billing/providers/dodo.ex`
   - Webhook verification with signature (lines 379-423)
   - Product mapping for packages (lines 493-537)

2. **Stripe** (Secondary)
   - File: `/lib/sparkline/billing/providers/stripe.ex`
   - Standard Stripe webhook handling
   - Checkout session integration

3. **LemonSqueezy** (Tertiary)
   - File: `/lib/sparkline/billing/providers/lemon_squeezy.ex`
   - Alternative payment provider

### Package/Product Mapping

**Critical Configuration**: `/lib/sparkline/billing/providers/dodo/product_mapping.ex`

Packages map to credit amounts:
- **Starter**: 6 credits for $10 (staging: 60 credits for testing)
- **Pro**: 25 credits for $30 (staging: 250 credits for testing)

**Environment-aware credits**: Different credit amounts for staging vs production
- Evidence: `/lib/sparkline/billing/ledger_integration.ex:363-386`

## Webhook Handling & Idempotency

### Webhook Controller
File: `/lib/sparkline_web/controllers/webhook_controller.ex`

#### Idempotency Implementation (lines 29-71)
1. Check if event already processed via `event_id`
2. Return cached response if duplicate
3. Process webhook with signature verification
4. Mark as processed to prevent reprocessing

#### Critical Events

**checkout.session.completed** (lines 649-745 in dodo.ex)
- Extracts product_id from webhook payload
- Maps product_id to package via ProductMapping
- Grants appropriate credits to workspace
- Creates audit log entry

**payment.succeeded** (lines 747-781)
- Secondary confirmation of payment
- May trigger additional credit grant if not already processed

### Signature Verification
File: `/lib/sparkline/billing/providers/dodo/webhook_verification.ex`

Uses webhook headers for verification:
- `webhook-id`
- `webhook-timestamp`
- `webhook-signature`

## Staging vs Production Differences

### Credit Amounts (Environment-Aware)
- **Staging**: 10x credits for testing (60 starter, 250 pro)
- **Production**: Real credit amounts (6 starter, 25 pro)
- Configured via ProductMapping with environment checks

### Admin Endpoints
- **Staging**: `/api/v1/dev/credits` endpoint enabled
- **Production**: Admin endpoints disabled/protected
- Evidence: `/lib/sparkline_web/controllers/api/v1/dev/credits_controller.ex`

### Testing Features
- **Staging**: Can manually grant credits via API
- **Production**: Credits only via real payments
- **Staging**: Extended webhook logging for debugging

## Financial Guarantees

### Atomicity
- All credit operations wrapped in database transactions
- Uses `FOR UPDATE` locks to prevent race conditions
- Evidence: `/lib/sparkline/billing/credit_ledger_repository.ex:324-334`

### Idempotency
- Every operation has unique idempotency key
- Duplicate requests return existing result
- Prevents double-charging or double-crediting
- Evidence: Lines 54, 114, 141-154 in credit_ledger_repository.ex

### Audit Trail
- Every credit movement logged with:
  - Transaction ID
  - Balance before/after
  - Reference type and ID
  - Metadata with timestamps
- Evidence: `/lib/sparkline/billing/billing_audit.ex`

### Reconciliation
- Ledger reconciliation validates transaction chain
- Detects any balance discrepancies
- Ensures credits conserved (no creation/destruction)
- Evidence: `reconcile_ledger/1` function (lines 221-270)

## Error Handling

### Insufficient Credits
- Returns `402 Payment Required` status
- Provides upgrade URL for purchasing
- No partial consumption - all or nothing
- Evidence: `/lib/sparkline_web/controllers/sparkline_analyze_controller.ex:236-246`

### Failed Transactions
- Automatic rollback on errors
- No balance changes on failure
- Comprehensive error logging
- Evidence: Transaction wrapping throughout credit_ledger_repository.ex

## Key Files Reference

| Component | File Path | Lines | Purpose |
|-----------|-----------|-------|---------|
| Credit Ledger | `/lib/sparkline/billing/credit_ledger_repository.ex` | 1-335 | Core credit operations |
| Ledger Integration | `/lib/sparkline/billing/ledger_integration.ex` | 1-420 | High-level credit API |
| Analysis Controller | `/lib/sparkline_web/controllers/sparkline_analyze_controller.ex` | 169-250 | Credit consumption |
| Webhook Handler | `/lib/sparkline_web/controllers/webhook_controller.ex` | 1-250 | Payment webhooks |
| Dodo Provider | `/lib/sparkline/billing/providers/dodo.ex` | 649-745 | Credit granting |

## Testing Credit Flow

1. **Purchase Flow**:
   ```
   Checkout → Payment → Webhook → Credit Grant → Analysis Available
   ```

2. **Consumption Flow**:
   ```
   Analysis Request → Quota Check → Validity Gate → Credit Charge → Analysis
   ```

3. **Refund Flow**:
   ```
   Refund Request → Credit Return → Balance Update → Audit Log
   ```

## Security Considerations

1. **No Credit Creation**: Credits only added via verified payment webhooks
2. **Atomic Operations**: Prevents race conditions and double-spending
3. **Signature Verification**: All webhooks verified before processing
4. **Audit Logging**: Complete trail of all credit movements
5. **Environment Isolation**: Dev/staging features disabled in production

---

*Documentation generated: 2026-01-21*
*Based on known-good production snapshot*