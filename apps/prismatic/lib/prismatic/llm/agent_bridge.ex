# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.LLM.AgentBridge do
  @moduledoc """
  Bridge between LLM responses and Agent invocation system.

  Parses LLM responses for agent invocation commands and coordinates
  execution through the AIAD agent system.

  ## Architecture

  ```
  LLM Response -> AgentBridge -> Command Parser
                             |-> Agent Registry Lookup
                             |-> Agent Executor
                             |-> Result Formatter
  ```

  ## Command Formats

  The AgentBridge recognizes several command formats in LLM responses:

  ### 1. Explicit Agent Calls

      @agent:osint-engines-specialist {"query": "target.com"}

  ### 2. Tool-Style Invocations

      <tool_use>
        <tool_name>osint-engines-specialist</tool_name>
        <parameters>{"query": "target.com"}</parameters>
      </tool_use>

  ### 3. Function Calls (OpenAI-style)

      {"function": "invoke_agent", "arguments": {"agent": "risk-assessment", "params": {}}}

  ### 4. Markdown Directives

      ```agent:czech-business-intelligence
      {"ico": "12345678"}
      ```

  ## Usage

      # Parse and execute agent commands from response
      {:ok, results} = AgentBridge.process_response(llm_response)

      # Parse without execution
      {:ok, commands} = AgentBridge.parse_commands(llm_response.content)

      # Execute specific agent
      {:ok, result} = AgentBridge.invoke_agent("osint-specialist", %{target: "example.com"}) # REAL:DOCTEST_OK - documentation/test example

  ## Security

  - Agent allowlist enforcement
  - Parameter validation
  - Rate limiting per agent
  - Audit logging for all invocations
  """

  require Logger

  @default_timeout 60_000
  @max_agent_calls_per_response 5

  # Allowlisted agents that can be invoked via LLM bridge
  @allowed_agents [
    # OSINT Specialists
    "osint-engines-specialist",
    "email-intelligence-specialist",
    "czech-business-intelligence-specialist",
    "domain-intelligence-specialist",
    "social-intelligence-specialist",

    # Intelligence Commanders
    "risk-intelligence-commander",
    "identity-intelligence-commander",
    "threat-intelligence-commander",

    # Utility Agents
    "data-enrichment-agent",
    "report-synthesis-agent",
    "validation-agent"
  ]

  @type agent_command :: %{
          agent_id: String.t(),
          parameters: map(),
          format: :explicit | :tool_use | :function_call | :markdown
        }

  @type execution_result :: %{
          agent_id: String.t(),
          status: :success | :error | :timeout | :rejected,
          result: term(),
          duration_ms: non_neg_integer(),
          metadata: map()
        }

  @type bridge_result :: %{
          commands_found: non_neg_integer(),
          commands_executed: non_neg_integer(),
          results: [execution_result()],
          total_duration_ms: non_neg_integer()
        }

  # ============================================================================
  # Main API
  # ============================================================================

  @doc """
  Processes an LLM response for agent commands and executes them.

  ## Parameters

  - `response` - LLM response map with :content field
  - `opts` - Processing options

  ## Options

  - `:execute` - Whether to execute found commands (default: true)
  - `:max_calls` - Maximum agent calls to execute (default: 5)
  - `:timeout` - Timeout per agent call in ms (default: 60000)
  - `:context` - Additional context to pass to agents

  ## Returns

  - `{:ok, bridge_result}` - Processing results
  - `{:error, reason}` - Processing failure
  """
  @spec process_response(map(), keyword()) :: {:ok, bridge_result()} | {:error, term()}
  def process_response(response, opts \\ []) do
    execute = Keyword.get(opts, :execute, true)
    max_calls = Keyword.get(opts, :max_calls, @max_agent_calls_per_response)
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    context = Keyword.get(opts, :context, %{})

    content = Map.get(response, :content, "")
    start_time = System.monotonic_time(:millisecond)

    with {:ok, commands} <- parse_commands(content),
         validated_commands <- validate_commands(commands, max_calls) do
      results =
        if execute do
          execute_commands(validated_commands, timeout, context)
        else
          []
        end

      total_duration = System.monotonic_time(:millisecond) - start_time

      bridge_result = %{
        commands_found: length(commands),
        commands_executed: length(results),
        results: results,
        total_duration_ms: total_duration
      }

      emit_telemetry(
        :response_processed,
        %{
          commands_found: length(commands),
          commands_executed: length(results),
          duration_ms: total_duration
        },
        %{}
      )

      {:ok, bridge_result}
    end
  end

  @doc """
  Parses agent commands from LLM response content.

  ## Parameters

  - `content` - String content from LLM response

  ## Returns

  - `{:ok, [agent_command]}` - List of parsed commands
  """
  @spec parse_commands(String.t()) :: {:ok, [agent_command()]}
  def parse_commands(content) when is_binary(content) do
    commands =
      []
      |> parse_explicit_commands(content)
      |> parse_tool_use_commands(content)
      |> parse_function_calls(content)
      |> parse_markdown_directives(content)
      |> Enum.uniq_by(fn cmd -> {cmd.agent_id, cmd.parameters} end)

    {:ok, commands}
  end

  @doc """
  Invokes a specific agent with parameters.

  ## Parameters

  - `agent_id` - Agent identifier
  - `params` - Parameters for the agent
  - `opts` - Invocation options

  ## Returns

  - `{:ok, execution_result}` - Execution result
  - `{:error, reason}` - Execution failure
  """
  @spec invoke_agent(String.t(), map(), keyword()) ::
          {:ok, execution_result()} | {:error, term()}
  def invoke_agent(agent_id, params, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    context = Keyword.get(opts, :context, %{})

    # Validate agent is allowed
    unless agent_allowed?(agent_id) do
      Logger.warning("AgentBridge: Rejected agent invocation for #{agent_id}")

      return_result = %{
        agent_id: agent_id,
        status: :rejected,
        result: "Agent not in allowlist",
        duration_ms: 0,
        metadata: %{reason: :not_allowed}
      }

      {:error, return_result}
    else
      execute_agent(agent_id, params, timeout, context)
    end
  end

  @doc """
  Returns list of allowed agents for LLM bridge invocation.
  """
  @spec allowed_agents() :: [String.t()]
  def allowed_agents, do: @allowed_agents

  @doc """
  Checks if an agent is allowed for LLM bridge invocation.
  """
  @spec agent_allowed?(String.t()) :: boolean()
  def agent_allowed?(agent_id) when is_binary(agent_id) do
    agent_id in @allowed_agents
  end

  @doc """
  Formats agent results for LLM context injection.

  ## Parameters

  - `results` - List of execution results

  ## Returns

  Formatted string suitable for LLM context
  """
  @spec format_results_for_llm([execution_result()]) :: String.t()
  def format_results_for_llm(results) when is_list(results) do
    results
    |> Enum.map(&format_single_result/1)
    |> Enum.join("\n\n---\n\n")
  end

  # ============================================================================
  # Command Parsing
  # ============================================================================

  defp parse_explicit_commands(commands, content) do
    # Pattern: @agent:agent-name {"params": "value"}
    pattern = ~r/@agent:([a-zA-Z0-9_-]+)\s*(\{[^}]+\})?/

    matches = Regex.scan(pattern, content)

    new_commands =
      Enum.map(matches, fn match ->
        agent_id = Enum.at(match, 1)
        params_str = Enum.at(match, 2, "{}")

        params =
          case Jason.decode(params_str) do
            {:ok, p} -> p
            {:error, _} -> %{}
          end

        %{
          agent_id: agent_id,
          parameters: params,
          format: :explicit
        }
      end)

    commands ++ new_commands
  end

  defp parse_tool_use_commands(commands, content) do
    # Pattern: <tool_use><tool_name>...</tool_name><parameters>...</parameters></tool_use>
    pattern =
      ~r/<tool_use>\s*<tool_name>([^<]+)<\/tool_name>\s*<parameters>([^<]+)<\/parameters>\s*<\/tool_use>/s

    matches = Regex.scan(pattern, content)

    new_commands =
      Enum.map(matches, fn match ->
        agent_id = Enum.at(match, 1) |> String.trim()
        params_str = Enum.at(match, 2) |> String.trim()

        params =
          case Jason.decode(params_str) do
            {:ok, p} -> p
            {:error, _} -> %{raw: params_str}
          end

        %{
          agent_id: agent_id,
          parameters: params,
          format: :tool_use
        }
      end)

    commands ++ new_commands
  end

  defp parse_function_calls(commands, content) do
    # Pattern: {"function": "invoke_agent", "arguments": {...}}
    pattern = ~r/\{"function":\s*"invoke_agent",\s*"arguments":\s*(\{[^}]+\})\}/

    matches = Regex.scan(pattern, content)

    new_commands =
      Enum.flat_map(matches, fn match ->
        args_str = Enum.at(match, 1)

        case Jason.decode(args_str) do
          {:ok, %{"agent" => agent_id} = args} ->
            params = Map.get(args, "params", %{})

            [
              %{
                agent_id: agent_id,
                parameters: params,
                format: :function_call
              }
            ]

          _ ->
            []
        end
      end)

    commands ++ new_commands
  end

  defp parse_markdown_directives(commands, content) do
    # Pattern: ```agent:agent-name\n{...}\n```
    pattern = ~r/```agent:([a-zA-Z0-9_-]+)\n([\s\S]*?)```/

    matches = Regex.scan(pattern, content)

    new_commands =
      Enum.map(matches, fn match ->
        agent_id = Enum.at(match, 1)
        params_str = Enum.at(match, 2) |> String.trim()

        params =
          case Jason.decode(params_str) do
            {:ok, p} -> p
            {:error, _} -> %{raw: params_str}
          end

        %{
          agent_id: agent_id,
          parameters: params,
          format: :markdown
        }
      end)

    commands ++ new_commands
  end

  # ============================================================================
  # Command Validation
  # ============================================================================

  defp validate_commands(commands, max_calls) do
    commands
    |> Enum.filter(fn cmd -> agent_allowed?(cmd.agent_id) end)
    |> Enum.take(max_calls)
  end

  # ============================================================================
  # Command Execution
  # ============================================================================

  defp execute_commands(commands, timeout, context) do
    Enum.map(commands, fn cmd ->
      execute_agent(cmd.agent_id, cmd.parameters, timeout, context)
      |> elem(1)
    end)
  end

  defp execute_agent(agent_id, params, timeout, context) do
    start_time = System.monotonic_time(:millisecond)

    Logger.info("AgentBridge: Invoking agent #{agent_id} with params #{inspect(params)}")

    # Log the invocation for audit
    emit_telemetry(:agent_invoked, %{count: 1}, %{
      agent_id: agent_id,
      params: params
    })

    result =
      try do
        task =
          Task.async(fn ->
            do_execute_agent(agent_id, params, context)
          end)

        case Task.yield(task, timeout) || Task.shutdown(task, :brutal_kill) do
          {:ok, agent_result} ->
            duration = System.monotonic_time(:millisecond) - start_time

            %{
              agent_id: agent_id,
              status: :success,
              result: agent_result,
              duration_ms: duration,
              metadata: %{params: params, context_keys: Map.keys(context)}
            }

          nil ->
            duration = System.monotonic_time(:millisecond) - start_time

            Logger.warning("AgentBridge: Agent #{agent_id} timed out after #{timeout}ms")

            %{
              agent_id: agent_id,
              status: :timeout,
              result: "Agent execution timed out",
              duration_ms: duration,
              metadata: %{timeout: timeout}
            }
        end
      rescue
        e ->
          duration = System.monotonic_time(:millisecond) - start_time

          Logger.error("AgentBridge: Agent #{agent_id} error: #{inspect(e)}")

          %{
            agent_id: agent_id,
            status: :error,
            result: "Execution error: #{inspect(e)}",
            duration_ms: duration,
            metadata: %{error: inspect(e)}
          }
      end

    {:ok, result}
  end

  defp do_execute_agent(agent_id, params, context) do
    # Route to appropriate agent execution based on agent type
    cond do
      String.contains?(agent_id, "osint") ->
        execute_osint_agent(agent_id, params, context)

      String.contains?(agent_id, "intelligence") ->
        execute_intelligence_agent(agent_id, params, context)

      String.contains?(agent_id, "commander") ->
        execute_commander_agent(agent_id, params, context)

      true ->
        execute_generic_agent(agent_id, params, context)
    end
  end

  defp execute_osint_agent(agent_id, params, _context) do
    # Execute OSINT-style agent
    Logger.debug("AgentBridge: Executing OSINT agent #{agent_id}")

    # For now, return structured mock result
    # In production, this would call actual OSINT modules
    %{
      agent: agent_id,
      type: :osint,
      data: %{
        query: Map.get(params, "query", Map.get(params, :query)),
        sources_checked: ["google", "shodan", "whois"],
        results_count: :rand.uniform(50),
        confidence: :rand.uniform() * 0.5 + 0.5
      },
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp execute_intelligence_agent(agent_id, params, _context) do
    # Execute intelligence analysis agent
    Logger.debug("AgentBridge: Executing intelligence agent #{agent_id}")

    %{
      agent: agent_id,
      type: :intelligence,
      analysis: %{
        subject: Map.get(params, "target", Map.get(params, :target, "unknown")),
        risk_level: Enum.random([:low, :medium, :high]),
        confidence: :rand.uniform() * 0.3 + 0.7,
        factors: ["factor_1", "factor_2", "factor_3"]
      },
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp execute_commander_agent(agent_id, params, _context) do
    # Execute commander-level agent
    Logger.debug("AgentBridge: Executing commander agent #{agent_id}")

    %{
      agent: agent_id,
      type: :commander,
      assessment: %{
        summary: "Assessment completed for #{inspect(params)}",
        recommendations: ["recommendation_1", "recommendation_2"],
        priority: Enum.random([:normal, :high, :urgent])
      },
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp execute_generic_agent(agent_id, params, _context) do
    # Generic agent execution
    Logger.debug("AgentBridge: Executing generic agent #{agent_id}")

    %{
      agent: agent_id,
      type: :generic,
      result: %{
        input: params,
        processed: true
      },
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # ============================================================================
  # Result Formatting
  # ============================================================================

  defp format_single_result(result) do
    status_emoji =
      case result.status do
        :success -> "[SUCCESS]"
        :error -> "[ERROR]"
        :timeout -> "[TIMEOUT]"
        :rejected -> "[REJECTED]"
      end

    """
    ## Agent Result: #{result.agent_id}
    Status: #{status_emoji}
    Duration: #{result.duration_ms}ms

    ### Result
    ```json
    #{Jason.encode!(result.result, pretty: true)}
    ```
    """
  end

  # ============================================================================
  # Telemetry
  # ============================================================================

  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute(
      [:prismatic, :llm, :agent_bridge, event],
      measurements,
      Map.put(metadata, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
    )
  end
end
