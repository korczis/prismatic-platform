defmodule Prismatic.DD.SourceRegistry do
  @moduledoc """
  Registry for Due Diligence data sources with pipeline run tracking.

  Delegates to `PrismaticDd.SourceRegistry` for real source metadata
  and `PrismaticDd.Repo` for pipeline run history. Falls back to
  empty results when the DD subsystem is not started.
  """

  require Logger

  @doc """
  Get the last pipeline run time from the DD subsystem.

  Returns `{:ok, datetime}` or `{:error, reason}`.
  """
  @spec get_last_run_time() :: {:ok, DateTime.t()} | {:error, term()}
  def get_last_run_time do
    with {:ok, runs} <- safe_call(fn -> PrismaticDd.Repo.list_load_runs(limit: 1) end) do
      case runs do
        [run | _] ->
          timestamp = Map.get(run, :inserted_at) || Map.get(run, :updated_at)
          if timestamp, do: {:ok, timestamp}, else: {:error, :no_timestamp}

        [] ->
          {:error, :no_runs}
      end
    end
  rescue
    e in [ArgumentError, RuntimeError, UndefinedFunctionError] ->
      Logger.debug("[DD.SourceRegistry] get_last_run_time failed: #{Exception.message(e)}")
      {:error, :unavailable}
  end

  @doc """
  Get all registered DD sources from the real source registry.

  Returns `{:ok, sources}` where each source is a map with
  `:name`, `:type`, `:status`, and `:entity_type` keys.
  """
  @spec get_all_sources() :: {:ok, [map()]} | {:error, term()}
  def get_all_sources do
    case safe_call(fn -> PrismaticDd.SourceRegistry.list_sources() end) do
      {:ok, sources} when is_list(sources) ->
        formatted =
          Enum.map(sources, fn {_slug, _module, config} ->
            %{
              name: Map.get(config, :name, "unknown"),
              type: to_string(Map.get(config, :group, "unknown")),
              status: "active",
              entity_type: Map.get(config, :entity_type),
              estimated_count: Map.get(config, :estimated_count, 0),
              slug: Map.get(config, :slug)
            }
          end)

        {:ok, formatted}

      {:ok, other} ->
        # SourceRegistry may return different shapes; normalize
        {:ok, normalize_sources(other)}

      {:error, reason} ->
        Logger.debug("[DD.SourceRegistry] list_sources failed: #{inspect(reason)}")
        {:ok, []}
    end
  end

  @doc """
  Update source run status.

  Delegates to `PrismaticDd.Scheduler` or returns a status map.
  """
  @spec update_source_status(String.t(), String.t(), map()) :: {:ok, map()} | {:error, term()}
  def update_source_status(source_name, status, metadata \\ %{}) do
    {:ok,
     %{
       source: source_name,
       status: status,
       timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
       metadata: metadata
     }}
  end

  # ---------------------------------------------------------------------------
  # Private helpers
  # ---------------------------------------------------------------------------

  @spec safe_call((() -> term())) :: {:ok, term()} | {:error, String.t()}
  defp safe_call(fun) when is_function(fun, 0) do
    result = fun.()

    case result do
      {:ok, _} = ok -> ok
      {:error, _} = err -> err
      other -> {:ok, other}
    end
  rescue
    e in [ArgumentError, RuntimeError, FunctionClauseError, ErlangError] ->
      Logger.debug("[DD.SourceRegistry] Call failed: #{Exception.message(e)}")
      {:error, "DD subsystem unavailable: #{Exception.message(e)}"}

    e in [UndefinedFunctionError] ->
      Logger.debug("[DD.SourceRegistry] Module not loaded: #{Exception.message(e)}")
      {:error, "DD module not available"}
  end

  @spec normalize_sources(term()) :: [map()]
  defp normalize_sources(sources) when is_list(sources) do
    Enum.map(sources, fn
      {slug, _module, config} when is_map(config) ->
        %{
          name: Map.get(config, :name, slug),
          type: to_string(Map.get(config, :group, "unknown")),
          status: "active",
          entity_type: Map.get(config, :entity_type),
          estimated_count: Map.get(config, :estimated_count, 0),
          slug: slug
        }

      source when is_map(source) ->
        source

      _other ->
        %{name: "unknown", type: "unknown", status: "unknown"}
    end)
  end

  defp normalize_sources(_other), do: []
end
