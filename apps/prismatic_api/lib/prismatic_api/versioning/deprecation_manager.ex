defmodule PrismaticApi.Versioning.DeprecationManager do
  @moduledoc """
  Graceful deprecation handling for API endpoints and features.

  Manages the deprecation lifecycle from announcement through sunset,
  providing warnings, migration guidance, and automatic feature disabling.

  ## Features

  - **Deprecation Announcements**: Track and announce deprecated features
  - **Sunset Scheduling**: Automatic disabling of deprecated features
  - **Warning Headers**: Add deprecation warnings to responses
  - **Usage Tracking**: Monitor deprecated feature usage
  - **Migration Hints**: Provide upgrade paths in responses

  ## Deprecation Lifecycle

  1. **Announced**: Feature marked for deprecation with sunset date
  2. **Warning**: Responses include deprecation warning headers
  3. **Sunset**: Feature returns 410 Gone after sunset date
  4. **Removed**: Feature removed from codebase

  ## Usage

  ```elixir
  # Deprecate an endpoint
  DeprecationManager.deprecate(:get_users, %{
    sunset_date: ~D[2024-06-01],
    replacement: :list_users,
    message: "Use list_users instead"
  })

  # Check in controller
  DeprecationManager.check_deprecation(conn, :get_users)
  ```
  """

  use GenServer

  require Logger

  @type feature_id :: atom()
  @type deprecation_status :: :announced | :warning | :sunset | :removed

  @type deprecation :: %{
          feature_id: feature_id(),
          status: deprecation_status(),
          announced_date: Date.t(),
          warning_date: Date.t() | nil,
          sunset_date: Date.t(),
          message: String.t(),
          replacement: feature_id() | String.t() | nil,
          migration_guide_url: String.t() | nil,
          usage_count: non_neg_integer()
        }

  # ETS tables
  @deprecations_table :deprecation_manager_deprecations
  @usage_table :deprecation_manager_usage

  # Client API

  @doc """
  Starts the deprecation manager.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Deprecates a feature.
  """
  @spec deprecate(feature_id(), map()) :: :ok | {:error, term()}
  def deprecate(feature_id, opts) do
    GenServer.call(__MODULE__, {:deprecate, feature_id, opts}, 15_000)
  end

  @doc """
  Gets deprecation info for a feature.
  """
  @spec get_deprecation(feature_id()) :: {:ok, deprecation()} | {:error, :not_found}
  def get_deprecation(feature_id) do
    case :ets.lookup(@deprecations_table, feature_id) do
      [{^feature_id, deprecation}] -> {:ok, deprecation}
      [] -> {:error, :not_found}
    end
  rescue
    _ -> {:error, :not_found}
  end

  @doc """
  Lists all deprecations.
  """
  @spec list_deprecations() :: [deprecation()]
  def list_deprecations do
    :ets.tab2list(@deprecations_table)
    |> Enum.map(fn {_, dep} -> dep end)
    |> Enum.sort_by(& &1.sunset_date)
  rescue
    _ -> []
  end

  @doc """
  Lists active deprecations (not yet sunset).
  """
  @spec list_active_deprecations() :: [deprecation()]
  def list_active_deprecations do
    today = Date.utc_today()

    list_deprecations()
    |> Enum.filter(&(Date.compare(&1.sunset_date, today) == :gt))
  end

  @doc """
  Checks if a feature is deprecated and updates usage stats.
  """
  @spec deprecated?(feature_id()) :: boolean()
  def deprecated?(feature_id) do
    case get_deprecation(feature_id) do
      {:ok, _} -> true
      {:error, :not_found} -> false
    end
  end

  @doc """
  Checks if a feature has passed its sunset date.
  """
  @spec sunset?(feature_id()) :: boolean()
  def sunset?(feature_id) do
    case get_deprecation(feature_id) do
      {:ok, %{sunset_date: sunset_date}} ->
        Date.compare(Date.utc_today(), sunset_date) != :lt

      {:error, :not_found} ->
        false
    end
  end

  @doc """
  Checks deprecation and returns appropriate response modifications.

  Returns `{:ok, conn}` with warning headers if deprecated but not sunset,
  `{:error, :sunset, conn}` if feature is sunset.
  """
  @spec check_deprecation(Plug.Conn.t(), feature_id()) ::
          {:ok, Plug.Conn.t()} | {:error, :sunset, Plug.Conn.t()}
  def check_deprecation(conn, feature_id) do
    record_usage(feature_id)

    case get_deprecation(feature_id) do
      {:ok, deprecation} ->
        if sunset?(feature_id) do
          conn =
            conn
            |> Plug.Conn.put_status(410)
            |> Plug.Conn.put_resp_header("x-api-sunset", to_string(deprecation.sunset_date))
            |> add_migration_headers(deprecation)

          {:error, :sunset, conn}
        else
          conn = add_deprecation_headers(conn, deprecation)
          {:ok, conn}
        end

      {:error, :not_found} ->
        {:ok, conn}
    end
  end

  @doc """
  Updates the sunset date for a deprecation.
  """
  @spec update_sunset_date(feature_id(), Date.t()) :: :ok | {:error, term()}
  def update_sunset_date(feature_id, new_date) do
    GenServer.call(__MODULE__, {:update_sunset_date, feature_id, new_date}, 15_000)
  end

  @doc """
  Removes a deprecation (feature fully removed from code).
  """
  @spec remove_deprecation(feature_id()) :: :ok
  def remove_deprecation(feature_id) do
    GenServer.call(__MODULE__, {:remove_deprecation, feature_id}, 15_000)
  end

  @doc """
  Returns usage statistics for deprecated features.
  """
  @spec usage_stats() :: %{feature_id() => non_neg_integer()}
  def usage_stats do
    :ets.tab2list(@usage_table)
    |> Map.new()
  rescue
    _ -> %{}
  end

  @doc """
  Generates a deprecation report.
  """
  @spec generate_report() :: String.t()
  def generate_report do
    deprecations = list_deprecations()
    stats = usage_stats()
    today = Date.utc_today()

    active =
      deprecations
      |> Enum.filter(&(Date.compare(&1.sunset_date, today) == :gt))

    sunset =
      deprecations
      |> Enum.filter(&(Date.compare(&1.sunset_date, today) != :gt))

    """
    # API Deprecation Report

    Generated: #{DateTime.utc_now() |> DateTime.to_iso8601()}

    ## Summary

    - Total Deprecations: #{length(deprecations)}
    - Active Deprecations: #{length(active)}
    - Sunset Features: #{length(sunset)}

    ## Active Deprecations

    #{format_deprecation_list(active, stats)}

    ## Sunset Features

    #{format_deprecation_list(sunset, stats)}

    ## Usage Statistics

    #{format_usage_stats(stats)}
    """
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    :ets.new(@deprecations_table, [:set, :named_table, :public, read_concurrency: true])
    :ets.new(@usage_table, [:set, :named_table, :public, write_concurrency: true])

    # Schedule status updates
    schedule_status_update()

    {:ok, %{}}
  end

  @impl true
  def handle_call({:deprecate, feature_id, opts}, _from, state) do
    today = Date.utc_today()

    deprecation = %{
      feature_id: feature_id,
      status: determine_status(Map.get(opts, :sunset_date), Map.get(opts, :warning_date)),
      announced_date: today,
      warning_date: opts[:warning_date] || today,
      sunset_date: opts[:sunset_date] || Date.add(today, 90),
      message: opts[:message] || "This feature is deprecated",
      replacement: Map.get(opts, :replacement),
      migration_guide_url: Map.get(opts, :migration_guide_url),
      usage_count: 0
    }

    :ets.insert(@deprecations_table, {feature_id, deprecation})
    Logger.info("Deprecated feature: #{feature_id}, sunset: #{deprecation.sunset_date}")

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:update_sunset_date, feature_id, new_date}, _from, state) do
    case :ets.lookup(@deprecations_table, feature_id) do
      [{^feature_id, deprecation}] ->
        updated = %{
          deprecation
          | sunset_date: new_date,
            status: determine_status(new_date, deprecation.warning_date)
        }

        :ets.insert(@deprecations_table, {feature_id, updated})
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:remove_deprecation, feature_id}, _from, state) do
    :ets.delete(@deprecations_table, feature_id)
    :ets.delete(@usage_table, feature_id)
    {:reply, :ok, state}
  end

  @impl true
  def handle_info(:update_statuses, state) do
    update_all_statuses()
    schedule_status_update()
    {:noreply, state}
  end

  # Private Functions

  defp determine_status(nil, _warning_date) do
    :announced
  end

  defp determine_status(sunset_date, warning_date) do
    today = Date.utc_today()

    cond do
      Date.compare(today, sunset_date) != :lt -> :sunset
      warning_date && Date.compare(today, warning_date) != :lt -> :warning
      true -> :announced
    end
  end

  defp update_all_statuses do
    :ets.foldl(
      fn {feature_id, deprecation}, _acc ->
        new_status = determine_status(deprecation.sunset_date, deprecation.warning_date)

        if new_status != deprecation.status do
          updated = %{deprecation | status: new_status}
          :ets.insert(@deprecations_table, {feature_id, updated})
          Logger.info("Deprecation status change: #{feature_id} -> #{new_status}")
        end

        nil
      end,
      nil,
      @deprecations_table
    )
  rescue
    _ -> :ok
  end

  defp record_usage(feature_id) do
    :ets.update_counter(@usage_table, feature_id, {2, 1}, {feature_id, 0})
  rescue
    _ -> :ok
  end

  defp add_deprecation_headers(conn, deprecation) do
    conn
    |> Plug.Conn.put_resp_header("deprecation", "true")
    |> Plug.Conn.put_resp_header("x-api-deprecation-date", to_string(deprecation.announced_date))
    |> Plug.Conn.put_resp_header("x-api-sunset", to_string(deprecation.sunset_date))
    |> Plug.Conn.put_resp_header("x-api-deprecation-message", deprecation.message)
    |> add_migration_headers(deprecation)
  end

  defp add_migration_headers(conn, deprecation) do
    conn =
      if deprecation.replacement do
        replacement_str =
          case deprecation.replacement do
            atom when is_atom(atom) -> Atom.to_string(atom)
            str -> str
          end

        Plug.Conn.put_resp_header(conn, "x-api-replacement", replacement_str)
      else
        conn
      end

    if deprecation.migration_guide_url do
      Plug.Conn.put_resp_header(
        conn,
        "link",
        "<#{deprecation.migration_guide_url}>; rel=\"deprecation\""
      )
    else
      conn
    end
  end

  defp schedule_status_update do
    Process.send_after(self(), :update_statuses, 3_600_000)
  end

  defp format_deprecation_list([], _stats), do: "_No deprecations._"

  defp format_deprecation_list(deprecations, stats) do
    deprecations
    |> Enum.map(fn dep ->
      usage = Map.get(stats, dep.feature_id, 0)
      replacement_info = if dep.replacement, do: " -> #{dep.replacement}", else: ""

      """
      ### `#{dep.feature_id}`#{replacement_info}

      - **Status**: #{dep.status}
      - **Sunset Date**: #{dep.sunset_date}
      - **Usage Count**: #{usage}
      - **Message**: #{dep.message}
      """
    end)
    |> Enum.join("\n")
  end

  defp format_usage_stats(stats) when map_size(stats) == 0, do: "_No usage recorded._"

  defp format_usage_stats(stats) do
    stats
    |> Enum.sort_by(fn {_, count} -> -count end)
    |> Enum.map(fn {feature, count} -> "| `#{feature}` | #{count} |" end)
    |> then(fn rows ->
      "| Feature | Usage Count |\n|---------|-------------|\n" <> Enum.join(rows, "\n")
    end)
  end
end
