# Welcome Credits Implementation Plan

**Feature**: Automatic 2-credit allocation for new registered users
**Estimated Duration**: 3-5 days
**Implementation Date**: 2026-01-18
**Target Release**: Week of 2026-01-25

---

## Overview

Automatically allocate 2 analysis credits to every newly registered user immediately after workspace creation to improve user onboarding and activation.

---

## Implementation Steps

### Phase 1: Core Module Development (Day 1 - 4 hours)

#### Step 1.1: Create WelcomeCredits Module

**File**: `lib/sparkline/billing/welcome_credits.ex`

```elixir
defmodule Sparkline.Billing.WelcomeCredits do
  @moduledoc """
  Handles automatic credit allocation for new users.

  Allocates 2 free analysis credits to newly registered users
  immediately after workspace creation.

  Features:
  - Idempotent allocation (prevents duplicates)
  - Configurable via application config
  - Comprehensive error handling
  - Full audit trail
  """

  require Logger

  alias Sparkline.Billing.CreditLedgerRepository
  alias Sparkline.Repo

  @welcome_credit_amount 200  # 2.00 credits (stored in cents)

  @doc """
  Allocates welcome credits to a newly created workspace.

  Uses idempotency protection via reference_id to prevent duplicate allocations.
  Returns {:ok, transaction} on success or {:error, reason} on failure.

  ## Examples

      iex> allocate_welcome_credits(workspace_id, user_id)
      {:ok, %CreditTransaction{amount_cents: 200, ...}}

      iex> allocate_welcome_credits(workspace_id, user_id)  # second call
      {:error, :already_allocated}
  """
  def allocate_welcome_credits(workspace_id, user_id) do
    if enabled?() do
      do_allocate_credits(workspace_id, user_id)
    else
      Logger.debug("Welcome credits disabled via config")
      {:ok, :disabled}
    end
  end

  @doc """
  Checks if user has already received welcome credits.
  """
  def already_allocated?(user_id) do
    reference_id = build_reference_id(user_id)

    case find_transaction_by_reference(reference_id) do
      nil -> false
      _transaction -> true
    end
  end

  @doc """
  Returns the configured welcome credit amount in cents.
  """
  def welcome_amount do
    Application.get_env(:sparkline, __MODULE__)[:amount_cents] || @welcome_credit_amount
  end

  # Private functions

  defp do_allocate_credits(workspace_id, user_id) do
    reference_id = build_reference_id(user_id)
    description = "Welcome bonus - 2 free analysis credits"
    amount = welcome_amount()

    Logger.info("Allocating welcome credits for user #{user_id}, workspace #{workspace_id}")

    case CreditLedgerRepository.allocate_credits(
      workspace_id,
      amount,
      reference_id,
      description
    ) do
      {:ok, transaction} ->
        Logger.info("Successfully allocated #{amount} cents to workspace #{workspace_id}")
        {:ok, transaction}

      {:error, :duplicate_reference_id} ->
        Logger.info("Welcome credits already allocated for user #{user_id}")
        {:error, :already_allocated}

      {:error, reason} = error ->
        Logger.error("Failed to allocate welcome credits: #{inspect(reason)}")
        error
    end
  end

  defp build_reference_id(user_id) do
    "welcome_bonus_#{user_id}"
  end

  defp find_transaction_by_reference(reference_id) do
    Repo.get_by(Sparkline.Billing.CreditTransaction, reference_id: reference_id)
  end

  defp enabled? do
    Application.get_env(:sparkline, __MODULE__)[:enabled] || true
  end
end
```

#### Step 1.2: Add Configuration

**File**: `config/config.exs`

```elixir
# Welcome Credits Configuration
config :sparkline, Sparkline.Billing.WelcomeCredits,
  enabled: true,
  amount_cents: 200  # 2.00 credits
```

**File**: `config/runtime.exs` (for production overrides)

```elixir
# Welcome Credits - can be disabled via environment variable
if System.get_env("WELCOME_CREDITS_ENABLED") do
  config :sparkline, Sparkline.Billing.WelcomeCredits,
    enabled: System.get_env("WELCOME_CREDITS_ENABLED") == "true",
    amount_cents: String.to_integer(System.get_env("WELCOME_CREDITS_AMOUNT") || "200")
end
```

---

### Phase 2: Integration with AuthController (Day 1 - 2 hours)

#### Step 2.1: Update AuthController

**File**: `lib/sparkline_web/controllers/api/v1/auth_controller.ex`

```elixir
defmodule SparklineWeb.Api.V1.AuthController do
  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs

  # Add import
  alias Sparkline.Billing.WelcomeCredits

  # ... existing code ...

  def register(conn, %{"user" => user_params}) do
    # Existing registration logic
    case Auth.register_user(user_params) do
      {:ok, user} ->
        # Existing workspace creation
        case Accounts.create_default_workspace(user) do
          {:ok, workspace} ->
            # 🎯 NEW: Allocate welcome credits
            allocate_welcome_credits_for_new_user(user, workspace)

            # Existing token generation
            {:ok, access_token, refresh_token} =
              Tokens.generate_user_tokens(user, workspace)

            # Existing confirmation email
            if confirmation_required?(user) do
              send_confirmation_email(user)
            end

            # Existing response
            conn
            |> put_status(:created)
            |> JsonUtils.safe_json(%{
              access_token: access_token,
              refresh_token: refresh_token,
              user: format_user(user),
              workspace: format_workspace(workspace)
            })

          {:error, changeset} ->
            # Existing error handling
            handle_workspace_creation_error(conn, changeset)
        end

      {:error, changeset} ->
        # Existing error handling
        handle_registration_error(conn, changeset)
    end
  end

  # 🎯 NEW: Private helper function
  defp allocate_welcome_credits_for_new_user(user, workspace) do
    # Allocate credits asynchronously to not block registration
    Task.start(fn ->
      case WelcomeCredits.allocate_welcome_credits(workspace.id, user.id) do
        {:ok, _transaction} ->
          Logger.info("Welcome credits allocated for user #{user.id}")

        {:ok, :disabled} ->
          Logger.debug("Welcome credits disabled, skipping for user #{user.id}")

        {:error, :already_allocated} ->
          Logger.info("Welcome credits already allocated for user #{user.id}")

        {:error, reason} ->
          Logger.error("Failed to allocate welcome credits for user #{user.id}: #{inspect(reason)}")
          # Don't fail registration - credits can be allocated manually if needed
      end
    end)
  end
end
```

**Alternative: Synchronous Approach** (if you want to guarantee credits before returning)

```elixir
defp allocate_welcome_credits_for_new_user(user, workspace) do
  case WelcomeCredits.allocate_welcome_credits(workspace.id, user.id) do
    {:ok, _transaction} ->
      Logger.info("Welcome credits allocated for user #{user.id}")
      :ok

    {:error, reason} ->
      Logger.error("Failed to allocate welcome credits: #{inspect(reason)}")
      # Continue with registration even if credits fail
      :ok
  end
end
```

---

### Phase 3: Testing (Day 2 - 4 hours)

#### Step 3.1: Unit Tests

**File**: `test/sparkline/billing/welcome_credits_test.exs`

```elixir
defmodule Sparkline.Billing.WelcomeCreditsTest do
  use Sparkline.DataCase

  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures

  alias Sparkline.Billing.WelcomeCredits
  alias Sparkline.Billing
  alias Sparkline.Repo

  describe "allocate_welcome_credits/2" do
    test "allocates 2 credits (200 cents) to new workspace" do
      user = user_fixture()
      workspace = workspace_fixture(user)

      assert {:ok, transaction} =
        WelcomeCredits.allocate_welcome_credits(workspace.id, user.id)

      assert transaction.amount_cents == 200
      assert transaction.description == "Welcome bonus - 2 free analysis credits"
      assert transaction.reference_id == "welcome_bonus_#{user.id}"
      assert transaction.workspace_id == workspace.id

      # Verify balance was updated
      subscription = Billing.get_subscription(workspace.id)
      assert subscription.credits_balance_cents == 200
    end

    test "prevents duplicate allocations via idempotency" do
      user = user_fixture()
      workspace = workspace_fixture(user)

      # First allocation succeeds
      assert {:ok, transaction1} =
        WelcomeCredits.allocate_welcome_credits(workspace.id, user.id)

      # Second allocation returns error
      assert {:error, :already_allocated} =
        WelcomeCredits.allocate_welcome_credits(workspace.id, user.id)

      # Balance should still be 200 cents
      subscription = Billing.get_subscription(workspace.id)
      assert subscription.credits_balance_cents == 200
    end

    test "handles concurrent allocations safely" do
      user = user_fixture()
      workspace = workspace_fixture(user)

      # Simulate 5 concurrent allocation attempts
      tasks = for _i <- 1..5 do
        Task.async(fn ->
          WelcomeCredits.allocate_welcome_credits(workspace.id, user.id)
        end)
      end

      results = Task.await_many(tasks)

      # Exactly one should succeed
      successful = Enum.count(results, &match?({:ok, _}, &1))
      already_allocated = Enum.count(results, &match?({:error, :already_allocated}, &1))

      assert successful == 1
      assert already_allocated == 4

      # Final balance should be exactly 200 cents
      subscription = Billing.get_subscription(workspace.id)
      assert subscription.credits_balance_cents == 200
    end

    test "returns :disabled when feature is disabled via config" do
      user = user_fixture()
      workspace = workspace_fixture(user)

      # Temporarily disable feature
      original_config = Application.get_env(:sparkline, WelcomeCredits)
      Application.put_env(:sparkline, WelcomeCredits, enabled: false)

      try do
        assert {:ok, :disabled} =
          WelcomeCredits.allocate_welcome_credits(workspace.id, user.id)

        # No credits should be allocated
        subscription = Billing.get_subscription(workspace.id)
        assert subscription.credits_balance_cents == 0
      after
        # Restore original config
        Application.put_env(:sparkline, WelcomeCredits, original_config)
      end
    end
  end

  describe "already_allocated?/1" do
    test "returns false for user without welcome credits" do
      user = user_fixture()
      refute WelcomeCredits.already_allocated?(user.id)
    end

    test "returns true for user who received welcome credits" do
      user = user_fixture()
      workspace = workspace_fixture(user)

      WelcomeCredits.allocate_welcome_credits(workspace.id, user.id)

      assert WelcomeCredits.already_allocated?(user.id)
    end
  end

  describe "welcome_amount/0" do
    test "returns configured amount" do
      assert WelcomeCredits.welcome_amount() == 200
    end
  end
end
```

#### Step 3.2: Integration Tests

**File**: `test/sparkline_web/controllers/api/v1/auth_controller_welcome_credits_test.exs`

```elixir
defmodule SparklineWeb.Api.V1.AuthControllerWelcomeCreditsTest do
  use SparklineWeb.ConnCase

  alias Sparkline.Auth
  alias Sparkline.Accounts
  alias Sparkline.Billing

  describe "POST /api/v1/auth/register - welcome credits integration" do
    test "allocates welcome credits on successful registration", %{conn: conn} do
      user_params = %{
        email: "newuser@futuretics.com",
        password: "ValidPassword123!",
        password_confirmation: "ValidPassword123!"
      }

      response = post(conn, ~p"/api/v1/auth/register", user: user_params)

      assert %{
        "access_token" => _,
        "refresh_token" => _,
        "user" => user_data,
        "workspace" => workspace_data
      } = json_response(response, 201)

      # Wait for async task to complete
      Process.sleep(100)

      # Verify user was created
      user = Auth.get_user_by_email(user_params.email)
      assert user

      # Verify workspace was created
      workspace = Accounts.get_workspace!(workspace_data["id"])
      assert workspace

      # Verify credits were allocated
      subscription = Billing.get_subscription(workspace.id)
      assert subscription.credits_balance_cents == 200
    end

    test "registration succeeds even if credit allocation fails", %{conn: conn} do
      # Mock credit allocation failure
      # (This would require dependency injection or mocking - simplified here)

      user_params = %{
        email: "testuser@futuretics.com",
        password: "ValidPassword123!",
        password_confirmation: "ValidPassword123!"
      }

      # Registration should succeed
      response = post(conn, ~p"/api/v1/auth/register", user: user_params)
      assert json_response(response, 201)
    end

    test "does not allocate credits twice for same user", %{conn: conn} do
      user_params = %{
        email: "multiworkspace@futuretics.com",
        password: "ValidPassword123!",
        password_confirmation: "ValidPassword123!"
      }

      # First registration
      response1 = post(conn, ~p"/api/v1/auth/register", user: user_params)
      assert json_response(response1, 201)

      Process.sleep(100)

      # If user somehow creates another workspace (edge case)
      user = Auth.get_user_by_email(user_params.email)

      # Create second workspace manually
      {:ok, workspace2} = Accounts.create_workspace(user, %{name: "Second Workspace"})

      # Try to allocate welcome credits again
      result = Sparkline.Billing.WelcomeCredits.allocate_welcome_credits(
        workspace2.id,
        user.id
      )

      # Should be rejected as already allocated
      assert {:error, :already_allocated} = result
    end
  end
end
```

#### Step 3.3: Load Tests

**File**: `test/load/welcome_credits_load_test.exs`

```elixir
defmodule LoadTest.WelcomeCreditsTest do
  @moduledoc """
  Load tests for welcome credits allocation during high-volume registrations.
  """

  use ExUnit.Case, async: false

  alias Sparkline.Billing.WelcomeCredits
  alias Sparkline.Auth
  alias Sparkline.Accounts
  alias Sparkline.Repo

  @tag :load_test
  test "handles 100 concurrent registrations correctly" do
    # Create 100 users in parallel
    tasks = for i <- 1..100 do
      Task.async(fn ->
        # Create user
        {:ok, user} = Auth.register_user(%{
          email: "loadtest#{i}@example.com",
          password: "Password123!",
          password_confirmation: "Password123!"
        })

        # Create workspace
        {:ok, workspace} = Accounts.create_default_workspace(user)

        # Allocate credits
        result = WelcomeCredits.allocate_welcome_credits(workspace.id, user.id)

        {user, workspace, result}
      end)
    end

    results = Task.await_many(tasks, 30_000)  # 30 second timeout

    # All should succeed
    assert length(results) == 100

    # Verify all allocations
    Enum.each(results, fn {user, workspace, result} ->
      assert {:ok, _transaction} = result

      # Verify balance
      subscription = Sparkline.Billing.get_subscription(workspace.id)
      assert subscription.credits_balance_cents == 200
    end)
  end
end
```

---

### Phase 4: Database Migration (Optional - if index needed)

#### Step 4.1: Add Index for Performance

**File**: `priv/repo/migrations/[timestamp]_add_credit_transactions_reference_id_index.exs`

```elixir
defmodule Sparkline.Repo.Migrations.AddCreditTransactionsReferenceIdIndex do
  use Ecto.Migration

  @disable_ddl_transaction true
  @disable_migration_lock true

  def up do
    # Add index concurrently to avoid locking table
    create index(:credit_transactions, [:reference_id],
      concurrently: true,
      name: :idx_credit_transactions_reference_id
    )
  end

  def down do
    drop index(:credit_transactions, [:reference_id],
      name: :idx_credit_transactions_reference_id
    )
  end
end
```

---

### Phase 5: Documentation (Day 2 - 1 hour)

#### Step 5.1: Update API Documentation

**File**: `docs/api/welcome_credits.md`

```markdown
# Welcome Credits

## Overview

All newly registered users automatically receive 2 free analysis credits upon registration.

## Technical Details

- **Amount**: 2 credits (200 cents)
- **Allocation**: Automatic during registration
- **Idempotency**: Guaranteed - users cannot receive credits twice
- **Reference ID**: `welcome_bonus_#{user_id}`

## Configuration

```elixir
# config/config.exs
config :sparkline, Sparkline.Billing.WelcomeCredits,
  enabled: true,
  amount_cents: 200
```

## Environment Variables

- `WELCOME_CREDITS_ENABLED`: "true" or "false"
- `WELCOME_CREDITS_AMOUNT`: Amount in cents (default: 200)
```

#### Step 5.2: Update User Documentation

Add to user-facing documentation explaining welcome credits.

---

### Phase 6: Monitoring & Observability (Day 3 - 2 hours)

#### Step 6.1: Add Telemetry Events

**File**: `lib/sparkline/billing/welcome_credits.ex` (add to existing)

```elixir
defp do_allocate_credits(workspace_id, user_id) do
  start_time = System.monotonic_time()

  # ... existing allocation logic ...

  result = case CreditLedgerRepository.allocate_credits(...) do
    {:ok, transaction} = success ->
      emit_telemetry(:success, start_time, %{
        workspace_id: workspace_id,
        user_id: user_id,
        amount: amount
      })
      success

    {:error, reason} = error ->
      emit_telemetry(:error, start_time, %{
        workspace_id: workspace_id,
        user_id: user_id,
        reason: reason
      })
      error
  end

  result
end

defp emit_telemetry(status, start_time, metadata) do
  duration = System.monotonic_time() - start_time

  :telemetry.execute(
    [:sparkline, :welcome_credits, :allocation],
    %{duration: duration},
    Map.put(metadata, :status, status)
  )
end
```

#### Step 6.2: Add Metrics Dashboard

**File**: `lib/sparkline_web/live/admin/welcome_credits_live.ex`

```elixir
defmodule SparklineWeb.Admin.WelcomeCreditsLive do
  use SparklineWeb, :live_view

  def mount(_params, _session, socket) do
    metrics = load_metrics()

    {:ok,
     assign(socket,
       total_allocated: metrics.total_allocated,
       success_rate: metrics.success_rate,
       total_users: metrics.total_users,
       avg_time_to_use: metrics.avg_time_to_use
     )}
  end

  def render(assigns) do
    ~H"""
    <div class="container mx-auto p-6">
      <h1 class="text-2xl font-bold mb-6">Welcome Credits Dashboard</h1>

      <div class="grid grid-cols-4 gap-4 mb-8">
        <div class="bg-white p-4 rounded shadow">
          <div class="text-sm text-gray-600">Total Allocated</div>
          <div class="text-2xl font-bold"><%= @total_allocated %></div>
        </div>

        <div class="bg-white p-4 rounded shadow">
          <div class="text-sm text-gray-600">Success Rate</div>
          <div class="text-2xl font-bold"><%= Float.round(@success_rate, 2) %>%</div>
        </div>

        <div class="bg-white p-4 rounded shadow">
          <div class="text-sm text-gray-600">Total Users</div>
          <div class="text-2xl font-bold"><%= @total_users %></div>
        </div>

        <div class="bg-white p-4 rounded shadow">
          <div class="text-sm text-gray-600">Avg Time to Use</div>
          <div class="text-2xl font-bold"><%= format_duration(@avg_time_to_use) %></div>
        </div>
      </div>
    </div>
    """
  end

  defp load_metrics do
    # Implementation to load metrics from database
    %{
      total_allocated: count_welcome_transactions(),
      success_rate: calculate_success_rate(),
      total_users: count_total_users(),
      avg_time_to_use: calculate_avg_time_to_use()
    }
  end
end
```

---

### Phase 7: Deployment (Day 3-5)

#### Step 7.1: Staging Deployment Checklist

```bash
# 1. Deploy to staging
git checkout main
git pull origin main
fly deploy --app sparkline-staging

# 2. Verify configuration
fly ssh console --app sparkline-staging
> Application.get_env(:sparkline, Sparkline.Billing.WelcomeCredits)

# 3. Test with real registration
curl -X POST https://api.viral.expert/api/v1/auth/register \
  -H "Content-Type: application/json" \
  -d '{
    "user": {
      "email": "test@futuretics.com",
      "password": "TestPass123!",
      "password_confirmation": "TestPass123!"
    }
  }'

# 4. Verify credits were allocated
# Check via database or API
```

#### Step 7.2: Production Deployment Plan

**Week 1: Staging Testing**
- [ ] Deploy to staging
- [ ] Test with @futuretics.com emails
- [ ] Verify no errors in logs
- [ ] Check metrics dashboard
- [ ] Perform load testing

**Week 2: Gradual Rollout**
- [ ] Day 1: Enable for 10% of users (feature flag)
- [ ] Day 2: Monitor metrics, increase to 25%
- [ ] Day 3: Increase to 50%
- [ ] Day 4: Increase to 75%
- [ ] Day 5: Enable for 100% of users

**Feature Flag Implementation**:

```elixir
# In AuthController
defp allocate_welcome_credits_for_new_user(user, workspace) do
  # Check if user is in rollout group
  if eligible_for_welcome_credits?(user) do
    # ... allocation logic ...
  end
end

defp eligible_for_welcome_credits?(user) do
  # Hash-based rollout percentage
  rollout_percentage = System.get_env("WELCOME_CREDITS_ROLLOUT") || "100"
  percentage = String.to_integer(rollout_percentage)

  # Use user ID hash to determine eligibility
  hash = :erlang.phash2(user.id, 100)
  hash < percentage
end
```

---

## Rollback Plan

### If Issues Detected

1. **Disable via Environment Variable**
```bash
fly secrets set WELCOME_CREDITS_ENABLED=false --app sparkline-staging
```

2. **Disable via Feature Flag**
```bash
fly secrets set WELCOME_CREDITS_ROLLOUT=0 --app sparkline-staging
```

3. **Emergency Code Rollback**
```bash
git revert [commit-hash]
git push origin main
fly deploy --app sparkline-staging
```

---

## Success Metrics

### Technical Metrics
- [ ] Allocation success rate > 99%
- [ ] Response time impact < 50ms
- [ ] Zero duplicate allocations in logs
- [ ] All tests passing (100% coverage for new code)

### Business Metrics
- [ ] User activation rate increase > 15%
- [ ] Time to first analysis < 24 hours (80% of users)
- [ ] Support tickets related to credits decrease by 20%

### Monitoring Queries

```sql
-- Count total welcome credit allocations
SELECT COUNT(*)
FROM credit_transactions
WHERE reference_id LIKE 'welcome_bonus_%';

-- Check for duplicates (should be 0)
SELECT reference_id, COUNT(*) as count
FROM credit_transactions
WHERE reference_id LIKE 'welcome_bonus_%'
GROUP BY reference_id
HAVING COUNT(*) > 1;

-- Average time to first credit use
SELECT AVG(
  EXTRACT(EPOCH FROM (first_use.created_at - allocation.created_at))
) / 3600 as hours_to_first_use
FROM credit_transactions allocation
LEFT JOIN analyses first_use ON first_use.workspace_id = allocation.workspace_id
WHERE allocation.reference_id LIKE 'welcome_bonus_%';
```

---

## Timeline Summary

| Day | Phase | Activities | Duration |
|-----|-------|-----------|----------|
| **Day 1** | Development | Core module + integration | 6 hours |
| **Day 2** | Testing | Unit + integration + load tests | 4 hours |
| **Day 2** | Documentation | API docs + user docs | 1 hour |
| **Day 3** | Monitoring | Telemetry + dashboard | 2 hours |
| **Day 3** | Staging Deploy | Deploy + verify | 2 hours |
| **Day 4-5** | Testing | Comprehensive staging tests | 1-2 days |
| **Week 2** | Production | Gradual rollout | 5 days |

**Total Effort**: 3-5 days development + 1 week staged rollout

---

## Checklist

### Pre-Implementation
- [ ] Review and approve this plan
- [ ] Assign developer resources
- [ ] Set up monitoring dashboard
- [ ] Create feature flag configuration

### Development
- [ ] Create WelcomeCredits module
- [ ] Add configuration
- [ ] Integrate with AuthController
- [ ] Write unit tests
- [ ] Write integration tests
- [ ] Write load tests
- [ ] Add telemetry events
- [ ] Create admin dashboard

### Testing
- [ ] All unit tests pass
- [ ] All integration tests pass
- [ ] Load tests successful
- [ ] Manual testing on local
- [ ] Code review completed

### Staging Deployment
- [ ] Deploy to staging
- [ ] Verify configuration
- [ ] Test with real registrations
- [ ] Monitor for 24 hours
- [ ] Load testing on staging
- [ ] UAT sign-off

### Production Rollout
- [ ] Day 1: 10% rollout
- [ ] Day 2: 25% rollout
- [ ] Day 3: 50% rollout
- [ ] Day 4: 75% rollout
- [ ] Day 5: 100% rollout
- [ ] Post-rollout monitoring

### Post-Launch
- [ ] Monitor success metrics
- [ ] Collect user feedback
- [ ] Document lessons learned
- [ ] Plan optimization iterations

---

## Risk Mitigation

| Risk | Probability | Impact | Mitigation |
|------|-------------|--------|------------|
| Duplicate allocations | Low | High | Idempotency keys + database constraints |
| Performance degradation | Low | Medium | Load testing + async processing |
| Credit abuse | Medium | Medium | Rate limiting + fraud detection |
| Allocation failures | Low | Low | Error handling + manual fallback |

---

## Contact & Support

**Technical Lead**: [Name]
**Product Owner**: [Name]
**On-Call Engineer**: [Name]

**Escalation Path**:
1. Check logs: `fly logs --app sparkline-staging`
2. Review metrics dashboard
3. Contact on-call engineer
4. Execute rollback plan if needed

---

**Document Version**: 1.0
**Last Updated**: 2026-01-18
**Status**: Ready for Implementation ✅

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
