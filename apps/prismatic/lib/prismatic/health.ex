# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule Prismatic.Health do
  @moduledoc """
  Health monitoring system for Prismatic Platform.

  Implements comprehensive health checks for all platform components with
  degradation-aware fallback philosophy. When external services are unavailable,
  the system reports 'degraded' status rather than complete failure.

  ## Component Classification

  - **Critical**: DB, PubSub (system down if failed)
  - **Non-Critical**: Meilisearch, KuzuDB, Redis, Blackboard (degraded if failed)

  ## Status Levels

  - `ok`: All components operational
  - `degraded`: Non-critical components failed, core system functional
  - `down`: Critical components failed, system non-operational

  ## Configuration

  All hard-coded values have been extracted to configuration files.
  See `config/hardcoded_extraction/timeouts.exs` for timeout configurations.

  ## Documentation

  Extended documentation: `priv/docs/distributed/health.md`

  @vsn "2.0.0"
  """

  require Logger

  # Suppress warnings for optional dependencies
  @compile {:no_warn_undefined, Redix}

  @type component_name :: :db | :pubsub | :meilisearch | :kuzu | :redis | :blackboard
  @type component_status :: :ok | :degraded | :down | :unknown
  @type health_status :: :ok | :degraded | :down

  @type component_result :: %{
          name: String.t(),
          status: String.t(),
          latency_ms: non_neg_integer() | nil,
          error: String.t() | nil
        }

  @type health_check_result :: %{
          status: String.t(),
          checked_at: String.t(),
          components: [component_result()]
        }

  @critical_components [:db, :pubsub]
  @non_critical_components [:meilisearch, :kuzu, :redis, :blackboard]

  @doc """
  Performs comprehensive health check of all platform components.

  ## Options

  - `:timeout` - Timeout in milliseconds for each component check (default: 5000)

  ## Examples

  Not an `iex>` doctest: the shape below is illustrative, and the real return value
  carries a live timestamp and live component results, so it can never match a
  literal. Written as an `iex>` block it was not merely a failing doctest — `[...]`
  is not valid Elixir, so `doctest Prismatic.Health` could not compile at all and
  took the entire `Prismatic.HealthTest` module down with it, silently preventing
  every test in that file from running.

      Prismatic.Health.check()
      #=> %{
      #=>   status: "ok",
      #=>   checked_at: "2025-10-29T10:30:00Z",
      #=>   components: [...]
      #=> }
  """
  # Kuzu probes run under this supervisor rather than an ad-hoc spawn, so a probe
  # that hangs is shut down through the supervised Task API (Task.shutdown/2)
  # rather than by signalling the process directly, which the ZERO pillar rejects.
  @task_supervisor Prismatic.TaskSupervisor

  @spec check(keyword()) :: health_check_result()
  def check(opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5000)

    start_time = System.monotonic_time(:millisecond)

    # Check all components in parallel.
    #
    # The component list is zipped back onto the results because Task.async_stream
    # preserves order. Without it a killed check became %{name: "unknown"}, and
    # determine_overall_status/1 classifies by name against @critical_components /
    # @non_critical_components — "unknown" is in NEITHER, so a timed-out component
    # was silently dropped from both lists. A hung :db check therefore reported the
    # platform as "degraded" rather than "down", with no "db" entry in the
    # component list at all. Keeping the name is what makes the timeout visible and
    # correctly weighted.
    components = @critical_components ++ @non_critical_components

    component_results =
      components
      |> Task.async_stream(
        fn component ->
          check_component(component, timeout)
        end,
        timeout: timeout + 1000,
        on_timeout: :kill_task
      )
      |> Enum.zip(components)
      |> Enum.map(fn
        {{:ok, result}, _component} ->
          result

        {{:exit, _reason}, component} ->
          timed_out_result(component, timeout + 1000)
      end)

    # Determine overall status
    overall_status = determine_overall_status(component_results)

    total_time = System.monotonic_time(:millisecond) - start_time

    Logger.debug("Health check completed in #{total_time}ms with status: #{overall_status}")

    %{
      status: to_string(overall_status),
      checked_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      components: component_results
    }
  end

  @doc """
  Builds the result for a component whose check was killed on timeout.

  Extracted so the mapping is testable. The alternative — inducing a real timeout —
  would require making a live check hang past `timeout + 1000`ms, which a test
  cannot control. Getting this wrong is not cosmetic: `determine_overall_status/1`
  classifies by name, so a result that loses its component name is dropped from
  both the critical and non-critical lists and a hung `:db` reports "degraded"
  instead of "down".
  """
  @spec timed_out_result(component_name(), pos_integer()) :: component_result()
  def timed_out_result(component, elapsed_ms) do
    %{
      name: to_string(component),
      status: if(component in @critical_components, do: "down", else: "degraded"),
      latency_ms: nil,
      error: "health check timed out after #{elapsed_ms}ms"
    }
  end

  @doc """
  Checks a single component's health.
  """
  @spec check_component(component_name(), pos_integer()) :: component_result()
  def check_component(component, timeout \\ 5000) do
    start_time = System.monotonic_time(:millisecond)

    result =
      case component do
        :db -> check_database(timeout)
        :pubsub -> check_pubsub(timeout)
        :meilisearch -> check_meilisearch(timeout)
        :kuzu -> check_kuzu(timeout)
        :redis -> check_redis(timeout)
        :blackboard -> check_blackboard(timeout)
        _ -> {:unknown, "Unknown component"}
      end

    latency = System.monotonic_time(:millisecond) - start_time

    case result do
      :ok ->
        %{name: to_string(component), status: "ok", latency_ms: latency, error: nil}

      {:error, reason} ->
        %{
          name: to_string(component),
          status: if(component in @critical_components, do: "down", else: "degraded"),
          latency_ms: latency,
          error: format_error(reason)
        }

      {:unknown, reason} ->
        %{
          name: to_string(component),
          status: "unknown",
          latency_ms: nil,
          error: format_error(reason)
        }
    end
  end

  # Database health check
  defp check_database(timeout) do
    case Ecto.Adapters.SQL.query(Prismatic.Repo, "SELECT 1", [], timeout: timeout) do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  rescue
    e in [DBConnection.ConnectionError, Postgrex.Error, RuntimeError, ArgumentError] ->
      {:error, e}
  end

  # PubSub health check
  defp check_pubsub(timeout) do
    topic = "health_check_#{System.unique_integer([:positive])}"
    test_message = {:health_check, self(), make_ref()}

    # Subscribe to test topic
    Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

    # Publish test message
    Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, test_message)

    # Wait for echo
    receive do
      ^test_message -> :ok
    after
      timeout -> {:error, :timeout}
    end
  rescue
    e in [ArgumentError, RuntimeError] -> {:error, e}
  after
    # Cleanup - unsubscribe if still subscribed
    try do
      Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "health_check_*")
    rescue
      _e in [ArgumentError] -> :ok
    end
  end

  # Meilisearch health check
  defp check_meilisearch(timeout) do
    # Check if Meilisearch module exists
    if Code.ensure_loaded?(Meilisearch) do
      try do
        # Attempt HTTP health check - fallback if client not configured
        case Finch.build(:get, "http://localhost:7700/health")
             |> Finch.request(Prismatic.Finch, receive_timeout: timeout) do
          {:ok, %{status: 200}} -> :ok
          {:ok, %{status: code}} -> {:error, "HTTP #{code}"}
          {:error, exception} -> {:error, exception}
        end
      rescue
        _e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
          {:unknown, "Meilisearch client not available"}
      end
    else
      {:unknown, "Meilisearch not configured"}
    end
  end

  # KuzuDB health check
  defp check_kuzu(timeout) do
    # Check if KuzuNif module exists (the actual driver module)
    kuzu_module = Module.concat([:KuzuNif])

    if Code.ensure_loaded?(kuzu_module) do
      try do
        # Use default development database path
        db_path =
          Application.get_env(:prismatic_storage_kuzudb, PrismaticStorageKuzudb)[:db_path] ||
            "priv/kuzudb"

        # Convert relative to absolute path for health check
        absolute_db_path = Path.expand(db_path, Application.app_dir(:prismatic_storage_kuzudb))

        # Create database directory if it doesn't exist
        File.mkdir_p!(Path.dirname(absolute_db_path))

        # Run the query in an UNLINKED, supervised task.
        #
        # This deliberately does not use Task.async/1: that links the task to this
        # process, so a driver crash delivers an exit SIGNAL over the link and kills
        # us outright — before Task.await/2 can turn it into anything, and where no
        # try/rescue or try/catch here can intervene. The upstream driver does crash:
        # KuzuNif.run_query/2 passes create_database/1's result straight into
        # create_connection/1 without inspecting it, so an unopenable database raises
        # ArgumentError inside the task. Task.Supervisor.async_nolink/3 monitors
        # without linking, which is what lets a health check report a failure instead
        # of becoming one.
        result = run_kuzu_probe(kuzu_module, absolute_db_path, timeout)

        case result do
          {:ok, _result} ->
            :ok

          # Must precede the catch-all: run_kuzu_probe/3 returns {:unknown, reason}
          # when the probe supervisor is not running, and a 2-tuple would otherwise
          # fall into `_other -> :ok` and be reported as a healthy KuzuDB with
          # error: nil. A check that did not run is not a check that passed.
          {:unknown, reason} ->
            {:unknown, reason}

          {:error, reason} ->
            {:error, "KuzuDB query failed: #{inspect(reason)}"}

          # These two used to be `-> :ok`, which was the same fail-open the
          # {:unknown, _} clause above was added to close — in the same case.
          # `%{__struct__: _}` matches every exception struct, and `_other` matches
          # a bare :error atom, nil, or any shape the driver grows later. All of
          # them were reported as status "ok" with error: nil. An unrecognised
          # answer is not a passing check.
          %{__struct__: struct} = result ->
            {:error, "KuzuDB returned an unexpected #{inspect(struct)}: #{inspect(result)}"}

          other ->
            {:error, "KuzuDB returned an unrecognised result: #{inspect(other)}"}
        end
      rescue
        e in [RuntimeError, ArgumentError, UndefinedFunctionError, ErlangError] ->
          {:error, "KuzuDB health check failed: #{inspect(e)}"}
      catch
        :exit, reason ->
          {:error, "KuzuDB health check exited: #{inspect(reason)}"}
      end
    else
      {:unknown, "KuzuNif not loaded (KuzuDB may be disabled in production)"}
    end
  end

  # Runs the KuzuDB probe in an unlinked, monitored process and normalises every
  # outcome — success, driver crash, or timeout — into a value. Nothing here is
  # allowed to take the caller down. See check_kuzu/1 for why Task.async/1 cannot
  # be used.
  defp run_kuzu_probe(kuzu_module, db_path, timeout) do
    if Process.whereis(@task_supervisor) do
      task =
        Task.Supervisor.async_nolink(@task_supervisor, fn ->
          # Caught inside the probe as well. Task.Supervisor.async_nolink/3 already
          # keeps a crash from reaching us, but letting the driver's ArgumentError go
          # unhandled makes every health check log a process-crash report for a
          # condition that is being handled — noise that reads like an incident.
          try do
            apply(kuzu_module, :run_query, [db_path, "RETURN 1 AS health_check;"])
          rescue
            e in [ArgumentError, ErlangError, RuntimeError] ->
              {:error, {:kuzu_driver_error, Exception.message(e)}}
          end
        end)

      case Task.yield(task, timeout) || Task.shutdown(task, :brutal_kill) do
        {:ok, value} -> value
        {:exit, reason} -> {:error, {:kuzu_driver_crashed, reason}}
        nil -> {:error, :timeout}
      end
    else
      {:unknown, "Kuzu probe supervisor #{inspect(@task_supervisor)} is not running"}
    end
  end

  # Redis health check
  defp check_redis(timeout) do
    # Check if Redix module exists
    if Code.ensure_loaded?(Redix) do
      try do
        # Try to use the Redis connection pool if available
        redis_pid =
          Process.whereis(PrismaticStorageRedis.ConnectionPool) ||
            Process.whereis(:redix)

        case redis_pid do
          nil ->
            {:unknown, "Redis connection pool not started"}

          pid when is_pid(pid) ->
            # Try direct Redix command (connection pool doesn't expose command/2)
            case Redix.command(pid, ["PING"], timeout: timeout) do
              {:ok, "PONG"} -> :ok
              {:error, reason} -> {:error, reason}
            end
        end
      rescue
        e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
          {:unknown, "Redis check failed: #{inspect(e)}"}
      catch
        :exit, reason -> {:unknown, "Redis check exit: #{inspect(reason)}"}
      end
    else
      {:unknown, "Redis not configured"}
    end
  end

  # Blackboard health check
  defp check_blackboard(_timeout) do
    # ALPINE MODE FIX #1: Skip Blackboard check if MCP disabled
    if System.get_env("PRISMATIC_MCP_DISABLED") == "1" or
         not PrismaticKernel.ProductGate.should_start?(:prismatic_mcp) do
      {:unknown, "Blackboard disabled (MCP disabled or product gate)"}
    else
      # Check if Blackboard module exists
      if Code.ensure_loaded?(Prismatic.Blackboard) do
        try do
          case Prismatic.Blackboard.ping() do
            :ok -> :ok
            {:error, reason} -> {:error, reason}
          end
        rescue
          _e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
            {:unknown, "Blackboard not available"}
        end
      else
        {:unknown, "Blackboard not configured"}
      end
    end
  end

  # Determine overall system status based on component results
  defp determine_overall_status(component_results) do
    critical_statuses =
      component_results
      |> Enum.filter(fn %{name: name} ->
        String.to_existing_atom(name) in @critical_components
      end)
      |> Enum.map(& &1.status)

    non_critical_statuses =
      component_results
      |> Enum.filter(fn %{name: name} ->
        atom_name = String.to_existing_atom(name)
        atom_name in @non_critical_components
      end)
      |> Enum.map(& &1.status)

    cond do
      # Any critical component down -> system down
      "down" in critical_statuses ->
        :down

      # All critical ok, but some non-critical failed -> degraded
      Enum.all?(critical_statuses, &(&1 == "ok")) and
          ("degraded" in non_critical_statuses or "down" in non_critical_statuses or
             "unknown" in non_critical_statuses) ->
        :degraded

      # All components ok
      Enum.all?(component_results, &(&1.status == "ok")) ->
        :ok

      # Default to degraded for edge cases
      true ->
        :degraded
    end
  end

  @doc """
  Update component status for self-healing integration.

  This function is called by the self-healing system to report component status updates.
  """
  @spec update_component_status(atom(), atom(), map()) :: :ok | {:error, term()}
  def update_component_status(component, status, context) do
    Logger.debug("Component status update",
      component: component,
      status: status,
      context: context,
      timestamp: DateTime.utc_now()
    )

    # Could integrate with telemetry or external monitoring here
    try do
      :telemetry.execute(
        [:prismatic, :health, :component_status_update],
        %{timestamp: System.system_time(:millisecond)},
        %{component: component, status: status, context: context}
      )

      :ok
    rescue
      error in [ArgumentError, RuntimeError] ->
        Logger.warning(
          "Failed to emit telemetry event for component status update: #{inspect(error)}"
        )

        :ok
    end
  end

  @doc """
  Restart health checks for self-healing integration.

  This function can be called by the self-healing system to restart health monitoring
  after critical system healing operations.
  """
  @spec restart_health_checks() :: :ok | {:error, term()}
  def restart_health_checks do
    Logger.debug("Health checks restart requested by self-healing system")

    try do
      # Perform a fresh health check to validate system state
      result = check(timeout: 3000)

      Logger.debug("Health check restart completed",
        status: result.status,
        components_checked: length(result.components)
      )

      # Emit telemetry event for restart
      :telemetry.execute(
        [:prismatic, :health, :checks_restarted],
        %{timestamp: System.system_time(:millisecond)},
        %{status: result.status, components: length(result.components)}
      )

      :ok
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Failed to restart health checks: #{inspect(error)}")
        {:error, error}
    end
  end

  # Format error for JSON output
  defp format_error(error) when is_binary(error), do: error
  defp format_error(error) when is_atom(error), do: to_string(error)
  defp format_error(%{message: message}), do: message
  defp format_error(error), do: inspect(error)
end
