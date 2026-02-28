defmodule Hawkeye.Billing.WorkspaceSubscription do
  @moduledoc """
  Workspace subscription schema for TASK F.3 - provider-agnostic subscription management.

  This schema tracks subscriptions for HAWKEYE workspaces across multiple payment providers
  (Stripe, Dodo, etc.) without interfering with existing PrismaticWeb.Billing.Subscription.

  SAFETY RULES (TASK F.3):
  - Stripe subscriptions MUST remain untouched
  - Allows Stripe + Dodo coexistence
  - Dodo subscriptions govern Hawkeye entitlements only
  - All operations are idempotent
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "hawkeye_workspace_subscriptions" do
    # Core identification
    # UUID for workspace
    field(:workspace_id, :binary_id)
    # "stripe" | "dodo"
    field(:provider, :string)
    # "starter" | "pro" | "business" | "enterprise"
    field(:plan, :string)
    # "active" | "canceled" | "past_due" | "trialing"
    field(:status, :string)

    # Provider-specific IDs (flexible)
    # customer_xxx (Stripe) | dodo_customer_id
    field(:provider_customer_id, :string)
    # sub_xxx (Stripe) | dodo_subscription_id
    field(:provider_subscription_id, :string)
    # price_xxx (Stripe) | dodo_price_id
    field(:provider_price_id, :string)

    # Billing periods
    field(:current_period_start, :utc_datetime)
    field(:current_period_end, :utc_datetime)
    field(:trial_start, :utc_datetime)
    field(:trial_end, :utc_datetime)

    # Cancellation management (TASK F.4)
    field(:cancel_at_period_end, :boolean, default: false)
    field(:canceled_at, :utc_datetime)
    field(:cancellation_reason, :string)

    # Pricing info
    field(:amount_cents, :integer)
    field(:currency, :string, default: "usd")

    # Provider-specific metadata (JSON for flexibility)
    field(:provider_data, :map)

    # Audit fields
    # "webhook" | "success_callback" | "admin"
    field(:created_via, :string)
    field(:last_synced_at, :utc_datetime)

    timestamps(type: :utc_datetime)
  end

  @type t :: %__MODULE__{
          id: binary() | nil,
          workspace_id: binary() | nil,
          provider: String.t() | nil,
          plan: String.t() | nil,
          status: String.t() | nil,
          provider_customer_id: String.t() | nil,
          provider_subscription_id: String.t() | nil,
          provider_price_id: String.t() | nil,
          current_period_start: DateTime.t() | nil,
          current_period_end: DateTime.t() | nil,
          trial_start: DateTime.t() | nil,
          trial_end: DateTime.t() | nil,
          cancel_at_period_end: boolean() | nil,
          canceled_at: DateTime.t() | nil,
          cancellation_reason: String.t() | nil,
          amount_cents: integer() | nil,
          currency: String.t() | nil,
          provider_data: map() | nil,
          created_via: String.t() | nil,
          last_synced_at: DateTime.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @valid_providers ["stripe", "dodo"]
  @valid_plans ["starter", "pro", "business", "enterprise"]
  @valid_statuses ["active", "canceled", "past_due", "trialing", "incomplete", "unpaid"]
  @valid_created_via ["webhook", "success_callback", "admin"]

  @doc """
  Changeset for creating a new workspace subscription.

  ## Examples

      # Create from Dodo webhook
      changeset = WorkspaceSubscription.changeset(%WorkspaceSubscription{}, %{
        workspace_id: "ws_123",
        provider: "dodo",
        plan: "pro",
        status: "active",
        provider_customer_id: "dodo_cust_456",
        provider_subscription_id: "dodo_sub_789",
        created_via: "webhook"
      })
  """
  def changeset(subscription, attrs) do
    subscription
    |> cast(attrs, [
      :workspace_id,
      :provider,
      :plan,
      :status,
      :provider_customer_id,
      :provider_subscription_id,
      :provider_price_id,
      :current_period_start,
      :current_period_end,
      :trial_start,
      :trial_end,
      :cancel_at_period_end,
      :canceled_at,
      :cancellation_reason,
      :amount_cents,
      :currency,
      :provider_data,
      :created_via,
      :last_synced_at
    ])
    |> validate_required([
      :workspace_id,
      :provider,
      :plan,
      :status,
      :provider_customer_id,
      :provider_subscription_id
    ])
    |> validate_inclusion(:provider, @valid_providers)
    |> validate_inclusion(:plan, @valid_plans)
    |> validate_inclusion(:status, @valid_statuses)
    |> validate_inclusion(:created_via, @valid_created_via)
    |> validate_length(:provider, max: 50)
    |> validate_length(:plan, max: 50)
    |> validate_length(:status, max: 50)
    |> validate_number(:amount_cents, greater_than_or_equal_to: 0)
    |> unique_constraint([:workspace_id, :provider],
      name: :hawkeye_workspace_subscriptions_workspace_provider_unique,
      message: "workspace already has subscription with this provider"
    )
    |> unique_constraint(:provider_subscription_id,
      name: :hawkeye_workspace_subscriptions_provider_subscription_id_unique,
      message: "provider subscription ID already exists"
    )
  end

  @doc """
  Creates or updates a workspace subscription idempotently (TASK F.3 safety).

  This function ensures that duplicate webhook calls don't create duplicate subscriptions.

  ## Parameters
  - repo: Ecto.Repo
  - attrs: Subscription attributes

  ## Returns
  - {:ok, subscription} - Created or updated subscription
  - {:error, changeset} - Validation errors
  """
  def create_or_update_subscription(repo, attrs) do
    workspace_id = attrs.workspace_id || Map.get(attrs, :workspace_id)
    provider = attrs.provider || Map.get(attrs, :provider)

    provider_subscription_id =
      attrs.provider_subscription_id || Map.get(attrs, :provider_subscription_id)

    if workspace_id && provider && provider_subscription_id do
      # Try to find existing subscription by workspace + provider OR provider_subscription_id
      import Ecto.Query

      existing =
        from(s in __MODULE__,
          where:
            (s.workspace_id == ^workspace_id and s.provider == ^provider) or
              s.provider_subscription_id == ^provider_subscription_id
        )
        |> repo.one()

      case existing do
        nil ->
          # Create new subscription
          %__MODULE__{}
          |> changeset(Map.put(attrs, :created_via, Map.get(attrs, :created_via) || "webhook"))
          |> repo.insert()

        subscription ->
          # Update existing subscription idempotently
          attrs_with_sync = Map.put(attrs, :last_synced_at, DateTime.utc_now())

          subscription
          |> changeset(attrs_with_sync)
          |> repo.update()
      end
    else
      changeset = changeset(%__MODULE__{}, attrs)

      {:error,
       add_error(
         changeset,
         :base,
         "workspace_id, provider, and provider_subscription_id are required"
       )}
    end
  end

  @doc """
  Gets the active subscription for a workspace and provider.

  ## Examples

      iex> WorkspaceSubscription.get_active_subscription(repo, workspace_id, "dodo")
      %WorkspaceSubscription{status: "active", ...}

      iex> WorkspaceSubscription.get_active_subscription(repo, workspace_id, "stripe")
      nil  # No active Stripe subscription for this workspace
  """
  def get_active_subscription(repo, workspace_id, provider) do
    import Ecto.Query

    from(s in __MODULE__,
      where:
        s.workspace_id == ^workspace_id and
          s.provider == ^provider and
          s.status in ["active", "trialing"]
    )
    |> repo.one()
  end

  @doc """
  Checks if workspace has any active subscriptions (any provider).

  Used by entitlements engine to determine plan tier.
  """
  def get_any_active_subscription(repo, workspace_id) do
    import Ecto.Query

    from(s in __MODULE__,
      where:
        s.workspace_id == ^workspace_id and
          s.status in ["active", "trialing"],
      order_by: [desc: :inserted_at]
    )
    |> repo.all()
  end

  @doc """
  Helper functions for status checks.
  """
  def active?(%__MODULE__{status: status}) when status in ["active", "trialing"], do: true
  def active?(_), do: false

  def trialing?(%__MODULE__{status: "trialing"}), do: true
  def trialing?(_), do: false

  def canceled?(%__MODULE__{status: "canceled"}), do: true
  def canceled?(_), do: false

  @doc """
  Plan tier mapping to match existing entitlements system.
  """
  def plan_to_atom("starter"), do: :starter
  def plan_to_atom("pro"), do: :pro
  def plan_to_atom("business"), do: :business
  def plan_to_atom("enterprise"), do: :enterprise
  def plan_to_atom(_), do: :starter

  @doc """
  Returns plan limits for entitlements integration.
  """
  def plan_limits("starter"), do: %{visitors: 2_000}
  def plan_limits("pro"), do: %{visitors: 20_000}
  def plan_limits("business"), do: %{visitors: 80_000}
  def plan_limits("enterprise"), do: %{visitors: 500_000}
  def plan_limits(_), do: plan_limits("starter")

  # ==========================================
  # TASK F.4: Upgrade/Downgrade Rules
  # ==========================================

  @doc """
  Schedules an upgrade for the workspace subscription (TASK F.4).

  Upgrades are allowed at any time. This function initiates a new Dodo
  checkout session for the upgraded plan.

  ## Parameters
  - repo: Ecto.Repo
  - workspace_id: Binary UUID of the workspace
  - new_plan: Target plan tier ("starter" | "pro" | "business" | "enterprise")
  - options: Additional options for checkout creation

  ## Returns
  - {:ok, checkout_result} - Checkout session created for upgrade
  - {:error, reason} - Upgrade not allowed or failed

  ## Examples

      {:ok, checkout} = WorkspaceSubscription.schedule_upgrade(repo, workspace_id, "pro",
        user_id: user_id,
        customer_email: "user@example.com"
      )

  ## TASK F.4 Rules
  - Upgrades allowed at any time
  - New checkout session created immediately
  - Previous subscription will be canceled via webhook when new one activates
  """
  @spec schedule_upgrade(Ecto.Repo.t(), binary(), String.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def schedule_upgrade(repo, workspace_id, new_plan, opts \\ []) do
    import Ecto.Query

    with {:ok, current_subscription} <- get_current_subscription(repo, workspace_id),
         :ok <- validate_upgrade(current_subscription, new_plan),
         {:ok, checkout_result} <- create_upgrade_checkout(workspace_id, new_plan, opts) do
      # Log the upgrade attempt for audit trail
      :telemetry.execute(
        [:hawkeye, :billing, :upgrade, :scheduled],
        %{count: 1},
        %{
          workspace_id: workspace_id,
          from_plan: current_subscription.plan,
          to_plan: new_plan,
          provider: current_subscription.provider
        }
      )

      {:ok, checkout_result}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Schedules a downgrade for the workspace subscription (TASK F.4).

  Downgrades mark the subscription as cancel_at_period_end = true,
  taking effect at the end of the current billing period.

  ## Parameters
  - repo: Ecto.Repo
  - workspace_id: Binary UUID of the workspace
  - new_plan: Target plan tier (must be lower tier)
  - options: Additional options including reason

  ## Returns
  - {:ok, subscription} - Downgrade scheduled successfully
  - {:error, reason} - Downgrade not allowed or failed

  ## Examples

      {:ok, subscription} = WorkspaceSubscription.schedule_downgrade(repo, workspace_id, "starter",
        reason: "cost_optimization"
      )

  ## TASK F.4 Rules
  - Downgrades mark cancel_at_period_end = true
  - Current subscription continues until period end
  - New plan takes effect in next billing cycle
  - NO proration unless documented
  """
  @spec schedule_downgrade(Ecto.Repo.t(), binary(), String.t(), keyword()) ::
          {:ok, t()} | {:error, term()}
  def schedule_downgrade(repo, workspace_id, new_plan, opts \\ []) do
    import Ecto.Query

    with {:ok, current_subscription} <- get_current_subscription(repo, workspace_id),
         :ok <- validate_downgrade(current_subscription, new_plan),
         {:ok, updated_subscription} <-
           mark_for_downgrade(repo, current_subscription, new_plan, opts) do
      # Log the downgrade for audit trail
      :telemetry.execute(
        [:hawkeye, :billing, :downgrade, :scheduled],
        %{count: 1},
        %{
          workspace_id: workspace_id,
          from_plan: current_subscription.plan,
          to_plan: new_plan,
          effective_at: updated_subscription.current_period_end
        }
      )

      {:ok, updated_subscription}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Gets the current active subscription for a workspace across all providers.

  ## Returns
  - {:ok, subscription} - Active subscription found
  - {:error, :not_found} - No active subscription
  """
  @spec get_current_subscription(Ecto.Repo.t(), binary()) :: {:ok, t()} | {:error, :not_found}
  def get_current_subscription(repo, workspace_id) do
    import Ecto.Query

    case from(s in __MODULE__,
           where:
             s.workspace_id == ^workspace_id and
               s.status in ["active", "trialing"],
           order_by: [desc: :inserted_at],
           limit: 1
         )
         |> repo.one() do
      nil -> {:error, :not_found}
      subscription -> {:ok, subscription}
    end
  end

  @doc """
  Cancels a subscription immediately (TASK F.4).

  Marks the subscription as canceled and sets canceled_at timestamp.
  Different from downgrade which waits until period end.

  ## Parameters
  - repo: Ecto.Repo
  - workspace_id: Binary UUID of the workspace
  - reason: Cancellation reason

  ## Returns
  - {:ok, subscription} - Cancellation successful
  - {:error, reason} - Cancellation failed
  """
  @spec cancel_subscription(Ecto.Repo.t(), binary(), String.t()) ::
          {:ok, t()} | {:error, term()}
  def cancel_subscription(repo, workspace_id, reason \\ "user_requested") do
    case get_current_subscription(repo, workspace_id) do
      {:ok, subscription} ->
        cancel_attrs = %{
          status: "canceled",
          canceled_at: DateTime.utc_now() |> DateTime.truncate(:second),
          cancellation_reason: reason,
          last_synced_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        case changeset(subscription, cancel_attrs) |> repo.update() do
          {:ok, canceled_subscription} ->
            # Log cancellation
            :telemetry.execute(
              [:hawkeye, :billing, :subscription, :canceled],
              %{count: 1},
              %{workspace_id: workspace_id, reason: reason}
            )

            {:ok, canceled_subscription}

          {:error, changeset} ->
            {:error, changeset.errors}
        end

      {:error, :not_found} ->
        {:error, :no_active_subscription}
    end
  end

  # Private Helper Functions for TASK F.4

  defp validate_upgrade(current_subscription, new_plan) do
    cond do
      current_subscription.plan == new_plan ->
        {:error, :same_plan}

      !is_valid_upgrade?(current_subscription.plan, new_plan) ->
        {:error, :invalid_upgrade_path}

      current_subscription.status not in ["active", "trialing"] ->
        {:error, :subscription_not_active}

      true ->
        :ok
    end
  end

  defp validate_downgrade(current_subscription, new_plan) do
    cond do
      current_subscription.plan == new_plan ->
        {:error, :same_plan}

      !is_valid_downgrade?(current_subscription.plan, new_plan) ->
        {:error, :invalid_downgrade_path}

      current_subscription.status not in ["active", "trialing"] ->
        {:error, :subscription_not_active}

      current_subscription.cancel_at_period_end ->
        {:error, :already_scheduled_for_cancellation}

      true ->
        :ok
    end
  end

  # Safe plan atom conversion - only allow known plan atoms (memory safety)
  # Valid plans: starter, pro, business, enterprise
  defp safe_plan_to_atom("starter"), do: {:ok, :starter}
  defp safe_plan_to_atom("pro"), do: {:ok, :pro}
  defp safe_plan_to_atom("business"), do: {:ok, :business}
  defp safe_plan_to_atom("enterprise"), do: {:ok, :enterprise}
  defp safe_plan_to_atom(_invalid), do: {:error, :invalid_plan}

  defp create_upgrade_checkout(workspace_id, new_plan, opts) do
    # Use existing Hawkeye.Billing API with explicit provider selection (TASK F.1)
    checkout_opts = Keyword.merge(opts, provider: :dodo)

    case safe_plan_to_atom(new_plan) do
      {:ok, plan_atom} ->
        case Hawkeye.Billing.create_checkout(workspace_id, plan_atom, checkout_opts) do
          {:ok, checkout_result} -> {:ok, checkout_result}
          {:error, reason} -> {:error, reason}
        end

      {:error, :invalid_plan} ->
        {:error, :invalid_plan}
    end
  end

  defp mark_for_downgrade(repo, subscription, new_plan, opts) do
    reason = Keyword.get(opts, :reason, "user_requested_downgrade")

    downgrade_attrs = %{
      cancel_at_period_end: true,
      cancellation_reason: "downgrade_to_#{new_plan}: #{reason}",
      last_synced_at: DateTime.utc_now() |> DateTime.truncate(:second),
      provider_data:
        Map.merge(subscription.provider_data || %{}, %{
          scheduled_downgrade: %{
            new_plan: new_plan,
            scheduled_at: DateTime.utc_now() |> DateTime.to_iso8601(),
            reason: reason,
            effective_at: subscription.current_period_end |> DateTime.to_iso8601()
          }
        })
    }

    changeset(subscription, downgrade_attrs) |> repo.update()
  end

  # Plan tier validation helpers

  @plan_tiers %{
    "starter" => 1,
    "pro" => 2,
    "business" => 3,
    "enterprise" => 4
  }

  defp is_valid_upgrade?(current_plan, new_plan) do
    current_tier = @plan_tiers[current_plan] || 0
    new_tier = @plan_tiers[new_plan] || 0
    new_tier > current_tier
  end

  defp is_valid_downgrade?(current_plan, new_plan) do
    current_tier = @plan_tiers[current_plan] || 0
    new_tier = @plan_tiers[new_plan] || 0
    new_tier < current_tier
  end
end
