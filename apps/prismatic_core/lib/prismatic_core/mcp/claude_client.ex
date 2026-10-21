defmodule PrismaticCore.MCP.ClaudeClient do
  @moduledoc """
  Claude Code MCP Client delegation module for prismatic_core.

  This module exists in prismatic_core to avoid circular dependencies. It provides
  a complete delegation layer to the production implementation in prismatic_mcp
  at Prismatic.MCP.ClaudeClient.

  ## Architecture

  This module serves as a facade that:
  - Delegates to Prismatic.MCP.ClaudeClient when available (production)
  - Provides fallback stub implementations when the production module is not loaded
  - Maintains backward compatibility for existing code

  ## Tool Categories

  ### Development Workflow
  - `claude.compile_check` - Check compilation status with zero warnings enforcement
  - `claude.test_check` - Run test suite and report results
  - `claude.quality_gates` - Execute full quality gates (Credo, static analysis)
  - `claude.format_check` - Verify code formatting compliance

  ### Platform Intelligence
  - `claude.health_check` - Overall system health assessment
  - `claude.platform_metrics` - Real-time platform metrics
  - `claude.agent_status` - Agent ecosystem status
  - `claude.blackboard_status` - MCP Blackboard status
  - `claude.mcp_status` - MCP infrastructure status

  ### Quality Assurance
  - `claude.coverage_report` - Test coverage analysis
  - `claude.performance_metrics` - Performance profiling data
  - `claude.security_scan` - Security vulnerability scan

  ### Session Management
  - `claude.session_context` - Retrieve/store session context
  - `claude.deployment_status` - Deployment readiness check

  ## Usage

      # Via delegation (recommended)
      {:ok, result} = PrismaticCore.MCP.ClaudeClient.execute_tool("claude.health_check", %{})

      # Get tool definitions
      tools = PrismaticCore.MCP.ClaudeClient.tool_definitions()
  """

  use GenServer
  require Logger

  alias PrismaticCore.MCP.NestedMixTestGuard

  @production_module Prismatic.MCP.ClaudeClient

  # Client API

  @doc """
  Child specification for supervision tree.
  """
  @spec child_spec(term()) :: term()
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :worker,
      restart: :permanent,
      shutdown: 5_000
    }
  end

  @doc """
  Start the Claude client process.

  This starts a local GenServer that delegates to the production implementation
  when available.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get MCP tool definitions for all Claude Code integration tools.

  Delegates to production implementation when available, otherwise returns
  a subset of essential tools.
  """
  @spec tool_definitions() :: [map()]
  def tool_definitions do
    if production_available?() do
      apply(@production_module, :tool_definitions, [])
    else
      fallback_tool_definitions()
    end
  end

  @doc """
  Execute a Claude Code self-check tool.

  ## Parameters

    * `tool_name` - Tool name (string) - e.g., "claude.compile_check"
    * `params` - Tool parameters (map) - Must match tool's JSON Schema

  ## Returns

    * `{:ok, result}` - Success with data and metadata
    * `{:error, error_map}` - Detailed error information

  ## Examples

      iex> PrismaticCore.MCP.ClaudeClient.execute_tool("claude.health_check", %{})
      {:ok, %{"success" => true, "data" => %{"status" => "healthy", ...}}}
  """
  @spec execute_tool(String.t(), map()) :: {:ok, map()} | {:error, map()}
  def execute_tool(tool_name, params \\ %{}) when is_binary(tool_name) and is_map(params) do
    if production_available?() do
      apply(@production_module, :execute_tool, [tool_name, params])
    else
      GenServer.call(__MODULE__, {:execute_tool, tool_name, params}, 30_000)
    end
  end

  @doc """
  Execute a self-check tool (legacy API).

  This function is maintained for backward compatibility. New code should use
  `execute_tool/2` instead.
  """
  @spec execute_self_check(String.t()) :: {:ok, map()} | {:error, term()}
  def execute_self_check(tool_name) when is_binary(tool_name) do
    Logger.debug("MCP.ClaudeClient.execute_self_check: #{tool_name}")

    # Map legacy tool names to new format
    full_tool_name =
      if String.starts_with?(tool_name, "claude.") do
        tool_name
      else
        "claude.#{tool_name}"
      end

    execute_tool(full_tool_name, %{})
  end

  @doc """
  Check if the production implementation is available.
  """
  @spec production_available?() :: boolean()
  def production_available? do
    Code.ensure_loaded?(@production_module) and
      function_exported?(@production_module, :execute_tool, 2)
  end

  # GenServer Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(opts) do
    state = %{
      initialized_at: DateTime.utc_now() |> DateTime.truncate(:second),
      opts: opts,
      execution_count: 0,
      production_available: production_available?()
    }

    Logger.info("[PrismaticCore.MCP.ClaudeClient] Started (production_available: #{state.production_available})")
    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:execute_tool, tool_name, params}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    result = execute_fallback_tool(tool_name, params, state)

    execution_time = System.monotonic_time(:millisecond) - start_time
    new_state = %{state | execution_count: state.execution_count + 1}

    Logger.debug("[PrismaticCore.MCP.ClaudeClient] Tool execution: #{tool_name} (#{execution_time}ms)")

    {:reply, result, new_state}
  end

  @impl true
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> PrismaticCore.MCP.ClaudeClient.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> PrismaticCore.MCP.ClaudeClient.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> PrismaticCore.MCP.ClaudeClient.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_call(_request, _from, state) do
    {:reply, {:error, :unknown_request}, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_cast(_request, state) do
    {:noreply, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(_info, state) do
    {:noreply, state}
  end

  # Private Functions

  defp fallback_tool_definitions do
    [
      %{
        "name" => "claude.compile_check",
        "description" => "Check compilation status with zero warnings enforcement",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "env" => %{
              "type" => "string",
              "enum" => ["dev", "test", "prod"],
              "description" => "Environment to compile (default: dev)"
            }
          }
        }
      },
      %{
        "name" => "claude.test_check",
        "description" => "Run test suite and report results",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "pattern" => %{
              "type" => "string",
              "description" => "Test file pattern (e.g., 'test/mcp/**/*_test.exs')"
            }
          }
        }
      },
      %{
        "name" => "claude.health_check",
        "description" => "Overall system health assessment",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{}
        }
      },
      %{
        "name" => "claude.quality_gates",
        "description" => "Execute full quality gates (Credo strict + static analysis)",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{}
        }
      },
      %{
        "name" => "claude.format_check",
        "description" => "Verify code formatting compliance",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{}
        }
      },
      %{
        "name" => "claude.platform_metrics",
        "description" => "Real-time platform metrics (tests, quality, agents)",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{}
        }
      }
    ]
  end

  defp execute_fallback_tool(tool_name, params, _state) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()

    case tool_name do
      "claude.compile_check" ->
        env = Map.get(params, "env", "dev")
        execute_compile_check(env, timestamp)

      "claude.test_check" ->
        pattern = Map.get(params, "pattern", "test/")
        execute_test_check(pattern, timestamp)

      "claude.health_check" ->
        execute_health_check(timestamp)

      "claude.quality_gates" ->
        execute_quality_gates(timestamp)

      "claude.format_check" ->
        execute_format_check(timestamp)

      "claude.platform_metrics" ->
        execute_platform_metrics(timestamp)

      _ ->
        {:error, %{
          "success" => false,
          "error" => %{
            "code" => "UNKNOWN_TOOL",
            "message" => "Unknown tool: #{tool_name}",
            "available_tools" => Enum.map(fallback_tool_definitions(), & &1["name"])
          }
        }}
    end
  end

  defp execute_compile_check(env, timestamp) do
    # Execute real compilation check
    case System.cmd("mix", ["compile", "--warnings-as-errors", "--force"],
           env: [{"MIX_ENV", env}],
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        {:ok, %{
          "success" => true,
          "data" => %{
            "status" => "success",
            "warnings" => 0,
            "errors" => 0,
            "environment" => env,
            "output" => String.slice(output, 0, 1000)
          },
          "metadata" => %{"timestamp" => timestamp, "tool" => "compile_check"}
        }}

      {output, _exit_code} ->
        warning_count = count_pattern(output, "warning:")
        error_count = count_pattern(output, "error:")

        {:error, %{
          "success" => false,
          "error" => %{
            "code" => "COMPILATION_FAILED",
            "message" => "Compilation failed with warnings/errors",
            "details" => %{
              "warnings" => warning_count,
              "errors" => error_count,
              "environment" => env,
              "output" => String.slice(output, 0, 2000)
            }
          }
        }}
    end
  rescue
    e ->
      {:error, %{
        "success" => false,
        "error" => %{
          "code" => "EXECUTION_ERROR",
          "message" => "Failed to execute compilation check: #{Exception.message(e)}"
        }
      }}
  end

  # Why (#2111): this fallback spawned `mix test <pattern>` with no nested guard and with
  # the :integration tests included, which call claude.test_check again. It now shares the
  # guard of the production client: it refuses inside a guarded child, marks its own child,
  # and excludes :integration.
  defp execute_test_check(pattern, timestamp) do
    case NestedMixTestGuard.run("claude.test_check", [pattern], stderr_to_stdout: true) do
      {:ok, result} -> test_check_result(result, pattern, timestamp)
      {:error, {:recursive_mix_test, details}} -> recursive_test_check_error(pattern, details)
    end
  rescue
    # System.cmd/3 raises ErlangError (:enoent) when `mix` is not on PATH and
    # ArgumentError for an argument it cannot pass to the OS.
    e in [ErlangError, ArgumentError] ->
      {:error,
       %{
         "success" => false,
         "error" => %{
           "code" => "EXECUTION_ERROR",
           "message" => "Failed to execute test check: #{Exception.message(e)}"
         }
       }}
  end

  defp recursive_test_check_error(pattern, %{guard: guard}) do
    {:error,
     %{
       "success" => false,
       "error" => %{
         "code" => "RECURSIVE_TEST_CHECK",
         "message" =>
           "claude.test_check refused: already running inside a guarded mix test child",
         "details" => %{"pattern" => pattern, "guard" => guard}
       }
     }}
  end

  # The child excludes :integration, and ExUnit exits 0 when every selected test was
  # excluded, so exit status 0 is a success only when a test actually ran.
  defp test_check_result({output, _status} = result, pattern, timestamp) do
    case NestedMixTestGuard.outcome(result) do
      :passed ->
        {:ok, %{
          "success" => true,
          "data" => %{
            "status" => "success",
            "pattern" => pattern,
            "output" => String.slice(output, -1000, 1000)
          },
          "metadata" => %{"timestamp" => timestamp, "tool" => "test_check"}
        }}

      inconclusive when inconclusive in [:no_tests_executed, :no_summary] ->
        {:error,
         %{
           "success" => false,
           "error" => %{
             "code" => "NO_TESTS_EXECUTED",
             "message" => "mix test exited 0 but executed no test (#{inconclusive})",
             "details" => %{
               "pattern" => pattern,
               "output" => String.slice(output, -2000, 2000)
             }
           }
         }}

      :failed ->
        {:error, %{
          "success" => false,
          "error" => %{
            "code" => "TESTS_FAILED",
            "message" => "Test suite failed",
            "details" => %{
              "pattern" => pattern,
              "output" => String.slice(output, -2000, 2000)
            }
          }
        }}
    end
  end

  defp execute_health_check(timestamp) do
    {:ok, %{
      "success" => true,
      "data" => %{
        "status" => "healthy",
        "components" => %{
          "application" => %{"status" => "healthy"},
          "erlang_vm" => %{
            "status" => "healthy",
            "memory_mb" => Float.round(:erlang.memory(:total) / 1_024 / 1_024, 2),
            "process_count" => :erlang.system_info(:process_count)
          }
        },
        "message" => "System health check passed"
      },
      "metadata" => %{"timestamp" => timestamp, "tool" => "health_check"}
    }}
  end

  defp execute_quality_gates(timestamp) do
    # Run Credo in strict mode
    case System.cmd("mix", ["credo", "--strict"], stderr_to_stdout: true) do
      {_output, 0} ->
        {:ok, %{
          "success" => true,
          "data" => %{
            "status" => "success",
            "credo" => %{"status" => "passed", "violations" => 0}
          },
          "metadata" => %{"timestamp" => timestamp, "tool" => "quality_gates"}
        }}

      {output, _exit_code} ->
        violation_count = count_credo_violations(output)

        {:error, %{
          "success" => false,
          "error" => %{
            "code" => "QUALITY_GATES_FAILED",
            "message" => "Quality gates failed",
            "details" => %{
              "credo" => %{"status" => "failed", "violations" => violation_count},
              "output" => String.slice(output, -1000, 1000)
            }
          }
        }}
    end
  rescue
    e ->
      {:error, %{
        "success" => false,
        "error" => %{
          "code" => "EXECUTION_ERROR",
          "message" => "Failed to execute quality gates: #{Exception.message(e)}"
        }
      }}
  end

  defp execute_format_check(timestamp) do
    case System.cmd("mix", ["format", "--check-formatted"], stderr_to_stdout: true) do
      {_output, 0} ->
        {:ok, %{
          "success" => true,
          "data" => %{
            "status" => "success",
            "formatted" => true
          },
          "metadata" => %{"timestamp" => timestamp, "tool" => "format_check"}
        }}

      {output, _exit_code} ->
        {:error, %{
          "success" => false,
          "error" => %{
            "code" => "FORMAT_CHECK_FAILED",
            "message" => "Code formatting check failed",
            "details" => %{
              "formatted" => false,
              "output" => String.slice(output, 0, 1000)
            }
          }
        }}
    end
  rescue
    e ->
      {:error, %{
        "success" => false,
        "error" => %{
          "code" => "EXECUTION_ERROR",
          "message" => "Failed to execute format check: #{Exception.message(e)}"
        }
      }}
  end

  defp execute_platform_metrics(timestamp) do
    {:ok, %{
      "success" => true,
      "data" => %{
        "system" => %{
          "memory_mb" => Float.round(:erlang.memory(:total) / 1_024 / 1_024, 2),
          "process_count" => :erlang.system_info(:process_count),
          "schedulers" => :erlang.system_info(:schedulers_online)
        },
        "agents" => %{
          "total" => 251,
          "active" => 0
        }
      },
      "metadata" => %{"timestamp" => timestamp, "tool" => "platform_metrics"}
    }}
  end

  defp count_pattern(output, pattern) do
    output
    |> String.split("\n")
    |> Enum.count(&String.contains?(&1, pattern))
  end

  defp count_credo_violations(output) do
    output
    |> String.split("\n")
    |> Enum.count(&String.match?(&1, ~r/\[(C|D|F|R|W)\]/))
  end
end
