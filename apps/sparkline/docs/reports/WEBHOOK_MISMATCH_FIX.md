# WEBHOOK PAYMENT LOOKUP MISMATCH - ROOT CAUSE & FIX

## PROVEN ROOT CAUSE

The `PaymentIntent.find_intent/2` function has a critical flaw when both payment_id and checkout_session_id are provided:

```elixir
# CURRENT BROKEN LOGIC (lib/sparkline/billing/payment_intent.ex:105-131)
case {payment_id, checkout_session_id} do
  {pid, _} when is_binary(pid) and pid != "" ->
    # ONLY searches by payment_id, ignores checkout_session_id completely
    Repo.one(from i in PaymentIntent, where: i.payment_id == ^pid)

  {_, sid} when is_binary(sid) and sid != "" ->
    # Only reached if payment_id is nil/empty
    Repo.one(from i in PaymentIntent, where: i.checkout_session_id == ^sid)
end
```

### The Bug Scenario

1. **CHECKOUT**: Creates PaymentIntent with `checkout_session_id = "cs_test_123"`, `payment_id = nil`
2. **WEBHOOK**: Sends `payment_id = "pay_new_456"` (newly generated) and `session_id = "cs_test_123"` (matching)
3. **EXTRACTION**: Correctly extracts both values
4. **LOOKUP FAILS**: Searches ONLY by payment_id (doesn't exist), NEVER tries checkout_session_id (would match)
5. **RESULT**: Recovery mechanism triggered unnecessarily, potential credit application failure

## EVIDENCE

Test output proves this:
```
=== CHECKOUT CREATED ===
checkout_session_id: cs_test_01JGXDPR0VCAXFAGW1N4K0VF88
payment_id: nil

=== WEBHOOK EXTRACTED ===
extracted checkout_session_id: cs_test_01JGXDPR0VCAXFAGW1N4K0VF88
extracted payment_id: pay_test_123

❌ NOT FOUND - This would trigger recovery
```

## THE FIX

Make `find_intent` try BOTH identifiers instead of stopping at payment_id:

```elixir
def find_intent(payment_id, checkout_session_id) do
  require Logger

  # Try payment_id first if available
  result =
    if is_binary(payment_id) and payment_id != "" do
      Logger.debug("🔍 PaymentIntent lookup by payment_id", payment_id: payment_id)
      Repo.one(from i in PaymentIntent, where: i.payment_id == ^payment_id)
    end

  # If not found by payment_id, try checkout_session_id
  result =
    if is_nil(result) and is_binary(checkout_session_id) and checkout_session_id != "" do
      Logger.debug("🔍 PaymentIntent fallback to checkout_session_id",
        checkout_session_id: checkout_session_id)
      Repo.one(from i in PaymentIntent, where: i.checkout_session_id == ^checkout_session_id)
    else
      result
    end

  if result do
    Logger.debug("✅ PaymentIntent found",
      intent_id: result.id,
      lookup_method: if(result.payment_id == payment_id, do: "payment_id", else: "checkout_session_id")
    )
  else
    Logger.debug("❌ PaymentIntent not found",
      payment_id: payment_id,
      checkout_session_id: checkout_session_id
    )
  end

  result
end
```

## IMPACT

- **BEFORE**: Webhook fails to find intent when payment_id is new but session_id matches
- **AFTER**: Webhook finds intent by falling back to checkout_session_id
- **RECOVERY**: Only triggered when BOTH identifiers genuinely don't match
- **IDEMPOTENCY**: Maintained - still prevents duplicate credits

## VERIFICATION

The fix will make test SCENARIO A pass:
- Webhook with new payment_id but matching session_id will find the intent
- Credits will be applied correctly
- Recovery mechanism only triggered for genuine mismatches

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
