# TACH:EXEMPT - MCP tool with existing test coverage
# DOCS:NO_DOC_OK - MCP tool handlers with standard tool_definitions/execute_tool interface
# DOCS:NO_DOCTEST_OK - Functions require running MCP infrastructure
defmodule Prismatic.MCP.Tools.PlatformIntrospection do
  @moduledoc """
  MCP tools for deep Elixir platform introspection.

  Exposes compile-time analysis, module introspection, dependency graphs,
  and route information to Claude Code via MCP.
  """

  alias PrismaticCore.MCP.NestedMixTestGuard

  require Logger

  @doc """
  Returns tool definitions for MCP tools/list.

  ## Examples

      iex> defs = Prismatic.MCP.Tools.PlatformIntrospection.tool_definitions()
      iex> is_list(defs) and not Enum.empty?(defs)
      true

  """
  @spec tool_definitions() :: [map()]
  def tool_definitions do
    [
      %{
        "name" => "compile_check",
        "description" =>
          "Run mix compile and return structured warnings/errors with file, line, and message",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "warnings_as_errors" => %{
              "type" => "boolean",
              "description" => "Treat warnings as errors",
              "default" => false
            },
            "app" => %{
              "type" => "string",
              "description" => "Specific umbrella app to compile (e.g. 'prismatic_web')"
            }
          }
        }
      },
      %{
        "name" => "credo_analysis",
        "description" =>
          "Run Credo static analysis and return structured issues with file, line, category, and priority",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "app" => %{"type" => "string", "description" => "Specific app to analyze"},
            "strict" => %{
              "type" => "boolean",
              "description" => "Use strict mode",
              "default" => false
            }
          }
        }
      },
      %{
        "name" => "test_run",
        "description" =>
          "Run tests (excluding :integration) and return the exit code, passed, and an " <>
            "outcome: passed, failed, no_tests_executed or no_summary",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "path" => %{"type" => "string", "description" => "Test file or directory path"},
            "name" => %{"type" => "string", "description" => "Test name pattern to filter"},
            "seed" => %{"type" => "integer", "description" => "Random seed for test ordering"}
          },
          "required" => ["path"]
        }
      },
      %{
        "name" => "route_list",
        "description" =>
          "List all Phoenix routes with verb, path, controller/live_view, and action",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "filter" => %{"type" => "string", "description" => "Filter routes by path pattern"}
          }
        }
      },
      %{
        "name" => "module_info",
        "description" =>
          "Get detailed info about an Elixir module: functions, specs, docs, behaviours",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "module" => %{
              "type" => "string",
              "description" => "Full module name (e.g. 'Prismatic.MCP.Server')"
            }
          },
          "required" => ["module"]
        }
      },
      %{
        "name" => "xref_graph",
        "description" =>
          "Get module dependency graph showing compile-time and runtime dependencies",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "source" => %{
              "type" => "string",
              "description" => "Source module to get dependencies for"
            },
            "sink" => %{
              "type" => "string",
              "description" => "Target module to find reverse dependencies"
            },
            "label" => %{
              "type" => "string",
              "description" => "Dependency type: compile, runtime, or all",
              "default" => "all"
            }
          }
        }
      },
      %{
        "name" => "doctrine_check",
        "description" =>
          "Run doctrine enforcement checks (ZERO/PERF/SEAL/DOCS etc.) and return structured violations",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "pillar" => %{
              "type" => "string",
              "description" => "Specific pillar to check (zero, perf, seal, docs, etc.)"
            },
            "files" => %{
              "type" => "array",
              "items" => %{"type" => "string"},
              "description" => "Specific files to check"
            }
          }
        }
      },
      %{
        "name" => "app_list",
        "description" =>
          "List all umbrella apps with module counts, test counts, and dependency info",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{}
        }
      }
    ]
  end

  @doc """
  Execute a platform introspection tool.

  ## Examples

      iex> {:ok, result} = Prismatic.MCP.Tools.PlatformIntrospection.execute_tool("app_list", %{})
      iex> is_map(result) and Map.has_key?(result, :apps)
      true

  """
  @spec execute_tool(String.t(), map()) :: {:ok, map()} | {:error, String.t()}
  def execute_tool(tool_name, args) do
    do_execute_tool(tool_name, args)
  end

  defp do_execute_tool("compile_check", args) do
    app_arg = if args["app"], do: ["--app", args["app"]], else: []

    warn_arg =
      if args["warnings_as_errors"], do: ["--warnings-as-errors"], else: ["--all-warnings"]

    cmd_args = ["compile", "--return-errors" | warn_arg] ++ app_arg

    case System.cmd("mix", cmd_args, stderr_to_stdout: true, env: [{"MIX_ENV", "dev"}]) do
      {output, 0} ->
        {:ok, %{status: "ok", warnings: parse_compiler_output(output), exit_code: 0}}

      {output, code} ->
        {:ok, %{status: "error", warnings: parse_compiler_output(output), exit_code: code}}
    end
  end

  defp do_execute_tool("credo_analysis", args) do
    app_path = if args["app"], do: "apps/#{args["app"]}", else: "."
    strict_arg = if args["strict"], do: ["--strict"], else: []

    case System.cmd("mix", ["credo", "--format", "json" | strict_arg],
           stderr_to_stdout: true,
           cd: app_path,
           env: [{"MIX_ENV", "dev"}]
         ) do
      {output, _code} ->
        case Jason.decode(output) do
          {:ok, result} -> {:ok, result}
          {:error, _} -> {:ok, %{raw_output: String.slice(output, 0, 5000)}}
        end
    end
  end

  defp do_execute_tool("test_run", args) do
    path = args["path"] || ""
    name_args = if args["name"], do: ["--only", args["name"]], else: []
    seed_args = if args["seed"], do: ["--seed", to_string(args["seed"])], else: []

    # Why (#2111): the child runs a test suite that can call test_run (or another tool that
    # spawns `mix test`) again. The guard refuses inside such a child, marks the child, and
    # excludes :integration, so one call never fans out into a tree of BEAMs.
    case NestedMixTestGuard.run("test_run", [path | name_args ++ seed_args],
           stderr_to_stdout: true,
           env: [{"MIX_ENV", "test"}]
         ) do
      {:ok, {output, code} = result} ->
        # The child excludes :integration, and ExUnit exits 0 when every selected test was
        # excluded: `passed` needs at least one executed test, and `outcome` says which.
        outcome = NestedMixTestGuard.outcome(result)

        {:ok,
         %{
           exit_code: code,
           passed: outcome == :passed,
           outcome: outcome,
           output: String.slice(output, -3000, 3000)
         }}

      {:error, {:recursive_mix_test, %{guard: guard}}} ->
        {:error, "test_run refused: already running inside a guarded mix test child (#{guard}=1)"}
    end
  end

  defp do_execute_tool("route_list", args) do
    filter = args["filter"]

    routes =
      try do
        if Code.ensure_loaded?(PrismaticWeb.Router) and
             function_exported?(PrismaticWeb.Router, :__routes__, 0) do
          apply(PrismaticWeb.Router, :__routes__, [])
          |> Enum.map(fn route ->
            %{
              verb: route.verb |> to_string() |> String.upcase(),
              path: route.path,
              plug: inspect(route.plug),
              plug_opts: inspect(route.plug_opts)
            }
          end)
          |> then(fn routes ->
            if filter do
              Enum.filter(routes, &String.contains?(&1.path, filter))
            else
              routes
            end
          end)
        else
          []
        end
      rescue
        e in [ArgumentError, UndefinedFunctionError] ->
          Logger.warning("route_list failed: #{Exception.message(e)}")
          []
      end

    {:ok, %{routes: routes, count: length(routes)}}
  end

  defp do_execute_tool("module_info", args) do
    module_name = args["module"]

    module =
      module_name
      |> String.split(".")
      |> Enum.map(&String.to_existing_atom/1)
      |> Module.concat()

    if Code.ensure_loaded?(module) do
      functions = module.__info__(:functions)

      docs =
        case Code.fetch_docs(module) do
          {:docs_v1, _, _, _, moduledoc, _, function_docs} ->
            %{
              moduledoc: extract_doc(moduledoc),
              functions:
                function_docs
                |> Enum.map(fn
                  {{:function, name, arity}, _anno, _sig, doc, _meta} ->
                    %{name: "#{name}/#{arity}", doc: extract_doc(doc)}

                  _other ->
                    nil
                end)
                |> Enum.reject(&is_nil/1)
            }

          _ ->
            %{moduledoc: nil, functions: []}
        end

      behaviours =
        try do
          module.module_info(:attributes)
          |> Keyword.get_values(:behaviour)
          |> List.flatten()
          |> Enum.map(&inspect/1)
        rescue
          e in [ArgumentError, UndefinedFunctionError] ->
            Logger.warning("Failed to get behaviours for #{module_name}: #{Exception.message(e)}")
            []
        end

      {:ok,
       %{
         module: module_name,
         functions: Enum.map(functions, fn {name, arity} -> "#{name}/#{arity}" end),
         docs: docs,
         behaviours: behaviours
       }}
    else
      {:error, "Module #{module_name} not found or not loaded"}
    end
  end

  defp do_execute_tool("xref_graph", args) do
    extra_args = []

    extra_args =
      if args["source"], do: ["--source", args["source"] | extra_args], else: extra_args

    extra_args = if args["sink"], do: ["--sink", args["sink"] | extra_args], else: extra_args
    label = args["label"] || "all"
    extra_args = ["--label", label | extra_args]

    case System.cmd("mix", ["xref", "graph", "--format", "stats" | extra_args],
           stderr_to_stdout: true
         ) do
      {output, _code} ->
        {:ok, %{output: String.slice(output, 0, 5000)}}
    end
  end

  defp do_execute_tool("doctrine_check", args) do
    pillar_args = if args["pillar"], do: ["--pillar", args["pillar"]], else: []

    file_args =
      if args["files"] do
        ["--files" | args["files"]]
      else
        ["--changed"]
      end

    case System.cmd(
           "mix",
           ["check.doctrines" | pillar_args ++ file_args ++ ["--format", "json"]],
           stderr_to_stdout: true,
           env: [{"MIX_ENV", "dev"}]
         ) do
      {output, code} ->
        case Jason.decode(output) do
          {:ok, result} -> {:ok, result}
          {:error, _} -> {:ok, %{exit_code: code, raw_output: String.slice(output, 0, 5000)}}
        end
    end
  end

  defp do_execute_tool("app_list", _args) do
    apps =
      Path.wildcard("apps/*/mix.exs")
      |> Enum.map(fn mix_path ->
        app_dir = Path.dirname(mix_path)
        app_name = Path.basename(app_dir)

        lib_files = Path.wildcard("#{app_dir}/lib/**/*.ex") |> length()
        test_files = Path.wildcard("#{app_dir}/test/**/*.exs") |> length()

        %{
          name: app_name,
          lib_files: lib_files,
          test_files: test_files
        }
      end)
      |> Enum.sort_by(& &1.name)

    {:ok, %{apps: apps, count: length(apps)}}
  end

  defp do_execute_tool(unknown, _args) do
    {:error, "Unknown tool: #{unknown}"}
  end

  # Private helpers

  @spec parse_compiler_output(String.t()) :: [map()]
  defp parse_compiler_output(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "warning:"))
    |> Enum.map(fn line ->
      case Regex.run(~r/([^:]+):(\d+)(?::(\d+))?: warning: (.+)/, line) do
        [_, file, line_num, col, message] ->
          %{
            file: file,
            line: String.to_integer(line_num),
            column: String.to_integer(col),
            message: message
          }

        [_, file, line_num, message] ->
          %{file: file, line: String.to_integer(line_num), message: message}

        _ ->
          %{raw: String.trim(line)}
      end
    end)
  end

  @spec extract_doc(map() | atom()) :: String.t() | nil
  defp extract_doc(%{"en" => doc}), do: doc
  defp extract_doc(:hidden), do: nil
  defp extract_doc(:none), do: nil
  defp extract_doc(_), do: nil
end
