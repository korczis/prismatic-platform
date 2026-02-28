defmodule Prismatic.MCP.Tools.PrologValidation do
  @moduledoc """
  MCP tools for Prolog-based logical inference validation.

  Exposes Prolog validation capabilities through the Model Context Protocol,
  allowing external systems to perform logical validation, consistency checking,
  and inference explanation.

  ## Available Tools

  - `prolog.validate_facts` - Validate logical consistency of facts
  - `prolog.apply_rules` - Apply domain-specific rules to facts
  - `prolog.detect_contradictions` - Find logical inconsistencies
  - `prolog.explain_inference` - Provide reasoning chain explanation
  - `prolog.load_domain_rules` - Load domain-specific rule sets
  """

  require Logger
  alias PrismaticAgents

  def name, do: "prolog_validation"

  @spec description() :: term()
  def description do
    "Prolog-based logical inference validation tools for epistemic hygiene"
  end

  @spec tools() :: term()
  def tools do
    [
      %{
        name: "prolog.validate_facts",
        description: "Validate logical consistency of investigation facts using Prolog inference",
        inputSchema: %{
          type: "object",
          properties: %{
            facts: %{
              type: "array",
              items: %{type: "string"},
              description: "List of facts to validate in Prolog format"
            },
            domain: %{
              type: "string",
              enum: ["osint", "financial", "legal", "compliance", "threat_analysis"],
              description: "Domain for validation rules",
              default: "general"
            }
          },
          required: ["facts"]
        }
      },
      %{
        name: "prolog.detect_contradictions",
        description: "Detect logical contradictions in a set of facts",
        inputSchema: %{
          type: "object",
          properties: %{
            facts: %{
              type: "array",
              items: %{type: "string"},
              description: "Facts to check for contradictions"
            },
            domain: %{
              type: "string",
              enum: ["osint", "financial", "legal", "compliance", "threat_analysis"],
              description: "Domain for contradiction detection rules",
              default: "general"
            }
          },
          required: ["facts"]
        }
      }
    ]
  end

  @spec execute(term(), term()) :: term()
  def execute("prolog.validate_facts", args) do
    with {:ok, agent_pid} <- get_or_start_prolog_agent(),
         {:ok, task} <- build_validation_task(args),
         {:ok, result} <- execute_agent_task(agent_pid, task) do
      {:ok,
       %{
         validation_result: result,
         facts_validated: length(Map.get(args, "facts", [])),
         consistency_status: result.consistency_status,
         confidence: result.confidence,
         contradictions: Map.get(result, :contradictions, []),
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    else
      {:error, reason} ->
        Logger.error("Prolog fact validation failed: #{inspect(reason)}")
        {:error, %{error: "validation_failed", details: inspect(reason)}}
    end
  end

  @spec execute(term(), term()) :: term()
  def execute("prolog.detect_contradictions", args) do
    with {:ok, agent_pid} <- get_or_start_prolog_agent(),
         {:ok, task} <- build_contradiction_detection_task(args),
         {:ok, result} <- execute_agent_task(agent_pid, task) do
      {:ok,
       %{
         contradictions_found: result.contradictions_found,
         contradictions: result.contradictions,
         consistency_status: result.consistency_status,
         facts_checked: length(Map.get(args, "facts", [])),
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    else
      {:error, reason} ->
        Logger.error("Prolog contradiction detection failed: #{inspect(reason)}")
        {:error, %{error: "contradiction_detection_failed", details: inspect(reason)}}
    end
  end

  @spec execute(term(), term()) :: term()
  def execute(tool_name, _args) do
    {:error, %{error: "unknown_tool", tool: tool_name}}
  end

  ## Private Functions

  defp get_or_start_prolog_agent do
    agent_id = "mcp_prolog_validator"

    case PrismaticAgents.health_check(agent_id) do
      {:ok, _health} ->
        # Agent is running
        case PrismaticAgents.Registry.lookup_agent(agent_id) do
          {:ok, pid} -> {:ok, pid}
          {:error, :not_found} -> start_prolog_agent(agent_id)
        end

      {:error, :agent_not_found} ->
        start_prolog_agent(agent_id)

      {:error, reason} ->
        Logger.warning("Prolog agent health check failed: #{inspect(reason)}, restarting...")
        start_prolog_agent(agent_id)
    end
  end

  defp start_prolog_agent(agent_id) do
    agent_spec = %{
      id: agent_id,
      type: "prolog_validation",
      capabilities: [
        "logical_inference",
        "fact_validation",
        "consistency_checking",
        "rule_application"
      ],
      config: %{
        timeout: :timer.minutes(5),
        consciousness_level: :l6_abstraction
      }
    }

    case PrismaticAgents.start_agent(agent_spec) do
      {:ok, pid} ->
        Logger.info("Started Prolog validation agent: #{agent_id}")
        {:ok, pid}

      {:error, reason} ->
        Logger.error("Failed to start Prolog validation agent: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp execute_agent_task(agent_pid, task) do
    case GenServer.call(agent_pid, {:execute_task, task}, :timer.minutes(5)) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
    end
  end

  defp build_validation_task(args) do
    task = %{
      type: "validate_facts",
      facts: Map.get(args, "facts", []),
      domain: Map.get(args, "domain", "general")
    }

    {:ok, task}
  end

  defp build_contradiction_detection_task(args) do
    task = %{
      type: "detect_contradictions",
      facts: Map.get(args, "facts", []),
      domain: Map.get(args, "domain", "general")
    }

    {:ok, task}
  end
end
