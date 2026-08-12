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
       bootstrap: :unknown,
       # {pid, ref, round_token} of the in-flight probe round. The monitor ref
       # tells a live :DOWN from a superseded one; the token tells live results
       # from those of a round that has already been replaced.
       probe: nil
     }}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    {:reply, {:ok, state}, state}
  end

  @impl true
  def handle_info(:validate_startup, state) do
    Logger.info("[MyceliumStartupValidator] Performing startup validation...")

    # Run the probes off the handler, not in it.
    #
    # The checks reach other processes — validate_mycelium_commander/0 makes a
    # GenServer.call with a 5s timeout — so running them inline made this
    # validator's own mailbox hostage to the health of everything it monitors: a
    # wedged Commander stalled the monitor that exists to notice a wedged
    # Commander, and get_validation_status/0 timed out alongside it.
    #
    # Monitored rather than fire-and-forget: an unmonitored process that dies
    # takes the round with it silently — no log, no state change — and the
    # validator would go on reporting its last good result every five minutes
    # while the probe crashed each time. A health monitor that fails invisibly
    # is worse than one that crashes loudly, which the inline version at least
    # did.
    state = supersede_running_probe(state)

    # Every round carries a token, and only the token of the round currently in
    # flight is accepted back. The cadence fires every five minutes regardless
    # of whether the previous round finished, so a probe that hung past it would
    # otherwise deliver its stale results after a newer round had already
    # completed and silently overwrite them — the validator would report a
    # health snapshot older than the one it had.
    round = make_ref()
    parent = self()

    {pid, ref} =
      spawn_monitor(fn -> send(parent, {:validation_results, round, run_validations()}) end)

    # Scheduled here rather than after the results arrive: the cadence is fixed
    # and must not drift with, or stop on, a slow or failed probe round.
    Process.send_after(self(), :validate_startup, 5 * 60 * 1000)

    {:noreply, %{state | probe: {pid, ref, round}}}
  end

  @impl true
  def handle_info({:DOWN, ref, :process, pid, reason}, %{probe: {pid, ref, _round}} = state) do
    case reason do
      :normal ->
        # Results already arrived by message; nothing to do.
        {:noreply, %{state | probe: nil}}

      other ->
        Logger.error(
          "[MyceliumStartupValidator] validation round crashed: #{inspect(other)} — " <>
            "status reported as :unknown until the next round"
        )

        {:noreply, %{state | probe: nil, status: :unknown, last_validation: DateTime.utc_now()}}
    end
  end

  # A stale monitor from a superseded round.
  @impl true
  def handle_info({:DOWN, _ref, :process, _pid, _reason}, state), do: {:noreply, state}

  @impl true
  def handle_info(
        {:validation_results, round, validation_results},
        %{probe: {_p, _r, round}} = state
      ) do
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

    {:noreply, %{new_state | probe: nil}}
  end

  # Results from a round that is no longer the one in flight. Dropping them is
  # the point: they are older than what the current round will report.
  @impl true
  def handle_info({:validation_results, _stale_round, _results}, state), do: {:noreply, state}

  # A round is still running when the next one is due. The cadence wins — a
  # permanently wedged probe must not stop the validator from ever checking
  # again — so the old round is released and its results will be dropped by the
  # token check when they eventually arrive.
  @spec supersede_running_probe(map()) :: map()
  defp supersede_running_probe(%{probe: {_pid, ref, _round}} = state) do
    Process.demonitor(ref, [:flush])

    Logger.warning(
      "[MyceliumStartupValidator] previous validation round still running at the next " <>
        "cadence tick; superseding it"
    )

    %{state | probe: nil}
  end

  defp supersede_running_probe(state), do: state

  @spec run_validations() :: map()
  defp run_validations do
    %{
      mcp_health: validate_mcp_health(),
      mycelium_commander: validate_mycelium_commander(),
      bootstrap: validate_mycelium_bootstrap(),
      ets_tables: validate_ets_tables(),
      pubsub: validate_pubsub_bridge()
    }
  end

  # Validation Functions

  defp validate_mcp_health do
    # Validate MCP infrastructure by checking core MCP processes directly
    # instead of relying on HTTP endpoint (which requires Phoenix to be running)
    mcp_processes = [
      Prismatic.MCP.Server,
      Prismatic.MCP.Blackboard,
      Prismatic.MCP.Cache,
      Prismatic.MCP.Discovery,
      Prismatic.MCP.HealthChecker
    ]

    results =
      Enum.map(mcp_processes, fn process_name ->
        case Process.whereis(process_name) do
          nil -> {process_name, :not_running}
          pid when is_pid(pid) -> {process_name, :running}
        end
      end)

    not_running = Enum.filter(results, fn {_, status} -> status == :not_running end)

    cond do
      Enum.empty?(not_running) ->
        :healthy

      Enum.count(not_running) == Enum.count(mcp_processes) ->
        {:error, :mcp_not_started, Enum.map(not_running, &elem(&1, 0))}

      true ->
        {:degraded, %{not_running: Enum.map(not_running, &elem(&1, 0))}}
    end
  end

  defp validate_mycelium_commander do
    case Process.whereis(Prismatic.Mycelium.Commander) do
      nil ->
        {:error, :not_started}

      pid when is_pid(pid) ->
        # Try to call the commander to ensure it's responsive.
        # The message must be :get_network_health — Commander.handle_call/3 has no
        # :get_health clause, so that call raised FunctionClauseError inside the
        # server, killing the Commander and reaching this caller as an exit (which
        # the rescue below cannot catch) instead of reporting :unresponsive.
        try do
          case GenServer.call(pid, :get_network_health, 5000) do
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

  defp validate_mycelium_bootstrap do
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

  defp validate_ets_tables do
    required_tables = [
      {:mycelial_patterns, [:set, :public, :named_table, read_concurrency: true]},
      {:mycelial_connections, [:set, :public, :named_table, read_concurrency: true]},
      {:mycelial_health_metrics, [:set, :public, :named_table, read_concurrency: true]},
      {:orchestration_jobs, [:set, :public, :named_table, read_concurrency: true]},
      {:orchestration_artifacts, [:set, :public, :named_table, read_concurrency: true]}
    ]

    # Ensure all required ETS tables exist, creating them if needed
    results =
      Enum.map(required_tables, fn {table, opts} ->
        case :ets.whereis(table) do
          :undefined ->
            # Create the table if it doesn't exist
            try do
              :ets.new(table, opts)
              Logger.info("[StartupValidator] Created missing ETS table: #{table}")
              {table, :created}
            rescue
              ArgumentError ->
                # Table might have been created by another process
                {table, :healthy}
            end

          _tid ->
            {table, :healthy}
        end
      end)

    failed_tables =
      Enum.filter(results, fn {_table, status} ->
        status not in [:healthy, :created]
      end)

    if Enum.empty?(failed_tables) do
      :healthy
    else
      {:warning, :failed_tables, failed_tables}
    end
  end

  defp validate_pubsub_bridge do
    case Process.whereis(Prismatic.PubSub.Bridge) do
      nil -> {:warning, :bridge_not_started}
      pid when is_pid(pid) -> :healthy
    end
  rescue
    e -> {:error, :validation_failed, e}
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
          Logger.debug("#{IO.ANSI.yellow()}  #{component}: WARNING#{IO.ANSI.reset()} - #{reason}")

        {:warning, reason, details} ->
          Logger.debug(
            "#{IO.ANSI.yellow()}  #{component}: WARNING#{IO.ANSI.reset()} - #{reason}: #{inspect(details)}"
          )

        {:degraded, details} ->
          Logger.debug(
            "#{IO.ANSI.yellow()}  #{component}: DEGRADED#{IO.ANSI.reset()} - #{inspect(details)}"
          )

        {:error, reason} ->
          Logger.debug("#{IO.ANSI.red()} #{component}: ERROR#{IO.ANSI.reset()} - #{reason}")

        {:error, reason, details} ->
          Logger.debug(
            "#{IO.ANSI.red()} #{component}: ERROR#{IO.ANSI.reset()} - #{reason}: #{inspect(details)}"
          )

        other ->
          Logger.debug(
            "#{IO.ANSI.yellow()}  #{component}: UNKNOWN#{IO.ANSI.reset()} - #{inspect(other)}"
          )
      end
    end)
  end
end
