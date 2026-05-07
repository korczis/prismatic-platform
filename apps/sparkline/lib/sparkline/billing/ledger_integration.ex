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

  alias Sparkline.Billing
  alias Sparkline.Billing.CreditLedgerRepository
  alias Sparkline.Repo
  alias Sparkline.Workspace.Workspace

  require Logger

  # REMOVED: No hardcoded plans - all must come from database
  # Plans are loaded dynamically from ProductMapping

  @doc """
  Gets the current credit balance for a workspace.

  Uses the CreditLedgerRepository for accurate balance calculation.
  """
  def get_balance(workspace_id) when is_binary(workspace_id) do
    CreditLedgerRepository.get_balance(workspace_id)
  end

  @doc """
  Adds credits to a workspace balance.

  Used by mix tasks and admin operations for manual credit additions.

  ## Parameters

  - `workspace_id` - The workspace UUID
  - `amount` - Number of credits to add
  - `metadata` - Map with description, reason, and other context

  ## Returns

  - `{:ok, new_balance}` on success
  - `{:error, reason}` on failure
  """
  @spec add_credits(String.t(), integer(), map()) :: {:ok, Decimal.t()} | {:error, term()}
  def add_credits(workspace_id, amount, metadata \\ %{})
      when is_binary(workspace_id) and is_integer(amount) do
    description = Map.get(metadata, :description, "Manual credit addition")
    reason = Map.get(metadata, :reason, "manual_addition")

    opts = %{
      reference_type: reason,
      idempotency_key: "manual_add_#{workspace_id}_#{System.system_time(:microsecond)}",
      metadata: metadata
    }

    case CreditLedgerRepository.add_credit(workspace_id, Decimal.new(amount), description, opts) do
      {:ok, _entry} ->
        get_balance(workspace_id)

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e ->
      Logger.error("[LedgerIntegration] Failed to add credits: #{inspect(e)}")
      {:error, {:add_credits_failed, Exception.message(e)}}
  end

  @doc """
  Atomically consumes credits for an analysis operation.

  This is the primary function used by analysis endpoints to enforce
  credit-based billing. Throws exception on insufficient credits.

  ## Examples

      iex> consume_credits!("ws_123", "req_456")
      :ok

      iex> consume_credits!("ws_no_credits", "req_789")
      ** (Sparkline.Billing.InsufficientCreditsError) Not enough credits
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

        raise Sparkline.Billing.InsufficientCreditsError,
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
    # Convert string plan_id to atom if needed - validate against known plans
    plan_id_atom =
      cond do
        is_atom(plan_id) ->
          plan_id

        is_binary(plan_id) ->
          try do
            String.to_existing_atom(plan_id)
          rescue
            _e in ArgumentError ->
              reraise ArgumentError, "Unknown plan_id: #{inspect(plan_id)}", __STACKTRACE__
          end

        true ->
          raise ArgumentError, "Invalid plan_id type: #{inspect(plan_id)}"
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
  Refunds credits back to a workspace account.

  This function is specifically designed for post-charge failure refunds
  and uses a unique idempotency key to ensure refunds are not duplicated.

  ## Parameters

    * `workspace_id` - The workspace to refund credits to
    * `idempotency_key` - Unique key for this refund (e.g., "refund_<request_id>")
    * `amount` - Number of credits to refund
    * `opts` - Additional options:
      * `:reason` - Reason for the refund (required)
      * `:original_request_id` - Original request that was charged

  ## Examples

      iex> refund_credits("ws_123", "refund_req_456", 1,
      ...>   reason: "Analysis failed", original_request_id: "req_456")
      {:ok, %{credits_refunded: 1, new_balance: 5}}
  """
  def refund_credits(workspace_id, idempotency_key, amount, opts) do
    reason = Keyword.fetch!(opts, :reason)
    original_request_id = Keyword.get(opts, :original_request_id)

    description = "Credit refund - #{reason}"
    refund_amount = Decimal.new(amount)

    # Use add_credit for refunds to increase the balance
    case CreditLedgerRepository.add_credit(
           workspace_id,
           refund_amount,
           description,
           %{
             reference_type: "refund",
             reference_id: original_request_id || idempotency_key,
             metadata: %{
               reason: reason,
               refunded_at: DateTime.utc_now(),
               original_request_id: original_request_id,
               refund_type: "post_charge_failure"
             },
             idempotency_key: idempotency_key
           }
         ) do
      {:ok, new_balance} ->
        log_credit_event(workspace_id, :refund, %{
          credits_refunded: refund_amount,
          new_balance: new_balance,
          original_request_id: original_request_id,
          reason: reason
        })

        {:ok, %{credits_refunded: refund_amount, new_balance: new_balance}}

      {:error, reason} = error ->
        Logger.error("Credit refund failed",
          workspace_id: workspace_id,
          idempotency_key: idempotency_key,
          original_request_id: original_request_id,
          reason: inspect(reason)
        )

        error
    end
  end

  @doc """
  Processes a refund by adding credits back to the workspace.

  Legacy function for payment refunds. For post-charge failure refunds,
  use `refund_credits/4` instead.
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
  All plans are loaded from the database through ProductMapping.
  """
  def get_plans do
    alias Sparkline.Billing.Providers.Dodo.ProductMapping

    # Map package IDs to plan format for backward compatibility
    starter_details = ProductMapping.get_package_details("starter")
    pro_details = ProductMapping.get_package_details("pro")

    plans = %{}

    # Build plans map only for packages that exist in database
    plans =
      case starter_details do
        {:ok, details} ->
          plans
          |> Map.put(:starter, %{
            name: details.name,
            price_cents: Decimal.to_integer(Decimal.mult(details.price, 100)),
            credits: details.credits,
            description: "Perfect for getting started with content analysis"
          })
          |> Map.put(:basic, %{
            name: "Basic Plan",
            price_cents: Decimal.to_integer(Decimal.mult(details.price, 100)),
            credits: details.credits,
            description: "Perfect for getting started with content analysis"
          })

        {:error, _} ->
          plans
      end

    case pro_details do
      {:ok, details} ->
        plans
        |> Map.put(:pro, %{
          name: details.name,
          price_cents: Decimal.to_integer(Decimal.mult(details.price, 100)),
          credits: details.credits,
          description: "Ideal for regular content creators and marketers"
        })
        |> Map.put(:standard, %{
          name: "Standard Plan",
          price_cents: Decimal.to_integer(Decimal.mult(details.price, 100)),
          credits: details.credits,
          description: "Ideal for regular content creators and marketers"
        })

      {:error, _} ->
        plans
    end
  end

  @doc """
  Gets a specific plan by ID.
  All plan data comes from the database - no fallbacks.
  """
  def get_plan!(plan_id) do
    alias Sparkline.Billing.Providers.Dodo.ProductMapping

    # Convert plan_id to package_id if needed
    package_id =
      case plan_id do
        :basic -> "starter"
        :standard -> "pro"
        :starter -> "starter"
        :pro -> "pro"
        atom when is_atom(atom) -> Atom.to_string(atom)
        binary when is_binary(binary) -> binary
      end

    case ProductMapping.get_package_details(package_id) do
      {:ok, details} ->
        %{
          name: details.name,
          price_cents: Decimal.to_integer(Decimal.mult(details.price, 100)),
          credits: details.credits,
          description: get_plan_description(package_id)
        }

      {:error, reason} ->
        raise ArgumentError, "Failed to get plan #{plan_id}: #{inspect(reason)}"
    end
  end

  defp get_plan_description("starter"), do: "Perfect for getting started with content analysis"
  defp get_plan_description("pro"), do: "Ideal for regular content creators and marketers"
  defp get_plan_description(_), do: "Credit package for content analysis"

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
         transaction_count: Enum.count(transactions)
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

  defp get_environment_aware_credits(plan_id_atom, _default_credits) do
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
      {:ok, credits} ->
        Logger.info("Using environment-aware credits for #{package_id}: #{credits}")
        Decimal.new(credits)

      {:error, reason} ->
        # NO FALLBACK - fail explicitly
        raise "Failed to get credits for package #{package_id}: #{inspect(reason)}"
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

defmodule Sparkline.Billing.InsufficientCreditsError do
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
