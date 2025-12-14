defmodule PrismaticWeb.Kernel.BlackboardProvider do
  @moduledoc """
  Provides real data from the Prismatic Blackboard system.

  Fetches actual blackboard metrics including:
  - Message counts and statistics
  - Recent entries and activity
  - Subscription counts
  - WAL (Write-Ahead Log) information
  - Key/namespace statistics

  ## Usage

      # Get all blackboard metrics
      {:ok, metrics} = BlackboardProvider.get_blackboard_metrics()

      # Get recent entries with filtering
      {:ok, entries} = BlackboardProvider.get_recent_entries(limit: 50)

  ## Data Sources

  - `Prismatic.Kernel.Blackboard` for current state
  - ETS table statistics
  - Message bus activity logs
  """

  require Logger

  @type metrics :: %{
          message_count: non_neg_integer(),
          namespace_count: non_neg_integer(),
          recent_entries: [map()],
          memory_usage_mb: float(),
          last_activity: DateTime.t() | nil,
          stats: map(),
          timestamp: DateTime.t()
        }

  @doc """
  Gets comprehensive blackboard metrics.

  ## Examples

      iex> PrismaticWeb.Kernel.BlackboardProvider.get_blackboard_metrics()
      {:ok, %{
        message_count: 1542,
        namespace_count: 8,
        memory_usage_mb: 12.5,
        recent_entries: [...],
        stats: %{...},
        timestamp: ~U[2025-10-09 15:30:00Z]
      }}
  """
  @spec get_blackboard_metrics() :: {:ok, metrics()} | {:error, term()}
  def get_blackboard_metrics do
    table_name = :prismatic_kernel_blackboard

    # Check if the ETS table exists
    case :ets.whereis(table_name) do
      :undefined ->
        {:ok, empty_metrics()}

      _tab ->
        stats = get_table_stats(table_name)
        recent = get_recent_entries(limit: 20)

        metrics = %{
          message_count: stats.entry_count,
          namespace_count: count_namespaces(table_name),
          memory_usage_mb: stats.memory_mb,
          recent_entries: recent,
          last_activity: get_last_activity(recent),
          stats: stats,
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }

        {:ok, metrics}
    end
  rescue
    error ->
      Logger.error("Failed to collect blackboard metrics: #{inspect(error)}")
      {:error, {:collection_failed, error}}
  end

  @doc """
  Gets recent blackboard entries with optional filtering.

  ## Options

  - `limit` - Maximum number of entries to return (default: 50)
  - `namespace` - Filter by specific namespace
  - `key_pattern` - Filter keys by pattern

  ## Examples

      iex> BlackboardProvider.get_recent_entries(limit: 10)
      [
        %{namespace: :agents, key: "status", value: %{...}, timestamp: ~U[...]},
        ...
      ]
  """
  @spec get_recent_entries(keyword()) :: [map()]
  def get_recent_entries(opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)
    namespace_filter = Keyword.get(opts, :namespace)
    key_pattern = Keyword.get(opts, :key_pattern)

    table_name = :prismatic_kernel_blackboard

    case :ets.whereis(table_name) do
      :undefined ->
        []

      _tab ->
        entries =
          table_name
          |> :ets.foldl(
            fn entry, acc ->
              formatted = format_entry(entry)
              if passes_filters?(formatted, namespace_filter, key_pattern) do
                [formatted | acc]
              else
                acc
              end
            end,
            []
          )
          |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
          |> Enum.take(limit)

        entries
    end
  rescue
    error ->
      Logger.error("Failed to get recent entries: #{inspect(error)}")
      []
  end

  @doc """
  Gets blackboard statistics by namespace.

  ## Examples

      iex> BlackboardProvider.get_namespace_stats()
      %{
        agents: %{count: 45, memory_mb: 2.1},
        llm: %{count: 12, memory_mb: 0.8},
        system: %{count: 8, memory_mb: 0.3}
      }
  """
  @spec get_namespace_stats() :: map()
  def get_namespace_stats do
    table_name = :prismatic_kernel_blackboard

    case :ets.whereis(table_name) do
      :undefined ->
        %{}

      _tab ->
        table_name
        |> :ets.tab2list()
        |> Enum.reduce(%{}, fn {{namespace, _key}, value}, acc ->
          namespace_atom = normalize_namespace(namespace)
          current = Map.get(acc, namespace_atom, %{count: 0, memory_mb: 0.0})

          # Estimate memory usage (rough calculation)
          value_size = estimate_term_size(value)

          updated = %{
            count: current.count + 1,
            memory_mb: current.memory_mb + value_size / 1_048_576
          }

          Map.put(acc, namespace_atom, updated)
        end)
    end
  rescue
    error ->
      Logger.error("Failed to get namespace stats: #{inspect(error)}")
      %{}
  end

  @doc """
  Searches blackboard entries by key pattern.

  ## Examples

      iex> BlackboardProvider.search_entries("agent_*")
      [%{namespace: :agents, key: "agent_001", value: %{...}}, ...]
  """
  @spec search_entries(String.t()) :: [map()]
  def search_entries(pattern) when is_binary(pattern) do
    table_name = :prismatic_kernel_blackboard

    case :ets.whereis(table_name) do
      :undefined ->
        []

      _tab ->
        # Convert pattern to regex
        regex_pattern =
          pattern
          |> String.replace("*", ".*")
          |> String.replace("?", ".")
          |> then(&("^" <> &1 <> "$"))

        case Regex.compile(regex_pattern) do
          {:ok, regex} ->
            table_name
            |> :ets.tab2list()
            |> Enum.filter(fn {{_namespace, key}, _value} ->
              key_str = to_string(key)
              Regex.match?(regex, key_str)
            end)
            |> Enum.map(&format_entry/1)

          {:error, _} ->
            []
        end
    end
  rescue
    error ->
      Logger.error("Failed to search entries with pattern '#{pattern}': #{inspect(error)}")
      []
  end

  # Private functions

  defp empty_metrics do
    %{
      message_count: 0,
      namespace_count: 0,
      memory_usage_mb: 0.0,
      recent_entries: [],
      last_activity: nil,
      stats: %{
        entry_count: 0,
        memory_mb: 0.0,
        table_type: :set,
        table_size: 0
      },
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  defp get_table_stats(table_name) do
    info = :ets.info(table_name)

    if info do
      memory_words = Map.get(info, :memory, 0)
      memory_bytes = memory_words * :erlang.system_info(:wordsize)

      %{
        entry_count: Map.get(info, :size, 0),
        memory_mb: Float.round(memory_bytes / 1_048_576, 2),
        table_type: Map.get(info, :type, :unknown),
        table_size: Map.get(info, :size, 0),
        owner: Map.get(info, :owner, :unknown),
        protection: Map.get(info, :protection, :unknown)
      }
    else
      %{entry_count: 0, memory_mb: 0.0, table_type: :unknown, table_size: 0}
    end
  rescue
    _ ->
      %{entry_count: 0, memory_mb: 0.0, table_type: :unknown, table_size: 0}
  end

  defp count_namespaces(table_name) do
    table_name
    |> :ets.tab2list()
    |> Enum.map(fn {{namespace, _key}, _value} -> namespace end)
    |> Enum.uniq()
    |> length()
  rescue
    _ -> 0
  end

  defp format_entry({{namespace, key}, value}) do
    %{
      namespace: normalize_namespace(namespace),
      key: to_string(key),
      value: sanitize_value(value),
      size_bytes: estimate_term_size(value),
      timestamp: extract_timestamp(value)
    }
  end

  # Valid namespace atoms - whitelist for memory safety
  @valid_namespaces ~w(
    system agents tasks coordination shared_knowledge artifacts chat
    sessions events metrics logs state cache
    investigation evidence analysis report
  )a

  defp normalize_namespace(namespace) when is_atom(namespace) do
    # Validate atom is in whitelist
    if namespace in @valid_namespaces, do: namespace, else: :system
  end

  # Safe conversion with whitelist validation
  defp normalize_namespace(namespace) when is_binary(namespace) do
    existing_atom = String.to_existing_atom(namespace)
    if existing_atom in @valid_namespaces, do: existing_atom, else: :system
  rescue
    ArgumentError ->
      # Namespace atom doesn't exist - return default
      :system
  end

  defp normalize_namespace(_namespace), do: :system

  defp sanitize_value(value) when is_map(value) do
    # Limit depth and size for UI display
    value
    # Max 10 keys
    |> Map.take(Enum.take(Map.keys(value), 10))
    |> Map.new(fn {k, v} ->
      {k, sanitize_nested_value(v)}
    end)
  end

  defp sanitize_value(value) when is_list(value) do
    # Max 10 items
    value
    |> Enum.take(10)
    |> Enum.map(&sanitize_nested_value/1)
  end

  defp sanitize_value(value), do: value

  defp sanitize_nested_value(value) when is_binary(value) and byte_size(value) > 100 do
    String.slice(value, 0, 97) <> "..."
  end

  defp sanitize_nested_value(value) when is_map(value) do
    "[Map with #{map_size(value)} keys]"
  end

  defp sanitize_nested_value(value) when is_list(value) do
    "[List with #{length(value)} items]"
  end

  defp sanitize_nested_value(value), do: value

  # Rough estimation of term size in bytes
  defp estimate_term_size(term) do
    term
    |> :erlang.term_to_binary()
    |> byte_size()
  rescue
    # Default estimate
    _ -> 100
  end

  defp extract_timestamp(value) when is_map(value) do
    # Try to find timestamp-like fields
    timestamp_keys = [:timestamp, :created_at, :updated_at, :inserted_at]

    timestamp_keys
    |> Enum.find_value(fn key ->
      case Map.get(value, key) do
        %DateTime{} = dt -> dt
        _ -> nil
      end
    end)
    |> case do
      nil -> DateTime.truncate(DateTime.utc_now(), :second)
      timestamp -> timestamp
    end
  end

  defp extract_timestamp(_), do: DateTime.truncate(DateTime.utc_now(), :second)

  defp get_last_activity([]), do: nil
  defp get_last_activity([latest | _]), do: latest.timestamp

  defp apply_filters(entries, nil, nil), do: entries

  defp apply_filters(entries, namespace_filter, nil) when namespace_filter != nil do
    Enum.filter(entries, &(&1.namespace == namespace_filter))
  end

  defp apply_filters(entries, nil, key_pattern) when key_pattern != nil do
    pattern = key_pattern |> String.replace("*", ".*") |> then(&("^" <> &1 <> "$"))

    case Regex.compile(pattern) do
      {:ok, regex} ->
        Enum.filter(entries, &Regex.match?(regex, &1.key))

      {:error, _} ->
        entries
    end
  end

  defp apply_filters(entries, namespace_filter, key_pattern) do
    entries
    |> apply_filters(namespace_filter, nil)
    |> apply_filters(nil, key_pattern)
  end

  # Helper for :ets.foldl filtering
  defp passes_filters?(entry, nil, nil), do: true
  defp passes_filters?(entry, namespace_filter, nil), do: entry.namespace == namespace_filter
  defp passes_filters?(entry, nil, key_pattern) do
    pattern = key_pattern |> String.replace("*", ".*") |> then(&("^" <> &1 <> "$"))
    case Regex.compile(pattern) do
      {:ok, regex} -> Regex.match?(regex, entry.key)
      {:error, _} -> true
    end
  end
  defp passes_filters?(entry, namespace_filter, key_pattern) do
    passes_filters?(entry, namespace_filter, nil) and passes_filters?(entry, nil, key_pattern)
  end
end
