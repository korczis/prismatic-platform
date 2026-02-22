# Credit System Database Invariants

## 1. Complete Database Schema

```sql
-- Purchase state tracking table
CREATE TABLE credit_purchases (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  workspace_id UUID NOT NULL REFERENCES workspaces(id),

  -- Purchase identifiers
  external_purchase_id VARCHAR(255) NOT NULL, -- Dodo's purchase ID
  idempotency_key VARCHAR(255) NOT NULL,      -- Computed from external_purchase_id

  -- Package details
  package_type VARCHAR(20) NOT NULL CHECK (package_type IN ('starter', 'pro')),
  credit_amount INTEGER NOT NULL CHECK (
    (package_type = 'starter' AND credit_amount = 6) OR
    (package_type = 'pro' AND credit_amount = 25)
  ),
  price_cents INTEGER NOT NULL CHECK (
    (package_type = 'starter' AND price_cents = 1000) OR
    (package_type = 'pro' AND price_cents = 3000)
  ),
  currency VARCHAR(3) NOT NULL DEFAULT 'USD',

  -- State machine
  status VARCHAR(20) NOT NULL DEFAULT 'pending' CHECK (
    status IN ('pending', 'processing', 'completed', 'failed', 'refunded', 'partially_refunded')
  ),

  -- Payment details
  payment_method VARCHAR(50),
  payment_provider VARCHAR(50) DEFAULT 'dodo',
  provider_metadata JSONB DEFAULT '{}',

  -- Ledger linkage
  ledger_transaction_id UUID REFERENCES credit_transactions(id),
  credits_applied_at TIMESTAMP WITH TIME ZONE,

  -- Refund tracking
  refund_amount_cents INTEGER DEFAULT 0 CHECK (refund_amount_cents >= 0),
  refund_credit_amount INTEGER DEFAULT 0 CHECK (refund_credit_amount >= 0),
  refunded_at TIMESTAMP WITH TIME ZONE,

  -- Audit trail
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),

  -- Unique constraints
  CONSTRAINT unique_external_purchase UNIQUE (external_purchase_id, payment_provider),
  CONSTRAINT unique_idempotency UNIQUE (idempotency_key),

  -- Business rule: credits only applied when completed
  CONSTRAINT credits_only_when_completed CHECK (
    (status = 'completed' AND ledger_transaction_id IS NOT NULL AND credits_applied_at IS NOT NULL) OR
    (status != 'completed' AND ledger_transaction_id IS NULL AND credits_applied_at IS NULL)
  ),

  -- Business rule: refunds only on completed purchases
  CONSTRAINT refunds_require_completion CHECK (
    (status IN ('refunded', 'partially_refunded')) = (refunded_at IS NOT NULL)
  ),

  -- Index for fast lookups
  INDEX idx_workspace_status (workspace_id, status),
  INDEX idx_external_purchase (external_purchase_id, payment_provider),
  INDEX idx_created_at (created_at DESC)
);

-- Enhanced credit_transactions table
ALTER TABLE credit_transactions
  ADD CONSTRAINT unique_idempotency UNIQUE (idempotency_key),
  ADD CONSTRAINT valid_transaction_type CHECK (
    transaction_type IN ('credit', 'debit')
  ),
  ADD CONSTRAINT valid_reference_type CHECK (
    reference_type IN ('purchase', 'refund', 'adjustment', 'usage', 'expiration')
  ),
  ADD CONSTRAINT balance_consistency CHECK (
    CASE
      WHEN transaction_type = 'credit' THEN balance_after = balance_before + amount
      WHEN transaction_type = 'debit' THEN balance_after = balance_before - amount
    END
  ),
  ADD CONSTRAINT positive_amounts CHECK (amount > 0),
  ADD CONSTRAINT non_negative_balances CHECK (
    balance_before >= 0 AND balance_after >= 0
  );
```

## 2. Bulletproof Invariant Rules

### Core Invariants (MUST NEVER BE VIOLATED)

1. **Single Credit Application**: Each purchase can create EXACTLY ONE credit transaction
   - Enforced by: `ledger_transaction_id` foreign key (one-to-one)
   - Validated by: `credits_only_when_completed` check constraint

2. **Idempotency Absolute**: No duplicate processing of webhooks
   - Enforced by: `unique_idempotency` constraint on both tables
   - Strategy: `SHA256(provider + external_purchase_id + timestamp)`

3. **State Machine Immutability**: Only valid state transitions allowed
   - Terminal states: `completed`, `failed`, `refunded`
   - No backward transitions from terminal states
   - Enforced by: Database trigger (see below)

4. **Credit-Purchase Atomicity**: Credits and purchase status update together
   - Enforced by: Transaction with SERIALIZABLE isolation
   - Both operations succeed or both fail

5. **Balance Consistency**: Ledger balance always equals sum of transactions
   - Enforced by: `balance_consistency` check constraint
   - Triggers maintain running balance

6. **Package Integrity**: Only valid package configurations allowed
   - Enforced by: Complex CHECK constraints on package_type/credit_amount/price_cents
   - No manual override possible

7. **Refund Safety**: Refunds only debit what was credited
   - Track `refund_credit_amount` separately
   - Never exceed original `credit_amount`

8. **Workspace Isolation**: Transactions never cross workspace boundaries
   - Enforced by: Foreign key constraints
   - All queries include workspace_id

9. **Append-Only Ledger**: Credit transactions are immutable
   - No UPDATE allowed on credit_transactions
   - Only INSERT permitted

10. **Reference Integrity**: Every credit links to valid purchase
    - Enforced by: Foreign key from purchase to ledger
    - reference_id in ledger points back to purchase

## 3. State Machine

```mermaid
stateDiagram-v2
    [*] --> pending: Purchase Created

    pending --> processing: Payment Initiated
    pending --> failed: Payment Rejected

    processing --> completed: Payment Confirmed
    processing --> failed: Payment Failed

    completed --> partially_refunded: Partial Refund
    completed --> refunded: Full Refund

    partially_refunded --> refunded: Remaining Refund

    failed --> [*]: Terminal
    refunded --> [*]: Terminal
    completed --> [*]: Terminal (if no refund)
```

### State Transition Rules

| From State | To State | Trigger | Side Effects |
|------------|----------|---------|--------------|
| pending | processing | Dodo webhook: payment_intent.processing | Update metadata |
| pending | failed | Dodo webhook: payment_intent.failed | Log failure reason |
| processing | completed | Dodo webhook: payment_intent.succeeded | **CREATE LEDGER ENTRY** |
| processing | failed | Dodo webhook: payment_intent.failed | Log failure reason |
| completed | partially_refunded | Dodo webhook: refund.created (partial) | Debit ledger partially |
| completed | refunded | Dodo webhook: refund.created (full) | Debit ledger fully |
| partially_refunded | refunded | Dodo webhook: refund.created (remaining) | Debit ledger remaining |

## 4. Database Triggers and Functions

```sql
-- Prevent invalid state transitions
CREATE OR REPLACE FUNCTION validate_purchase_state_transition()
RETURNS TRIGGER AS $$
BEGIN
  -- Terminal states cannot change
  IF OLD.status IN ('completed', 'failed', 'refunded') AND OLD.status != NEW.status THEN
    RAISE EXCEPTION 'Cannot transition from terminal state % to %', OLD.status, NEW.status;
  END IF;

  -- Validate specific transitions
  CASE OLD.status
    WHEN 'pending' THEN
      IF NEW.status NOT IN ('processing', 'failed') THEN
        RAISE EXCEPTION 'Invalid transition from pending to %', NEW.status;
      END IF;
    WHEN 'processing' THEN
      IF NEW.status NOT IN ('completed', 'failed') THEN
        RAISE EXCEPTION 'Invalid transition from processing to %', NEW.status;
      END IF;
    WHEN 'completed' THEN
      IF NEW.status NOT IN ('partially_refunded', 'refunded', 'completed') THEN
        RAISE EXCEPTION 'Invalid transition from completed to %', NEW.status;
      END IF;
    WHEN 'partially_refunded' THEN
      IF NEW.status NOT IN ('refunded', 'partially_refunded') THEN
        RAISE EXCEPTION 'Invalid transition from partially_refunded to %', NEW.status;
      END IF;
  END CASE;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER enforce_state_transitions
  BEFORE UPDATE ON credit_purchases
  FOR EACH ROW
  EXECUTE FUNCTION validate_purchase_state_transition();

-- Maintain ledger balance consistency
CREATE OR REPLACE FUNCTION update_credit_balance()
RETURNS TRIGGER AS $$
DECLARE
  v_current_balance DECIMAL(10,2);
BEGIN
  -- Get current balance for workspace (with row lock)
  SELECT COALESCE(balance_after, 0) INTO v_current_balance
  FROM credit_transactions
  WHERE workspace_id = NEW.workspace_id
  ORDER BY inserted_at DESC
  LIMIT 1
  FOR UPDATE;

  -- Set balance_before
  NEW.balance_before := COALESCE(v_current_balance, 0);

  -- Calculate balance_after
  IF NEW.transaction_type = 'credit' THEN
    NEW.balance_after := NEW.balance_before + NEW.amount;
  ELSIF NEW.transaction_type = 'debit' THEN
    NEW.balance_after := NEW.balance_before - NEW.amount;
    -- Prevent negative balance
    IF NEW.balance_after < 0 THEN
      RAISE EXCEPTION 'Insufficient credits. Current balance: %, Attempted debit: %',
        NEW.balance_before, NEW.amount;
    END IF;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER maintain_balance
  BEFORE INSERT ON credit_transactions
  FOR EACH ROW
  EXECUTE FUNCTION update_credit_balance();

-- Prevent updates to ledger (append-only)
CREATE OR REPLACE FUNCTION prevent_ledger_update()
RETURNS TRIGGER AS $$
BEGIN
  RAISE EXCEPTION 'Credit transactions are immutable. No updates allowed.';
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER enforce_append_only
  BEFORE UPDATE ON credit_transactions
  FOR EACH ROW
  EXECUTE FUNCTION prevent_ledger_update();
```

## 5. Transaction Isolation Requirements

### Critical Operations Requiring SERIALIZABLE Isolation

```sql
-- Purchase completion with credit application
BEGIN TRANSACTION ISOLATION LEVEL SERIALIZABLE;

-- 1. Update purchase status
UPDATE credit_purchases
SET
  status = 'completed',
  updated_at = NOW()
WHERE
  id = :purchase_id
  AND status = 'processing';

-- 2. Create ledger entry (triggers maintain balance)
INSERT INTO credit_transactions (
  workspace_id,
  transaction_type,
  amount,
  reference_type,
  reference_id,
  description,
  idempotency_key,
  metadata,
  inserted_at
) VALUES (
  :workspace_id,
  'credit',
  :credit_amount,
  'purchase',
  :purchase_id,
  'Credit purchase: ' || :package_type,
  :idempotency_key,
  jsonb_build_object('package_type', :package_type),
  NOW()
) RETURNING id INTO v_transaction_id;

-- 3. Link purchase to ledger
UPDATE credit_purchases
SET
  ledger_transaction_id = v_transaction_id,
  credits_applied_at = NOW()
WHERE id = :purchase_id;

COMMIT;
```

### Operations Requiring READ COMMITTED Isolation

- Reading current balance (non-critical)
- Listing purchase history
- Analytics queries

### Deadlock Prevention Strategy

1. **Consistent Lock Order**: Always lock in order: purchases → transactions
2. **Row-Level Locking**: Use `SELECT ... FOR UPDATE` on specific rows
3. **Timeout Configuration**: Set `lock_timeout = '5s'` for all credit operations
4. **Retry Logic**: Implement exponential backoff for serialization failures

## 6. Idempotency Key Strategy

### Generation Formula

```elixir
defmodule CreditSystem.Idempotency do
  def generate_key(provider, external_id, timestamp \\ nil) do
    # Use webhook timestamp if available, otherwise current time
    ts = timestamp || DateTime.utc_now() |> DateTime.to_unix()

    # Create deterministic key
    data = "#{provider}:#{external_id}:#{div(ts, 300)}"  # 5-minute windows

    # Generate SHA256 hash
    :crypto.hash(:sha256, data)
    |> Base.encode16(case: :lower)
  end

  def for_purchase(external_purchase_id) do
    generate_key("dodo", external_purchase_id)
  end

  def for_ledger_entry(purchase_id, operation) do
    # Ensures one ledger entry per purchase operation
    "#{purchase_id}:#{operation}"
  end
end
```

### Idempotency Enforcement

1. **Database Level**: UNIQUE constraints prevent duplicates
2. **Application Level**: Check before insert
3. **Webhook Level**: Store processed webhook IDs in Redis (TTL: 7 days)

## 7. Critical Queries

### Apply Credits (Atomic Operation)

```elixir
defmodule CreditSystem.Operations do
  def apply_credits(purchase_id) do
    Ecto.Multi.new()
    |> Ecto.Multi.run(:lock_purchase, fn repo, _ ->
      repo.get_by(CreditPurchase,
        id: purchase_id,
        status: "processing"
      )
      |> repo.preload(:workspace)
      |> case do
        nil -> {:error, :invalid_state}
        purchase -> {:ok, purchase}
      end
    end)
    |> Ecto.Multi.run(:create_ledger_entry, fn repo, %{lock_purchase: purchase} ->
      %CreditTransaction{}
      |> CreditTransaction.changeset(%{
        workspace_id: purchase.workspace_id,
        transaction_type: "credit",
        amount: purchase.credit_amount,
        reference_type: "purchase",
        reference_id: purchase.id,
        idempotency_key: CreditSystem.Idempotency.for_ledger_entry(purchase.id, "credit"),
        description: "Credit purchase: #{purchase.package_type}",
        metadata: %{
          package_type: purchase.package_type,
          external_purchase_id: purchase.external_purchase_id
        }
      })
      |> repo.insert()
    end)
    |> Ecto.Multi.run(:complete_purchase, fn repo, %{lock_purchase: purchase, create_ledger_entry: transaction} ->
      purchase
      |> CreditPurchase.complete_changeset(%{
        status: "completed",
        ledger_transaction_id: transaction.id,
        credits_applied_at: DateTime.utc_now()
      })
      |> repo.update()
    end)
    |> Repo.transaction(isolation_level: :serializable)
  end
end
```

### Get Current Balance (With Caching)

```elixir
def get_balance(workspace_id) do
  # Try cache first
  case Redis.get("balance:#{workspace_id}") do
    {:ok, balance} when not is_nil(balance) ->
      {:ok, String.to_float(balance)}

    _ ->
      # Fallback to database
      query = from t in CreditTransaction,
        where: t.workspace_id == ^workspace_id,
        order_by: [desc: t.inserted_at],
        limit: 1,
        select: t.balance_after

      balance = Repo.one(query) || 0.0

      # Update cache with 1-minute TTL
      Redis.setex("balance:#{workspace_id}", 60, balance)

      {:ok, balance}
  end
end
```

## 8. Monitoring and Alerts

### Key Metrics to Track

1. **Double-Credit Attempts**: Count of duplicate idempotency key violations
2. **State Machine Violations**: Count of invalid transition attempts
3. **Balance Inconsistencies**: Periodic reconciliation checks
4. **Webhook Processing Time**: P50, P95, P99 latencies
5. **Failed Transactions**: By reason and provider

### Alert Thresholds

- Any double-credit attempt → CRITICAL alert
- State machine violation → WARNING alert
- Balance mismatch > $0.01 → CRITICAL alert
- Webhook processing > 5s → WARNING alert
- Failed transaction rate > 5% → WARNING alert

## 9. Testing Strategy

### Unit Tests
- State machine transitions
- Idempotency key generation
- Balance calculations

### Integration Tests
- Concurrent purchase processing
- Webhook replay scenarios
- Refund processing
- Network partition handling

### Chaos Testing
- Random webhook order
- Duplicate webhooks
- Database connection drops
- Redis cache failures

## 10. Recovery Procedures

### Double-Credit Detected

1. Immediate transaction rollback
2. Log full context to audit table
3. Send alert to engineering
4. Automatic reconciliation attempt
5. Manual review if reconciliation fails

### Balance Inconsistency

1. Lock affected workspace
2. Recalculate balance from ledger
3. Identify discrepancy source
4. Apply adjustment transaction
5. Notify customer if needed

### Failed Purchase Recovery

1. Check webhook logs
2. Verify payment provider status
3. Reconcile if payment succeeded
4. Refund if payment failed but charged
5. Update purchase status accordingly

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
