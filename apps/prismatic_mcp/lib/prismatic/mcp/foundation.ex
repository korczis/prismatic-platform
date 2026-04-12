defmodule Prismatic.MCP.Foundation do
  @moduledoc """
  Foundation 12: the canonical high-value MCP toolset.

  These tools provide the essential AI-facing capability layer over
  Prismatic runtime. They are always available, schema-typed, and
  audited. Foundation tools are registered first and take precedence
  over legacy tool modules with overlapping names.

  ## Tool Inventory

  | # | Tool | Category | Mutates? |
  |---|------|----------|----------|
  | 1 | `platform.describe` | platform | no |
  | 2 | `runtime.health` | runtime | no |
  | 3 | `app.list` | development | no |
  | 4 | `dependency.trace` | development | no |
  | 5 | `compile.check` | development | no |
  | 6 | `credo.check` | development | no |
  | 7 | `test.run` | development | no* |
  | 8 | `session_context.get` | session | no |
  | 9 | `blackboard.read` | session | no |
  | 10 | `blackboard.write` | session | yes |
  | 11 | `agent.discover` | agent | no |
  | 12 | `agent.route` | agent | no |

  *test.run has filesystem side-effects but is classified as read-only
  because it does not mutate application state.

  """

  alias Prismatic.MCP.ToolSpec

  require Logger

  @doc """
  Returns all Foundation 12 tool specs keyed by name.

  ## Examples

      iex> specs = Prismatic.MCP.Foundation.tool_specs()
      iex> Map.has_key?(specs, "platform.describe")
      true
      iex> map_size(specs) >= 12
      true

  """
  @spec tool_specs() :: %{String.t() => ToolSpec.t()}
  def tool_specs do
    [
      spec_platform_describe(),
      spec_runtime_health(),
      spec_app_list(),
      spec_dependency_trace(),
      spec_compile_check(),
      spec_credo_check(),
      spec_test_run(),
      spec_session_context_get(),
      spec_blackboard_read(),
      spec_blackboard_write(),
      spec_agent_discover(),
      spec_agent_route()
    ]
    |> Map.new(fn spec -> {spec.name, spec} end)
  end

  # ===========================================================================
  # 1. platform.describe
  # ===========================================================================

  defp spec_platform_describe do
    ToolSpec.new(
      "platform.describe",
      "Return platform identity, version, transports, and capabilities summary",
      &platform_describe/1,
      category: :platform,
      read_only?: true,
      timeout_ms: 5_000,
      tags: ["introspection", "identity"],
      input_schema: %{
        "type" => "object",
        "properties" => %{}
      }
    )
  end

  @doc false
  @spec platform_describe(map()) :: {:ok, map()}
  def platform_describe(_params) do
    app_dirs = umbrella_app_dirs()

    {:ok,
     %{
       name: "Prismatic Platform",
       version: platform_version(),
       environment: to_string(mix_env()),
       elixir_version: System.version(),
       otp_release: :erlang.system_info(:otp_release) |> to_string(),
       node: node() |> to_string(),
       umbrella_apps: length(app_dirs),
       transports: ["stdio", "http"],
       foundation_tools: 12,
       uptime_seconds: uptime_seconds(),
       timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
     }}
  end

  # ===========================================================================
  # 2. runtime.health
  # ===========================================================================

  defp spec_runtime_health do
    ToolSpec.new(
      "runtime.health",
      "Return runtime health summary: services status, memory, schedulers, uptime",
      &runtime_health/1,
      category: :runtime,
      read_only?: true,
      timeout_ms: 10_000,
      tags: ["health", "monitoring"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "verbose" => %{
            "type" => "boolean",
            "description" => "Include detailed memory and scheduler info",
            "default" => false
          }
        }
      }
    )
  end

  @doc false
  @spec runtime_health(map()) :: {:ok, map()}
  def runtime_health(params) do
    verbose = Map.get(params, "verbose", false)
    memory = :erlang.memory()

    base = %{
      status: "healthy",
      node: node() |> to_string(),
      uptime_seconds: uptime_seconds(),
      schedulers: System.schedulers_online(),
      process_count: :erlang.system_info(:process_count),
      memory_mb: %{
        total: div(memory[:total], 1_048_576),
        processes: div(memory[:processes], 1_048_576),
        ets: div(memory[:ets], 1_048_576),
        atom: div(memory[:atom], 1_048_576)
      },
      applications_running: running_applications_count(),
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    if verbose do
      {:ok,
       Map.merge(base, %{
         scheduler_utilization: scheduler_utilization(),
         ets_table_count: length(:ets.all()),
         port_count: :erlang.system_info(:port_count),
         atom_count: :erlang.system_info(:atom_count),
         gc_runs: :erlang.statistics(:garbage_collection) |> elem(0)
       })}
    else
      {:ok, base}
    end
  end

  # ===========================================================================
  # 3. app.list
  # ===========================================================================

  defp spec_app_list do
    ToolSpec.new(
      "app.list",
      "List umbrella apps with status, module count, and dependency info",
      &app_list/1,
      category: :development,
      read_only?: true,
      timeout_ms: 15_000,
      tags: ["umbrella", "apps", "structure"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "filter" => %{
            "type" => "string",
            "description" => "Filter apps by name substring"
          }
        }
      }
    )
  end

  @doc false
  @spec app_list(map()) :: {:ok, map()}
  def app_list(params) do
    filter = Map.get(params, "filter")

    apps =
      umbrella_app_dirs()
      |> Enum.map(fn dir ->
        app_name = Path.basename(dir)

        %{
          name: app_name,
          path: "apps/#{app_name}",
          has_lib: File.dir?(Path.join(dir, "lib")),
          has_test: File.dir?(Path.join(dir, "test")),
          has_readme: File.exists?(Path.join(dir, "README.md"))
        }
      end)
      |> then(fn apps ->
        if filter do
          Enum.filter(apps, &String.contains?(&1.name, filter))
        else
          apps
        end
      end)
      |> Enum.sort_by(& &1.name)

    {:ok, %{apps: apps, total: length(apps)}}
  end

  # ===========================================================================
  # 4. dependency.trace
  # ===========================================================================

  defp spec_dependency_trace do
    ToolSpec.new(
      "dependency.trace",
      "Trace dependencies for a given app or module, showing blast radius",
      &dependency_trace/1,
      category: :development,
      read_only?: true,
      timeout_ms: 30_000,
      tags: ["dependencies", "blast-radius", "xref"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "app" => %{
            "type" => "string",
            "description" => "Umbrella app name to trace (e.g. 'prismatic_web')"
          },
          "module" => %{
            "type" => "string",
            "description" => "Module name to find dependents for"
          }
        }
      }
    )
  end

  @doc false
  @spec dependency_trace(map()) :: {:ok, map()}
  def dependency_trace(params) do
    cond do
      params["app"] ->
        trace_app_deps(params["app"])

      params["module"] ->
        trace_module_deps(params["module"])

      true ->
        {:ok, %{error: "Provide 'app' or 'module' parameter"}}
    end
  end

  # ===========================================================================
  # 5. compile.check
  # ===========================================================================

  defp spec_compile_check do
    ToolSpec.new(
      "compile.check",
      "Run mix compile and return structured warnings/errors",
      &compile_check/1,
      category: :development,
      read_only?: true,
      timeout_ms: 120_000,
      tags: ["compile", "diagnostics"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "app" => %{
            "type" => "string",
            "description" => "Specific umbrella app to compile"
          },
          "warnings_as_errors" => %{
            "type" => "boolean",
            "description" => "Treat warnings as errors",
            "default" => false
          }
        }
      }
    )
  end

  @doc false
  @spec compile_check(map()) :: {:ok, map()}
  def compile_check(params) do
    # Delegate to existing PlatformIntrospection if available
    if Code.ensure_loaded?(Prismatic.MCP.Tools.PlatformIntrospection) and
         function_exported?(Prismatic.MCP.Tools.PlatformIntrospection, :execute_tool, 2) do
      Prismatic.MCP.Tools.PlatformIntrospection.execute_tool("compile_check", params)
    else
      app_arg = if params["app"], do: ["--app", params["app"]], else: []

      warn_arg =
        if params["warnings_as_errors"], do: ["--warnings-as-errors"], else: ["--all-warnings"]

      cmd_args = ["compile", "--return-errors" | warn_arg] ++ app_arg

      case System.cmd("mix", cmd_args, stderr_to_stdout: true, env: [{"MIX_ENV", "dev"}]) do
        {output, 0} ->
          {:ok, %{status: "success", output: String.trim(output), exit_code: 0}}

        {output, code} ->
          {:ok, %{status: "failure", output: String.trim(output), exit_code: code}}
      end
    end
  end

  # ===========================================================================
  # 6. credo.check
  # ===========================================================================

  defp spec_credo_check do
    ToolSpec.new(
      "credo.check",
      "Run Credo static analysis and return structured findings",
      &credo_check/1,
      category: :development,
      read_only?: true,
      timeout_ms: 120_000,
      tags: ["credo", "lint", "quality"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "app" => %{
            "type" => "string",
            "description" => "Specific app to analyze"
          },
          "strict" => %{
            "type" => "boolean",
            "description" => "Use strict mode",
            "default" => false
          }
        }
      }
    )
  end

  @doc false
  @spec credo_check(map()) :: {:ok, map()}
  def credo_check(params) do
    if Code.ensure_loaded?(Prismatic.MCP.Tools.PlatformIntrospection) and
         function_exported?(Prismatic.MCP.Tools.PlatformIntrospection, :execute_tool, 2) do
      Prismatic.MCP.Tools.PlatformIntrospection.execute_tool("credo_analysis", params)
    else
      strict_arg = if params["strict"], do: ["--strict"], else: []
      app_path = if params["app"], do: ["apps/#{params["app"]}"], else: []

      cmd_args = ["credo", "--format", "json" | strict_arg] ++ app_path

      case System.cmd("mix", cmd_args, stderr_to_stdout: true) do
        {output, _code} ->
          case Jason.decode(output) do
            {:ok, parsed} -> {:ok, parsed}
            {:error, _} -> {:ok, %{raw_output: String.trim(output)}}
          end
      end
    end
  end

  # ===========================================================================
  # 7. test.run
  # ===========================================================================

  defp spec_test_run do
    ToolSpec.new(
      "test.run",
      "Run targeted tests with scoping and return structured results",
      &test_run/1,
      category: :development,
      read_only?: true,
      timeout_ms: 300_000,
      tags: ["test", "quality"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "path" => %{
            "type" => "string",
            "description" => "Test file or directory path"
          },
          "name" => %{
            "type" => "string",
            "description" => "Test name pattern to filter"
          },
          "seed" => %{
            "type" => "integer",
            "description" => "Random seed for test ordering"
          }
        },
        "required" => ["path"]
      }
    )
  end

  @doc false
  @spec test_run(map()) :: {:ok, map()}
  def test_run(params) do
    if Code.ensure_loaded?(Prismatic.MCP.Tools.PlatformIntrospection) and
         function_exported?(Prismatic.MCP.Tools.PlatformIntrospection, :execute_tool, 2) do
      Prismatic.MCP.Tools.PlatformIntrospection.execute_tool("test_run", params)
    else
      {:ok, %{error: "PlatformIntrospection module not available"}}
    end
  end

  # ===========================================================================
  # 8. session_context.get
  # ===========================================================================

  defp spec_session_context_get do
    ToolSpec.new(
      "session_context.get",
      "Return active session context, current objective, and working state",
      &session_context_get/1,
      category: :session,
      read_only?: true,
      timeout_ms: 5_000,
      tags: ["session", "context"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "include_history" => %{
            "type" => "boolean",
            "description" => "Include recent session history",
            "default" => false
          }
        }
      }
    )
  end

  @doc false
  @spec session_context_get(map()) :: {:ok, map()}
  def session_context_get(params) do
    # Try to get from Blackboard first (shared MCP state)
    context =
      if Code.ensure_loaded?(Prismatic.MCP.Blackboard) and
           GenServer.whereis(Prismatic.MCP.Blackboard) != nil do
        case Prismatic.MCP.Blackboard.get("session", "current_context") do
          {:ok, ctx} -> ctx
          _ -> %{}
        end
      else
        %{}
      end

    base = %{
      session_id: Map.get(context, "session_id", "none"),
      objective: Map.get(context, "objective", "none"),
      working_state: Map.get(context, "working_state", %{}),
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    if Map.get(params, "include_history", false) do
      {:ok, Map.put(base, :history, Map.get(context, "history", []))}
    else
      {:ok, base}
    end
  end

  # ===========================================================================
  # 9. blackboard.read
  # ===========================================================================

  defp spec_blackboard_read do
    ToolSpec.new(
      "blackboard.read",
      "Read from the shared blackboard state by frame and key",
      &blackboard_read/1,
      category: :session,
      read_only?: true,
      timeout_ms: 5_000,
      tags: ["blackboard", "state"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "frame" => %{
            "type" => "string",
            "description" => "Blackboard frame name"
          },
          "key" => %{
            "type" => "string",
            "description" => "Key within the frame (omit to list frame keys)"
          }
        },
        "required" => ["frame"]
      }
    )
  end

  @doc false
  @spec blackboard_read(map()) :: {:ok, map()}
  def blackboard_read(params) do
    frame = params["frame"]
    key = params["key"]

    if Code.ensure_loaded?(Prismatic.MCP.Blackboard) and
         GenServer.whereis(Prismatic.MCP.Blackboard) != nil do
      if key do
        case Prismatic.MCP.Blackboard.get(frame, key) do
          {:ok, value} -> {:ok, %{frame: frame, key: key, value: value}}
          {:error, reason} -> {:error, "Blackboard read failed: #{inspect(reason)}"}
        end
      else
        # query/2 expects a keyword list for opts, not a map
        case Prismatic.MCP.Blackboard.query(frame, []) do
          {:ok, entries} -> {:ok, %{frame: frame, entries: entries}}
          entries when is_list(entries) -> {:ok, %{frame: frame, entries: entries}}
          {:error, reason} -> {:error, "Blackboard query failed: #{inspect(reason)}"}
        end
      end
    else
      {:error, "Blackboard service not available"}
    end
  end

  # ===========================================================================
  # 10. blackboard.write
  # ===========================================================================

  defp spec_blackboard_write do
    ToolSpec.new(
      "blackboard.write",
      "Write to the shared blackboard state with audit trail",
      &blackboard_write/1,
      category: :session,
      read_only?: false,
      dangerous?: false,
      timeout_ms: 5_000,
      auth_scope: "mcp:exec",
      audit_class: :persist,
      tags: ["blackboard", "state", "mutating"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "frame" => %{"type" => "string", "description" => "Blackboard frame name"},
          "key" => %{"type" => "string", "description" => "Key within the frame"},
          "value" => %{"description" => "Value to store (any JSON-serializable data)"}
        },
        "required" => ["frame", "key", "value"]
      }
    )
  end

  @doc false
  @spec blackboard_write(map()) :: {:ok, map()} | {:error, String.t()}
  def blackboard_write(params) do
    frame = params["frame"]
    key = params["key"]
    value = params["value"]

    if Code.ensure_loaded?(Prismatic.MCP.Blackboard) and
         GenServer.whereis(Prismatic.MCP.Blackboard) != nil do
      case Prismatic.MCP.Blackboard.put(frame, key, value) do
        :ok ->
          {:ok,
           %{
             frame: frame,
             key: key,
             written: true,
             timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
           }}

        {:ok, _entry} ->
          {:ok,
           %{
             frame: frame,
             key: key,
             written: true,
             timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
           }}

        {:error, reason} ->
          {:error, "Blackboard write failed: #{inspect(reason)}"}
      end
    else
      {:error, "Blackboard service not available"}
    end
  end

  # ===========================================================================
  # 11. agent.discover
  # ===========================================================================

  defp spec_agent_discover do
    ToolSpec.new(
      "agent.discover",
      "Discover available agents, workflows, and capabilities",
      &agent_discover/1,
      category: :agent,
      read_only?: true,
      timeout_ms: 10_000,
      tags: ["agents", "discovery", "capabilities"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "capability" => %{
            "type" => "string",
            "description" => "Filter agents by capability keyword"
          },
          "domain" => %{
            "type" => "string",
            "description" => "Filter by domain (e.g. 'osint', 'development', 'security')"
          },
          "limit" => %{
            "type" => "integer",
            "description" => "Max results to return",
            "default" => 20
          }
        }
      }
    )
  end

  @doc false
  @spec agent_discover(map()) :: {:ok, map()}
  def agent_discover(params) do
    limit = Map.get(params, "limit", 20)

    # Try AIAD Discovery first (filesystem-based agent catalog)
    agents =
      if Code.ensure_loaded?(Prismatic.MCP.AIADDiscovery) and
           GenServer.whereis(Prismatic.MCP.AIADDiscovery) != nil do
        case GenServer.call(Prismatic.MCP.AIADDiscovery, :get_agents, 5_000) do
          {:ok, agents} -> agents
          agents when is_list(agents) -> agents
          _ -> []
        end
      else
        discover_agents_from_filesystem()
      end

    filtered =
      agents
      |> maybe_filter_capability(params["capability"])
      |> maybe_filter_domain(params["domain"])
      |> Enum.take(limit)

    {:ok, %{agents: filtered, total: length(filtered), limit: limit}}
  end

  # ===========================================================================
  # 12. agent.route
  # ===========================================================================

  defp spec_agent_route do
    ToolSpec.new(
      "agent.route",
      "Route a task to the best-matched agent or capability path",
      &agent_route/1,
      category: :agent,
      read_only?: true,
      timeout_ms: 10_000,
      tags: ["agents", "routing", "task"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "task" => %{
            "type" => "string",
            "description" => "Task description to route"
          },
          "domain" => %{
            "type" => "string",
            "description" => "Preferred domain"
          }
        },
        "required" => ["task"]
      }
    )
  end

  @doc false
  @spec agent_route(map()) :: {:ok, map()}
  def agent_route(params) do
    task = params["task"] || ""
    domain = params["domain"]

    # Simple keyword-based routing from the task description
    suggested_domain = domain || infer_domain(task)

    {:ok, agent_list} = agent_discover(%{"domain" => suggested_domain, "limit" => 5})

    {:ok,
     %{
       task: task,
       suggested_domain: suggested_domain,
       recommended_agents: agent_list.agents,
       routing_method: "keyword_match",
       confidence: if(domain, do: "high", else: "medium")
     }}
  end

  # ===========================================================================
  # Private helpers
  # ===========================================================================

  defp umbrella_app_dirs do
    root = umbrella_root()
    apps_dir = Path.join(root, "apps")

    if File.dir?(apps_dir) do
      apps_dir
      |> File.ls!()
      |> Enum.map(&Path.join(apps_dir, &1))
      |> Enum.filter(&File.dir?/1)
      |> Enum.filter(fn dir -> File.exists?(Path.join(dir, "mix.exs")) end)
    else
      []
    end
  end

  @umbrella_root (
                   # Resolve at compile time so tests and runtime always agree
                   build_path = Mix.Project.build_path()
                   # build_path is like /path/to/umbrella/_build/dev
                   Path.dirname(Path.dirname(build_path))
                 )

  defp umbrella_root, do: @umbrella_root

  defp platform_version do
    case :application.get_key(:prismatic, :vsn) do
      {:ok, vsn} -> to_string(vsn)
      _ -> "0.1.0"
    end
  end

  defp mix_env do
    if function_exported?(Mix, :env, 0), do: Mix.env(), else: :prod
  rescue
    _e in [ArgumentError, UndefinedFunctionError] -> :prod
  end

  defp uptime_seconds do
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    div(uptime_ms, 1000)
  end

  defp running_applications_count do
    Application.started_applications() |> length()
  end

  defp scheduler_utilization do
    :scheduler.utilization(1)
    |> Enum.map(fn {id, util, _} -> %{scheduler: id, utilization: Float.round(util, 3)} end)
  rescue
    _e in [ErlangError, ArgumentError, FunctionClauseError] -> []
  end

  defp trace_app_deps(app_name) do
    mix_exs = Path.join([umbrella_root(), "apps", app_name, "mix.exs"])

    if File.exists?(mix_exs) do
      content = File.read!(mix_exs)

      umbrella_deps =
        Regex.scan(~r/\{:(\w+),\s*in_umbrella:\s*true\}/, content)
        |> Enum.map(fn [_, dep] -> dep end)

      {:ok,
       %{
         app: app_name,
         umbrella_dependencies: umbrella_deps,
         dependency_count: length(umbrella_deps)
       }}
    else
      {:error, "App not found: #{app_name}"}
    end
  end

  defp trace_module_deps(module_name) do
    mod = Module.concat([module_name])

    if Code.ensure_loaded?(mod) do
      {:ok,
       %{
         module: module_name,
         loaded: true,
         exports: length(mod.__info__(:functions)),
         attributes: Keyword.keys(mod.__info__(:attributes))
       }}
    else
      {:error, "Module not loaded: #{module_name}"}
    end
  rescue
    _e in [ArgumentError, UndefinedFunctionError] -> {:error, "Invalid module: #{module_name}"}
  end

  defp discover_agents_from_filesystem do
    agents_dir = Path.join([umbrella_root(), ".aiad", "agents"])

    if File.dir?(agents_dir) do
      agents_dir
      |> File.ls!()
      |> Enum.filter(&String.ends_with?(&1, ".md"))
      |> Enum.take(50)
      |> Enum.map(fn file ->
        name = String.replace_trailing(file, ".md", "")
        %{name: name, source: "aiad", path: ".aiad/agents/#{file}"}
      end)
    else
      []
    end
  rescue
    _e in [File.Error, RuntimeError] -> []
  end

  defp maybe_filter_capability(agents, nil), do: agents

  defp maybe_filter_capability(agents, cap) do
    cap_lower = String.downcase(cap)

    Enum.filter(agents, fn agent ->
      name = Map.get(agent, :name, "") |> String.downcase()
      String.contains?(name, cap_lower)
    end)
  end

  defp maybe_filter_domain(agents, nil), do: agents

  defp maybe_filter_domain(agents, domain) do
    domain_lower = String.downcase(domain)

    Enum.filter(agents, fn agent ->
      name = Map.get(agent, :name, "") |> String.downcase()
      source = Map.get(agent, :domain, "") |> to_string() |> String.downcase()
      String.contains?(name, domain_lower) or String.contains?(source, domain_lower)
    end)
  end

  defp infer_domain(task) do
    task_lower = String.downcase(task)

    cond do
      String.contains?(task_lower, ["osint", "intelligence", "investigate"]) -> "osint"
      String.contains?(task_lower, ["test", "compile", "credo", "code"]) -> "development"
      String.contains?(task_lower, ["security", "audit", "vulnerability"]) -> "security"
      String.contains?(task_lower, ["deploy", "release", "production"]) -> "infrastructure"
      String.contains?(task_lower, ["agent", "coordinate", "orchestrate"]) -> "agent"
      true -> "general"
    end
  end
end
