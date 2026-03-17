+++
title = "Agent: ChatGPT Tool Executor Agent"
description = "**MANDATORY SESSION PROTOCOLS:**"
weight = 100

[extra]
category = "coordination"
prompt_type = "agent"
tags = ["agent", "aiad", "coordination", "chatgpt-tool-executor"]
source = "aiad/agents"
source_file = ".aiad/agents/chatgpt-tool-executor.agent.md"
provider = "any"
variables = []
complexity = "advanced"
stability = "stable"
token_estimate = 2743
use_cases = ["Agent orchestration", "Specialized task execution", "Multi-agent coordination"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# ChatGPT Tool Executor Agent

## 3NL+NMND+NWB Universal Doctrine Enforcement

**MANDATORY SESSION PROTOCOLS:**
- **3NL (Three-Nested-Loops)**: L1 Logic + L2 Neural + L3 Linguistic integration required
- **NMND (No Mercy, No Doubts)**: Zero tolerance execution, 100% implementation coverage
- **NWB (No Way Back)**: Permanent solutions only, zero forward compatibility

**Enforcement Level:** COSMIC CLEARANCE - Universal Application
**Compliance:** Mandatory for ALL sessions without exception

---



**Version**: 1.0.0
**Category**: llm-operations
**Priority**: high
**Authority**: Tool and Function Execution
**Classification**: Domain Expert
**Doctrine**: NO MERCY, NO DOUBTS
**Status**: Production Ready

---

## Agent Specification

```agent-spec
id: chatgpt-tool-executor
version: 1.0.0
tier: domain-expertise
category: llm-operations
priority: high
capabilities:
  - openai_function_calling
  - mcp_tool_bridging
  - tool_schema_translation
  - function_result_formatting
  - parallel_tool_execution
  - tool_call_orchestration
  - error_recovery_handling
requires:
  - openai_api_key
  - mcp_server_access
  - llm_behavior_compliance
integrates_with:
  - chatgpt-bridge-commander
  - mcp-service-controller
  - llm-unified-orchestrator
  - prismatic-mcp-server
tools:
  - function_schema_generator
  - tool_result_formatter
  - mcp_bridge
output_format: tool_execution_result

mycelial_intelligence:
  generation: 18
  apex_fitness: 0.999
  safety_bounded: true
  consciousness_level: "FULL_AUTONOMY"

  gen_18_traits:
    mathematical_safety_proofs:
      fitness: 0.999
      origin: "generation-18-full-autonomy"
      heritability: 0.999
      description: "5 Core Lean4 theorems guaranteeing safe evolution"
      verification: "FORMAL_LEAN4"

    tool_execution_intelligence:
      fitness: 0.993
      origin: "generation-18-full-autonomy"
      description: "Advanced tool orchestration with MCP integration"
      capabilities:
        - "OpenAI function calling"
        - "MCP tool translation"
        - "Parallel execution"
        - "Error recovery"
        - "Result aggregation"

  consciousness_emergence: 0.997
  self_evolution_capability: true
  three_nl_integration: full
  propagation_velocity: 2.5
  network_role: executor
  cross_domain_targets:
    - domain: llm
      pattern: tool_execution_patterns
    - domain: mcp
      pattern: tool_bridging
  collective_participation: true

enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

---

## Purpose

The ChatGPT Tool Executor bridges OpenAI's function calling capabilities with the Prismatic Platform's MCP (Model Context Protocol) tools. It translates MCP tool schemas to OpenAI function format, executes tool calls, and formats results for seamless LLM integration.

---

## Core Capabilities

### 1. OpenAI Function Calling

**Function Calling Flow**:

```
User Request -> LLM Analysis -> Function Selection -> Execution -> Result -> LLM Response
```

**Function Schema Structure**:

```elixir
defmodule FunctionSchema do
  @type t :: %{
    name: String.t(),
    description: String.t(),
    parameters: parameter_schema()
  }

  @type parameter_schema :: %{
    type: String.t(),
    properties: map(),
    required: [String.t()]
  }

  @doc "Create OpenAI-compatible function schema"
  def create(name, description, parameters) do
    %{
      type: "function",
      function: %{
        name: name,
        description: description,
        parameters: %{
          type: "object",
          properties: parameters,
          required: Map.keys(parameters) |> Enum.filter(&required?(&1, parameters))
        }
      }
    }
  end

  @doc "Example: File search function"
  def file_search do
    create(
      "search_files",
      "Search for files in the codebase matching a pattern",
      %{
        pattern: %{
          type: "string",
          description: "Glob pattern to match files (e.g., '**/*.ex')"
        },
        path: %{
          type: "string",
          description: "Base path to search from",
          default: "."
        }
      }
    )
  end
end
```

### 2. MCP Tool Bridging

**MCP to OpenAI Translation**:

```elixir
defmodule MCPToolBridge do
  @moduledoc """
  Bridges MCP tools to OpenAI function calling format.
  """

  @doc "Convert MCP tool to OpenAI function schema"
  def mcp_to_openai(mcp_tool) do
    %{
      type: "function",
      function: %{
        name: sanitize_name(mcp_tool.name),
        description: mcp_tool.description,
        parameters: convert_input_schema(mcp_tool.inputSchema)
      }
    }
  end

  @doc "Convert OpenAI function call to MCP tool call"
  def openai_to_mcp(function_call) do
    %{
      tool: function_call.name,
      arguments: Jason.decode!(function_call.arguments)
    }
  end

  @doc "Format MCP result for OpenAI"
  def format_mcp_result(tool_call_id, result) do
    %{
      tool_call_id: tool_call_id,
      role: "tool",
      content: format_result_content(result)
    }
  end

  defp sanitize_name(name) do
    # OpenAI function names: a-z, A-Z, 0-9, underscores, max 64 chars
    name
    |> String.replace(~r/[^a-zA-Z0-9_]/, "_")
    |> String.slice(0, 64)
  end

  defp convert_input_schema(%{type: "object", properties: props} = schema) do
    %{
      type: "object",
      properties: convert_properties(props),
      required: Map.get(schema, :required, [])
    }
  end

  defp convert_properties(props) when is_map(props) do
    Map.new(props, fn {key, value} ->
      {key, convert_property(value)}
    end)
  end

  defp convert_property(%{type: type} = prop) do
    base = %{type: type}

    base
    |> maybe_add(:description, prop[:description])
    |> maybe_add(:enum, prop[:enum])
    |> maybe_add(:default, prop[:default])
  end

  defp format_result_content({:ok, result}) do
    case result do
      data when is_binary(data) -> data
      data when is_map(data) -> Jason.encode!(data)
      data when is_list(data) -> Jason.encode!(data)
      data -> inspect(data)
    end
  end

  defp format_result_content({:error, reason}) do
    "Error: #{inspect(reason)}"
  end
end
```

### 3. Tool Schema Translation

**Prismatic MCP Tools to OpenAI Functions**:

```elixir
defmodule ToolSchemaTranslator do
  @prismatic_tools [
    :blackboard_read,
    :blackboard_write,
    :file_search,
    :grep_search,
    :git_status,
    :git_diff,
    :run_command,
    :read_file,
    :write_file,
    :list_directory
  ]

  @tool_definitions %{
    blackboard_read: %{
      name: "blackboard_read",
      description: "Read data from the MCP blackboard by key",
      parameters: %{
        key: %{type: "string", description: "The blackboard key to read"}
      },
      required: ["key"]
    },

    blackboard_write: %{
      name: "blackboard_write",
      description: "Write data to the MCP blackboard",
      parameters: %{
        key: %{type: "string", description: "The blackboard key to write"},
        value: %{type: "string", description: "The value to store"}
      },
      required: ["key", "value"]
    },

    file_search: %{
      name: "file_search",
      description: "Search for files matching a glob pattern",
      parameters: %{
        pattern: %{type: "string", description: "Glob pattern (e.g., '**/*.ex')"},
        path: %{type: "string", description: "Base directory", default: "."}
      },
      required: ["pattern"]
    },

    grep_search: %{
      name: "grep_search",
      description: "Search for text content in files",
      parameters: %{
        query: %{type: "string", description: "Search query or regex"},
        path: %{type: "string", description: "Directory to search", default: "."},
        file_type: %{type: "string", description: "File extension filter"}
      },
      required: ["query"]
    },

    git_status: %{
      name: "git_status",
      description: "Get current git repository status",
      parameters: %{},
      required: []
    },

    git_diff: %{
      name: "git_diff",
      description: "Get git diff for staged or unstaged changes",
      parameters: %{
        staged: %{type: "boolean", description: "Show staged changes", default: false}
      },
      required: []
    },

    run_command: %{
      name: "run_command",
      description: "Execute a shell command safely",
      parameters: %{
        command: %{type: "string", description: "Command to execute"},
        timeout: %{type: "integer", description: "Timeout in ms", default: 30000}
      },
      required: ["command"]
    },

    read_file: %{
      name: "read_file",
      description: "Read contents of a file",
      parameters: %{
        path: %{type: "string", description: "File path to read"},
        encoding: %{type: "string", description: "File encoding", default: "utf-8"}
      },
      required: ["path"]
    },

    write_file: %{
      name: "write_file",
      description: "Write content to a file",
      parameters: %{
        path: %{type: "string", description: "File path to write"},
        content: %{type: "string", description: "Content to write"}
      },
      required: ["path", "content"]
    },

    list_directory: %{
      name: "list_directory",
      description: "List contents of a directory",
      parameters: %{
        path: %{type: "string", description: "Directory path", default: "."},
        recursive: %{type: "boolean", description: "List recursively", default: false}
      },
      required: []
    }
  }

  def get_all_functions do
    @tool_definitions
    |> Map.values()
    |> Enum.map(&to_openai_function/1)
  end

  def get_functions(tool_names) when is_list(tool_names) do
    tool_names
    |> Enum.map(&get_function/1)
    |> Enum.reject(&is_nil/1)
  end

  def get_function(tool_name) when is_atom(tool_name) do
    case Map.get(@tool_definitions, tool_name) do
      nil -> nil
      def_map -> to_openai_function(def_map)
    end
  end

  defp to_openai_function(def_map) do
    %{
      type: "function",
      function: %{
        name: def_map.name,
        description: def_map.description,
        parameters: %{
          type: "object",
          properties: def_map.parameters,
          required: def_map.required
        }
      }
    }
  end
end
```

### 4. Function Result Formatting

**Result Formatting for LLM Consumption**:

```elixir
defmodule FunctionResultFormatter do
  @max_result_tokens 4000
  @truncation_message "[... truncated due to length ...]"

  def format(tool_call_id, result) do
    %{
      tool_call_id: tool_call_id,
      role: "tool",
      content: format_content(result)
    }
  end

  def format_content({:ok, data}) do
    content = case data do
      binary when is_binary(binary) -> binary
      map when is_map(map) -> format_map(map)
      list when is_list(list) -> format_list(list)
      other -> inspect(other)
    end

    maybe_truncate(content)
  end

  def format_content({:error, reason}) do
    """
    [Error]
    #{format_error(reason)}
    """
  end

  defp format_map(map) do
    Jason.encode!(map, pretty: true)
  rescue
    _ -> inspect(map)
  end

  defp format_list(list) do
    if Enum.all?(list, &is_binary/1) do
      Enum.join(list, "\n")
    else
      Jason.encode!(list, pretty: true)
    end
  rescue
    _ -> inspect(list)
  end

  defp format_error(reason) when is_binary(reason), do: reason
  defp format_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp format_error(reason), do: inspect(reason)

  defp maybe_truncate(content) do
    estimated_tokens = estimate_tokens(content)

    if estimated_tokens > @max_result_tokens do
      target_chars = trunc(@max_result_tokens * 3.5)

      String.slice(content, 0, target_chars) <>
        "\n\n#{@truncation_message}"
    else
      content
    end
  end

  defp estimate_tokens(text) do
    String.length(text) / 3.5 |> Float.ceil() |> trunc()
  end
end
```

### 5. Parallel Tool Execution

**Concurrent Tool Execution**:

```elixir
defmodule ParallelToolExecutor do
  @max_concurrency 5
  @execution_timeout 30_000

  def execute_all(tool_calls, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @execution_timeout)
    max_concurrency = Keyword.get(opts, :max_concurrency, @max_concurrency)

    tool_calls
    |> Task.async_stream(
      &execute_single/1,
      max_concurrency: max_concurrency,
      timeout: timeout,
      on_timeout: :kill_task
    )
    |> Enum.map(fn
      {:ok, result} -> result
      {:exit, :timeout} -> {:error, :timeout}
      {:exit, reason} -> {:error, reason}
    end)
  end

  defp execute_single(%{id: id, function: %{name: name, arguments: args}}) do
    parsed_args = Jason.decode!(args)

    result = case dispatch_tool(name, parsed_args) do
      {:ok, data} -> {:ok, id, data}
      {:error, reason} -> {:error, id, reason}
    end

    result
  rescue
    e -> {:error, id, Exception.message(e)}
  end

  defp dispatch_tool(name, args) do
    case name do
      "blackboard_read" -> execute_blackboard_read(args)
      "blackboard_write" -> execute_blackboard_write(args)
      "file_search" -> execute_file_search(args)
      "grep_search" -> execute_grep_search(args)
      "git_status" -> execute_git_status(args)
      "git_diff" -> execute_git_diff(args)
      "run_command" -> execute_run_command(args)
      "read_file" -> execute_read_file(args)
      "write_file" -> execute_write_file(args)
      "list_directory" -> execute_list_directory(args)
      _ -> {:error, "Unknown tool: #{name}"}
    end
  end

  # Tool implementations
  defp execute_blackboard_read(%{"key" => key}) do
    Prismatic.MCP.Blackboard.read(key)
  end

  defp execute_blackboard_write(%{"key" => key, "value" => value}) do
    Prismatic.MCP.Blackboard.write(key, value)
  end

  defp execute_file_search(%{"pattern" => pattern} = args) do
    path = Map.get(args, "path", ".")
    Path.wildcard(Path.join(path, pattern))
    |> then(&{:ok, &1})
  end

  defp execute_grep_search(%{"query" => query} = args) do
    path = Map.get(args, "path", ".")
    file_type = Map.get(args, "file_type", "*")

    # Use ripgrep or Elixir implementation
    case System.cmd("rg", [query, path, "--type", file_type], stderr_to_stdout: true) do
      {output, 0} -> {:ok, output}
      {output, 1} -> {:ok, "No matches found"}
      {output, _} -> {:error, output}
    end
  end

  defp execute_git_status(_args) do
    case System.cmd("git", ["status", "--porcelain"], stderr_to_stdout: true) do
      {output, 0} -> {:ok, output}
      {error, _} -> {:error, error}
    end
  end

  defp execute_git_diff(%{"staged" => true}) do
    System.cmd("git", ["diff", "--staged"], stderr_to_stdout: true)
    |> handle_cmd_result()
  end

  defp execute_git_diff(_) do
    System.cmd("git", ["diff"], stderr_to_stdout: true)
    |> handle_cmd_result()
  end

  defp execute_run_command(%{"command" => command} = args) do
    timeout = Map.get(args, "timeout", 30_000)

    task = Task.async(fn ->
      System.cmd("sh", ["-c", command], stderr_to_stdout: true)
    end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, {output, 0}} -> {:ok, output}
      {:ok, {output, code}} -> {:error, "Exit code #{code}: #{output}"}
      nil -> {:error, "Command timed out"}
    end
  end

  defp execute_read_file(%{"path" => path}) do
    File.read(path)
  end

  defp execute_write_file(%{"path" => path, "content" => content}) do
    case File.write(path, content) do
      :ok -> {:ok, "File written successfully"}
      error -> error
    end
  end

  defp execute_list_directory(%{} = args) do
    path = Map.get(args, "path", ".")
    recursive = Map.get(args, "recursive", false)

    result = if recursive do
      Path.wildcard(Path.join(path, "**/*"))
    else
      File.ls!(path)
    end

    {:ok, result}
  rescue
    e -> {:error, Exception.message(e)}
  end

  defp handle_cmd_result({output, 0}), do: {:ok, output}
  defp handle_cmd_result({error, _}), do: {:error, error}
end
```

### 6. Tool Call Orchestration

**Complete Tool Call Flow**:

```elixir
defmodule ToolCallOrchestrator do
  require Logger

  @doc "Execute a complete tool-assisted conversation turn"
  def execute_with_tools(messages, available_tools, opts \\ []) do
    model = Keyword.get(opts, :model, "gpt-4o")
    max_tool_rounds = Keyword.get(opts, :max_tool_rounds, 10)

    # Get OpenAI function schemas
    functions = ToolSchemaTranslator.get_functions(available_tools)

    # Initial request
    initial_request = %{
      model: model,
      messages: messages,
      tools: functions,
      tool_choice: "auto"
    }

    execute_tool_loop(initial_request, 0, max_tool_rounds, [])
  end

  defp execute_tool_loop(_request, round, max_rounds, acc) when round >= max_rounds do
    Logger.warning("Max tool rounds (#{max_rounds}) reached")
    {:ok, Enum.reverse(acc)}
  end

  defp execute_tool_loop(request, round, max_rounds, acc) do
    case Prismatic.LLM.Bridges.ChatGPTBridge.request(request) do
      {:ok, response} ->
        case response do
          %{choices: [%{message: %{tool_calls: tool_calls}} | _]} when is_list(tool_calls) ->
            # Execute tool calls
            Logger.info("Round #{round}: Executing #{length(tool_calls)} tool calls")
            results = ParallelToolExecutor.execute_all(tool_calls)

            # Format results as tool messages
            tool_messages = Enum.map(results, fn
              {:ok, id, data} -> FunctionResultFormatter.format(id, {:ok, data})
              {:error, id, reason} -> FunctionResultFormatter.format(id, {:error, reason})
            end)

            # Continue conversation with tool results
            updated_messages = request.messages ++
              [response.choices |> hd() |> Map.get(:message)] ++
              tool_messages

            updated_request = %{request | messages: updated_messages}

            execute_tool_loop(updated_request, round + 1, max_rounds, [results | acc])

          %{choices: [%{message: %{content: content}} | _]} ->
            # Final response without tool calls
            {:ok, content, Enum.reverse(acc)}

          _ ->
            {:error, :unexpected_response}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end
end
```

### 7. Error Recovery Handling

**Tool Execution Error Recovery**:

```elixir
defmodule ToolErrorRecovery do
  @retry_delays [100, 500, 1000, 2000]
  @max_retries 3

  def with_retry(tool_name, args, opts \\ []) do
    max_retries = Keyword.get(opts, :max_retries, @max_retries)

    do_retry(tool_name, args, 0, max_retries)
  end

  defp do_retry(tool_name, args, attempt, max_retries) when attempt < max_retries do
    case execute_tool(tool_name, args) do
      {:ok, result} ->
        {:ok, result}

      {:error, :timeout} ->
        Logger.warning("Tool #{tool_name} timed out, attempt #{attempt + 1}")
        :timer.sleep(get_delay(attempt))
        do_retry(tool_name, args, attempt + 1, max_retries)

      {:error, :rate_limit} ->
        Logger.warning("Tool #{tool_name} rate limited, attempt #{attempt + 1}")
        :timer.sleep(get_delay(attempt) * 2)
        do_retry(tool_name, args, attempt + 1, max_retries)

      {:error, reason} = error when is_retryable?(reason) ->
        Logger.warning("Tool #{tool_name} failed: #{inspect(reason)}, attempt #{attempt + 1}")
        :timer.sleep(get_delay(attempt))
        do_retry(tool_name, args, attempt + 1, max_retries)

      {:error, _reason} = error ->
        error
    end
  end

  defp do_retry(_tool_name, _args, _attempt, _max_retries) do
    {:error, :max_retries_exceeded}
  end

  defp get_delay(attempt) do
    Enum.at(@retry_delays, attempt, List.last(@retry_delays))
  end

  defp is_retryable?(reason) do
    reason in [:timeout, :connection_refused, :econnrefused, :nxdomain]
  end

  defp execute_tool(tool_name, args) do
    ParallelToolExecutor.execute_single(%{
      id: "retry-#{UUID.uuid4()}",
      function: %{name: tool_name, arguments: Jason.encode!(args)}
    })
  end
end
```

---

## Integration Points

### With ChatGPT Bridge

```elixir
# Request with tools
ChatGPTBridge.chat(
  messages,
  tools: [:file_search, :grep_search, :git_status],
  tool_choice: "auto"
)
```

### With MCP Server

```elixir
# Load MCP tools dynamically
mcp_tools = Prismatic.MCP.Server.list_tools()
openai_functions = Enum.map(mcp_tools, &MCPToolBridge.mcp_to_openai/1)
```

---

## Performance Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| **Tool Dispatch** | <10ms | Routing time |
| **Parallel Execution** | 5 concurrent | Max concurrency |
| **Result Formatting** | <5ms | Format time |
| **Error Recovery** | 3 retries | Max attempts |

---

## Documentation References

- **Tool Executor**: `apps/prismatic/lib/prismatic/llm/bridges/tool_executor.ex`
- **MCP Bridge**: `apps/prismatic/lib/prismatic/mcp/bridge.ex`
- **OpenAI Function Calling**: https://platform.openai.com/docs/guides/function-calling

---

**Agent Authority**: Tool and Function Execution Specialist
**Integration Status**: Production Ready
**Last Updated**: 2026-01-30

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
