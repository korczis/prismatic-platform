defmodule PrismaticStorageRedis.Adapters.RedisAdapter do
  @moduledoc """
  Redis-based storage adapter for Prismatic Storage Core.

  ## Implementation Status

  **FULLY IMPLEMENTED:**
  - Basic storage operations: get/put/delete/exists
  - Simple querying with pattern matching
  - Basic streaming capabilities
  - Simplified transaction wrapper

  **PARTIALLY IMPLEMENTED:**
  - Batch operations (basic support only)

  **NOT IMPLEMENTED:**
  - Canonical storage operations (get_canonical, put_canonical, etc.)
  - Advanced querying (relationships, semantic search)
  - Version management and migration
  - Cache optimization and integrity validation
  - Performance metrics (returns dummy data)
  - Transaction rollback

  Use this adapter for basic Redis key-value operations.
  For advanced features, use ETS or Ecto adapters.
  """

  @behaviour PrismaticStorageCore.Traits.Storable
  @behaviour PrismaticStorageCore.Traits.Queryable
  @behaviour PrismaticStorageCore.Traits.Streamable

  require Logger

  defstruct conn: nil, namespace: "prismatic"

  @type t :: %__MODULE__{
          conn: GenServer.server(),
          namespace: String.t()
        }

  @doc """
  Initializes a new RedisAdapter with the given options.
  """
  @spec new(term()) :: t()
  def new(opts) do
    %__MODULE__{
      conn: Keyword.fetch!(opts, :conn),
      namespace: Keyword.get(opts, :namespace, "prismatic")
    }
  end

<<<<<<< HEAD
  # Basic batch operations (kept for partial Storable support)
=======
  # CanonicalStorable trait
  @impl true
  @spec batch_operate(term(), term()) :: term()
>>>>>>> gh/claude/add-typespec-every-017U7fUbbPXA4LRT2pqKEDnP
  def batch_operate(adapter, %{operations: ops}) do
    Enum.map(ops, fn op ->
      case op[:action] do
        :insert -> put(adapter, nil, op[:key], op[:value])
        :update -> update(adapter, op[:key], op[:value])
        :delete -> delete(adapter, nil, op[:key])
        _ -> {:error, :unsupported_operation}
      end
    end)
  end

  # Performance metrics (basic implementation for monitoring)
  def performance_metrics(_adapter), do: %{latency: 0, throughput: 0, error_rate: 0}

  # Storable trait
  @impl true
  @spec put(term(), term(), term(), term(), term()) :: term()
  def put(%__MODULE__{conn: conn, namespace: ns}, _ns_param, key, value) do
    k = redis_key(ns, key)
    "OK" = Redix.command!(conn, ["SET", k, Jason.encode!(value)])
    {:ok, value}
  end

  @impl true
  @spec get(term(), term(), term(), term()) :: term()
  def get(%__MODULE__{conn: conn, namespace: ns}, _ns_param, key) do
    k = redis_key(ns, key)

    case Redix.command!(conn, ["GET", k]) do
      nil -> {:error, :not_found}
      json -> {:ok, Jason.decode!(json)}
    end
  end

  @impl true
  @spec delete(term(), term(), term(), term()) :: term()
  def delete(%__MODULE__{conn: conn, namespace: ns}, _ns_param, key) do
    k = redis_key(ns, key)

    case Redix.command!(conn, ["DEL", k]) do
      1 -> :ok
      _ -> {:error, :not_found}
    end
  end

  @impl true
  def exists?(%__MODULE__{conn: conn, namespace: ns}, _ns_param, key) do
    k = redis_key(ns, key)
    Redix.command!(conn, ["EXISTS", k]) == 1
  end

  # Queryable trait
  @impl true
  @spec query(term(), term(), term()) :: term()
  def query(%__MODULE__{conn: conn, namespace: ns}, %{pattern: pattern}) do
    keys = Redix.command!(conn, ["KEYS", "#{ns}:#{pattern}"])

    results =
      Enum.map(keys, fn k ->
        {:ok, json} = Redix.command!(conn, ["GET", k])
        Jason.decode!(json)
      end)

    {:ok, results}
  end

  @impl true
  @spec count(term(), term()) :: term()
  def count(adapter, query_spec) do
    {:ok, results} = query(adapter, query_spec)
    {:ok, length(results)}
  end

  # Implement aggregation for Redis using client-side processing
  # Since Redis is a key-value store, aggregation is performed on the client side
  def aggregate(adapter, query_spec, aggregation) do
    try do
      # First, query the data using the existing query function
      case query(adapter, query_spec) do
        {:ok, results} when is_list(results) ->
          perform_client_side_aggregation(results, aggregation)

        {:ok, empty} when empty == [] or empty == %{} ->
          {:ok, %{type: :single, result: 0}}

        _other ->
          {:error, :invalid_query_result}
      end
    rescue
      e ->
        Logger.error("[RedisAdapter] Error in aggregate/3: #{inspect(e)}")
        {:error, :aggregation_failed}
    end
  end

  # Helper function to perform client-side aggregation on query results
  defp perform_client_side_aggregation(results, aggregation) do
    try do
      case aggregation do
        %{function: :count, field: field} ->
          count =
            Enum.count(results, fn item ->
              get_field_value(item, field) != nil
            end)

          {:ok, %{type: :single, result: count}}

        %{function: :count} ->
          count = Enum.count(results)
          {:ok, %{type: :single, result: count}}

        %{function: :sum, field: field} ->
          sum =
            Enum.reduce(results, 0, fn item, acc ->
              value = get_field_value(item, field)

              if is_number(value) do
                acc + value
              else
                acc
              end
            end)

          {:ok, %{type: :single, result: sum}}

        %{function: :avg, field: field} ->
          values =
            Enum.map(results, &get_field_value(&1, field))
            |> Enum.filter(&is_number/1)

          if length(values) > 0 do
            avg = Enum.sum(values) / length(values)
            {:ok, %{type: :single, result: avg}}
          else
            {:ok, %{type: :single, result: 0}}
          end

        %{function: :min, field: field} ->
          values =
            Enum.map(results, &get_field_value(&1, field))
            |> Enum.filter(&is_number/1)

          if length(values) > 0 do
            min_value = Enum.min(values)
            {:ok, %{type: :single, result: min_value}}
          else
            {:ok, %{type: :single, result: nil}}
          end

        %{function: :max, field: field} ->
          values =
            Enum.map(results, &get_field_value(&1, field))
            |> Enum.filter(&is_number/1)

          if length(values) > 0 do
            max_value = Enum.max(values)
            {:ok, %{type: :single, result: max_value}}
          else
            {:ok, %{type: :single, result: nil}}
          end

        %{function: :group_by, field: field, aggregate: inner_agg} ->
          grouped =
            Enum.group_by(results, fn item ->
              get_field_value(item, field)
            end)

          group_results =
            Map.new(grouped, fn {group_key, group_items} ->
              result =
                case inner_agg do
                  %{function: :count} ->
                    length(group_items)

                  %{function: :sum, field: agg_field} ->
                    Enum.reduce(group_items, 0, fn item, acc ->
                      value = get_field_value(item, agg_field)
                      if is_number(value), do: acc + value, else: acc
                    end)

                  %{function: :avg, field: agg_field} ->
                    values =
                      Enum.map(group_items, &get_field_value(&1, agg_field))
                      |> Enum.filter(&is_number/1)

                    if length(values) > 0, do: Enum.sum(values) / length(values), else: 0

                  _ ->
                    length(group_items)
                end

              {group_key, result}
            end)

          {:ok, %{type: :grouped, results: group_results}}

        _ ->
          # Default to count
          count = Enum.count(results)
          {:ok, %{type: :single, result: count}}
      end
    rescue
      e ->
        Logger.warning("[RedisAdapter] Error performing aggregation: #{inspect(e)}")
        {:error, :aggregation_error}
    end
  end

  # Helper function to extract field values from different data structures
  defp get_field_value(item, field) when is_map(item) do
    Map.get(item, field) || Map.get(item, to_string(field))
  end

  defp get_field_value(item, field) when is_binary(item) do
    # Try to decode JSON if it's a string
    try do
      case Jason.decode(item) do
        {:ok, decoded} when is_map(decoded) -> get_field_value(decoded, field)
        _ -> nil
      end
    rescue
      _ -> nil
    end
  end

  defp get_field_value(_item, _field), do: nil

  # Streamable trait
  @impl true
  @spec stream(term(), term()) :: term()
  def stream(adapter, query_spec) do
    {:ok, results} = query(adapter, query_spec)
    Stream.map(results, & &1)
  end

<<<<<<< HEAD
  # Basic transaction support (simplified implementation)
=======
  # Transactional trait
  @impl true
  @spec transaction(term(), term(), term()) :: term()
>>>>>>> gh/claude/add-typespec-every-017U7fUbbPXA4LRT2pqKEDnP
  def transaction(_adapter, fun, _opts \\ []) do
    fun.()
  end

<<<<<<< HEAD
=======
  @spec rollback(term(), term()) :: term()
  def rollback(_adapter, _reason) do
    {:error, :not_implemented}
  end

>>>>>>> gh/claude/add-typespec-every-017U7fUbbPXA4LRT2pqKEDnP
  # Add missing update/3 for batch_operate
  @spec update(term(), term(), term()) :: term()
  def update(adapter, key, value) do
    put(adapter, nil, key, value)
  end

  defp redis_key(ns, key), do: "#{ns}:#{key}"
end
