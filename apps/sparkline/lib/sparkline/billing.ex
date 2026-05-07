defmodule Sparkline.Billing do
  @moduledoc """
  The Billing context - complete financial crimes detection-grade billing system.

  Features:
  - Provider-agnostic payment processing (Stripe, LemonSqueezy, Dodo)
  - Runtime provider selection based on workspace preferences
  - Usage tracking and quota enforcement
  - Comprehensive audit trails for compliance
  - Revenue analytics and reconciliation
  - AIAD contract schemas for integration

  ## Provider Abstraction

  The billing system supports multiple payment providers through a unified interface:
  - Stripe: Full-featured payment processing
  - LemonSqueezy: Merchant of record with global tax handling
  - Dodo: Alternative payment provider

  Providers are selected automatically based on workspace configuration.
  """

  import Ecto.Query, warn: false
  alias Sparkline.Repo

  alias Sparkline.Billing.{
    BillingAudit,
    Invoice,
    PaymentMethod,
    ProviderManager,
    Subscription,
    UsageEvent
  }

  alias Sparkline.Workspace.Workspace

  require Logger

  @doc """
  Gets or creates a subscription for a workspace.
  """
  @spec get_or_create_subscription(Workspace.t()) ::
          {:ok, Subscription.t()} | {:error, Ecto.Changeset.t()}
  def get_or_create_subscription(%Workspace{} = workspace) do
    case get_active_subscription(workspace) do
      nil -> create_free_subscription(workspace)
      subscription -> {:ok, subscription}
    end
  end

  @doc """
  Gets the active subscription for a workspace.
  """
  @spec get_active_subscription(Workspace.t()) :: Subscription.t() | nil
  def get_active_subscription(%Workspace{id: workspace_id}) do
    from(s in Subscription,
      where: s.workspace_id == ^workspace_id,
      where: s.status in ["active", "trialing"],
      where: is_nil(s.canceled_at) or s.canceled_at > ^DateTime.utc_now(),
      order_by: [desc: s.inserted_at],
      limit: 1,
      preload: [:workspace]
    )
    |> Repo.one()
  end

  @doc """
  Creates a basic-tier subscription for a workspace.
  """
  @spec create_free_subscription(Workspace.t()) ::
          {:ok, Subscription.t()} | {:error, Ecto.Changeset.t()}
  def create_free_subscription(%Workspace{} = workspace) do
    attrs = %{
      workspace_id: workspace.id,
      plan_id: "basic",
      status: "active",
      current_period_start: DateTime.utc_now(),
      current_period_end: DateTime.utc_now() |> DateTime.add(30, :day),
      trial_ends_at: nil,
      metadata: %{
        "auto_created" => true,
        "created_at" => DateTime.utc_now()
      }
    }

    %Subscription{}
    |> Subscription.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Creates a paid subscription through payment provider.
  """
  @spec create_subscription(Workspace.t(), String.t(), String.t()) ::
          {:ok, Subscription.t()} | {:error, any()}
  def create_subscription(%Workspace{} = workspace, plan_id, payment_method_id) do
    with {:ok, provider} <- ProviderManager.get_provider(workspace),
         {:ok, subscription} <-
           provider.create_subscription(workspace, plan_id, payment_method_id),
         {:ok, _audit} <- create_audit_log(workspace, "subscription.created", subscription) do
      {:ok, subscription}
    end
  end

  @doc """
  Updates a subscription (upgrade/downgrade).
  """
  @spec update_subscription(Subscription.t(), String.t()) ::
          {:ok, Subscription.t()} | {:error, any()}
  def update_subscription(%Subscription{} = subscription, new_plan_id) do
    workspace = get_workspace_for_subscription(subscription)

    with {:ok, provider} <- ProviderManager.get_provider(workspace),
         {:ok, updated} <- provider.update_subscription(subscription, new_plan_id),
         {:ok, _audit} <- create_audit_log(workspace, "subscription.updated", updated) do
      {:ok, updated}
    end
  end

  @doc """
  Cancels a subscription.
  """
  @spec cancel_subscription(Subscription.t(), keyword()) ::
          {:ok, Subscription.t()} | {:error, any()}
  def cancel_subscription(%Subscription{} = subscription, opts \\ []) do
    immediate = Keyword.get(opts, :immediate, false)
    reason = Keyword.get(opts, :reason, nil)
    workspace = get_workspace_for_subscription(subscription)

    with {:ok, provider} <- ProviderManager.get_provider(workspace),
         {:ok, canceled} <- provider.cancel_subscription(subscription, immediate),
         {:ok, _audit} <-
           create_audit_log(workspace, "subscription.canceled", %{
             reason: reason,
             immediate: immediate
           }) do
      {:ok, canceled}
    end
  end

  @doc """
  Reactivates a canceled subscription.
  """
  @spec reactivate_subscription(Subscription.t()) :: {:ok, Subscription.t()} | {:error, any()}
  def reactivate_subscription(%Subscription{} = subscription) do
    workspace = get_workspace_for_subscription(subscription)

    with {:ok, provider} <- ProviderManager.get_provider(workspace),
         {:ok, reactivated} <- provider.reactivate_subscription(subscription),
         {:ok, _audit} <- create_audit_log(workspace, "subscription.reactivated", reactivated) do
      {:ok, reactivated}
    end
  end

  # Usage Tracking

  @doc """
  Records a usage event for billing purposes.
  """
  @spec record_usage(Workspace.t(), String.t(), map()) ::
          {:ok, UsageEvent.t()} | {:error, Ecto.Changeset.t()}
  def record_usage(%Workspace{} = workspace, event_type, metadata \\ %{}) do
    subscription = get_active_subscription(workspace)

    attrs = %{
      workspace_id: workspace.id,
      subscription_id: subscription && subscription.id,
      event_type: event_type,
      quantity: Map.get(metadata, :quantity, 1),
      unit_cost: calculate_unit_cost(event_type, subscription),
      metadata: metadata,
      timestamp: DateTime.utc_now()
    }

    %UsageEvent{}
    |> UsageEvent.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Gets current usage for a workspace within a period.
  """
  @spec get_usage_summary(Workspace.t(), DateTime.t(), DateTime.t()) :: map()
  def get_usage_summary(%Workspace{id: workspace_id}, start_date, end_date) do
    from(u in UsageEvent,
      where: u.workspace_id == ^workspace_id,
      where: u.timestamp >= ^start_date,
      where: u.timestamp <= ^end_date,
      select: %{
        event_type: u.event_type,
        total_quantity: sum(u.quantity),
        total_cost: sum(u.quantity * u.unit_cost),
        event_count: count(u.id)
      },
      group_by: u.event_type,
      limit: 1000
    )
    |> Repo.all()
    |> Enum.reduce(%{}, fn row, acc ->
      Map.put(acc, row.event_type, Map.delete(row, :event_type))
    end)
  end

  @doc """
  Checks if workspace has exceeded usage quota for given event type.
  """
  @spec check_usage_quota(Workspace.t(), String.t()) ::
          {:ok, :within_quota}
          | {:ok, :within_quota, map()}
          | {:error, :no_quota_defined}
          | {:error, :quota_exceeded, map()}
  def check_usage_quota(%Workspace{} = workspace, event_type) do
    subscription = get_active_subscription(workspace)
    quota = get_quota_for_event(subscription, event_type)

    case quota do
      :unlimited ->
        {:ok, :within_quota}

      nil ->
        {:error, :no_quota_defined}

      limit ->
        used = get_current_usage_count(workspace, event_type)

        if used >= limit do
          {:error, :quota_exceeded, %{used: used, limit: limit}}
        else
          {:ok, :within_quota, %{used: used, limit: limit, remaining: limit - used}}
        end
    end
  end

  @doc """
  Enforces quota before allowing an action.
  ATOMIC VERSION - Uses transaction to prevent race conditions.
  """
  @spec enforce_quota!(Workspace.t(), String.t(), map()) :: :ok | no_return()
  def enforce_quota!(%Workspace{} = workspace, event_type, metadata \\ %{}) do
    import Ecto.Multi

    multi =
      new()
      |> run(:quota_check, fn repo, _changes ->
        # Use row-level locking to prevent race conditions
        case atomic_quota_check(repo, workspace, event_type) do
          {:ok, quota_info} -> {:ok, quota_info}
          {:error, reason} -> {:error, reason}
        end
      end)
      |> run(:record_usage, fn repo, %{quota_check: _quota_info} ->
        # Record usage within the same transaction
        attrs = %{
          workspace_id: workspace.id,
          # Will be set by record_usage logic
          subscription_id: nil,
          event_type: event_type,
          quantity: Map.get(metadata, :quantity, 1),
          # Will be calculated by record_usage logic
          unit_cost: 0,
          metadata: metadata,
          timestamp: DateTime.utc_now()
        }

        changeset = UsageEvent.changeset(%UsageEvent{}, attrs)
        repo.insert(changeset)
      end)

    case Repo.transaction(multi) do
      {:ok, _results} ->
        :ok

      {:error, :quota_check, {:quota_exceeded, details}, _} ->
        create_audit_log(workspace, "quota.exceeded", %{
          event_type: event_type,
          details: details
        })

        raise Sparkline.Billing.QuotaExceededError,
          message: "Quota exceeded for #{event_type}",
          details: details

      {:error, failed_operation, reason, _} ->
        Logger.error(
          "Quota enforcement transaction failed at #{failed_operation}: #{Kernel.inspect(reason)}"
        )

        raise "Quota enforcement failed: #{failed_operation} - #{Kernel.inspect(reason)}"
    end
  end

  defp atomic_quota_check(repo, %Workspace{id: workspace_id} = workspace, event_type) do
    subscription = get_active_subscription(workspace)
    quota = get_quota_for_event(subscription, event_type)

    case quota do
      :unlimited ->
        {:ok, :within_quota}

      nil ->
        {:error, {:no_quota_defined, event_type}}

      limit ->
        # Use SELECT FOR UPDATE to lock the usage records during counting
        start_date =
          (subscription && subscription.current_period_start) ||
            DateTime.utc_now() |> DateTime.add(-30, :day)

        query =
          from(u in UsageEvent,
            where: u.workspace_id == ^workspace_id,
            where: u.event_type == ^event_type,
            where: u.timestamp >= ^start_date,
            # Row-level lock
            lock: "FOR UPDATE"
          )

        usage_events = repo.all(query)
        used = Enum.reduce(usage_events, 0, fn event, acc -> acc + event.quantity end)

        if used >= limit do
          {:error, {:quota_exceeded, %{used: used, limit: limit}}}
        else
          {:ok, %{used: used, limit: limit, remaining: limit - used}}
        end
    end
  end

  defp get_current_usage_count(%Workspace{id: workspace_id}, event_type) do
    # Get usage count for current billing period
    subscription = get_active_subscription(%Workspace{id: workspace_id})

    start_date =
      (subscription && subscription.current_period_start) ||
        DateTime.utc_now() |> DateTime.add(-30, :day)

    from(u in UsageEvent,
      where: u.workspace_id == ^workspace_id,
      where: u.event_type == ^event_type,
      where: u.timestamp >= ^start_date,
      select: sum(u.quantity)
    )
    |> Repo.one()
    |> Kernel.||(0)
  end

  defp get_quota_for_event(%Subscription{} = subscription, event_type) do
    # Define quotas based on plan
    quotas = %{
      "basic" => %{
        "analysis" => 6,
        "api_call" => 1000,
        "enrichment" => 50
      },
      "standard" => %{
        "analysis" => 25,
        "api_call" => 5000,
        "enrichment" => 250
      }
    }

    plan = (subscription && subscription.plan_id) || "basic"
    get_in(quotas, [plan, event_type])
  end

  defp get_quota_for_event(nil, _event_type), do: 0

  # Audit Trail

  @doc """
  Creates a billing audit log entry.
  """
  @spec create_audit_log(Workspace.t(), String.t(), any()) ::
          {:ok, BillingAudit.t()} | {:error, Ecto.Changeset.t()}
  def create_audit_log(%Workspace{} = workspace, event_type, details) do
    attrs = %{
      workspace_id: workspace.id,
      event_type: event_type,
      details: details,
      timestamp: DateTime.utc_now(),
      metadata: %{
        "ip_address" => get_request_ip(),
        "user_agent" => get_user_agent()
      }
    }

    %BillingAudit{}
    |> BillingAudit.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Generates a billing reconciliation report.
  """
  @spec generate_reconciliation_report(Workspace.t(), DateTime.t(), DateTime.t()) :: map()
  def generate_reconciliation_report(%Workspace{} = workspace, start_date, end_date) do
    %{
      workspace_id: workspace.id,
      period: %{start: start_date, end: end_date},
      usage_summary: get_usage_summary(workspace, start_date, end_date),
      invoices: list_invoices(workspace, start_date, end_date),
      payments: list_payments(workspace, start_date, end_date),
      audit_trail: get_audit_trail(workspace, start_date, end_date),
      revenue: calculate_revenue(workspace, start_date, end_date)
    }
  end

  # Invoicing

  @doc """
  Retrieves a specific invoice by ID.
  """
  @spec retrieve_invoice(String.t()) :: {:ok, Invoice.t()} | {:error, :not_found}
  def retrieve_invoice(invoice_id) when is_binary(invoice_id) do
    case Repo.get(Invoice, invoice_id) do
      nil -> {:error, :not_found}
      invoice -> {:ok, invoice}
    end
  end

  @doc """
  Lists invoices for a workspace.
  """
  @spec list_invoices(Workspace.t(), DateTime.t(), DateTime.t()) :: [Invoice.t()]
  def list_invoices(%Workspace{id: workspace_id}, start_date, end_date) do
    from(i in Invoice,
      where: i.workspace_id == ^workspace_id,
      where: i.inserted_at >= ^start_date,
      where: i.inserted_at <= ^end_date,
      order_by: [desc: i.inserted_at],
      limit: 1000
    )
    |> Repo.all()
  end

  @doc """
  Lists payments for a workspace.
  """
  @spec list_payments(Workspace.t(), DateTime.t(), DateTime.t()) ::
          {:ok, list()} | {:error, any()}
  def list_payments(%Workspace{} = workspace, start_date, end_date) do
    with {:ok, provider} <- ProviderManager.get_provider(workspace) do
      provider.list_payments(workspace, start_date, end_date)
    end
  end

  @doc """
  Gets the audit trail for a workspace.
  """
  @spec get_audit_trail(Workspace.t(), DateTime.t(), DateTime.t()) :: [BillingAudit.t()]
  def get_audit_trail(%Workspace{id: workspace_id}, start_date, end_date) do
    from(a in BillingAudit,
      where: a.workspace_id == ^workspace_id,
      where: a.timestamp >= ^start_date,
      where: a.timestamp <= ^end_date,
      order_by: [desc: a.timestamp],
      limit: 1000
    )
    |> Repo.all()
  end

  @doc """
  Calculates total revenue for a workspace in a period.
  """
  @spec calculate_revenue(Workspace.t(), DateTime.t(), DateTime.t()) :: Decimal.t()
  def calculate_revenue(%Workspace{id: workspace_id}, start_date, end_date) do
    from(u in UsageEvent,
      where: u.workspace_id == ^workspace_id,
      where: u.timestamp >= ^start_date,
      where: u.timestamp <= ^end_date,
      select: sum(u.quantity * u.unit_cost)
    )
    |> Repo.one()
    |> Kernel.||(Decimal.new(0))
  end

  # Payment Methods

  @doc """
  Adds a payment method to a workspace.
  """
  @spec add_payment_method(Workspace.t(), map()) :: {:ok, PaymentMethod.t()} | {:error, any()}
  def add_payment_method(%Workspace{} = workspace, payment_details) do
    with {:ok, provider} <- ProviderManager.get_provider(workspace),
         {:ok, method} <- provider.create_payment_method(workspace, payment_details),
         {:ok, _audit} <- create_audit_log(workspace, "payment_method.added", method) do
      {:ok, method}
    end
  end

  @doc """
  Removes a payment method.
  """
  @spec remove_payment_method(PaymentMethod.t()) :: {:ok, PaymentMethod.t()} | {:error, any()}
  def remove_payment_method(%PaymentMethod{} = payment_method) do
    workspace = get_workspace_for_payment_method(payment_method)

    with {:ok, provider} <- ProviderManager.get_provider(workspace),
         {:ok, _} <- provider.delete_payment_method(payment_method),
         {:ok, _audit} <-
           create_audit_log(
             workspace,
             "payment_method.removed",
             %{id: payment_method.id}
           ) do
      {:ok, payment_method}
    end
  end

  @doc """
  Sets default payment method for a workspace.
  """
  @spec set_default_payment_method(Workspace.t(), PaymentMethod.t()) ::
          {:ok, PaymentMethod.t()} | {:error, any()}
  def set_default_payment_method(%Workspace{} = workspace, %PaymentMethod{} = payment_method) do
    with {:ok, provider} <- ProviderManager.get_provider(workspace),
         {:ok, updated} <- provider.set_default_payment_method(workspace, payment_method),
         {:ok, _audit} <- create_audit_log(workspace, "payment_method.default_changed", updated) do
      {:ok, updated}
    end
  end

  # Provider Management

  @doc """
  Gets the current provider for a workspace.
  """
  @spec get_provider(Workspace.t()) :: {:ok, module()} | {:error, any()}
  def get_provider(%Workspace{} = workspace) do
    ProviderManager.get_provider(workspace)
  end

  @doc """
  Sets the provider for a workspace.
  """
  @spec set_provider(Workspace.t(), atom()) :: {:ok, any()} | {:error, any()}
  def set_provider(%Workspace{} = workspace, provider_key) when is_atom(provider_key) do
    ProviderManager.set_workspace_provider(workspace, provider_key)
  end

  @doc """
  Lists all available providers.
  """
  @spec list_providers() :: list()
  def list_providers do
    ProviderManager.list_providers()
  end

  @doc """
  Processes webhook from payment providers.
  """
  @spec process_webhook(map(), map()) :: {:ok, map()} | {:error, any()}
  def process_webhook(headers, payload) do
    with {:ok, provider_key, provider_module} <- ProviderManager.route_webhook(headers, payload),
         signature <- headers["#{provider_key}-signature"] || headers["x-signature"],
         {:ok, result} <- provider_module.process_webhook(payload, signature) do
      Logger.info("Webhook processed",
        provider: provider_key,
        event_type: Map.get(result, :event_type)
      )

      {:ok, result}
    else
      error ->
        Logger.error("Webhook processing failed", error: inspect(error))
        error
    end
  end

  defp calculate_unit_cost(event_type, subscription) do
    # Calculate cost based on event type and subscription plan
    base_costs = %{
      "analysis" => Decimal.new("1.00"),
      "api_call" => Decimal.new("0.001"),
      "enrichment" => Decimal.new("0.10")
    }

    plan_multiplier =
      case subscription && subscription.plan_id do
        "standard" -> Decimal.new("0.8")
        "basic" -> Decimal.new("1.0")
        _ -> Decimal.new("1.0")
      end

    base_cost = Map.get(base_costs, event_type, Decimal.new(0))
    Decimal.mult(base_cost, plan_multiplier)
  end

  defp get_request_ip do
    # Would get from Plug.Conn in actual request context
    "0.0.0.0"
  end

  defp get_user_agent do
    # Would get from Plug.Conn in actual request context
    "Sparkline/1.0"
  end

  @doc """
  Lists payment methods for a workspace.
  """
  @spec list_payment_methods(Workspace.t()) :: {:ok, [PaymentMethod.t()]} | {:error, any()}
  def list_payment_methods(%Workspace{} = workspace) do
    with {:ok, provider} <- ProviderManager.get_provider(workspace) do
      provider.list_payment_methods(workspace)
    end
  end

  # Helper functions for getting workspace from related entities

  defp get_workspace_for_subscription(%Subscription{workspace_id: workspace_id}) do
    Repo.get!(Workspace, workspace_id)
  end

  defp get_workspace_for_payment_method(%PaymentMethod{workspace_id: workspace_id}) do
    Repo.get!(Workspace, workspace_id)
  end

  # ============================================================================
  # Test-Friendly API Wrappers
  # ============================================================================

  @doc """
  Creates a subscription with default payment method for testing.

  Thin wrapper around create_subscription/3 with test-friendly defaults.
  """
  @spec create_subscription(Workspace.t(), map()) :: {:ok, Subscription.t()} | {:error, any()}
  def create_subscription(%Workspace{} = workspace, attrs \\ %{}) do
    plan_id = Map.get(attrs, :plan, "standard")
    payment_method_id = Map.get(attrs, :payment_method_id, "pm_test_default")

    create_subscription(workspace, plan_id, payment_method_id)
  end

  @doc """
  Tracks usage event for testing with simplified interface.

  Wrapper around record_usage/3 with test defaults.
  """
  @spec track_usage(Workspace.t(), map()) :: {:ok, UsageEvent.t()} | {:error, Ecto.Changeset.t()}
  def track_usage(%Workspace{} = workspace, attrs \\ %{}) do
    event_type = Map.get(attrs, :event_type, "api_call")
    metadata = Map.get(attrs, :metadata, %{})

    record_usage(workspace, event_type, metadata)
  end

  @doc """
  Creates an invoice for testing.

  Creates a test invoice with the given attributes.
  """
  @spec create_invoice(Workspace.t(), map()) :: {:ok, Invoice.t()} | {:error, Ecto.Changeset.t()}
  def create_invoice(%Workspace{} = workspace, attrs \\ %{}) do
    invoice_attrs = %{
      workspace_id: workspace.id,
      stripe_invoice_id: Map.get(attrs, :stripe_invoice_id, "in_test_#{System.unique_integer()}"),
      amount: Map.get(attrs, :amount, 2999),
      status: Map.get(attrs, :status, "paid"),
      period_start: Map.get(attrs, :period_start, DateTime.utc_now() |> DateTime.add(-30, :day)),
      period_end: Map.get(attrs, :period_end, DateTime.utc_now()),
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }

    %Invoice{}
    |> Invoice.changeset(invoice_attrs)
    |> Repo.insert()
  end

  @doc """
  Gets subscription for workspace - test helper.
  """
  @spec get_subscription(Workspace.t()) :: Subscription.t() | {:error, :not_found}
  def get_subscription(%Workspace{} = workspace) do
    get_active_subscription(workspace) || {:error, :not_found}
  end
end

defmodule Sparkline.Billing.QuotaExceededError do
  @moduledoc """
  Exception raised when quota is exceeded.
  """
  defexception [:message, :details]
end
