# Credit Webhook Idempotency Implementation

## Overview

The `CreditWebhookController` implements robust idempotency for handling duplicate webhook events from payment providers. This leverages the existing idempotency mechanism built into the `credit_transactions` table.

## How It Works

### 1. Database Level (Already Exists)
```sql
-- From existing migration
CREATE UNIQUE INDEX credit_transactions_idempotency_key_index
ON credit_transactions(idempotency_key)
WHERE idempotency_key IS NOT NULL;
```

### 2. Webhook Controller
```elixir
# apps/prismatic_web/lib/prismatic_web/controllers/api/v1/credit_webhook_controller.ex

def credits(conn, params) do
  # Extract provider_event_id from webhook payload
  provider_event_id = params["provider_event_id"]  # e.g., "evt_dodo_123456"

  # Use as idempotency_key
  LedgerIntegration.credit_purchase!(
    workspace_id,
    credits,
    amount,
    description,
    idempotency_key: provider_event_id  # <-- KEY MECHANISM
  )
end
```

### 3. LedgerIntegration (Existing)
```elixir
def credit_purchase!(workspace_id, credits, amount, description, opts \\ []) do
  idempotency_key = Keyword.get(opts, :idempotency_key)

  # Pass to repository
  CreditLedgerRepository.credit_purchase!(
    workspace_id,
    credits,
    amount,
    description,
    idempotency_key: idempotency_key
  )
end
```

### 4. CreditLedgerRepository (Existing)
```elixir
def credit_purchase!(workspace_id, credits, amount, description, opts \\ []) do
  transaction = %{
    workspace_id: workspace_id,
    amount: amount,
    type: :credit_purchase,
    idempotency_key: opts[:idempotency_key],  # Stored in DB
    # ...
  }

  # Insert or return existing (due to unique constraint)
  case Repo.insert(transaction) do
    {:ok, txn} ->
      txn
    {:error, %{errors: [idempotency_key: {"has already been taken", _}]}} ->
      # Return existing transaction
      Repo.get_by(CreditTransaction, idempotency_key: opts[:idempotency_key])
  end
end
```

## Webhook Flow

### First Webhook Delivery
```
POST /api/v1/billing/webhooks/credits
{
  "provider_event_id": "evt_dodo_123",
  "workspace_id": "...",
  "credits": 5000,
  ...
}

1. Verify signature ✓
2. Extract provider_event_id
3. Call LedgerIntegration with idempotency_key: "evt_dodo_123"
4. Creates new transaction
5. Returns: {"status": "success", "transaction_id": "abc-123"}
```

### Duplicate Webhook Delivery (Same provider_event_id)
```
POST /api/v1/billing/webhooks/credits
{
  "provider_event_id": "evt_dodo_123",  # Same ID
  "workspace_id": "...",
  "credits": 5000,
  ...
}

1. Verify signature ✓
2. Extract provider_event_id
3. Call LedgerIntegration with idempotency_key: "evt_dodo_123"
4. Unique constraint prevents duplicate
5. Returns existing transaction
6. Returns: {"status": "duplicate", "transaction_id": "abc-123"}  # Same transaction ID
```

## Key Benefits

1. **Database-Level Guarantee**: Unique index ensures no duplicates even under race conditions
2. **Provider Event ID as Key**: Natural idempotency key from payment provider
3. **Transparent Handling**: Duplicate webhooks return success (idempotent behavior)
4. **Same Transaction ID**: Client gets same transaction_id for duplicate requests

## Testing Idempotency

```elixir
# Test sending duplicate webhook
test "handles duplicate webhook delivery", %{conn: conn} do
  payload = %{
    "provider_event_id" => "evt_test_123",
    # ...
  }

  # First delivery
  conn1 = post(conn, "/api/v1/billing/webhooks/credits", payload)
  assert json_response(conn1, 200)["status"] == "success"
  transaction_id_1 = json_response(conn1, 200)["transaction_id"]

  # Duplicate delivery
  conn2 = post(conn, "/api/v1/billing/webhooks/credits", payload)
  assert json_response(conn2, 200)["status"] == "duplicate"
  transaction_id_2 = json_response(conn2, 200)["transaction_id"]

  # Same transaction returned
  assert transaction_id_1 == transaction_id_2
end
```

## Provider-Specific Event IDs

Each payment provider uses unique event identifiers:
- **Dodo**: `evt_dodo_[unique_id]`
- **Stripe**: `evt_[unique_id]`
- **Paddle**: `evt_paddle_[unique_id]`

These are guaranteed unique by the provider and perfect for idempotency keys.

## Error Handling

Even if the webhook processing fails after the transaction is created, subsequent retries will:
1. Find the existing transaction via idempotency_key
2. Return success with the same transaction_id
3. Prevent double-charging

This ensures reliability even with network failures or timeouts.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
