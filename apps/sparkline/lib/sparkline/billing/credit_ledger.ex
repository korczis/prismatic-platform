defmodule Sparkline.Billing.CreditLedger do
  @moduledoc """
  Behavior for credit-based billing operations.

  This behavior defines the contract for managing credits in a prepaid or
  credit-based billing system. Credits can be added, deducted, and tracked
  for audit purposes.

  ## Implementation Example

      defmodule MyApp.CreditLedgerImpl do
        @behaviour Sparkline.Billing.CreditLedger

        @impl true
        def get_balance(workspace_id) do
          # Fetch current credit balance
          {:ok, 1000}
        end

        @impl true
        def add_credits(workspace_id, amount, metadata) do
          # Add credits to workspace
          {:ok, %{new_balance: 1500, transaction_id: "txn_123"}}
        end

        @impl true
        def deduct_credits(workspace_id, amount, metadata) do
          # Deduct credits from workspace
          {:ok, %{new_balance: 950, transaction_id: "txn_124"}}
        end

        @impl true
        def get_transactions(workspace_id, opts) do
          # Fetch transaction history
          {:ok, [%{id: "txn_123", amount: 500, type: :credit}]}
        end

        @impl true
        def reserve_credits(workspace_id, amount, reservation_id) do
          # Reserve credits for pending operation
          {:ok, %{reservation_id: reservation_id, expires_at: DateTime.utc_now()}}
        end

        @impl true
        def confirm_reservation(reservation_id) do
          # Confirm and finalize reserved credits
          {:ok, %{transaction_id: "txn_125"}}
        end

        @impl true
        def cancel_reservation(reservation_id) do
          # Cancel reservation and release credits
          :ok
        end
      end
  """

  @type workspace_id :: String.t()
  @type amount :: integer()
  @type transaction_id :: String.t()
  @type reservation_id :: String.t()
  @type metadata :: map()
  @type error_reason :: atom() | String.t()

  @type transaction :: %{
          id: transaction_id(),
          workspace_id: workspace_id(),
          amount: amount(),
          type: :credit | :debit,
          metadata: metadata(),
          created_at: DateTime.t()
        }

  @type balance_response :: %{
          balance: amount(),
          reserved: amount(),
          available: amount()
        }

  @doc """
  Gets the current credit balance for a workspace.

  ## Returns

  - `{:ok, balance}` - Current credit balance
  - `{:error, reason}` - Failed to retrieve balance
  """
  @callback get_balance(workspace_id()) :: {:ok, amount()} | {:error, error_reason()}

  @doc """
  Adds credits to a workspace account.

  ## Parameters

  - `workspace_id` - The workspace to add credits to
  - `amount` - Number of credits to add (must be positive)
  - `metadata` - Additional information about the transaction

  ## Returns

  - `{:ok, %{new_balance: integer, transaction_id: string}}` - Success
  - `{:error, reason}` - Failed to add credits
  """
  @callback add_credits(workspace_id(), amount(), metadata()) ::
              {:ok, %{new_balance: amount(), transaction_id: transaction_id()}}
              | {:error, error_reason()}

  @doc """
  Deducts credits from a workspace account.

  ## Parameters

  - `workspace_id` - The workspace to deduct credits from
  - `amount` - Number of credits to deduct (must be positive)
  - `metadata` - Additional information about the transaction

  ## Returns

  - `{:ok, %{new_balance: integer, transaction_id: string}}` - Success
  - `{:error, :insufficient_credits}` - Not enough credits
  - `{:error, reason}` - Other failure
  """
  @callback deduct_credits(workspace_id(), amount(), metadata()) ::
              {:ok, %{new_balance: amount(), transaction_id: transaction_id()}}
              | {:error, error_reason()}

  @doc """
  Gets transaction history for a workspace.

  ## Options

  - `:limit` - Maximum number of transactions to return
  - `:offset` - Number of transactions to skip
  - `:from` - Start date for transaction history
  - `:to` - End date for transaction history

  ## Returns

  - `{:ok, [transaction]}` - List of transactions
  - `{:error, reason}` - Failed to retrieve transactions
  """
  @callback get_transactions(workspace_id(), keyword()) ::
              {:ok, list(transaction())} | {:error, error_reason()}

  @doc """
  Reserves credits for a pending operation.

  Reserved credits are held but not yet deducted, useful for operations
  that may fail or be cancelled.

  ## Returns

  - `{:ok, %{reservation_id: string, expires_at: DateTime}}` - Reservation created
  - `{:error, :insufficient_credits}` - Not enough available credits
  - `{:error, reason}` - Other failure
  """
  @callback reserve_credits(workspace_id(), amount(), reservation_id()) ::
              {:ok, %{reservation_id: reservation_id(), expires_at: DateTime.t()}}
              | {:error, error_reason()}

  @doc """
  Confirms a credit reservation, finalizing the deduction.

  ## Returns

  - `{:ok, %{transaction_id: string}}` - Reservation confirmed
  - `{:error, :reservation_not_found}` - Invalid reservation ID
  - `{:error, :reservation_expired}` - Reservation has expired
  - `{:error, reason}` - Other failure
  """
  @callback confirm_reservation(reservation_id()) ::
              {:ok, %{transaction_id: transaction_id()}} | {:error, error_reason()}

  @doc """
  Cancels a credit reservation, releasing the held credits.

  ## Returns

  - `:ok` - Reservation cancelled
  - `{:error, reason}` - Failed to cancel
  """
  @callback cancel_reservation(reservation_id()) :: :ok | {:error, error_reason()}
end
