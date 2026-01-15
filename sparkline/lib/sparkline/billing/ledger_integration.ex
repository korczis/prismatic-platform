defmodule Sparkline.Billing.LedgerIntegration do
  @moduledoc """
  Integration layer between the Credit Ledger and Billing systems.

  This module provides a unified interface for credit-based billing operations,
  connecting the existing CreditLedgerRepository with the Billing context.

  ## Canonical Event Types

  - `:analysis_consumed` - Analysis performed (1 credit)
  - `:credits_purchased` - Credits added via payment
  - `:refund` - Credits refunded back to customer
  - `:chargeback` - Credits removed due to chargeback
  - `:adjustment` - Manual adjustment by admin

  ## Plan Configuration

  - `basic` - $10 for 6 analysis credits
  - `standard` - $30 for 25 analysis credits
  """

  alias Sparkline.Billing.CreditLedgerRepository
  alias Sparkline.Billing
  alias Sparkline.Workspace.Workspace
  alias Sparkline.Repo

  require Logger

  # Plan definitions with stable identifiers
  # Note: We support both old naming (basic/standard) and new naming (starter/pro)
  @plans %{
    basic: %{
      name: "Basic Plan",
      # $10.00
      price_cents: 1000,
      credits: 6,
      description: "Perfect for getting started with content analysis"
    },
    standard: %{
      name: "Standard Plan",
      # $30.00
      price_cents: 3000,
      credits: 25,
      description: "Ideal for regular content creators and marketers"
    },
    starter: %{
      name: "Starter Package",
      # $10.00
      price_cents: 1000,
      credits: 6,
      description: "Perfect for getting started with content analysis"
    },
    pro: %{
      name: "Pro Package",
      # $30.00
      price_cents: 3000,
      credits: 25,
      description: "Ideal for regular content creators and marketers"
    }
  }

  @doc """
  Gets the current credit balance for a workspace.

  Uses the CreditLedgerRepository for accurate balance calculation.
  """
  def get_balance(workspace_id) when is_binary(workspace_id) do
    CreditLedgerRepository.get_balance(workspace_id)
  end

  @doc """
  Atomically consumes credits for an analysis operation.

  This is the primary function used by analysis endpoints to enforce
  credit-based billing. Throws exception on insufficient credits.

  ## Examples

      iex> consume_credits!("ws_123", "req_456")
      :ok

      iex> consume_credits!("ws_no_credits", "req_789")
      ** (Sparkline.Billing.InsufficientCreditsException) Not enough credits
  """
  def consume_credits!(workspace_id, request_id, opts \\ []) do
    amount = Keyword.get(opts, :amount, Decimal.new(1))
    description = Keyword.get(opts, :description, "Analysis performed")

    case CreditLedgerRepository.deduct_credit(
           workspace_id,
           amount,
           description,
           %{
             reference_type: "invoice",
             reference_id: request_id,
             metadata: %{
               consumed_at: DateTime.utc_now(),
               request_id: request_id
             },
             idempotency_key: "analysis_#{request_id}"
           }
         ) do
      {:ok, _new_balance} ->
        # Log successful consumption for audit
        log_credit_event(workspace_id, :analysis_consumed, %{
          request_id: request_id,
          amount: amount
        })

        :ok

      {:error, :insufficient_credits} ->
        # Log attempt for audit
        log_credit_event(workspace_id, :insufficient_credits_blocked, %{
          request_id: request_id,
          attempted_amount: amount
        })

        raise Sparkline.Billing.InsufficientCreditsException,
          message: "Not enough credits to perform analysis",
          workspace_id: workspace_id,
          required: amount

      {:error, reason} ->
        Logger.error("Credit consumption failed",
          workspace_id: workspace_id,
          request_id: request_id,
          reason: inspect(reason)
        )

        raise "Credit consumption failed: #{inspect(reason)}"
    end
  end

  @doc """
  Adds credits to workspace when payment is completed.

  Should be called from payment webhook handlers to credit purchased
  analysis credits to the workspace account.
  """
  def credit_purchase!(workspace_id, plan_id, payment_id, opts \\ []) do
    # Convert string plan_id to atom if needed
    plan_id_atom =
      cond do
        is_atom(plan_id) -> plan_id
        is_binary(plan_id) -> String.to_atom(plan_id)
        true -> raise ArgumentError, "Invalid plan_id type: #{inspect(plan_id)}"
      end

    plan = get_plan!(plan_id_atom)

    # Use environment-aware credits from ProductMapping for staging
    credits = get_environment_aware_credits(plan_id_atom, plan.credits)

    description = "Credits purchased - #{plan.name}"

    case CreditLedgerRepository.add_credit(
           workspace_id,
           credits,
           description,
           %{
             reference_type: "purchase",
             reference_id: payment_id,
             metadata: %{
               plan_id: plan_id,
               plan_name: plan.name,
               price_cents: plan.price_cents,
               purchased_at: DateTime.utc_now(),
               payment_provider: Keyword.get(opts, :provider, "dodo")
             },
             idempotency_key: "purchase_#{payment_id}"
           }
         ) do
      {:ok, new_balance} ->
        log_credit_event(workspace_id, :credits_purchased, %{
          plan_id: plan_id,
          credits_added: credits,
          new_balance: new_balance,
          payment_id: payment_id
        })

        {:ok, %{credits_added: credits, new_balance: new_balance}}

      {:error, reason} ->
        Logger.error("Credit purchase failed",
          workspace_id: workspace_id,
          plan_id: plan_id,
          payment_id: payment_id,
          reason: inspect(reason)
        )

        {:error, reason}
    end
  end

  @doc """
  Processes a refund by adding credits back to the workspace.
  """
  def process_refund!(workspace_id, original_payment_id, refund_amount, reason) do
    description = "Refund processed - #{reason}"

    # For refunds, we need to deduct (subtract) credits using deduct_credit
    case CreditLedgerRepository.deduct_credit(
           workspace_id,
           refund_amount,
           description,
           %{
             reference_type: "refund",
             reference_id: original_payment_id,
             metadata: %{
               reason: reason,
               refunded_at: DateTime.utc_now(),
               original_payment: original_payment_id
             },
             idempotency_key: "refund_#{original_payment_id}"
           }
         ) do
      {:ok, new_balance} ->
        # Return the absolute value of credits refunded for consistency
        absolute_refund = Decimal.abs(refund_amount)

        log_credit_event(workspace_id, :refund, %{
          credits_refunded: absolute_refund,
          new_balance: new_balance,
          original_payment_id: original_payment_id,
          reason: reason
        })

        {:ok, %{credits_refunded: absolute_refund, new_balance: new_balance}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Gets available plans with pricing and credit information.
  """
  def get_plans do
    @plans
  end

  @doc """
  Gets a specific plan by ID.
  """
  def get_plan!(plan_id) do
    case Map.get(@plans, plan_id) do
      nil -> raise ArgumentError, "Unknown plan: #{plan_id}"
      plan -> plan
    end
  end

  @doc """
  Gets usage summary with credit-focused metrics.

  Returns current balance, recent transactions, and usage statistics.
  """
  def get_usage_summary(workspace_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 10)

    with {:ok, current_balance} <- get_balance(workspace_id),
         {:ok, transactions} <-
           CreditLedgerRepository.get_transactions(workspace_id, limit: limit) do
      # Calculate recent usage stats
      recent_consumption =
        transactions
        |> Enum.filter(&(&1.transaction_type == "debit"))
        |> Enum.reduce(Decimal.new(0), &Decimal.add(&2, &1.amount))

      recent_purchases =
        transactions
        |> Enum.filter(&(&1.transaction_type == "credit"))
        |> Enum.reduce(Decimal.new(0), &Decimal.add(&2, &1.amount))

      {:ok,
       %{
         current_balance: current_balance,
         recent_consumption: recent_consumption,
         recent_purchases: recent_purchases,
         recent_transactions: transactions,
         transaction_count: length(transactions)
       }}
    end
  end

  @doc """
  Checks if workspace has sufficient credits for an operation.

  Returns quota-compatible response format.
  """
  def check_quota(workspace_id, _event_type, required_amount \\ 1) do
    with {:ok, balance} <- get_balance(workspace_id) do
      required = Decimal.new(required_amount)

      if Decimal.compare(balance, required) != :lt do
        {:ok, :within_quota,
         %{
           current_balance: balance,
           required: required,
           remaining: Decimal.sub(balance, required)
         }}
      else
        {:error, :quota_exceeded,
         %{
           current_balance: balance,
           required: required,
           shortfall: Decimal.sub(required, balance)
         }}
      end
    end
  end

  # Private helpers

  defp get_environment_aware_credits(plan_id_atom, default_credits) do
    # Map atom plan IDs to string package IDs for ProductMapping
    package_id =
      case plan_id_atom do
        :basic -> "starter"
        :standard -> "pro"
        :starter -> "starter"
        :pro -> "pro"
        _ -> Atom.to_string(plan_id_atom)
      end

    # Use ProductMapping to get environment-aware credits
    alias Sparkline.Billing.Providers.Dodo.ProductMapping

    case ProductMapping.get_credits(package_id) do
      nil ->
        # Fall back to default credits if not found
        Logger.warning(
          "No environment-aware credits found for package: #{package_id}, using default: #{default_credits}"
        )

        Decimal.new(default_credits)

      credits when is_integer(credits) ->
        Logger.info("Using environment-aware credits for #{package_id}: #{credits}")
        Decimal.new(credits)
    end
  end

  defp log_credit_event(workspace_id, event_type, metadata) do
    # Create audit log entry using existing Billing audit system
    case Repo.get(Workspace, workspace_id) do
      nil ->
        Logger.warning("Could not log credit event - workspace not found",
          workspace_id: workspace_id
        )

      workspace ->
        Billing.create_audit_log(workspace, "credit.#{event_type}", metadata)
    end
  end
end

defmodule Sparkline.Billing.InsufficientCreditsException do
  @moduledoc """
  Exception raised when workspace has insufficient credits for an operation.
  """
  defexception [:message, :workspace_id, :required]

  def exception(opts) do
    workspace_id = Keyword.fetch!(opts, :workspace_id)
    required = Keyword.fetch!(opts, :required)
    message = Keyword.get(opts, :message, "Insufficient credits")

    %__MODULE__{
      message: "#{message} (workspace: #{workspace_id}, required: #{required})",
      workspace_id: workspace_id,
      required: required
    }
  end
end
