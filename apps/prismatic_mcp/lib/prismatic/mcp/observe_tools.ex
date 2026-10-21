defmodule Prismatic.MCP.ObserveTools do
  @moduledoc """
  Observe category MCP tools for platform monitoring and introspection.

  Provides 5 core observation tools:
  1. observe.logs - Stream application logs with real-time filtering
  2. observe.metrics - Real-time platform metrics collection
  3. observe.processes - Monitor OTP processes and supervisors
  4. observe.network - Network connections and health monitoring
  5. observe.dependencies - Dependency versions and vulnerability scanning

  All tools are read-only with mcp:observe authorization scope.

  Only `observe.processes` is served over stdio (`Prismatic.MCP.Executor.list_tools/0`,
  #1414); it reads the live VM, including the supervision trees. The other four still
  fill parts of their output with placeholder values, so they are reachable only through
  `Prismatic.MCP.Foundation.all_tool_specs/0`.
  """

  alias Prismatic.MCP.ToolSpec
  require Logger

  # observe.processes lists at most this many children per top supervisor; a dynamic
  # supervisor can hold thousands. The full count is in the tree's :counts.
  @tree_child_limit 50
  # Bound on each count_children/which_children call: Supervisor.count_children/1 waits
  # forever, so one busy supervisor would block the whole tool past the Executor timeout.
  @tree_call_timeout_ms 2_000

  @doc """
  Returns all observe category tool specs keyed by name.
  """
  @spec tool_specs() :: %{String.t() => ToolSpec.t()}
  def tool_specs do
    [
      spec_observe_logs(),
      spec_observe_metrics(),
      spec_observe_processes(),
      spec_observe_network(),
      spec_observe_dependencies()
    ]
    |> Map.new(fn spec -> {spec.name, spec} end)
  end

  # ===========================================================================
  # 1. observe.logs
  # ===========================================================================

  defp spec_observe_logs do
    ToolSpec.new(
      "observe.logs",
      "Stream application logs with real-time filtering and pattern matching",
      &observe_logs/1,
      category: :observe,
      taxonomy_category: :observe,
      read_only?: true,
      timeout_ms: 30_000,
      auth_scope: "mcp:observe",
      audit_class: :log,
      tags: ["logs", "monitoring", "streaming", "observe"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "level" => %{
            "type" => "string",
            "enum" => [
              "emergency",
              "alert",
              "critical",
              "error",
              "warning",
              "notice",
              "info",
              "debug"
            ],
            "description" => "Minimum log level to show",
            "default" => "info"
          },
          "limit" => %{
            "type" => "integer",
            "minimum" => 1,
            "maximum" => 1000,
            "description" => "Maximum number of log entries to return",
            "default" => 100
          },
          "grep" => %{
            "type" => "string",
            "description" => "Filter pattern (substring or regex)",
            "maxLength" => 500
          },
          "since" => %{
            "type" => "string",
            "description" => "ISO8601 timestamp to start from",
            "format" => "date-time"
          },
          "follow" => %{
            "type" => "boolean",
            "description" => "Stream live logs (limits response size)",
            "default" => false
          }
        }
      }
    )
  end

  @doc false
  @spec observe_logs(map()) :: {:ok, map()}
  def observe_logs(params) do
    level = Map.get(params, "level", "info")
    limit = Map.get(params, "limit", 100)
    grep = Map.get(params, "grep")
    since = Map.get(params, "since")
    follow = Map.get(params, "follow", false)

    try do
      # Get recent log entries from Logger backend
      entries = collect_log_entries(level, limit, grep, since, follow)

      {:ok,
       %{
         level_filter: level,
         entries_returned: length(entries),
         entries: entries,
         follow_mode: follow,
         timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
         truncated: length(entries) >= limit
       }}
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("observe.logs execution failed", error: inspect(error))
        {:error, "Log collection failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # 2. observe.metrics
  # ===========================================================================

  defp spec_observe_metrics do
    ToolSpec.new(
      "observe.metrics",
      "Real-time platform metrics: memory, processes, schedulers, telemetry",
      &observe_metrics/1,
      category: :observe,
      taxonomy_category: :observe,
      read_only?: true,
      timeout_ms: 10_000,
      auth_scope: "mcp:observe",
      audit_class: :log,
      tags: ["metrics", "telemetry", "performance", "observe"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "include_memory" => %{
            "type" => "boolean",
            "description" => "Include detailed memory breakdown",
            "default" => true
          },
          "include_processes" => %{
            "type" => "boolean",
            "description" => "Include process count and top consumers",
            "default" => true
          },
          "include_schedulers" => %{
            "type" => "boolean",
            "description" => "Include scheduler utilization",
            "default" => true
          },
          "include_telemetry" => %{
            "type" => "boolean",
            "description" => "Include recent telemetry events",
            "default" => false
          },
          "top_processes" => %{
            "type" => "integer",
            "minimum" => 0,
            "maximum" => 100,
            "description" => "Number of top memory/reduction processes to include",
            "default" => 10
          }
        }
      }
    )
  end

  @doc false
  @spec observe_metrics(map()) :: {:ok, map()}
  def observe_metrics(params) do
    include_memory = Map.get(params, "include_memory", true)
    include_processes = Map.get(params, "include_processes", true)
    include_schedulers = Map.get(params, "include_schedulers", true)
    include_telemetry = Map.get(params, "include_telemetry", false)
    top_processes = Map.get(params, "top_processes", 10)

    try do
      metrics = %{
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        node: node() |> to_string(),
        uptime_seconds: uptime_seconds()
      }

      metrics =
        if include_memory, do: Map.put(metrics, :memory, collect_memory_metrics()), else: metrics

      metrics =
        if include_processes,
          do: Map.put(metrics, :processes, collect_process_metrics(top_processes)),
          else: metrics

      metrics =
        if include_schedulers,
          do: Map.put(metrics, :schedulers, collect_scheduler_metrics()),
          else: metrics

      metrics =
        if include_telemetry,
          do: Map.put(metrics, :telemetry, collect_telemetry_metrics()),
          else: metrics

      {:ok, metrics}
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("observe.metrics execution failed", error: inspect(error))
        {:error, "Metrics collection failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # 3. observe.processes
  # ===========================================================================

  defp spec_observe_processes do
    ToolSpec.new(
      "observe.processes",
      "Monitor OTP processes, supervisors, and application supervision trees",
      &observe_processes/1,
      category: :observe,
      taxonomy_category: :observe,
      read_only?: true,
      timeout_ms: 15_000,
      auth_scope: "mcp:observe",
      audit_class: :log,
      tags: ["processes", "supervisors", "otp", "observe"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "filter" => %{
            "type" => "string",
            "enum" => [
              "all",
              "supervisors",
              "workers",
              "applications",
              "top_memory",
              "top_reductions"
            ],
            "description" => "Process filter type",
            "default" => "all"
          },
          "limit" => %{
            "type" => "integer",
            "minimum" => 1,
            "maximum" => 500,
            "description" => "Maximum processes to return",
            "default" => 100
          },
          "include_tree" => %{
            "type" => "boolean",
            "description" => "Include supervision tree structure",
            "default" => false
          },
          "application" => %{
            "type" => "string",
            "description" => "Filter by specific application name"
          }
        }
      }
    )
  end

  @doc false
  @spec observe_processes(map()) :: {:ok, map()}
  def observe_processes(params) do
    filter = Map.get(params, "filter", "all")
    limit = Map.get(params, "limit", 100)
    include_tree = Map.get(params, "include_tree", false)
    app_filter = Map.get(params, "application")

    try do
      with :ok <- validate_application(app_filter) do
        observe_processes(filter, limit, include_tree, app_filter)
      end
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("observe.processes execution failed", error: inspect(error))
        {:error, "Process monitoring failed: #{Exception.message(error)}"}
    end
  end

  # An application filter that names no started application is an error, not an empty
  # result: otherwise a typo reads as "this application runs nothing".
  defp validate_application(nil), do: :ok

  defp validate_application(app_name) do
    started = Enum.map(Application.started_applications(), fn {app, _, _} -> to_string(app) end)

    if app_name in started do
      :ok
    else
      {:error, "Unknown or not started application: #{app_name}"}
    end
  end

  defp observe_processes(filter, limit, include_tree, app_filter) do
    processes = collect_process_info(filter, limit, app_filter)

    result = %{
      filter: filter,
      total_processes: :erlang.system_info(:process_count),
      returned_count: length(processes),
      processes: processes,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    result =
      if include_tree do
        Map.put(result, :supervision_trees, collect_supervision_trees(app_filter))
      else
        result
      end

    {:ok, result}
  end

  # ===========================================================================
  # 4. observe.network
  # ===========================================================================

  defp spec_observe_network do
    ToolSpec.new(
      "observe.network",
      "Monitor network connections, ports, and API endpoint health",
      &observe_network/1,
      category: :observe,
      taxonomy_category: :observe,
      read_only?: true,
      timeout_ms: 10_000,
      auth_scope: "mcp:observe",
      audit_class: :log,
      tags: ["network", "connections", "health", "observe"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "include_ports" => %{
            "type" => "boolean",
            "description" => "Include open ports and listeners",
            "default" => true
          },
          "include_connections" => %{
            "type" => "boolean",
            "description" => "Include active network connections",
            "default" => true
          },
          "include_health" => %{
            "type" => "boolean",
            "description" => "Include API endpoint health checks",
            "default" => true
          },
          "health_endpoints" => %{
            "type" => "array",
            "items" => %{"type" => "string"},
            "description" => "Custom endpoints to health check",
            "default" => []
          }
        }
      }
    )
  end

  @doc false
  @spec observe_network(map()) :: {:ok, map()}
  def observe_network(params) do
    include_ports = Map.get(params, "include_ports", true)
    include_connections = Map.get(params, "include_connections", true)
    include_health = Map.get(params, "include_health", true)
    health_endpoints = Map.get(params, "health_endpoints", [])

    try do
      result = %{
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      }

      result = if include_ports, do: Map.put(result, :ports, collect_port_info()), else: result

      result =
        if include_connections,
          do: Map.put(result, :connections, collect_connection_info()),
          else: result

      result =
        if include_health,
          do: Map.put(result, :health, collect_health_info(health_endpoints)),
          else: result

      {:ok, result}
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("observe.network execution failed", error: inspect(error))
        {:error, "Network monitoring failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # 5. observe.dependencies
  # ===========================================================================

  defp spec_observe_dependencies do
    ToolSpec.new(
      "observe.dependencies",
      "Track dependency versions, vulnerabilities, and outdated packages",
      &observe_dependencies/1,
      category: :observe,
      taxonomy_category: :observe,
      read_only?: true,
      timeout_ms: 20_000,
      auth_scope: "mcp:observe",
      audit_class: :log,
      tags: ["dependencies", "security", "versions", "observe"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "include_versions" => %{
            "type" => "boolean",
            "description" => "Include current and available versions",
            "default" => true
          },
          "include_security" => %{
            "type" => "boolean",
            "description" => "Include security vulnerability information",
            "default" => false
          },
          "app_filter" => %{
            "type" => "string",
            "description" => "Filter dependencies by app (umbrella projects)"
          },
          "outdated_only" => %{
            "type" => "boolean",
            "description" => "Show only outdated dependencies",
            "default" => false
          }
        }
      }
    )
  end

  @doc false
  @spec observe_dependencies(map()) :: {:ok, map()}
  def observe_dependencies(params) do
    include_versions = Map.get(params, "include_versions", true)
    include_security = Map.get(params, "include_security", false)
    app_filter = Map.get(params, "app_filter")
    outdated_only = Map.get(params, "outdated_only", false)

    try do
      deps = collect_dependency_info(include_versions, app_filter, outdated_only)

      result = %{
        total_dependencies: length(deps),
        dependencies: deps,
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        security_scan_included: include_security
      }

      result =
        if include_security do
          Map.put(result, :security, collect_security_info(deps))
        else
          result
        end

      {:ok, result}
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("observe.dependencies execution failed", error: inspect(error))
        {:error, "Dependency scanning failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # Private Helper Functions
  # ===========================================================================

  defp collect_log_entries(level, limit, grep, since, follow) do
    # Implementation would integrate with Logger backend
    # For now, return mock data structure
    level_atom = String.to_existing_atom(level)

    # Mock recent log entries
    base_entries = [
      %{
        level: :info,
        message: "MCP server started successfully",
        timestamp: DateTime.utc_now() |> DateTime.add(-30, :second) |> DateTime.to_iso8601(),
        module: "Prismatic.MCP.Application"
      },
      %{
        level: :warning,
        message: "Tool execution timeout warning",
        timestamp: DateTime.utc_now() |> DateTime.add(-15, :second) |> DateTime.to_iso8601(),
        module: "Prismatic.MCP.Executor"
      },
      %{
        level: :info,
        message: "Foundation tool executed: platform.describe",
        timestamp: DateTime.utc_now() |> DateTime.add(-5, :second) |> DateTime.to_iso8601(),
        module: "Prismatic.MCP.Foundation"
      }
    ]

    # Filter by level, grep, and since
    entries =
      base_entries
      |> Enum.filter(fn entry ->
        level_priority(entry.level) >= level_priority(level_atom)
      end)
      |> Enum.filter(fn entry ->
        if grep do
          String.contains?(entry.message, grep) or String.contains?(entry.module, grep)
        else
          true
        end
      end)
      |> Enum.filter(fn entry ->
        if since do
          case DateTime.from_iso8601(since) do
            {:ok, since_dt, _} ->
              {:ok, entry_dt, _} = DateTime.from_iso8601(entry.timestamp)
              DateTime.compare(entry_dt, since_dt) != :lt

            _ ->
              true
          end
        else
          true
        end
      end)
      |> Enum.take(limit)

    if follow do
      # In real implementation, this would set up a live stream
      entries ++
        [
          %{
            level: :info,
            message: "Live streaming mode enabled (mock)",
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
            module: "Prismatic.MCP.ObserveTools"
          }
        ]
    else
      entries
    end
  end

  defp level_priority(:emergency), do: 7
  defp level_priority(:alert), do: 6
  defp level_priority(:critical), do: 5
  defp level_priority(:error), do: 4
  defp level_priority(:warning), do: 3
  defp level_priority(:notice), do: 2
  defp level_priority(:info), do: 1
  defp level_priority(:debug), do: 0
  defp level_priority(_), do: 0

  defp collect_memory_metrics do
    memory = :erlang.memory()

    %{
      total_mb: div(memory[:total], 1_048_576),
      processes_mb: div(memory[:processes], 1_048_576),
      system_mb: div(memory[:system], 1_048_576),
      atom_mb: div(memory[:atom], 1_048_576),
      binary_mb: div(memory[:binary], 1_048_576),
      code_mb: div(memory[:code], 1_048_576),
      ets_mb: div(memory[:ets], 1_048_576)
    }
  end

  defp collect_process_metrics(top_count) do
    %{
      total_count: :erlang.system_info(:process_count),
      limit: :erlang.system_info(:process_limit),
      utilization:
        Float.round(
          :erlang.system_info(:process_count) / :erlang.system_info(:process_limit) * 100,
          1
        ),
      top_memory: collect_top_processes(:memory, top_count),
      top_reductions: collect_top_processes(:reductions, top_count)
    }
  end

  defp collect_scheduler_metrics do
    %{
      online: System.schedulers_online(),
      available: System.schedulers(),
      utilization: get_scheduler_utilization()
    }
  end

  defp collect_telemetry_metrics do
    # Mock telemetry data - in real implementation would integrate with :telemetry
    %{
      recent_events: [
        %{event: [:mcp, :tool, :execute], count: 42, avg_duration_ms: 156},
        %{event: [:mcp, :auth, :success], count: 38, avg_duration_ms: 12},
        %{event: [:phoenix, :router, :dispatch], count: 156, avg_duration_ms: 89}
      ],
      metrics_count: 3
    }
  end

  defp collect_top_processes(type, limit) do
    Process.list()
    |> Enum.map(fn pid ->
      info = Process.info(pid, [:memory, :reductions, :registered_name, :current_function])

      case info do
        nil ->
          nil

        props ->
          %{
            pid: inspect(pid),
            memory: props[:memory] || 0,
            reductions: props[:reductions] || 0,
            name: props[:registered_name] || nil,
            current_function: format_function(props[:current_function])
          }
      end
    end)
    |> Enum.filter(& &1)
    |> Enum.sort_by(
      fn proc ->
        case type do
          :memory -> proc.memory
          :reductions -> proc.reductions
        end
      end,
      :desc
    )
    |> Enum.take(limit)
  end

  defp format_function(nil), do: nil
  defp format_function({module, function, arity}), do: "#{module}.#{function}/#{arity}"

  defp get_scheduler_utilization do
    # Mock scheduler utilization - real implementation would use scheduler statistics
    Float.round(85.5, 1)
  end

  defp uptime_seconds do
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    div(uptime_ms, 1000)
  end

  defp collect_process_info(filter, limit, app_filter) do
    case filter do
      "supervisors" -> get_supervisors(limit)
      "workers" -> get_workers(limit)
      "applications" -> get_application_processes(app_filter, limit)
      "top_memory" -> collect_top_processes(:memory, limit)
      "top_reductions" -> collect_top_processes(:reductions, limit)
      _ -> get_all_processes(limit)
    end
  end

  # Why (#1414): observe.processes is served over stdio as the supervision-tree tool, so
  # every filter reads the live VM. The "supervisors" filter matched {Supervisor, _, _},
  # which no process ever has, and "workers" and "applications" returned a hard-coded [].
  defp get_supervisors(limit) do
    Process.list()
    |> Stream.filter(&(process_kind(&1) == :supervisor))
    |> take_formatted(limit)
  end

  defp get_workers(limit) do
    Process.list()
    |> Stream.filter(&(process_kind(&1) == :worker))
    |> take_formatted(limit)
  end

  defp get_application_processes(nil, limit), do: get_all_processes(limit)

  defp get_application_processes(app_name, limit) do
    Process.list()
    |> Stream.filter(&(process_application(&1) == app_name))
    |> take_formatted(limit)
  end

  defp get_all_processes(limit) do
    take_formatted(Process.list(), limit)
  end

  # A process can exit between Process.list/0 and Process.info/2. It is skipped rather
  # than returned as a nil entry.
  defp take_formatted(pids, limit) do
    pids
    |> Stream.map(&format_process_info/1)
    |> Stream.reject(&is_nil/1)
    |> Enum.take(limit)
  end

  # proc_lib records a supervisor's initial call as {:supervisor, CallbackModule, 1}
  # (proc_lib:translate_initial_call/1). Any other process that proc_lib started under a
  # supervision tree carries $ancestors and is a worker.
  defp process_kind(pid) do
    case Process.info(pid, :dictionary) do
      {:dictionary, dict} -> classify_dictionary(dict)
      nil -> :gone
    end
  end

  defp classify_dictionary(dict) do
    cond do
      match?({_, {:supervisor, _, _}}, List.keyfind(dict, :"$initial_call", 0)) -> :supervisor
      List.keymember?(dict, :"$ancestors", 0) -> :worker
      true -> :other
    end
  end

  # Compared as strings so a caller-supplied name never creates an atom.
  defp process_application(pid) do
    case :application.get_application(pid) do
      {:ok, app} -> Atom.to_string(app)
      :undefined -> nil
    end
  end

  defp format_process_info(pid) do
    case Process.info(pid, [:registered_name, :memory, :message_queue_len, :current_function]) do
      nil ->
        nil

      info ->
        %{
          pid: inspect(pid),
          name: info[:registered_name],
          memory: info[:memory],
          message_queue_len: info[:message_queue_len],
          current_function: format_function(info[:current_function])
        }
    end
  end

  # The live supervision trees (#1414): each started application's top supervisor
  # (:application.get_supervisor/1) with the child counts and children it reports itself.
  # An application without a supervisor (a library) is listed by name. A supervisor that
  # does not answer is listed under :unreadable with the reason, never dropped or shown as
  # an empty tree.
  defp collect_supervision_trees(app_filter) do
    results =
      Application.started_applications()
      |> Enum.map(fn {app, _description, _vsn} -> app end)
      |> Enum.filter(&(is_nil(app_filter) or Atom.to_string(&1) == app_filter))
      |> Enum.map(&application_tree/1)

    %{
      applications: for({:ok, tree} <- results, do: tree),
      library_applications: for({:library, app} <- results, do: app),
      unreadable: for({:error, info} <- results, do: info)
    }
  end

  defp application_tree(app) do
    case :application.get_supervisor(app) do
      {:ok, pid} -> supervisor_tree(app, pid)
      :undefined -> {:library, app}
    end
  end

  # Only a process that proc_lib started as a supervisor is asked for its children: a
  # plain GenServer as an application's top process could crash on the unexpected call.
  defp supervisor_tree(app, pid) do
    case process_kind(pid) do
      :supervisor -> read_supervisor_tree(app, pid)
      kind -> {:error, %{name: app, pid: inspect(pid), reason: "top process is #{kind}"}}
    end
  end

  # :supervisor and DynamicSupervisor both answer :count_children and :which_children.
  # The calls are bounded, so a busy supervisor costs at most @tree_call_timeout_ms each.
  defp read_supervisor_tree(app, pid) do
    counts = Map.new(GenServer.call(pid, :count_children, @tree_call_timeout_ms))
    children = GenServer.call(pid, :which_children, @tree_call_timeout_ms)

    {:ok,
     %{
       name: app,
       supervisor: registered_name(pid),
       pid: inspect(pid),
       status: :running,
       counts: Map.take(counts, [:specs, :active, :supervisors, :workers]),
       children: children |> Enum.take(@tree_child_limit) |> Enum.map(&child_summary/1),
       children_truncated: length(children) > @tree_child_limit
     }}
  catch
    # The supervisor exited, or timed out, between get_supervisor/1 and the call.
    # ZERO:CATCH_EXIT_OK - not hidden: the app is listed under :unreadable with the reason
    :exit, reason -> {:error, %{name: app, pid: inspect(pid), reason: inspect(reason)}}
  end

  defp child_summary({id, child, type, _modules}) do
    %{id: inspect(id), pid: inspect(child), type: type}
  end

  defp registered_name(pid) do
    case Process.info(pid, :registered_name) do
      {:registered_name, name} when is_atom(name) -> inspect(name)
      _unnamed_or_gone -> nil
    end
  end

  defp collect_port_info do
    ports = Port.list()

    %{
      total_ports: length(ports),
      tcp_listeners: get_tcp_listeners(),
      udp_sockets: get_udp_sockets()
    }
  end

  defp get_tcp_listeners do
    # Mock TCP listeners - real implementation would use :inet.i() or similar
    [
      %{port: 4000, address: "0.0.0.0", type: "HTTP", status: "listening"},
      %{port: 4001, address: "127.0.0.1", type: "HTTP", status: "listening"}
    ]
  end

  defp get_udp_sockets do
    # Mock UDP sockets
    []
  end

  defp collect_connection_info do
    # Mock connection information
    %{
      active_connections: 12,
      total_connections: 156,
      connection_types: %{
        http: 10,
        websocket: 2
      }
    }
  end

  defp collect_health_info(custom_endpoints) do
    # Default health endpoints for Prismatic Platform
    default_endpoints = [
      "http://localhost:4000/api/health",
      "http://localhost:4000/api/mcp/describe"
    ]

    endpoints = default_endpoints ++ custom_endpoints

    health_checks = Enum.map(endpoints, &check_endpoint_health/1)

    %{
      endpoints_checked: length(health_checks),
      healthy: Enum.count(health_checks, fn check -> check.status == "healthy" end),
      unhealthy: Enum.count(health_checks, fn check -> check.status != "healthy" end),
      checks: health_checks
    }
  end

  defp check_endpoint_health(endpoint) do
    # Mock health check - real implementation would make HTTP requests
    %{
      endpoint: endpoint,
      status: "healthy",
      response_time_ms: rem(System.unique_integer([:positive]), 200) + 1,
      last_checked: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  defp collect_dependency_info(include_versions, app_filter, outdated_only) do
    # Mock dependency information - real implementation would parse mix.lock
    mock_deps = [
      %{
        name: "jason",
        current_version: "1.4.1",
        latest_version: "1.4.1",
        outdated: false,
        app: "prismatic_mcp"
      },
      %{
        name: "req",
        current_version: "0.4.5",
        latest_version: "0.5.2",
        outdated: true,
        app: "prismatic_mcp"
      },
      %{
        name: "phoenix",
        current_version: "1.7.10",
        latest_version: "1.7.14",
        outdated: true,
        app: "prismatic_web"
      }
    ]

    deps =
      if app_filter do
        Enum.filter(mock_deps, fn dep -> dep.app == app_filter end)
      else
        mock_deps
      end

    deps =
      if outdated_only do
        Enum.filter(deps, fn dep -> dep.outdated end)
      else
        deps
      end

    if include_versions do
      deps
    else
      Enum.map(deps, fn dep ->
        Map.drop(dep, [:current_version, :latest_version])
      end)
    end
  end

  defp collect_security_info(_deps) do
    # Mock security vulnerability information
    %{
      scan_date: DateTime.utc_now() |> DateTime.to_iso8601(),
      vulnerabilities_found: 0,
      scan_provider: "mock",
      vulnerabilities: []
    }
  end
end
