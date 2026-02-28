defmodule Sparkline.BillingDomain do
  @moduledoc """
  The Billing domain boundary for Sparkline.

  This module provides the core billing functionality including:
  - Plan management with 10/50 analysis tiers
  - Credit-based ledger operations
  - Usage accounting and quota enforcement
  - Provider-agnostic billing interfaces

  ## Domain Boundaries

  The Billing domain is completely isolated from other domains:
  - NO dependencies on Sparkline.Core (analysis-agnostic)
  - NO dependencies on Sparkline.Accounts (user-agnostic)
  - NO database implementation (interface-only design)

  ## Architecture Principles

  1. **Pure Domain Logic**: All modules use pure structs and behaviors
  2. **Provider Abstraction**: Billing is provider-agnostic
  3. **Credit-First Design**: Credits provide prepaid simplicity
  4. **Usage-Based Model**: Track and enforce consumption quotas

  ## Module Structure

      Sparkline.BillingDomain
      ├── Plan                # Subscription plan definitions
      ├── CreditLedger        # Credit operations behavior
      ├── UsageAccounting     # Usage tracking behavior
      └── QuotaEnforcer       # Quota enforcement logic

  ## Usage Example

      # Define a concrete billing provider
      defmodule MyApp.StripeBilling do
        @behaviour Sparkline.Billing.CreditLedger
        @behaviour Sparkline.Billing.UsageAccounting

        # Implement credit operations
        @impl Sparkline.Billing.CreditLedger
        def add_credits(workspace_id, amount, metadata) do
          # Stripe payment processing
        end

        # Implement usage tracking
        @impl Sparkline.Billing.UsageAccounting
        def record_usage(workspace_id, resource, quantity, metadata) do
          # Usage recording logic
        end
      end

      # Use domain structs
      plan = %Sparkline.Billing.Plan{
        id: "plan_starter",
        name: "Starter",
        tier: :starter,
        analysis_quota: 50,
        price_cents: 999
      }

  ## Billing Tiers

  The system uses a simple 10/50 analysis model:

  | Tier | Analyses/Month | Price |
  |------|---------------|-------|
  | Free | 10 | $0 |
  | Starter | 50 | $9.99 |
  | Professional | 500 | $49.99 |
  | Enterprise | Unlimited | Custom |
  """

  alias Sparkline.Billing.Plan

  @doc """
  Creates a new plan struct with default values.

  ## Examples

      iex> Sparkline.BillingDomain.new_plan(%{name: "Custom", tier: :professional})
      %Sparkline.Billing.Plan{name: "Custom", tier: :professional}
  """
  def new_plan(attrs \\ %{}) do
    Plan.new(attrs)
  end

  @doc """
  Gets the default billing plans.

  ## Examples

      iex> plans = Sparkline.BillingDomain.get_default_plans()
      iex> Enum.count(plans)
      4
  """
  def get_default_plans do
    Plan.default_plans()
  end

  @doc """
  Checks if a workspace has available quota.

  This is a pure function that compares usage against plan limits.

  ## Examples

      iex> plan = %Sparkline.Billing.Plan{analysis_quota: 50}
      iex> Sparkline.BillingDomain.has_quota?(plan, 45)
      true

      iex> Sparkline.BillingDomain.has_quota?(plan, 50)
      false
  """
  def has_quota?(%Plan{analysis_quota: :unlimited}, _current_usage), do: true

  def has_quota?(%Plan{analysis_quota: quota}, current_usage) when is_integer(quota) do
    current_usage < quota
  end

  @doc """
  Calculates remaining quota for a plan.

  ## Examples

      iex> plan = %Sparkline.Billing.Plan{analysis_quota: 50}
      iex> Sparkline.BillingDomain.remaining_quota(plan, 30)
      20

      iex> plan = %Sparkline.Billing.Plan{analysis_quota: :unlimited}
      iex> Sparkline.BillingDomain.remaining_quota(plan, 100)
      :unlimited
  """
  def remaining_quota(%Plan{analysis_quota: :unlimited}, _current_usage), do: :unlimited

  def remaining_quota(%Plan{analysis_quota: quota}, current_usage) when is_integer(quota) do
    max(0, quota - current_usage)
  end

  @doc """
  Calculates overage for usage beyond quota.

  ## Examples

      iex> plan = %Sparkline.Billing.Plan{analysis_quota: 50}
      iex> Sparkline.BillingDomain.calculate_overage(plan, 60)
      10

      iex> Sparkline.BillingDomain.calculate_overage(plan, 30)
      0
  """
  def calculate_overage(%Plan{analysis_quota: :unlimited}, _current_usage), do: 0

  def calculate_overage(%Plan{analysis_quota: quota}, current_usage) when is_integer(quota) do
    max(0, current_usage - quota)
  end

  @doc """
  Determines if a plan upgrade is recommended based on usage.

  ## Examples

      iex> plan = %Sparkline.Billing.Plan{tier: :free, analysis_quota: 10}
      iex> Sparkline.BillingDomain.should_upgrade?(plan, 9)
      true
  """
  def should_upgrade?(%Plan{tier: :enterprise}, _current_usage), do: false

  def should_upgrade?(%Plan{analysis_quota: quota}, current_usage) when is_integer(quota) do
    # Recommend upgrade at 90% usage
    current_usage >= quota * 0.9
  end
end
