defmodule Prismatic.MCP.Tools.HealthCheck do
  @moduledoc """
  MCP Tools for Platform Health Monitoring and Validation.

  Provides comprehensive health checking and validation tools for the
  Claude Code integration with Prismatic Platform.

  ## Overview

  This module exposes health and validation tools in the `health.*` namespace:

  - `health.status` - Get overall platform health status
  - `health.services` - Get status of all platform services
  - `health.mcp` - Get MCP server health
  - `health.aiad` - Get AIAD ecosystem health
  - `health.quality` - Get quality gates status
  - `validate.integration` - Validate Claude Code integration completeness

  ## Examples

      # Via MCP JSON-RPC
      {
        "jsonrpc": "2.0",
        "method": "tools/call",
        "params": {
          "name": "health.status",
          "arguments": {}
        }
      }

  ## NO MERCY, NO DOUBTS Compliance

  - Zero tolerance for unhealthy services
  - Complete validation with no silent failures
  - Immediate alerting for degraded status
  """

  require Logger

  @vsn "1.0.0"

  # ===========================================================================
  # Tool Definitions
  # ===========================================================================

  @doc """
  Returns the list of available health tools with their schemas.
  """
  @spec list_tools() :: [map()]
  def list_tools do
    [
      %{
        name: "health.status",
        description: "Get overall platform health status including all services",
        inputSchema: %{
          type: "object",
          properties: %{
            verbose: %{
              type: "boolean",
              description: "Include detailed service information",
              default: false
            }
          },
          required: []
        }
      },
      %{
        name: "health.services",
        description: "Get detailed status of all platform services",
        inputSchema: %{
          type: "object",
          properties: %{},
          required: []
        }
      },
      %{
        name: "health.mcp",
        description: "Get MCP server health and statistics",
        inputSchema: %{
          type: "object",
          properties: %{},
          required: []
        }
      },
      %{
        name: "health.aiad",
        description: "Get AIAD ecosystem health including agents, commands, and workflows",
        inputSchema: %{
          type: "object",
          properties: %{},
          required: []
        }
      },
      %{
        name: "health.quality",
        description: "Get quality gates status and enforcement level",
        inputSchema: %{
          type: "object",
          properties: %{},
          required: []
        }
      },
      %{
        name: "validate.integration",
        description: "Validate Claude Code integration completeness",
        inputSchema: %{
          type: "object",
          properties: %{
            check_mcp: %{
              type: "boolean",
              description: "Check MCP server connectivity",
              default: true
            },
            check_aiad: %{
              type: "boolean",
              description: "Check AIAD component availability",
              default: true
            },
            check_services: %{
              type: "boolean",
              description: "Check platform service health",
              default: true
            }
          },
          required: []
        }
      }
    ]
  end

  # ===========================================================================
  # Tool Execution
  # ===========================================================================

  @doc """
  Execute a health tool with the given arguments.
  """
  @spec execute_tool(String.t(), map()) :: {:ok, map()} | {:error, map()}
  def execute_tool(tool_name, args \\ %{}) do
    start_time = System.monotonic_time(:microsecond)

    result =
      case tool_name do
        "health.status" -> execute_health_status(args)
        "health.services" -> execute_health_services(args)
        "health.mcp" -> execute_health_mcp(args)
        "health.aiad" -> execute_health_aiad(args)
        "health.quality" -> execute_health_quality(args)
        "validate.integration" -> execute_validate_integration(args)
        _ -> {:error, error_response("INVALID_TOOL", "Unknown tool: #{tool_name}")}
      end

    end_time = System.monotonic_time(:microsecond)
    execution_time_ms = (end_time - start_time) / 1000

    wrap_response(result, tool_name, execution_time_ms)
  end

  # ===========================================================================
  # Health Tool Implementations
  # ===========================================================================

  defp execute_health_status(args) do
    verbose = Map.get(args, "verbose", false)

    try do
      # Check all health components
      mcp_health = check_mcp_health()
      aiad_health = check_aiad_health()
      quality_health = check_quality_health()
      services_health = check_services_health()

      overall_status =
        determine_overall_status([
          mcp_health.status,
          aiad_health.status,
          quality_health.status,
          services_health.status
        ])

      status = %{
        "overall_status" => overall_status,
        "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
        "components" => %{
          "mcp" => mcp_health.status,
          "aiad" => aiad_health.status,
          "quality" => quality_health.status,
          "services" => services_health.status
        }
      }

      status =
        if verbose do
          Map.merge(status, %{
            "details" => %{
              "mcp" => mcp_health,
              "aiad" => aiad_health,
              "quality" => quality_health,
              "services" => services_health
            }
          })
        else
          status
        end

      {:ok, status}
    rescue
      e ->
        Logger.error("Health status check failed: #{inspect(e)}")
        {:error, error_response("HEALTH_CHECK_FAILED", "Failed to check health: #{inspect(e)}")}
    end
  end

  defp execute_health_services(_args) do
    try do
      services_health = check_services_health()
      {:ok, services_health}
    rescue
      e ->
        Logger.error("Services health check failed: #{inspect(e)}")

        {:error,
         error_response("SERVICES_CHECK_FAILED", "Failed to check services: #{inspect(e)}")}
    end
  end

  defp execute_health_mcp(_args) do
    try do
      mcp_health = check_mcp_health()
      {:ok, mcp_health}
    rescue
      e ->
        Logger.error("MCP health check failed: #{inspect(e)}")
        {:error, error_response("MCP_CHECK_FAILED", "Failed to check MCP: #{inspect(e)}")}
    end
  end

  defp execute_health_aiad(_args) do
    try do
      aiad_health = check_aiad_health()
      {:ok, aiad_health}
    rescue
      e ->
        Logger.error("AIAD health check failed: #{inspect(e)}")
        {:error, error_response("AIAD_CHECK_FAILED", "Failed to check AIAD: #{inspect(e)}")}
    end
  end

  defp execute_health_quality(_args) do
    try do
      quality_health = check_quality_health()
      {:ok, quality_health}
    rescue
      e ->
        Logger.error("Quality health check failed: #{inspect(e)}")
        {:error, error_response("QUALITY_CHECK_FAILED", "Failed to check quality: #{inspect(e)}")}
    end
  end

  defp execute_validate_integration(args) do
    check_mcp = Map.get(args, "check_mcp", true)
    check_aiad = Map.get(args, "check_aiad", true)
    check_services = Map.get(args, "check_services", true)

    try do
      checks = []

      # MCP Integration Check
      checks =
        if check_mcp do
          mcp_result = validate_mcp_integration()
          [mcp_result | checks]
        else
          checks
        end

      # AIAD Integration Check
      checks =
        if check_aiad do
          aiad_result = validate_aiad_integration()
          [aiad_result | checks]
        else
          checks
        end

      # Services Integration Check
      checks =
        if check_services do
          services_result = validate_services_integration()
          [services_result | checks]
        else
          checks
        end

      # Determine overall validation result
      all_passed = Enum.all?(checks, fn check -> check["passed"] end)

      result = %{
        "validation_passed" => all_passed,
        "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
        "checks" => checks,
        "summary" => %{
          "total_checks" => length(checks),
          "passed" => Enum.count(checks, fn c -> c["passed"] end),
          "failed" => Enum.count(checks, fn c -> not c["passed"] end)
        }
      }

      {:ok, result}
    rescue
      e ->
        Logger.error("Integration validation failed: #{inspect(e)}")

        {:error,
         error_response("VALIDATION_FAILED", "Failed to validate integration: #{inspect(e)}")}
    end
  end

  # ===========================================================================
  # Health Check Implementations
  # ===========================================================================

  defp check_mcp_health do
    mcp_server_running = Process.whereis(Prismatic.MCP.Server) != nil

    tools_available =
      if Code.ensure_loaded?(Prismatic.MCP.Tools.ClaudeServices) do
        length(Prismatic.MCP.Tools.ClaudeServices.list_tools())
      else
        0
      end

    %{
      status: if(mcp_server_running, do: "healthy", else: "degraded"),
      server_running: mcp_server_running,
      tools_available: tools_available,
      protocol_version: "2024-11-05"
    }
  end

  defp check_aiad_health do
    agents_count = count_files(".aiad/agents", "*.agent.md")
    commands_count = count_files(".aiad/commands", "*.cmd.md")

    workflows_count =
      count_files(".aiad/workflows", "*.workflow.md") + count_files(".claude/workflows", "*.md")

    status =
      cond do
        agents_count == 0 -> "degraded"
        commands_count == 0 -> "degraded"
        true -> "healthy"
      end

    %{
      status: status,
      agents_count: agents_count,
      commands_count: commands_count,
      workflows_count: workflows_count,
      total_components: agents_count + commands_count + workflows_count
    }
  end

  defp check_quality_health do
    quality_dna_path = ".claude/quality-dna/current-state.json"

    if File.exists?(quality_dna_path) do
      case File.read(quality_dna_path) do
        {:ok, content} ->
          case Jason.decode(content) do
            {:ok, data} ->
              quality_score = Map.get(data, "quality_score", 0)
              enforcement_level = Map.get(data, "enforcement_level", "unknown")

              status =
                cond do
                  quality_score >= 95 -> "excellent"
                  quality_score >= 80 -> "healthy"
                  quality_score >= 60 -> "degraded"
                  true -> "critical"
                end

              %{
                status: status,
                quality_score: quality_score,
                enforcement_level: enforcement_level,
                legendary_status: Map.get(data, "legendary_status_achieved", false)
              }

            _ ->
              %{status: "degraded", error: "Failed to parse quality DNA"}
          end

        _ ->
          %{status: "degraded", error: "Failed to read quality DNA"}
      end
    else
      %{status: "unavailable", error: "Quality DNA file not found"}
    end
  end

  defp check_services_health do
    # Check key platform services
    services = [
      {"mcp_server", Process.whereis(Prismatic.MCP.Server) != nil},
      {"pubsub", Process.whereis(Prismatic.PubSub) != nil},
      {"ets_tables", :ets.whereis(:mcp_router_metrics) != :undefined}
    ]

    healthy_count = Enum.count(services, fn {_, healthy} -> healthy end)
    total_count = length(services)

    status =
      cond do
        healthy_count == total_count -> "healthy"
        healthy_count > total_count / 2 -> "degraded"
        true -> "critical"
      end

    %{
      status: status,
      healthy_count: healthy_count,
      total_count: total_count,
      services:
        Enum.map(services, fn {name, healthy} ->
          %{name: name, healthy: healthy}
        end)
    }
  end

  # ===========================================================================
  # Validation Implementations
  # ===========================================================================

  defp validate_mcp_integration do
    checks = [
      {"MCP Server Module", Code.ensure_loaded?(Prismatic.MCP.Server)},
      {"Claude Services Module", Code.ensure_loaded?(Prismatic.MCP.Tools.ClaudeServices)},
      {"MCP Config File", File.exists?(".claude/mcp-servers.json")},
      {"Tool Definitions", match?([_ | _], Prismatic.MCP.Tools.ClaudeServices.list_tools())}
    ]

    passed = Enum.all?(checks, fn {_, result} -> result end)

    %{
      "name" => "MCP Integration",
      "passed" => passed,
      "checks" =>
        Enum.map(checks, fn {name, result} ->
          %{"name" => name, "passed" => result}
        end)
    }
  end

  defp validate_aiad_integration do
    checks = [
      {"AIAD Directory", File.dir?(".aiad")},
      {"Agents Directory", File.dir?(".aiad/agents")},
      {"Commands Directory", File.dir?(".aiad/commands")},
      {"Agents Present", count_files(".aiad/agents", "*.agent.md") > 0},
      {"Commands Present", count_files(".aiad/commands", "*.cmd.md") > 0}
    ]

    passed = Enum.all?(checks, fn {_, result} -> result end)

    %{
      "name" => "AIAD Integration",
      "passed" => passed,
      "checks" =>
        Enum.map(checks, fn {name, result} ->
          %{"name" => name, "passed" => result}
        end)
    }
  end

  defp validate_services_integration do
    checks = [
      {"Claude Directory", File.dir?(".claude")},
      {"Session Context", File.dir?(".claude/session-context")},
      {"Quality DNA", File.exists?(".claude/quality-dna/current-state.json")},
      {"Knowledge Index", File.exists?(".claude/KNOWLEDGE_INDEX.md")}
    ]

    passed = Enum.all?(checks, fn {_, result} -> result end)

    %{
      "name" => "Services Integration",
      "passed" => passed,
      "checks" =>
        Enum.map(checks, fn {name, result} ->
          %{"name" => name, "passed" => result}
        end)
    }
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp count_files(path, pattern) do
    if File.dir?(path) do
      Path.wildcard(Path.join(path, pattern)) |> length()
    else
      0
    end
  end

  defp determine_overall_status(statuses) do
    cond do
      Enum.all?(statuses, &(&1 in ["healthy", "excellent"])) -> "healthy"
      Enum.any?(statuses, &(&1 == "critical")) -> "critical"
      Enum.any?(statuses, &(&1 in ["degraded", "unavailable"])) -> "degraded"
      true -> "unknown"
    end
  end

  defp wrap_response({:ok, data}, tool_name, execution_time_ms) do
    {:ok,
     %{
       "success" => true,
       "data" => data,
       "metadata" => %{
         "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
         "execution_time_ms" => Float.round(execution_time_ms, 2),
         "operation" => tool_name,
         "version" => @vsn
       }
     }}
  end

  defp wrap_response({:error, error}, tool_name, execution_time_ms) do
    {:error,
     %{
       "success" => false,
       "error" => error,
       "metadata" => %{
         "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
         "execution_time_ms" => Float.round(execution_time_ms, 2),
         "operation" => tool_name
       }
     }}
  end

  defp error_response(code, message, details \\ %{}) do
    %{
      "code" => code,
      "message" => message,
      "details" => details
    }
  end
end
