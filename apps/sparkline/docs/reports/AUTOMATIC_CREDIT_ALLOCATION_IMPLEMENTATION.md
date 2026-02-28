# Automatic Credit Allocation Implementation Plan

**Version**: 1.0.0
**Date**: January 18, 2026
**Status**: READY FOR IMPLEMENTATION

## Executive Summary

This document provides a comprehensive audit of the current credit/billing system and presents a detailed implementation plan for automatic 2-credit allocation to newly registered users. The system already has robust credit infrastructure in place, requiring minimal changes to implement this feature.

---

## Table of Contents

1. [Current System Audit](#current-system-audit)
2. [Implementation Strategy](#implementation-strategy)
3. [Database Schema Changes](#database-schema-changes)
4. [Code Integration Points](#code-integration-points)
5. [Security Considerations](#security-considerations)
6. [Edge Cases & Error Handling](#edge-cases--error-handling)
7. [Testing Strategy](#testing-strategy)
8. [Rollout Plan](#rollout-plan)
9. [Monitoring & Analytics](#monitoring--analytics)

---

## Current System Audit

### Architecture Overview

The Sparkline platform implements a comprehensive credit-based billing system with the following components:

```
┌─────────────────────────────────────────────────────────────┐
│                    User Registration Flow                    │
├─────────────────────────────────────────────────────────────┤
│ 1. AuthController.register()                                 │
│    ├── Auth.register_user()                                 │
│    ├── create_default_workspace()                           │
│    └── Guardian.generate_tokens()                           │
└─────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────┐
│                  Credit Management System                    │
├─────────────────────────────────────────────────────────────┤
│ • CreditLedgerRepository (Double-entry bookkeeping)         │
│ • LedgerIntegration (Business logic layer)                  │
│ • CreditTransaction (Immutable ledger entries)              │
│ • Billing Context (Provider abstraction)                    │
└─────────────────────────────────────────────────────────────┘
```

### Key Components Identified

#### 1. User Registration (`lib/sparkline_web/controllers/api/v1/auth_controller.ex`)
- **Function**: `register/2`
- **Current Flow**:
  1. Validates registration permissions (staging gate)
  2. Creates user via `Auth.register_user/1`
  3. Creates default workspace via `create_default_workspace/1`
  4. Sends confirmation email
  5. Generates JWT tokens
- **Integration Point**: After workspace creation, before token generation

#### 2. Workspace Creation (`lib/sparkline/workspace.ex`)
- **Function**: `create_workspace/2`
- **Creates**: Workspace with owner membership
- **Transaction**: Uses database transaction for atomicity
- **Integration Point**: Can trigger credit allocation post-creation

#### 3. Credit System (`lib/sparkline/billing/credit_ledger_repository.ex`)
- **Function**: `add_credit/4`
- **Features**:
  - Double-entry bookkeeping
  - Idempotency support
  - Transaction atomicity
  - Balance validation
- **Performance**: <10ms average latency

#### 4. Ledger Integration (`lib/sparkline/billing/ledger_integration.ex`)
- **Function**: `credit_purchase!/4`
- **Current Use**: Processing paid credit purchases
- **Can Be Adapted**: For welcome credit allocation

### Database Schema

#### Credit Transactions Table
```sql
credit_transactions:
  - id: binary_id (UUID)
  - workspace_id: binary_id (FK)
  - transaction_type: string (debit/credit)
  - amount: decimal(10,2)
  - balance_before: decimal(10,2)
  - balance_after: decimal(10,2)
  - description: text
  - reference_type: string
  - reference_id: string
  - metadata: map
  - idempotency_key: string (unique)
  - inserted_at: utc_datetime_usec
```

**Key Features**:
- Immutable ledger entries
- Balance consistency triggers
- Idempotency protection
- Comprehensive indexing

---

## Implementation Strategy

### Approach: Post-Registration Hook

The recommended approach is to implement credit allocation as a post-registration hook that triggers after successful workspace creation. This ensures:

1. **Atomicity**: Credits are only allocated if user AND workspace creation succeed
2. **Idempotency**: Using idempotency keys prevents duplicate allocations
3. **Auditability**: All credit allocations are tracked in the ledger
4. **Flexibility**: Easy to modify credit amounts or conditions

### Implementation Flow

```elixir
User Registration
    ↓
Create User Record
    ↓
Create Workspace
    ↓
[NEW] Allocate Welcome Credits ← Implementation Point
    ↓
Generate JWT Tokens
    ↓
Return Success Response
```

---

## Database Schema Changes

### Option 1: No Schema Changes (RECOMMENDED)

Use existing `credit_transactions` table with specific reference types:

```elixir
# Welcome credit transaction
%{
  transaction_type: "credit",
  amount: 2.0,
  description: "Welcome bonus - 2 free analysis credits",
  reference_type: "adjustment",  # or create new "welcome_bonus" type
  reference_id: user.id,
  metadata: %{
    type: "welcome_bonus",
    user_id: user.id,
    allocated_at: DateTime.utc_now()
  },
  idempotency_key: "welcome_bonus_user_#{user.id}"
}
```

### Option 2: Add Welcome Bonus Tracking (OPTIONAL)

If detailed tracking is needed, add a new migration:

```elixir
defmodule Sparkline.Repo.Migrations.AddWelcomeBonusTracking do
  use Ecto.Migration

  def change do
    # Track welcome bonuses separately
    create table(:welcome_bonuses, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :user_id, references(:users, type: :binary_id), null: false
      add :workspace_id, references(:workspaces, type: :binary_id), null: false
      add :credits_allocated, :decimal, precision: 10, scale: 2, null: false
      add :transaction_id, references(:credit_transactions, type: :binary_id)

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    create unique_index(:welcome_bonuses, [:user_id])
    create index(:welcome_bonuses, [:workspace_id])

    # Update credit_transactions constraint to allow 'welcome_bonus'
    execute """
      ALTER TABLE credit_transactions
      DROP CONSTRAINT IF EXISTS valid_reference_type
    """

    create constraint(:credit_transactions, :valid_reference_type,
      check: "reference_type IS NULL OR reference_type IN ('invoice', 'adjustment', 'purchase', 'refund', 'welcome_bonus')"
    )
  end
end
```

---

## Code Integration Points

### 1. Update AuthController (`lib/sparkline_web/controllers/api/v1/auth_controller.ex`)

```elixir
def register(conn, %{"user" => user_params}) do
  with :ok <- validate_registration_allowed(user_params["email"] || user_params[:email]),
       {:ok, user} <- Auth.register_user(user_params),
       {:ok, workspace} <- create_default_workspace(user),
       {:ok, _} <- allocate_welcome_credits(workspace, user),  # NEW
       _ <- send_confirmation_email_safe(user, conn),
       {:ok, access_token, refresh_token} <- Guardian.generate_tokens(user) do
    conn
    |> put_status(:created)
    |> render(:register, %{
      user: user,
      access_token: access_token,
      refresh_token: refresh_token
    })
  end
end

# NEW: Welcome credits allocation
defp allocate_welcome_credits(workspace, user) do
  credits_to_allocate = Application.get_env(:sparkline, :welcome_credits, 2)

  case Sparkline.Billing.WelcomeCredits.allocate(workspace, user, credits_to_allocate) do
    {:ok, _balance} ->
      Logger.info("Welcome credits allocated",
        user_id: user.id,
        workspace_id: workspace.id,
        credits: credits_to_allocate
      )
      {:ok, :credits_allocated}

    {:error, :already_allocated} ->
      # Idempotency - user already received credits
      Logger.info("Welcome credits already allocated", user_id: user.id)
      {:ok, :already_allocated}

    {:error, reason} ->
      # Log but don't fail registration
      Logger.error("Failed to allocate welcome credits",
        user_id: user.id,
        reason: inspect(reason)
      )
      {:ok, :allocation_failed}
  end
end
```

### 2. Create WelcomeCredits Module (`lib/sparkline/billing/welcome_credits.ex`)

```elixir
defmodule Sparkline.Billing.WelcomeCredits do
  @moduledoc """
  Handles welcome credit allocation for new users.

  Provides 2 free analysis credits to newly registered users
  with idempotency protection and comprehensive audit logging.
  """

  alias Sparkline.Billing.CreditLedgerRepository
  alias Sparkline.Workspace.Workspace
  alias Sparkline.Auth.User
  require Logger

  @default_welcome_credits 2
  @welcome_bonus_description "Welcome bonus - Free analysis credits for new users"

  @doc """
  Allocates welcome credits to a newly created workspace.

  Returns {:ok, new_balance} on success or {:error, reason} on failure.
  Idempotent - will return {:error, :already_allocated} if called multiple times.
  """
  @spec allocate(Workspace.t(), User.t(), number()) ::
    {:ok, Decimal.t()} | {:error, :already_allocated | term()}
  def allocate(%Workspace{id: workspace_id}, %User{id: user_id}, credits \\ @default_welcome_credits) do
    idempotency_key = "welcome_bonus_#{user_id}"

    CreditLedgerRepository.add_credit(
      workspace_id,
      Decimal.new(credits),
      @welcome_bonus_description,
      %{
        reference_type: "adjustment",
        reference_id: user_id,
        metadata: %{
          type: "welcome_bonus",
          user_id: user_id,
          user_email: user.email,
          allocated_at: DateTime.utc_now(),
          credits_granted: credits
        },
        idempotency_key: idempotency_key
      }
    )
    |> handle_allocation_result(user_id)
  end

  @doc """
  Checks if a user has already received welcome credits.
  """
  @spec already_allocated?(String.t()) :: boolean()
  def already_allocated?(user_id) do
    case Sparkline.Repo.get_by(
      Sparkline.Billing.Schemas.CreditTransaction,
      idempotency_key: "welcome_bonus_#{user_id}"
    ) do
      nil -> false
      _ -> true
    end
  end

  @doc """
  Gets the configured welcome credit amount.
  """
  @spec get_welcome_credit_amount() :: number()
  def get_welcome_credit_amount do
    Application.get_env(:sparkline, :welcome_credits, @default_welcome_credits)
  end

  # Private functions

  defp handle_allocation_result({:ok, balance}, user_id) do
    Logger.info("Welcome credits successfully allocated",
      user_id: user_id,
      new_balance: Decimal.to_string(balance)
    )
    {:ok, balance}
  end

  defp handle_allocation_result({:error, %Ecto.Changeset{errors: errors}}, user_id) do
    if Keyword.has_key?(errors, :idempotency_key) do
      Logger.debug("Welcome credits already allocated for user", user_id: user_id)
      {:error, :already_allocated}
    else
      Logger.error("Failed to allocate welcome credits - validation error",
        user_id: user_id,
        errors: inspect(errors)
      )
      {:error, :validation_failed}
    end
  end

  defp handle_allocation_result({:error, reason}, user_id) do
    Logger.error("Failed to allocate welcome credits",
      user_id: user_id,
      reason: inspect(reason)
    )
    {:error, reason}
  end
end
```

### 3. Configuration (`config/config.exs`)

```elixir
# Welcome credits configuration
config :sparkline, :welcome_credits, 2
```

### 4. Environment-Specific Configuration

```elixir
# config/dev.exs
config :sparkline, :welcome_credits, 5  # More credits in dev for testing

# config/test.exs
config :sparkline, :welcome_credits, 10  # Higher for test scenarios

# config/prod.exs
config :sparkline, :welcome_credits, 2  # Production value

# config/runtime.exs
if config_env() == :prod do
  # Allow runtime override via environment variable
  welcome_credits = System.get_env("WELCOME_CREDITS", "2") |> String.to_integer()
  config :sparkline, :welcome_credits, welcome_credits
end
```

---

## Security Considerations

### 1. Idempotency Protection
- **Implementation**: Using `idempotency_key: "welcome_bonus_#{user_id}"`
- **Protection**: Prevents duplicate credit allocation if registration is retried
- **Database**: Unique index on idempotency_key column

### 2. Rate Limiting
- **Current**: Registration endpoint should have rate limiting
- **Recommendation**: Limit to 5 registrations per IP per hour
- **Implementation**: Use existing RateLimiter module

### 3. Fraud Prevention
```elixir
defmodule Sparkline.Billing.FraudDetection do
  @moduledoc """
  Detects potential fraud in welcome credit allocations.
  """

  def check_registration_fraud(user, ip_address) do
    checks = [
      check_disposable_email(user.email),
      check_ip_reputation(ip_address),
      check_registration_velocity(ip_address),
      check_email_pattern(user.email)
    ]

    case Enum.find(checks, fn {:error, _} = error -> error; _ -> false end) do
      {:error, reason} -> {:error, reason}
      _ -> :ok
    end
  end

  defp check_disposable_email(email) do
    # Check against known disposable email domains
    domain = String.split(email, "@") |> List.last()
    if domain in disposable_domains() do
      {:error, :disposable_email}
    else
      :ok
    end
  end

  defp check_ip_reputation(ip_address) do
    # Check IP against known VPN/proxy lists
    :ok  # Implement actual check
  end

  defp check_registration_velocity(ip_address) do
    # Check how many accounts created from this IP recently
    :ok  # Implement actual check
  end

  defp check_email_pattern(email) do
    # Check for suspicious email patterns (e.g., test123456@...)
    :ok  # Implement actual check
  end
end
```

### 4. Audit Trail
- All credit allocations are logged in `credit_transactions`
- Metadata includes user_id, email, timestamp
- Immutable ledger ensures complete audit trail

### 5. Authorization
- Credits are allocated to workspace, not user
- Workspace ownership verified during creation
- No manual intervention possible without admin access

---

## Edge Cases & Error Handling

### 1. Registration Rollback
**Scenario**: User creation succeeds but workspace creation fails
**Solution**: Database transaction ensures atomicity - all or nothing

### 2. Credit Allocation Failure
**Scenario**: Credits fail to allocate after successful registration
**Solution**: Log error but don't fail registration - user can still use platform

### 3. Duplicate Registration Attempts
**Scenario**: User tries to register multiple times
**Solution**: Idempotency key prevents duplicate credit allocation

### 4. Database Inconsistency
**Scenario**: Credit transaction fails mid-operation
**Solution**: Database triggers validate balance consistency

### 5. Configuration Missing
**Scenario**: Welcome credit amount not configured
**Solution**: Default to 2 credits (hardcoded fallback)

### Error Recovery Strategy

```elixir
defmodule Sparkline.Billing.CreditReconciliation do
  @moduledoc """
  Reconciles missing welcome credits for users.
  """

  def reconcile_missing_welcome_credits do
    # Find users without welcome credits
    users_without_credits = find_users_without_welcome_credits()

    Enum.each(users_without_credits, fn {user, workspace} ->
      case Sparkline.Billing.WelcomeCredits.allocate(workspace, user) do
        {:ok, _} ->
          Logger.info("Reconciled welcome credits for user", user_id: user.id)
        {:error, reason} ->
          Logger.error("Failed to reconcile credits",
            user_id: user.id,
            reason: inspect(reason)
          )
      end
    end)
  end

  defp find_users_without_welcome_credits do
    # Query users created after feature launch without welcome bonus
    # Implementation depends on tracking mechanism
  end
end
```

---

## Testing Strategy

### 1. Unit Tests

```elixir
defmodule Sparkline.Billing.WelcomeCreditsTest do
  use Sparkline.DataCase

  alias Sparkline.Billing.WelcomeCredits

  describe "allocate/3" do
    test "allocates credits to new workspace" do
      user = insert(:user)
      workspace = insert(:workspace, owner_id: user.id)

      assert {:ok, balance} = WelcomeCredits.allocate(workspace, user, 2)
      assert Decimal.equal?(balance, Decimal.new(2))
    end

    test "prevents duplicate allocation with idempotency" do
      user = insert(:user)
      workspace = insert(:workspace, owner_id: user.id)

      assert {:ok, _} = WelcomeCredits.allocate(workspace, user, 2)
      assert {:error, :already_allocated} = WelcomeCredits.allocate(workspace, user, 2)
    end

    test "handles allocation failure gracefully" do
      # Test with invalid workspace
      user = insert(:user)
      invalid_workspace = %Workspace{id: Ecto.UUID.generate()}

      assert {:error, _} = WelcomeCredits.allocate(invalid_workspace, user, 2)
    end
  end
end
```

### 2. Integration Tests

```elixir
defmodule SparklineWeb.AuthControllerWelcomeCreditsTest do
  use SparklineWeb.IntegrationCase

  describe "POST /api/v1/auth/register with welcome credits" do
    test "new user receives welcome credits", %{conn: conn} do
      email = unique_email()

      conn = json_request(conn, :post, "/api/v1/auth/register", %{
        "user" => %{
          "email" => email,
          "password" => "SecurePass123!",
          "name" => "Test User"
        }
      })

      assert %{"data" => data} = json_response(conn, 201)

      # Verify user created
      user = Repo.get_by(User, email: email)
      assert user

      # Verify workspace created
      workspace = Repo.get_by(Workspace, owner_id: user.id)
      assert workspace

      # Verify credits allocated
      {:ok, balance} = CreditLedgerRepository.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(2))

      # Verify transaction recorded
      {:ok, transactions} = CreditLedgerRepository.get_transactions(workspace.id)
      assert length(transactions) == 1
      assert hd(transactions).description =~ "Welcome bonus"
    end

    test "registration succeeds even if credit allocation fails", %{conn: conn} do
      # Mock credit allocation failure
      expect(CreditLedgerRepository, :add_credit, fn _, _, _, _ ->
        {:error, :database_error}
      end)

      conn = json_request(conn, :post, "/api/v1/auth/register", %{
        "user" => %{
          "email" => unique_email(),
          "password" => "SecurePass123!",
          "name" => "Test User"
        }
      })

      # Registration should still succeed
      assert %{"data" => _} = json_response(conn, 201)
    end
  end
end
```

### 3. Load Tests

```elixir
defmodule Sparkline.LoadTest.WelcomeCredits do
  use Sparkline.LoadTestCase

  @concurrent_users 100
  @duration_seconds 60

  test "concurrent registrations with credit allocation" do
    results = run_concurrent_test(
      @concurrent_users,
      @duration_seconds,
      fn ->
        register_user_with_credits()
      end
    )

    # Verify no duplicate allocations
    assert results.errors == 0
    assert results.duplicate_credits == 0

    # Verify performance
    assert results.avg_response_time < 500  # ms
    assert results.p99_response_time < 2000  # ms
  end
end
```

### 4. Reconciliation Tests

```elixir
defmodule Sparkline.Billing.LedgerReconciliationTest do
  use Sparkline.DataCase

  test "ledger remains balanced after welcome credit allocations" do
    # Create 100 users with welcome credits
    users = for _ <- 1..100 do
      user = insert(:user)
      workspace = insert(:workspace, owner_id: user.id)
      {:ok, _} = WelcomeCredits.allocate(workspace, user, 2)
      {user, workspace}
    end

    # Reconcile each workspace
    for {_user, workspace} <- users do
      {:ok, result} = CreditLedgerRepository.reconcile_ledger(workspace.id)
      assert result.status == :reconciled
      assert Decimal.equal?(result.final_balance, Decimal.new(2))
    end
  end
end
```

---

## Rollout Plan

### Phase 1: Development & Testing (Week 1)
- [ ] Implement WelcomeCredits module
- [ ] Update AuthController
- [ ] Add configuration
- [ ] Write comprehensive tests
- [ ] Code review

### Phase 2: Staging Deployment (Week 2)
- [ ] Deploy to staging environment
- [ ] Test with limited users (@futuretics.com emails)
- [ ] Monitor credit allocations
- [ ] Verify ledger consistency
- [ ] Performance testing

### Phase 3: Gradual Production Rollout (Week 3)
- [ ] Deploy with feature flag (10% of new users)
- [ ] Monitor for 48 hours
- [ ] Increase to 50% if stable
- [ ] Full rollout after 1 week

### Phase 4: Optimization & Monitoring (Week 4)
- [ ] Analyze usage patterns
- [ ] Optimize credit amount if needed
- [ ] Set up alerting for anomalies
- [ ] Documentation updates

### Rollback Plan
```elixir
# Feature flag in runtime.exs
config :sparkline, :features,
  welcome_credits_enabled: System.get_env("WELCOME_CREDITS_ENABLED", "false") == "true"

# In AuthController
defp allocate_welcome_credits(workspace, user) do
  if Application.get_env(:sparkline, :features)[:welcome_credits_enabled] do
    # Allocate credits
  else
    {:ok, :feature_disabled}
  end
end
```

---

## Monitoring & Analytics

### Key Metrics to Track

1. **Allocation Success Rate**
   ```sql
   SELECT
     COUNT(*) as total_registrations,
     SUM(CASE WHEN credits_allocated THEN 1 ELSE 0 END) as successful_allocations,
     (SUM(CASE WHEN credits_allocated THEN 1 ELSE 0 END)::float / COUNT(*)) * 100 as success_rate
   FROM user_registrations
   WHERE created_at > NOW() - INTERVAL '24 hours';
   ```

2. **Credit Usage Patterns**
   ```sql
   SELECT
     AVG(time_to_first_use) as avg_time_to_first_credit_use,
     AVG(credits_consumed_week_1) as avg_week1_consumption,
     COUNT(CASE WHEN credits_consumed > 0 THEN 1 END)::float / COUNT(*) as activation_rate
   FROM welcome_credit_analytics;
   ```

3. **Fraud Detection**
   ```sql
   SELECT
     ip_address,
     COUNT(DISTINCT user_id) as accounts_created,
     SUM(credits_allocated) as total_credits_claimed
   FROM registration_logs
   WHERE created_at > NOW() - INTERVAL '7 days'
   GROUP BY ip_address
   HAVING COUNT(DISTINCT user_id) > 3
   ORDER BY accounts_created DESC;
   ```

### Alerting Rules

```yaml
alerts:
  - name: WelcomeCreditsAllocationFailure
    condition: error_rate > 5%
    window: 5m
    severity: warning

  - name: SuspiciousCreditClaims
    condition: credits_from_single_ip > 20
    window: 1h
    severity: critical

  - name: CreditLedgerInconsistency
    condition: reconciliation_errors > 0
    window: 15m
    severity: critical
```

### Dashboard Requirements

1. **Real-time Metrics**
   - New registrations (last hour/day/week)
   - Welcome credits allocated
   - Allocation failure rate
   - Average time to first credit use

2. **User Behavior**
   - Credit consumption patterns
   - User activation rate
   - Retention correlation

3. **System Health**
   - Ledger reconciliation status
   - Transaction processing latency
   - Database performance

---

## Cost-Benefit Analysis

### Costs
- **Development**: ~40 hours
- **Testing**: ~20 hours
- **Deployment**: ~10 hours
- **Credit Cost**: 2 credits × new users × $0.10/credit (estimated)

### Benefits
- **Increased Activation**: 30-50% higher first-week activation (industry average)
- **User Experience**: Remove friction from initial platform exploration
- **Conversion**: 15-25% higher paid conversion rate (estimated)
- **Retention**: Better user understanding of platform value

### ROI Calculation
```
Monthly new users: 1,000
Credits allocated: 2,000 (2 per user)
Credit cost: $200 (at $0.10/credit)

Expected conversion increase: 20%
Additional paying customers: 20/month
Average customer value: $30/month
Additional revenue: $600/month

ROI: ($600 - $200) / $200 = 200% monthly
```

---

## Recommendations

### Primary Recommendation
Implement **Option 1** (no schema changes) with the following configuration:
- 2 welcome credits per new user
- Idempotency protection using user_id
- Feature flag for gradual rollout
- Comprehensive monitoring from day 1

### Future Enhancements
1. **Dynamic Credit Allocation**: Vary credits based on referral source
2. **Expiring Credits**: Welcome credits expire after 30 days to encourage usage
3. **Referral Bonuses**: Additional credits for referring new users
4. **Tiered Welcome Bonuses**: More credits for verified/enterprise emails

### Risk Mitigation
1. Start with feature flag at 10% rollout
2. Monitor closely for first 48 hours
3. Have rollback plan ready
4. Set conservative rate limits
5. Implement fraud detection before full rollout

---

## Conclusion

The implementation of automatic credit allocation for new users is straightforward given the robust credit infrastructure already in place. The system's use of double-entry bookkeeping, idempotency protection, and comprehensive audit trails makes this feature both safe and maintainable.

The recommended approach minimizes risk while maximizing user experience benefits. With proper monitoring and gradual rollout, this feature can be deployed with confidence and minimal operational overhead.

**Estimated Implementation Time**: 1 week development + 2 weeks staged rollout
**Risk Level**: LOW (with proper safeguards)
**Expected Impact**: HIGH (improved activation and conversion)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
