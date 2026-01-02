defmodule PrismaticCompliance.Behaviours.IRContext.Default do
  @moduledoc """
  Production implementation of IRContext that reads from the Prismatic IR/PVM system.

  This implementation provides read-only access to investigation results
  through the existing Prismatic.Investigations context. It integrates with
  the full IR/PVM pipeline including evidence, artifacts, and run data.

  ## Usage

  This is the default context used when no custom implementation is configured:

      config :prismatic_compliance,
        ir_context: PrismaticCompliance.Behaviours.IRContext.Default

  ## Dependencies

  Requires the `prismatic` and `prismatic_ir_pvm` apps to be running.

  ## Caching

  Results are cached in ETS for performance. Cache TTL defaults to 5 minutes.

  ## Error Handling

  All errors are logged and returned as tagged tuples. The implementation
  gracefully handles unavailable services.
  """

  @behaviour PrismaticCompliance.Behaviours.IRContext

  require Logger

  @cache_ttl_ms 300_000  # 5 minutes
  @cache_table :prismatic_compliance_ir_cache

  @impl true
  @spec fetch_investigation_results(String.t() | integer()) :: {:ok, term()} | {:error, term()}
  @doc """
  Fetches investigation results given investigation id.

iex> PrismaticCompliance.Behaviours.IRContext.Default.fetch_investigation_results("id_1")
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Default.fetch_investigation_results("id_2")
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Default.fetch_investigation_results("id_3")
    {:ok, result}
  """
  def fetch_investigation_results(investigation_id) do
    cache_key = {:results, investigation_id}

    case get_cached(cache_key) do
      {:ok, cached} ->
        {:ok, cached}

      :miss ->
        result = fetch_results_from_source(investigation_id)

        case result do
          {:ok, results} ->
            put_cache(cache_key, results)
            {:ok, results}

          error ->
            error
        end
    end
  end

  defp fetch_results_from_source(investigation_id) do
    # Read-only access through the Investigations context
    case get_run_with_results(investigation_id) do
      {:ok, run} ->
        results =
          (run.ir_results || [])
          |> Enum.map(&normalize_ir_result/1)

        # Also try to enrich with additional data from related sources
        enriched_results = maybe_enrich_results(results, run)

        {:ok, enriched_results}

      {:error, reason} ->
        Logger.warning("Failed to fetch investigation results for #{investigation_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp maybe_enrich_results(results, run) do
    # Enrich results with case-level metadata if available
    case_metadata =
      if Map.has_key?(run, :case) and run.case != nil do
        %{
          case_identifier: run.case.identifier,
          case_type: run.case.identifier_type,
          case_tags: run.case.tags || []
        }
      else
        %{}
      end

    # Add run-level metadata to each result
    Enum.map(results, fn result ->
      Map.update(result, :metadata, %{}, fn meta ->
        meta
        |> Map.merge(case_metadata)
        |> Map.put(:run_id, run.id)
        |> Map.put(:run_status, run.status)
      end)
    end)
  end

  @impl true
  @spec fetch_case(String.t() | integer()) :: {:ok, term()} | {:error, term()}
  @doc """
  Fetches case given case id.

iex> PrismaticCompliance.Behaviours.IRContext.Default.fetch_case("id_1")
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Default.fetch_case("id_2")
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Default.fetch_case("id_3")
    {:ok, result}
  """
  def fetch_case(case_id) do
    case get_case(case_id) do
      {:ok, case_data} ->
        {:ok, normalize_case(case_data)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  @spec fetch_run(String.t() | integer()) :: {:ok, term()} | {:error, term()}
  @doc """
  Fetches run given run id.

iex> PrismaticCompliance.Behaviours.IRContext.Default.fetch_run("id_1")
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Default.fetch_run("id_2")
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Default.fetch_run("id_3")
    {:ok, result}
  """
  def fetch_run(run_id) do
    case get_run(run_id) do
      {:ok, run_data} ->
        {:ok, normalize_run(run_data)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  @spec fetch_results_by_type(String.t() | integer(), atom()) :: {:ok, term()} | {:error, term()}
  @doc """
  Fetches results by type given investigation id and given artifact type.

iex> PrismaticCompliance.Behaviours.IRContext.Default.fetch_results_by_type("id_1", arg_1)
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Default.fetch_results_by_type("id_2", arg_2)
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Default.fetch_results_by_type("id_3", arg_3)
    {:ok, result}
  """
  def fetch_results_by_type(investigation_id, artifact_type) do
    with {:ok, all_results} <- fetch_investigation_results(investigation_id) do
      filtered =
        all_results
        |> Enum.filter(&(&1.artifact_type == artifact_type))

      {:ok, filtered}
    end
  end

  @impl true
  @spec fetch_results_by_agent(String.t() | integer(), String.t() | integer()) :: {:ok, term()} | {:error, term()}
  @doc """
  Fetches results by agent given investigation id and given agent id.

iex> PrismaticCompliance.Behaviours.IRContext.Default.fetch_results_by_agent("id_1", "id_1")
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Default.fetch_results_by_agent("id_2", "id_2")
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Default.fetch_results_by_agent("id_3", "id_3")
    {:ok, result}
  """
  def fetch_results_by_agent(investigation_id, agent_id) do
    with {:ok, all_results} <- fetch_investigation_results(investigation_id) do
      filtered =
        all_results
        |> Enum.filter(&(&1.agent_id == agent_id))

      {:ok, filtered}
    end
  end

  @impl true
  @spec list_investigations(list()) :: list()
  @doc """
  Lists investigations.

iex> PrismaticCompliance.Behaviours.IRContext.Default.list_investigations(arg_1)
    [...]

iex> PrismaticCompliance.Behaviours.IRContext.Default.list_investigations(arg_2)
    [...]

iex> PrismaticCompliance.Behaviours.IRContext.Default.list_investigations(arg_3)
    [...]
  """
  def list_investigations(opts \\ []) do
    # This would integrate with the actual Investigations context
    # For now, return empty list - to be implemented when integrated
    status = Keyword.get(opts, :status)
    limit = Keyword.get(opts, :limit, 100)

    {:ok, cases} = list_cases(status, limit)
    {:ok, Enum.map(cases, & &1.id)}
  end

  # Private Functions - Integration Points

  defp get_run_with_results(run_id) do
    # Integration point with Prismatic.Investigations
    # This calls through to the existing context without modifications
    if Code.ensure_loaded?(Prismatic.Investigations) do
      apply(Prismatic.Investigations, :get_run_with_results, [run_id])
    else
      Logger.warning("Prismatic.Investigations not available, returning mock data")
      {:error, :not_available}
    end
  end

  defp get_case(case_id) do
    if Code.ensure_loaded?(Prismatic.Investigations) do
      case apply(Prismatic.Investigations, :get_case!, [case_id]) do
        nil -> {:error, :not_found}
        case_data -> {:ok, case_data}
      end
    else
      {:error, :not_available}
    end
  rescue
    Ecto.NoResultsError -> {:error, :not_found}
  end

  defp get_run(run_id) do
    if Code.ensure_loaded?(Prismatic.Investigations) do
      case apply(Prismatic.Investigations, :get_run!, [run_id]) do
        nil -> {:error, :not_found}
        run_data -> {:ok, run_data}
      end
    else
      {:error, :not_available}
    end
  rescue
    Ecto.NoResultsError -> {:error, :not_found}
  end

  defp list_cases(status, limit) do
    if Code.ensure_loaded?(Prismatic.Investigations) do
      opts = if status, do: [status: status], else: []
      cases = apply(Prismatic.Investigations, :list_cases, [opts])
      {:ok, Enum.take(cases, limit)}
    else
      {:ok, []}
    end
  end

  # Normalization Functions

  defp normalize_ir_result(result) do
    %{
      id: get_field(result, :id),
      agent_id: get_field(result, :agent_id),
      artifact_type: get_field(result, :artifact_type),
      data: get_field(result, :data, %{}),
      confidence: get_field(result, :confidence, 0.0),
      timestamp: get_field(result, :timestamp) || get_field(result, :inserted_at),
      source: get_field(result, :source),
      metadata: get_field(result, :metadata, %{})
    }
  end

  defp normalize_case(case_data) do
    %{
      id: get_field(case_data, :id),
      identifier: get_field(case_data, :identifier),
      identifier_type: get_field(case_data, :identifier_type),
      status: get_field(case_data, :status),
      priority: get_field(case_data, :priority),
      title: get_field(case_data, :title),
      description: get_field(case_data, :description),
      metadata: get_field(case_data, :metadata, %{}),
      tags: get_field(case_data, :tags, []),
      inserted_at: get_field(case_data, :inserted_at),
      updated_at: get_field(case_data, :updated_at)
    }
  end

  defp normalize_run(run_data) do
    %{
      id: get_field(run_data, :id),
      case_id: get_field(run_data, :case_id),
      status: get_field(run_data, :status),
      progress: get_field(run_data, :progress, %{}),
      agents_used: get_field(run_data, :agents_used, []),
      started_at: get_field(run_data, :started_at),
      completed_at: get_field(run_data, :completed_at),
      duration_ms: get_field(run_data, :duration_ms),
      metadata: get_field(run_data, :metadata, %{})
    }
  end

  defp get_field(map, key, default \\ nil) when is_map(map) do
    Map.get(map, key) || Map.get(map, to_string(key)) || default
  end

  # Caching Functions

  defp ensure_cache_table do
    if :ets.whereis(@cache_table) == :undefined do
      :ets.new(@cache_table, [:named_table, :set, :public, read_concurrency: true])
    end

    :ok
  end

  defp get_cached(key) do
    ensure_cache_table()

    case :ets.lookup(@cache_table, key) do
      [{^key, value, expires_at}] ->
        if System.monotonic_time(:millisecond) < expires_at do
          {:ok, value}
        else
          :ets.delete(@cache_table, key)
          :miss
        end

      [] ->
        :miss
    end
  rescue
    ArgumentError -> :miss
  end

  defp put_cache(key, value) do
    ensure_cache_table()
    expires_at = System.monotonic_time(:millisecond) + @cache_ttl_ms
    :ets.insert(@cache_table, {key, value, expires_at})
    :ok
  rescue
    ArgumentError -> :ok
  end

  @doc """
  Clears the cache for a specific investigation or all cached data.

  ## Examples

      # Clear specific investigation cache
      Default.clear_cache("inv-123")

      # Clear all cached data
      Default.clear_cache()

  """
  @spec clear_cache(String.t() | nil) :: :ok
  @doc """
  Executes clear cache.

iex> PrismaticCompliance.Behaviours.IRContext.Default.clear_cache(arg_1)
    result

iex> PrismaticCompliance.Behaviours.IRContext.Default.clear_cache(arg_2)
    result

iex> PrismaticCompliance.Behaviours.IRContext.Default.clear_cache(arg_3)
    result
  """
  def clear_cache(investigation_id \\ nil) do
    ensure_cache_table()

    if investigation_id do
      :ets.delete(@cache_table, {:results, investigation_id})
    else
      :ets.delete_all_objects(@cache_table)
    end

    :ok
  rescue
    ArgumentError -> :ok
  end

  @doc """
  Returns statistics about the cache.

  ## Examples

      Default.cache_stats()
      %{size: 42, memory_bytes: 12345}

  """
  @spec cache_stats() :: map()
  def cache_stats do
    ensure_cache_table()

    info = :ets.info(@cache_table)

    %{
      size: Keyword.get(info, :size, 0),
      memory_bytes: Keyword.get(info, :memory, 0) * :erlang.system_info(:wordsize)
    }
  rescue
    ArgumentError -> %{size: 0, memory_bytes: 0}
  end
end
