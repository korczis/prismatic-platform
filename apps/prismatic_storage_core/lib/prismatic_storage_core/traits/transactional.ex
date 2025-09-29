defmodule PrismaticStorageCore.Traits.Transactional do
  @moduledoc """
  Transaction support trait for ACID operations.

  This trait provides transaction capabilities for operations that need
  atomic, consistent, isolated, and durable execution. It supports both
  automatic transaction management (using the `transaction/3` callback)
  and manual transaction control.

  ## Examples

      defmodule MyAdapter do
        @behaviour PrismaticStorageCore.Traits.Transactional

        def transaction(adapter, fun, _opts \\\\ []) do
          case start_transaction(adapter, opts) do
            {:ok, tx} ->
              try do
                result = fun.(tx)
                commit_transaction(tx)
                {:ok, result}
              rescue
                error ->
                  rollback_transaction(tx)
                  {:error, error}
              end
            error -> error
          end
        end
      end

  ## Doctests

      iex> defmodule TestTransactionalAdapter do
      ...>   @behaviour PrismaticStorageCore.Traits.Transactional
      ...>   defstruct [:data, :transaction_state]
      ...>
      ...>   def new, do: %__MODULE__{data: %{}, transaction_state: :none}
      ...>
      ...>   def transaction(%__MODULE__{} = adapter, fun, _opts \\\\ []) do
      ...>     tx_adapter = %{adapter | transaction_state: :active}
      ...>     try do
      ...>       result = fun.(tx_adapter)
      ...>       {:ok, result}
      ...>     rescue
      ...>       error -> {:error, error}
      ...>     end
      ...>   end
      ...>
      ...>   def begin_transaction(adapter, _opts \\\\ []) do
      ...>     tx_adapter = %{adapter | transaction_state: :active}
      ...>     {:ok, tx_adapter}
      ...>   end
      ...>
      ...>   def commit_transaction(%__MODULE__{transaction_state: :active} = tx) do
      ...>     %{tx | transaction_state: :committed}
      ...>     :ok
      ...>   end
      ...>   def commit_transaction(_), do: {:error, :no_active_transaction}
      ...>
      ...>   def rollback_transaction(%__MODULE__{transaction_state: :active} = tx) do
      ...>     %{tx | transaction_state: :rolled_back}
      ...>     :ok
      ...>   end
      ...>   def rollback_transaction(_), do: {:error, :no_active_transaction}
      ...> end
      iex> adapter = TestTransactionalAdapter.new()
      iex> {:ok, result} = TestTransactionalAdapter.transaction(adapter, fn _tx -> "success" end)
      iex> result
      "success"
      iex> {:ok, tx} = TestTransactionalAdapter.begin_transaction(adapter)
      iex> tx.transaction_state
      :active
      iex> TestTransactionalAdapter.commit_transaction(tx)
      :ok

  """

  @type adapter :: term()
  @type transaction :: term()
  @type transaction_fun :: (transaction() -> term())
  @type transaction_opts :: keyword()
  @type error :: term()

  @doc """
  Executes a function within a transaction.

  The function will be called with a transaction-enabled adapter.
  If the function completes successfully, the transaction is committed.
  If an exception is raised, the transaction is rolled back.

  ## Options

  - `:isolation_level` - Transaction isolation level (:read_committed, :serializable, etc.)
  - `:timeout` - Transaction timeout in milliseconds (default: 30_000)
  - `:retry_attempts` - Number of retry attempts on conflict (default: 3)

  ## Examples

      iex> adapter = %MyAdapter{}
      iex> MyAdapter.transaction(adapter, fn tx ->
      ...>   MyAdapter.put(tx, "key1", "value1")
      ...>   MyAdapter.put(tx, "key2", "value2")
      ...>   "success"
      ...> end)
      {:ok, "success"}

      iex> MyAdapter.transaction(adapter, fn tx ->
      ...>   MyAdapter.put(tx, "key1", "value1")
      ...>   raise "something went wrong"
      ...> end)
      {:error, %RuntimeError{message: "something went wrong"}}

  """
  @callback transaction(adapter(), transaction_fun(), transaction_opts()) ::
              {:ok, term()} | {:error, error()}

  @doc """
  Starts a new transaction.

  Returns a transaction-enabled adapter that can be used for subsequent
  operations within the transaction scope.

  ## Examples

      iex> adapter = %MyAdapter{}
      iex> {:ok, tx} = MyAdapter.begin_transaction(adapter)
      iex> MyAdapter.put(tx, "key", "value")
      iex> MyAdapter.commit_transaction(tx)
      :ok

  """
  @callback begin_transaction(adapter(), transaction_opts()) ::
              {:ok, transaction()} | {:error, error()}

  @doc """
  Commits a transaction.

  Makes all changes within the transaction permanent.
  The transaction cannot be used after committing.

  ## Examples

      iex> {:ok, tx} = MyAdapter.begin_transaction(adapter)
      iex> MyAdapter.put(tx, "key", "value")
      iex> MyAdapter.commit_transaction(tx)
      :ok

  """
  @callback commit_transaction(transaction()) :: :ok | {:error, error()}

  @doc """
  Rolls back a transaction.

  Discards all changes made within the transaction.
  The transaction cannot be used after rolling back.

  ## Examples

      iex> {:ok, tx} = MyAdapter.begin_transaction(adapter)
      iex> MyAdapter.put(tx, "key", "value")
      iex> MyAdapter.rollback_transaction(tx)
      :ok

  """
  @callback rollback_transaction(transaction()) :: :ok | {:error, error()}

  @optional_callbacks begin_transaction: 2, commit_transaction: 1, rollback_transaction: 1

  @doc """
  Returns the associated types for this trait.

  ## Examples

      iex> PrismaticStorageCore.Traits.Transactional.associated_types(MyAdapter)
      %{transaction: :term, transaction_fun: :function, transaction_opts: :keyword}

  """
  @spec associated_types(module()) :: map()
  def associated_types(_adapter_module) do
    %{
      transaction: :term,
      transaction_fun: :function,
      transaction_opts: :keyword
    }
  end

  @doc """
  Returns the associated constants for this trait.

  ## Examples

      iex> PrismaticStorageCore.Traits.Transactional.associated_constants(MyAdapter)
      %{isolation_level: :read_committed, timeout: 30000, supports_nested: false}

  """
  @spec associated_constants(module()) :: map()
  def associated_constants(_adapter_module) do
    %{
      isolation_level: :read_committed,
      # 30 seconds
      timeout: 30_000,
      supports_nested: false
    }
  end
end
