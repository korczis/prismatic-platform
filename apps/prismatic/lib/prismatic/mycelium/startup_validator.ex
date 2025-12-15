defmodule Prismatic.Mycelium.StartupValidator do
  @moduledoc """
  Mycelium Infrastructure Startup Validator

  Validates that mycelium infrastructure is properly initialized during
  application startup. This module addresses Gap 3 of MCP-Mycelium
  integration by ensuring service startup validates mycelium readiness.

  AUTHORITY: MCP-Mycelium Integration Gap 3
  CLASSIFICATION: Infrastructure Validation
  """

  use GenServer
  require Logger

  # 30 seconds for startup validation
  @startup_timeout 30_000

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def get_validation_status do
    GenServer.call(__MODULE__, :get_status, @startup_timeout)
  end

  @impl true
  def init(_opts) do
    Logger.info("[MyceliumStartupValidator] Starting mycelium infrastructure validation...")

    # Schedule immediate validation
    send(self(), :validate_startup)

    {:ok,
     %{
       status: :initializing,
       validation_results: %{},
       last_validation: nil,
       mcp_health: :unknown,
       mycelium_commander: :unknown,
       bootstrap: :unknown
     }}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    {:reply, {:ok, state}, state}
  end

  @impl true
  def handle_info(:validate_startup, state) do
    Logger.info("[MyceliumStartupValidator] Performing startup validation...")

    validation_results = %{
      mcp_health: validate_mcp_health(),
      mycelium_commander: validate_mycelium_commander(),
      bootstrap: validate_mycelium_bootstrap(),
      ets_tables: validate_ets_tables(),
      pubsub: validate_pubsub_bridge()
    }

    overall_status = determine_overall_status(validation_results)

    new_state = %{
      state
      | status: overall_status,
        validation_results: validation_results,
        last_validation: DateTime.utc_now(),
        mcp_health: validation_results.mcp_health,
        mycelium_commander: validation_results.mycelium_commander,
        bootstrap: validation_results.bootstrap
    }

    log_validation_results(validation_results, overall_status)

    # Schedule periodic re-validation every 5 minutes
    Process.send_after(self(), :validate_startup, 5 * 60 * 1000)

    {:noreply, new_state}
  end

  # Validation Functions

  defp validate_mcp_health do
    case :httpc.request(
           :get,
           {~c"http://localhost:4000/api/mcp/health", []},
           [{:timeout, 5000}],
           []
         ) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        case Jason.decode(body) do
          {:ok, %{"status" => "healthy"}} -> :healthy
          {:ok, response} -> {:degraded, response}
          {:error, reason} -> {:error, :decode_failed, reason}
        end

      {:ok, {{_, status, _}, _, _}} ->
        {:error, :http_error, status}

      {:error, reason} ->
        {:error, :connection_failed, reason}
    end
  end

  defp validate_mycelium_commander do
    try do
      case Process.whereis(Prismatic.Mycelium.Commander) do
        nil ->
          {:error, :not_started}

        pid when is_pid(pid) ->
          # Try to call the commander to ensure it's responsive
          try do
            case GenServer.call(pid, :get_health, 5000) do
              {:ok, _health} -> :healthy
              {:error, reason} -> {:error, :unresponsive, reason}
            end
          rescue
            e -> {:error, :exception, e}
          end
      end
    rescue
      e -> {:error, :validation_failed, e}
    end
  end

  defp validate_mycelium_bootstrap do
    try do
      # Check if Bootstrap module exists and has expected functions
      if Code.ensure_loaded?(Prismatic.Mycelium.Bootstrap) do
        # Try to get bootstrap status
        case apply(Prismatic.Mycelium.Bootstrap, :get_status, []) do
          {:ok, status} -> {:healthy, status}
          {:error, reason} -> {:error, :bootstrap_error, reason}
          other -> {:warning, :unexpected_response, other}
        end
      else
        {:error, :module_not_loaded}
      end
    rescue
      UndefinedFunctionError -> {:warning, :function_not_implemented}
      e -> {:error, :validation_failed, e}
    end
  end

  defp validate_ets_tables do
    required_tables = [
      :mycelial_patterns,
      :mycelial_connections,
      :mycelial_health_metrics,
      :orchestration_jobs,
      :orchestration_artifacts
    ]

    results =
      Enum.map(required_tables, fn table ->
        case :ets.whereis(table) do
          :undefined -> {table, {:error, :not_found}}
          _tid -> {table, :healthy}
        end
      end)

    unhealthy_tables =
      Enum.filter(results, fn {_table, status} ->
        case status do
          :healthy -> false
          _ -> true
        end
      end)

    if Enum.empty?(unhealthy_tables) do
      :healthy
    else
      {:warning, :missing_tables, unhealthy_tables}
    end
  end

  defp validate_pubsub_bridge do
    try do
      case Process.whereis(Prismatic.PubSub.Bridge) do
        nil -> {:warning, :bridge_not_started}
        pid when is_pid(pid) -> :healthy
      end
    rescue
      e -> {:error, :validation_failed, e}
    end
  end

  # Status Determination

  defp determine_overall_status(validation_results) do
    errors =
      Enum.filter(validation_results, fn {_key, result} ->
        case result do
          {:error, _, _} -> true
          {:error, _} -> true
          _ -> false
        end
      end)

    warnings =
      Enum.filter(validation_results, fn {_key, result} ->
        case result do
          {:warning, _, _} -> true
          {:warning, _} -> true
          {:degraded, _} -> true
          _ -> false
        end
      end)

    cond do
      !Enum.empty?(errors) -> :degraded
      !Enum.empty?(warnings) -> :partial
      true -> :healthy
    end
  end

  # Logging

  defp log_validation_results(results, overall_status) do
    status_color =
      case overall_status do
        :healthy -> IO.ANSI.green()
        :partial -> IO.ANSI.yellow()
        :degraded -> IO.ANSI.red()
      end

    Logger.info(
      "#{status_color}[MyceliumStartupValidator] Overall Status: #{String.upcase(Atom.to_string(overall_status))}#{IO.ANSI.reset()}"
    )

    Enum.each(results, fn {component, result} ->
      case result do
        :healthy ->
          Logger.info("#{IO.ANSI.green()}✅ #{component}: HEALTHY#{IO.ANSI.reset()}")

        {:healthy, details} ->
          Logger.info(
            "#{IO.ANSI.green()}✅ #{component}: HEALTHY#{IO.ANSI.reset()} - #{inspect(details)}"
          )

        {:warning, reason} ->
          Logger.warning(
            "#{IO.ANSI.yellow()}⚠️  #{component}: WARNING#{IO.ANSI.reset()} - #{reason}"
          )

        {:warning, reason, details} ->
          Logger.warning(
            "#{IO.ANSI.yellow()}⚠️  #{component}: WARNING#{IO.ANSI.reset()} - #{reason}: #{inspect(details)}"
          )

        {:degraded, details} ->
          Logger.warning(
            "#{IO.ANSI.yellow()}⚠️  #{component}: DEGRADED#{IO.ANSI.reset()} - #{inspect(details)}"
          )

        {:error, reason} ->
          Logger.error("#{IO.ANSI.red()}❌ #{component}: ERROR#{IO.ANSI.reset()} - #{reason}")

        {:error, reason, details} ->
          Logger.error(
            "#{IO.ANSI.red()}❌ #{component}: ERROR#{IO.ANSI.reset()} - #{reason}: #{inspect(details)}"
          )

        other ->
          Logger.warning(
            "#{IO.ANSI.yellow()}⚠️  #{component}: UNKNOWN#{IO.ANSI.reset()} - #{inspect(other)}"
          )
      end
    end)
  end
end
