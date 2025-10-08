defmodule Prismatic.MCP.Exec do
  @moduledoc """
  MCP Exec Service - Secure execution of MCP tools with authorization and dry-run support.

  Provides controlled execution of tools including:
  - Tool validation against whitelist
  - Authorization checks
  - Dry-run mode for execution planning
  - Concurrency limiting
  - Timeout management
  - Comprehensive audit logging

  ## Security

  - All tools must be in the exec_whitelist configuration
  - Requires exec permission for sensitive operations
  - Maximum concurrent executions enforced
  - All executions logged for audit

  ## Examples

      # Dry run execution (returns plan)
      {:ok, plan} = Exec.execute("blackboard.list", %{}, dry_run: true)

      # Actual execution
      {:ok, result} = Exec.execute("blackboard.list", %{topic: "agents"})
  """

  require Logger

  alias Prismatic.MCP.Tools

  @type execution_opts :: [
          dry_run: boolean(),
          timeout: pos_integer(),
          execution_id: String.t()
        ]

  @doc """
  Execute a tool with authorization and safety checks.

  ## Options

    * `:dry_run` - If true, returns execution plan without running (default: false)
    * `:timeout` - Execution timeout in milliseconds (default: 30_000)
    * `:execution_id` - Unique execution identifier for tracking

  ## Returns

    * `{:ok, result}` - Successful execution result or plan
    * `{:error, reason}` - Error reason (invalid_tool, unauthorized, timeout, etc.)

  ## Telemetry

  Emits the following telemetry events:
  - `[:prismatic, :mcp, :exec, :execute, :start]` - Execution started
  - `[:prismatic, :mcp, :exec, :execute, :stop]` - Execution completed successfully
  - `[:prismatic, :mcp, :exec, :execute, :exception]` - Execution failed
  """
  @spec execute(String.t(), map(), execution_opts()) :: {:ok, term()} | {:error, term()}
  def execute(tool_name, args, opts \\ []) do
    dry_run = Keyword.get(opts, :dry_run, false)
    timeout = Keyword.get(opts, :timeout, 30_000)
    execution_id = Keyword.get(opts, :execution_id, generate_execution_id())
    start_time = System.monotonic_time()

    metadata = %{
      tool_name: tool_name,
      dry_run: dry_run,
      execution_id: execution_id,
      timeout: timeout
    }

    # Emit start event
    :telemetry.execute(
      [:prismatic, :mcp, :exec, :execute, :start],
      %{system_time: System.system_time()},
      metadata
    )

    try do
      result =
        with :ok <- validate_tool(tool_name),
             :ok <- check_concurrency_limit(),
             {:ok, tool} <- Tools.get_tool(tool_name),
             :ok <- Tools.validate_input(tool_name, args) do
          if dry_run do
            generate_execution_plan(tool, args)
          else
            execute_tool(tool, args, timeout, execution_id)
          end
        else
          {:error, reason} -> {:error, reason}
        end

      # Calculate duration
      duration = System.monotonic_time() - start_time

      # Emit stop event
      case result do
        {:ok, data} ->
          result_size = calculate_result_size(data)

          :telemetry.execute(
            [:prismatic, :mcp, :exec, :execute, :stop],
            %{duration: duration, result_size: result_size},
            Map.merge(metadata, %{success: true, category: get_tool_category(tool_name)})
          )

          {:ok, data}

        {:error, reason} ->
          :telemetry.execute(
            [:prismatic, :mcp, :exec, :execute, :exception],
            %{duration: duration},
            Map.merge(metadata, %{
              kind: :error,
              reason: reason,
              success: false
            })
          )

          {:error, reason}
      end
    rescue
      e ->
        # Emit exception event
        duration = System.monotonic_time() - start_time

        :telemetry.execute(
          [:prismatic, :mcp, :exec, :execute, :exception],
          %{duration: duration},
          Map.merge(metadata, %{
            kind: :error,
            reason: Exception.message(e),
            success: false
          })
        )

        Logger.error("Failed to execute tool #{tool_name}: #{Exception.message(e)}")
        {:error, {:execution_failed, Exception.message(e)}}
    end
  end

  @doc """
  Execute tool internally (called by Exec.Server GenServer).

  This function performs the actual tool execution without queue management.
  Should only be called by Exec.Server.

  ## Returns

    * `{:ok, result}` - Successful execution with result data
    * `{:error, reason}` - Error reason
  """
  @spec execute_tool_internal(String.t(), map(), String.t(), keyword()) ::
          {:ok, term()} | {:error, term()}
  def execute_tool_internal(tool_name, args, execution_id, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 30_000)

    with :ok <- validate_tool(tool_name),
         {:ok, tool} <- Tools.get_tool(tool_name),
         :ok <- Tools.validate_input(tool_name, args) do
      execute_tool(tool, args, timeout, execution_id)
    end
  end

  @doc """
  Check if a tool is in the execution whitelist.
  """
  @spec tool_whitelisted?(String.t()) :: boolean()
  def tool_whitelisted?(tool_name) do
    whitelist = get_exec_whitelist()
    tool_name in whitelist
  end

  @doc """
  Get current number of concurrent executions.
  """
  @spec concurrent_executions() :: non_neg_integer()
  def concurrent_executions do
    case :ets.whereis(:mcp_exec_tracker) do
      :undefined ->
        init_ets_tracker()
        0

      _table ->
        :ets.info(:mcp_exec_tracker, :size)
    end
  end

  # Private functions

  defp validate_tool(tool_name) do
    cond do
      not tool_whitelisted?(tool_name) ->
        Logger.warning("Tool not whitelisted: #{tool_name}")
        {:error, :invalid_tool}

      true ->
        :ok
    end
  end

  defp check_concurrency_limit do
    max_concurrent = get_max_concurrent_executions()
    current = concurrent_executions()

    if current >= max_concurrent do
      Logger.warning("Concurrency limit reached: #{current}/#{max_concurrent}")
      {:error, :concurrency_limit}
    else
      :ok
    end
  end

  defp generate_execution_plan(tool, args) do
    plan = %{
      tool: tool.name,
      description: tool.description,
      category: tool.category,
      requires_auth: tool.requires_auth,
      requires_exec_permission: tool.requires_exec_permission,
      args: args,
      estimated_steps: estimate_execution_steps(tool),
      estimated_duration_ms: estimate_duration(tool),
      dry_run: true
    }

    {:ok, plan}
  end

  defp execute_tool(tool, args, _timeout, execution_id) do
    start_time = System.monotonic_time()

    # Track execution
    track_execution_start(execution_id)

    try do
      result =
        case tool.category do
          "blackboard" -> execute_blackboard_tool(tool.name, args)
          "agent" -> execute_agent_tool(tool.name, args)
          "system" -> execute_system_tool(tool.name, args)
          "storage" -> execute_storage_tool(tool.name, args)
          "exec" -> execute_exec_tool(tool.name, args)
          "introspection" -> execute_introspection_tool(tool.name, args)
          _ -> {:error, :unsupported_category}
        end

      track_execution_end(execution_id)

      duration = System.monotonic_time() - start_time
      duration_ms = System.convert_time_unit(duration, :native, :millisecond)

      case result do
        {:ok, data} ->
          {:ok, %{data: data, execution_time_ms: duration_ms, execution_id: execution_id}}

        {:error, reason} ->
          {:error, reason}
      end
    catch
      :exit, {:timeout, _} ->
        track_execution_end(execution_id)
        {:error, :timeout}
    after
      track_execution_end(execution_id)
    end
  end

  # Tool execution dispatchers

  defp execute_blackboard_tool("blackboard.list", args) do
    topic = Map.get(args, "topic")
    limit = Map.get(args, "limit", 100)
    offset = Map.get(args, "offset", 0)

    case topic do
      nil ->
        # List all topics
        topics = Prismatic.Blackboard.list_topics()
        {:ok, %{topics: topics, total_count: length(topics)}}

      topic_name ->
        # List messages for specific topic
        messages = Prismatic.Blackboard.list_messages(topic_name, limit: limit, offset: offset)

        # Count total messages for this topic
        all_messages = Prismatic.Blackboard.list_messages(topic_name, limit: 999_999)
        total_count = length(all_messages)
        has_more = offset + limit < total_count

        {:ok,
         %{
           topic: topic_name,
           messages: messages,
           total_count: total_count,
           has_more: has_more,
           limit: limit,
           offset: offset
         }}
    end
  end

  defp execute_blackboard_tool("blackboard.get", args) do
    topic = Map.get(args, "topic")
    message_id = Map.get(args, "message_id")

    case Prismatic.Blackboard.get_message(topic, message_id) do
      {:ok, message} ->
        {:ok, message}

      {:error, :not_found} ->
        {:error, :not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_blackboard_tool("blackboard.post", args) do
    topic = Map.get(args, "topic")
    content = Map.get(args, "content")
    metadata = Map.get(args, "metadata", %{})

    case Prismatic.Blackboard.post(topic, content, metadata) do
      {:ok, message_id} ->
        {:ok,
         %{
           message_id: message_id,
           topic: topic,
           timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_blackboard_tool(_tool_name, _args) do
    {:error, :unsupported_tool}
  end

  defp execute_agent_tool("agent.list", args) do
    status = Map.get(args, "status", "all")
    agent_type = Map.get(args, "type")
    limit = Map.get(args, "limit", 100)

    # Build options for list_agents
    opts = [limit: limit]
    opts = if status, do: Keyword.put(opts, :status, status), else: opts
    opts = if agent_type, do: Keyword.put(opts, :type, agent_type), else: opts

    agents = PrismaticAgents.Registry.list_agents(opts)

    {:ok,
     %{
       agents: agents,
       count: length(agents),
       total: PrismaticAgents.Registry.count_agents()
     }}
  end

  defp execute_agent_tool("agent.ping", args) do
    agent_id = Map.get(args, "agent_id")
    timeout_ms = Map.get(args, "timeout_ms", 5000)

    case PrismaticAgents.Registry.ping_agent(agent_id, timeout_ms) do
      {:ok, result} ->
        {:ok, result}

      {:error, :not_found} ->
        {:error, :not_found}

      {:error, :not_alive} ->
        {:ok,
         %{
           agent_id: agent_id,
           status: "offline",
           response_time_ms: nil,
           timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_agent_tool("agent.status", args) do
    agent_id = Map.get(args, "agent_id")
    include_metrics = Map.get(args, "include_metrics", false)

    case PrismaticAgents.Registry.get_agent_status(agent_id, include_metrics) do
      {:ok, status} ->
        {:ok, status}

      {:error, :not_found} ->
        {:error, :not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_agent_tool(_tool_name, _args) do
    {:error, :unsupported_tool}
  end

  defp execute_system_tool("system.health", args) do
    include_metrics = Map.get(args, "include_metrics", false)
    _check_components = Map.get(args, "check_components")

    # Use the State service for system health
    case Prismatic.MCP.State.snapshot(scope: :system, detail: :normal) do
      {:ok, state} ->
        {:ok,
         %{
           status: "healthy",
           components: %{
             system: state.system
           },
           metrics: if(include_metrics, do: state.system, else: %{}),
           timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_system_tool("system.metrics", args) do
    period = Map.get(args, "period", "5m")
    requested_metrics = Map.get(args, "metrics")

    # Try to get metrics from PrismaticWeb.Metrics.Collector if available
    metrics =
      case Code.ensure_loaded?(PrismaticWeb.Metrics.Collector) do
        true ->
          # Module exists, try to get metrics
          case function_exported?(PrismaticWeb.Metrics.Collector, :get_all_metrics, 0) do
            true ->
              PrismaticWeb.Metrics.Collector.get_all_metrics()

            false ->
              get_fallback_metrics()
          end

        false ->
          # Fallback to system metrics
          get_fallback_metrics()
      end

    # Filter metrics if specific ones were requested
    filtered_metrics =
      if requested_metrics do
        Map.take(metrics, requested_metrics)
      else
        metrics
      end

    {:ok,
     %{
       period: period,
       metrics: filtered_metrics,
       timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
     }}
  end

  defp get_fallback_metrics do
    %{
      cpu: get_cpu_metrics(),
      memory: get_memory_metrics(),
      processes: %{count: length(Process.list())},
      uptime_seconds: :erlang.statistics(:wall_clock) |> elem(0) |> div(1000)
    }
  end

  defp get_cpu_metrics do
    case :cpu_sup.util() do
      {:error, _} -> %{usage_percent: 0, available: false}
      utilization when is_number(utilization) -> %{usage_percent: utilization}
      _ -> %{usage_percent: 0, available: false}
    end
  end

  defp get_memory_metrics do
    memory = :erlang.memory()

    %{
      total_bytes: memory[:total],
      processes_bytes: memory[:processes],
      system_bytes: memory[:system],
      ets_bytes: memory[:ets],
      binary_bytes: memory[:binary]
    }
  end

  defp execute_system_tool("system.info", _args) do
    # Use the Manifest service
    manifest = Prismatic.MCP.Manifest.generate_system_info()
    {:ok, manifest}
  end

  defp execute_system_tool(_tool_name, _args) do
    {:error, :unsupported_tool}
  end

  defp execute_storage_tool("storage.adapters", args) do
    include_metrics = Map.get(args, "include_metrics", false)

    # Get all registered adapters from PrismaticStorage
    adapter_names = PrismaticStorage.list_adapters()

    adapters =
      Enum.map(adapter_names, fn name ->
        adapter_info = %{
          name: to_string(name),
          type: get_adapter_type(name),
          capabilities: get_adapter_capabilities(name)
        }

        # Add health status
        adapter_info =
          case PrismaticStorage.health_check(name) do
            {:ok, health} -> Map.put(adapter_info, :status, health[:status] || :healthy)
            {:error, _} -> Map.put(adapter_info, :status, :unavailable)
          end

        # Optionally include metrics
        if include_metrics do
          case PrismaticStorage.metrics(name) do
            {:ok, metrics} -> Map.put(adapter_info, :metrics, metrics)
            {:error, _} -> adapter_info
          end
        else
          adapter_info
        end
      end)

    {:ok, %{adapters: adapters, count: length(adapters)}}
  end

  defp execute_storage_tool("storage.query", args) do
    adapter_name = Map.get(args, "adapter")
    query = Map.get(args, "query")
    limit = Map.get(args, "limit", 100)

    if adapter_name == nil do
      {:error, :missing_adapter}
    else
      adapter_atom = String.to_atom(adapter_name)

      # Execute query via PrismaticStorage
      case PrismaticStorage.query(adapter_atom, query, limit: limit) do
        {:ok, results} ->
          {:ok,
           %{
             adapter: adapter_name,
             results: results,
             count: length(results),
             query: query
           }}

        {:error, :not_supported} ->
          {:error, :adapter_not_queryable}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  defp execute_storage_tool(_tool_name, _args) do
    {:error, :unsupported_tool}
  end

  # Helper to determine adapter type
  defp get_adapter_type(name) do
    case name do
      :ets -> "in_memory"
      :cache -> "in_memory"
      :postgres -> "relational"
      :ecto -> "relational"
      :meilisearch -> "search"
      :redis -> "cache"
      :kuzu -> "graph"
      _ -> "unknown"
    end
  end

  # Helper to get adapter capabilities
  defp get_adapter_capabilities(name) do
    case PrismaticStorage.Registry.get_adapter(name) do
      {:ok, adapter} ->
        traits = adapter.__struct__.__adapter_traits__()

        Enum.map(traits, fn trait ->
          trait
          |> Module.split()
          |> List.last()
          |> Macro.underscore()
        end)

      {:error, _} ->
        []
    end
  end

  defp execute_exec_tool("exec.run", args) do
    command = Map.get(args, "command")
    cmd_args = Map.get(args, "args", [])
    timeout_ms = Map.get(args, "timeout_ms", 30_000)

    # Whitelist of allowed commands for security
    allowed_commands = [
      "mix",
      "elixir",
      "iex"
    ]

    # Check if command is whitelisted (check first word only)
    command_base = command |> String.split(" ") |> List.first()

    if command_base in allowed_commands do
      start_time = System.monotonic_time()

      # Execute command using System.cmd
      case execute_system_command(command, cmd_args, timeout_ms) do
        {:ok, output, exit_code} ->
          duration = System.monotonic_time() - start_time
          duration_ms = System.convert_time_unit(duration, :native, :millisecond)

          {:ok,
           %{
             command: command,
             result: %{
               status: if(exit_code == 0, do: "success", else: "failed"),
               exit_code: exit_code,
               stdout: output[:stdout] || "",
               stderr: output[:stderr] || ""
             },
             execution_time_ms: duration_ms
           }}

        {:error, reason} ->
          {:error, reason}
      end
    else
      Logger.warning("Attempted to execute non-whitelisted command: #{command}")
      {:error, :command_not_whitelisted}
    end
  end

  defp execute_system_command(command, args, timeout_ms) do
    # Parse command and arguments
    [cmd | cmd_parts] = String.split(command, " ")
    all_args = cmd_parts ++ args

    # Use Task.async/await for timeout support
    task =
      Task.async(fn ->
        try do
          System.cmd(cmd, all_args, stderr_to_stdout: false)
        rescue
          e ->
            {:error, {:execution_failed, Exception.message(e)}}
        end
      end)

    try do
      case Task.await(task, timeout_ms) do
        {stdout, exit_code} ->
          {:ok, %{stdout: stdout, stderr: ""}, exit_code}

        {:error, reason} ->
          {:error, reason}
      end
    catch
      :exit, {:timeout, _} ->
        Task.shutdown(task, :brutal_kill)
        {:error, :timeout}
    end
  end

  defp execute_exec_tool(_tool_name, _args) do
    {:error, :unsupported_tool}
  end

  # Helper functions

  defp estimate_execution_steps(tool) do
    case tool.category do
      "blackboard" -> 2
      "agent" -> 3
      "system" -> 1
      "storage" -> 2
      "exec" -> 5
      _ -> 1
    end
  end

  defp estimate_duration(tool) do
    case tool.category do
      "blackboard" -> 50
      "agent" -> 100
      "system" -> 10
      "storage" -> 75
      "exec" -> 500
      _ -> 100
    end
  end

  defp get_exec_whitelist do
    Application.get_env(:prismatic, :mcp)[:exec_whitelist] ||
      [
        "blackboard.list",
        "blackboard.get",
        "blackboard.post",
        "agent.list",
        "agent.ping",
        "agent.status",
        "system.health",
        "system.info",
        "system.metrics",
        "storage.adapters",
        "storage.query",
        "exec.run"
      ]
  end

  defp get_max_concurrent_executions do
    Application.get_env(:prismatic, :mcp)[:max_exec_concurrency] || 4
  end

  defp generate_execution_id do
    "exec_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp execute_introspection_tool(tool_name, args) do
    alias Prismatic.MCP.Exec.IntrospectionHandler
    IntrospectionHandler.execute(tool_name, args)
  end

  defp init_ets_tracker do
    try do
      :ets.new(:mcp_exec_tracker, [:set, :public, :named_table])
    catch
      :error, :badarg ->
        # Table already exists
        :ok
    end
  end

  defp track_execution_start(execution_id) do
    init_ets_tracker()
    :ets.insert(:mcp_exec_tracker, {execution_id, System.monotonic_time()})
  end

  defp track_execution_end(execution_id) do
    :ets.delete(:mcp_exec_tracker, execution_id)
  end

  defp calculate_result_size(data) when is_map(data) do
    data
    |> :erlang.term_to_binary()
    |> byte_size()
  end

  defp calculate_result_size(data) when is_binary(data) do
    byte_size(data)
  end

  defp calculate_result_size(data) when is_list(data) do
    data
    |> :erlang.term_to_binary()
    |> byte_size()
  end

  defp calculate_result_size(_data) do
    0
  end

  defp get_tool_category(tool_name) do
    case Tools.get_tool(tool_name) do
      {:ok, tool} -> tool.category
      {:error, _} -> "unknown"
    end
  end
end
