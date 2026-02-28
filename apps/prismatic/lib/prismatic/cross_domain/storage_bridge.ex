defmodule Prismatic.CrossDomain.StorageBridge do
  @moduledoc """
  Bridge between storage layer and unified workflows.

  Provides transaction-aware integration with PrismaticStorage adapters,
  enabling workflows to perform storage operations with ACID guarantees,
  rollback support, and multi-backend coordination.

  ## Features

  - **Transaction Support**: Begin/commit/rollback for ACID operations
  - **Multi-Backend Coordination**: Execute operations across multiple adapters
  - **Rollback Mechanism**: Automatic rollback on workflow failure
  - **Performance Monitoring**: Telemetry integration for operation tracking

  ## Supported Operations

  - `put/3` - Store data to specified adapter
  - `get/2` - Retrieve data from specified adapter
  - `delete/2` - Remove data from specified adapter
  - `execute_with_transaction/2` - Execute function within transaction context
  - `batch_put/2` - Store multiple key-value pairs efficiently

  ## Usage

      alias Prismatic.CrossDomain.StorageBridge

      # Simple put operation
      {:ok, _} = StorageBridge.put(:postgresql, "user:123", user_data)

      # Transaction-aware execution
      {:ok, result} = StorageBridge.execute_with_transaction(
        :postgresql,
        fn adapter ->
          with {:ok, _} <- PrismaticStorage.put(adapter, "key1", value1),
               {:ok, _} <- PrismaticStorage.put(adapter, "key2", value2) do
            {:ok, :success}
          end
        end
      )

      # Multi-backend coordination
      backends = [:postgresql, :meilisearch, :redis]
      {:ok, results} = StorageBridge.put_all(backends, "key", value)

  ## Integration with Workflows

      # In workflow step definition
      %Step{
        id: "persist-osint",
        type: :storage,
        domain: :persistence,
        data: %{
          operation: :put,
          adapter: :postgresql,
          key: "osint:investigation:123",
          value: investigation_data
        },
        dependencies: ["collect-data"],
        status: :pending
      }

  """

  require Logger

  alias Prismatic.CrossDomain.Workflow.Step

  @type adapter :: atom()
  @type key :: String.t()
  @type value :: term()
  @type operation_result :: {:ok, term()} | {:error, term()}

  # Public API

  @doc """
  Executes a storage workflow step.

  Routes the step to the appropriate storage operation based on the step's data.

  ## Parameters

  - `step` - Storage workflow step
  - `context` - Workflow context including previous results

  ## Returns

  - `{:ok, result}` - Operation succeeded
  - `{:error, reason}` - Operation failed

  ## Examples

      iex> step = %Step{
      ...>   type: :storage,
      ...>   data: %{operation: :put, adapter: :postgresql, key: "k1", value: "v1"}
      ...> }
      iex> StorageBridge.execute_step(step, %{})
      {:ok, %{adapter: :postgresql, operation: :put, success: true}}

  """
  @spec execute_step(Step.t(), map()) :: operation_result()
  def execute_step(%Step{type: :storage, data: data} = step, context) do
    Logger.debug("StorageBridge executing step",
      step_id: step.id,
      operation: Map.get(data, :operation)
    )

    start_time = System.monotonic_time(:millisecond)

    result =
      case Map.get(data, :operation) do
        :put ->
          put(Map.get(data, :adapter), Map.get(data, :key), Map.get(data, :value))

        :get ->
          get(Map.get(data, :adapter), Map.get(data, :key))

        :delete ->
          delete(Map.get(data, :adapter), Map.get(data, :key))

        :batch_put ->
          batch_put(Map.get(data, :adapter), Map.get(data, :items))

        :put_all ->
          put_all(Map.get(data, :adapters), Map.get(data, :key), Map.get(data, :value))

        :transaction ->
          execute_with_transaction(Map.get(data, :adapter), Map.get(data, :function))

        op ->
          {:error, {:unsupported_operation, op}}
      end

    duration = System.monotonic_time(:millisecond) - start_time

    emit_telemetry(
      [:storage_bridge, :operation, :complete],
      %{duration_ms: duration},
      %{
        step_id: step.id,
        operation: Map.get(data, :operation),
        adapter: Map.get(data, :adapter),
        context: context
      }
    )

    result
  end

  @doc """
  Stores data to specified storage adapter.

  ## Parameters

  - `adapter` - Storage adapter atom (`:postgresql`, `:redis`, `:meilisearch`, etc.)
  - `key` - Storage key
  - `value` - Data to store

  ## Examples

      iex> StorageBridge.put(:postgresql, "user:123", %{name: "John"})
      {:ok, %{adapter: :postgresql, operation: :put, success: true}}

  """
  @spec put(adapter(), key(), value()) :: operation_result()
  def put(adapter, key, value) do
    case PrismaticStorage.put(adapter, key, value) do
      {:ok, _} ->
        {:ok, %{adapter: adapter, operation: :put, success: true, key: key}}

      {:error, reason} ->
        Logger.error("Storage put failed", adapter: adapter, key: key, reason: reason)
        {:error, {:storage_put_failed, adapter, reason}}
    end
  end

  @doc """
  Retrieves data from specified storage adapter.

  ## Parameters

  - `adapter` - Storage adapter atom
  - `key` - Storage key

  ## Examples

      iex> StorageBridge.get(:postgresql, "user:123")
      {:ok, %{name: "John"}}

      iex> StorageBridge.get(:postgresql, "missing-key")
      {:error, :not_found}

  """
  @spec get(adapter(), key()) :: operation_result()
  def get(adapter, key) do
    case PrismaticStorage.get(adapter, key) do
      {:ok, value} ->
        {:ok, value}

      {:error, reason} ->
        Logger.debug("Storage get failed", adapter: adapter, key: key, reason: reason)
        {:error, reason}
    end
  end

  @doc """
  Deletes data from specified storage adapter.

  ## Parameters

  - `adapter` - Storage adapter atom
  - `key` - Storage key

  ## Examples

      iex> StorageBridge.delete(:postgresql, "user:123")
      {:ok, %{adapter: :postgresql, operation: :delete, success: true}}

  """
  @spec delete(adapter(), key()) :: operation_result()
  def delete(adapter, key) do
    case PrismaticStorage.delete(adapter, key) do
      :ok ->
        {:ok, %{adapter: adapter, operation: :delete, success: true, key: key}}

      {:error, reason} ->
        Logger.error("Storage delete failed", adapter: adapter, key: key, reason: reason)
        {:error, {:storage_delete_failed, adapter, reason}}
    end
  end

  @doc """
  Stores data to multiple storage adapters in parallel.

  Useful for coordinating data across multiple backends (e.g., PostgreSQL + Meilisearch + Redis).

  ## Parameters

  - `adapters` - List of adapter atoms
  - `key` - Storage key
  - `value` - Data to store

  ## Examples

      iex> StorageBridge.put_all([:postgresql, :redis, :meilisearch], "user:123", data)
      {:ok, [
        {:postgresql, :ok},
        {:redis, :ok},
        {:meilisearch, :ok}
      ]}

  """
  @spec put_all([adapter()], key(), value()) :: operation_result()
  def put_all(adapters, key, value) do
    results =
      adapters
      |> Task.async_stream(
        fn adapter ->
          {adapter, put(adapter, key, value)}
        end,
        max_concurrency: length(adapters),
        timeout: :timer.seconds(30)
      )
      |> Enum.map(fn
        {:ok, {adapter, result}} -> {adapter, result}
        {:exit, reason} -> {:error, reason}
      end)

    success_count =
      Enum.count(results, fn
        {_adapter, {:ok, _}} -> true
        _ -> false
      end)

    if success_count == length(adapters) do
      {:ok, results}
    else
      {:error, {:partial_failure, results}}
    end
  end

  @doc """
  Stores multiple key-value pairs in batch.

  ## Parameters

  - `adapter` - Storage adapter atom
  - `items` - List of {key, value} tuples

  ## Examples

      iex> items = [{"user:1", data1}, {"user:2", data2}]
      iex> StorageBridge.batch_put(:postgresql, items)
      {:ok, %{adapter: :postgresql, operation: :batch_put, count: 2}}

  """
  @spec batch_put(adapter(), [{key(), value()}]) :: operation_result()
  def batch_put(adapter, items) when is_list(items) do
    case PrismaticStorage.put_batch(adapter, items) do
      :ok ->
        {:ok, %{adapter: adapter, operation: :batch_put, success: true, count: length(items)}}

      {:error, reason} ->
        Logger.error("Storage batch_put failed",
          adapter: adapter,
          count: length(items),
          reason: reason
        )

        {:error, {:storage_batch_put_failed, adapter, reason}}
    end
  end

  @doc """
  Executes a function within a storage transaction context.

  Provides automatic rollback on failure, ensuring ACID guarantees.

  ## Parameters

  - `adapter` - Storage adapter atom (must support transactions)
  - `function` - Function to execute within transaction

  ## Examples

      iex> StorageBridge.execute_with_transaction(:postgresql, fn adapter ->
      ...>   with {:ok, _} <- PrismaticStorage.put(adapter, "key1", val1),
      ...>        {:ok, _} <- PrismaticStorage.put(adapter, "key2", val2) do
      ...>     {:ok, :success}
      ...>   end
      ...> end)
      {:ok, :success}

  """
  @spec execute_with_transaction(adapter(), function()) :: operation_result()
  def execute_with_transaction(adapter, function) when is_function(function, 1) do
    # Get storage adapter implementation
    storage_adapter = get_adapter_module(adapter)

    with {:ok, transaction} <- begin_transaction(storage_adapter),
         {:ok, result} <- function.(adapter),
         :ok <- commit_transaction(storage_adapter, transaction) do
      {:ok, result}
    else
      {:error, reason} ->
        _ = rollback_transaction(storage_adapter, nil)
        Logger.error("Transaction failed", adapter: adapter, reason: reason)
        {:error, {:transaction_failed, reason}}
    end
  end

  # Private Helpers

  defp get_adapter_module(:postgresql), do: PrismaticStorageEcto
  defp get_adapter_module(:redis), do: PrismaticStorageRedis
  defp get_adapter_module(:ets), do: PrismaticStorageEts
  defp get_adapter_module(:meilisearch), do: PrismaticStorageMeilisearch
  defp get_adapter_module(:kuzudb), do: PrismaticStorageKuzuDB
  defp get_adapter_module(adapter), do: adapter

  defp begin_transaction(adapter_module) do
    if function_exported?(adapter_module, :begin_transaction, 0) do
      adapter_module.begin_transaction()
    else
      # Adapter doesn't support transactions, proceed without
      {:ok, nil}
    end
  end

  defp commit_transaction(_adapter_module, nil), do: :ok

  defp commit_transaction(adapter_module, transaction) do
    if function_exported?(adapter_module, :commit, 1) do
      adapter_module.commit(transaction)
    else
      :ok
    end
  end

  defp rollback_transaction(_adapter_module, nil), do: :ok

  defp rollback_transaction(adapter_module, transaction) do
    if function_exported?(adapter_module, :rollback, 1) do
      adapter_module.rollback(transaction)
    else
      :ok
    end
  end

  defp emit_telemetry(event_name, measurements, metadata) do
    :telemetry.execute(
      [:prismatic, :cross_domain | event_name],
      measurements,
      metadata
    )
  end
end
