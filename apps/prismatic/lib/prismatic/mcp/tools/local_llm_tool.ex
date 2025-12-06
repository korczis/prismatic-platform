defmodule Prismatic.MCP.Tools.LocalLLMTool do
  @moduledoc """
  MCP Tool for Local LLM Provider Access.

  This tool exposes local LLM capabilities through the MCP protocol,
  enabling AI agents to execute LLM requests with full observability.

  ## Tool Registration

  ```json
  {
    "name": "local_llm",
    "description": "Execute LLM requests using local providers (Ollama, LM Studio)",
    "inputSchema": {
      "type": "object",
      "properties": {
        "action": {
          "type": "string",
          "enum": ["chat", "stream", "status", "models", "cost_estimate"]
        },
        "profile": {
          "type": "string",
          "default": "default"
        },
        "messages": {
          "type": "array",
          "items": {
            "type": "object",
            "properties": {
              "role": {"type": "string"},
              "content": {"type": "string"}
            }
          }
        },
        "model": {"type": "string"},
        "params": {"type": "object"}
      },
      "required": ["action"]
    }
  }
  ```

  ## Actions

  - `chat` - Execute chat completion
  - `stream` - Execute streaming chat
  - `status` - Get provider status
  - `models` - List available models
  - `cost_estimate` - Estimate request cost

  ## Integration

  This tool integrates with:
  - Provider Profiles for intelligent routing
  - IR/PVM Executor for observability
  - Blackboard for evidence logging
  """

  # Note: ToolBehaviour may be defined elsewhere or this is a standalone tool
  # @behaviour Prismatic.MCP.ToolBehaviour

  require Logger

  alias Prismatic.LLM.ProviderProfiles
  alias PrismaticIrPvm.LLM.ProviderProfileExecutor

  @tool_name "local_llm"

  @doc "Get the tool name"
  def name, do: @tool_name

  @doc "Get the tool description"
  def description do
    "Execute LLM requests using local providers (Ollama, LM Studio) with zero API cost"
  end

  @doc "Get the JSON Schema for input validation"
  def input_schema do
    %{
      type: "object",
      properties: %{
        action: %{
          type: "string",
          enum: ["chat", "stream", "status", "models", "cost_estimate"],
          description: "Action to perform"
        },
        profile: %{
          type: "string",
          default: "default",
          description: "Provider profile (default, local_only, code_generation, reasoning)"
        },
        messages: %{
          type: "array",
          items: %{
            type: "object",
            properties: %{
              role: %{type: "string", enum: ["system", "user", "assistant"]},
              content: %{type: "string"}
            },
            required: ["role", "content"]
          },
          description: "Chat messages"
        },
        prompt: %{
          type: "string",
          description: "Simple prompt (converted to user message)"
        },
        model: %{
          type: "string",
          description: "Specific model to use (overrides profile default)"
        },
        params: %{
          type: "object",
          description: "Model parameters (temperature, max_tokens, etc.)"
        }
      },
      required: ["action"]
    }
  end

  @doc "Execute the tool with params and context"
  def execute(params, context) do
    action = Map.get(params, "action")
    profile_id = Map.get(params, "profile", "default") |> String.to_existing_atom()

    Logger.info("[LocalLLMTool] Executing action: #{action}, profile: #{profile_id}")

    case action do
      "chat" -> execute_chat(params, profile_id, context)
      "stream" -> execute_stream(params, profile_id, context)
      "status" -> execute_status()
      "models" -> execute_models()
      "cost_estimate" -> execute_cost_estimate(params, profile_id)
      _ -> {:error, "Unknown action: #{action}"}
    end
  rescue
    e ->
      Logger.error("[LocalLLMTool] Error: #{inspect(e)}")
      {:error, "Execution error: #{inspect(e)}"}
  end

  # Action implementations

  defp execute_chat(params, profile_id, context) do
    messages = build_messages(params)
    model = Map.get(params, "model")
    params_map = Map.get(params, "params", %{})

    opts =
      [
        profile: profile_id,
        messages: messages,
        workflow_id: Map.get(context, :workflow_id)
      ]
      |> maybe_add_model(model)
      |> maybe_add_params(params_map)

    case ProviderProfileExecutor.execute(opts) do
      {:ok, result} ->
        {:ok,
         %{
           content: extract_content(result.response),
           run_id: result.envelope.run_id,
           duration_ms: result.envelope.duration_ms,
           cost: Decimal.to_string(result.envelope.cost),
           usage: result.usage
         }}

      {:error, error} ->
        {:error, format_error(error)}
    end
  end

  defp execute_stream(params, profile_id, context) do
    messages = build_messages(params)

    opts = [
      profile: profile_id,
      messages: messages,
      workflow_id: Map.get(context, :workflow_id)
    ]

    case ProviderProfileExecutor.execute_stream(opts) do
      {:ok, result} ->
        # For MCP, we need to collect the stream
        content =
          result.stream
          |> Enum.to_list()
          |> Enum.join("")

        {:ok,
         %{
           content: content,
           run_id: result.envelope.run_id,
           streaming: true
         }}

      {:error, error} ->
        {:error, format_error(error)}
    end
  end

  defp execute_status do
    status = ProviderProfiles.provider_status()

    formatted =
      status
      |> Enum.map(fn {provider, available} ->
        emoji = if available, do: "✅", else: "❌"
        "#{emoji} #{provider}: #{if available, do: "available", else: "unavailable"}"
      end)
      |> Enum.join("\n")

    {:ok,
     %{
       status: status,
       formatted: formatted,
       local_available: Map.get(status, :ollama) || Map.get(status, :lmstudio)
     }}
  end

  defp execute_models do
    # Get models from both local providers
    ollama_models = get_ollama_models()
    lmstudio_models = get_lmstudio_models()

    {:ok,
     %{
       ollama: ollama_models,
       lmstudio: lmstudio_models,
       total_count: length(ollama_models) + length(lmstudio_models)
     }}
  end

  defp execute_cost_estimate(params, profile_id) do
    messages = build_messages(params)

    case ProviderProfiles.load_profile(profile_id) do
      {:ok, profile} ->
        {:ok, cost} = ProviderProfiles.estimate_cost(profile, messages)

        {:ok,
         %{
           estimated_cost: Decimal.to_string(cost),
           is_zero_cost: Decimal.equal?(cost, Decimal.new("0.0")),
           profile: profile.name,
           note:
             if(Decimal.equal?(cost, Decimal.new("0.0")),
               do: "Using local provider - no API cost",
               else: "Using cloud provider - API cost applies"
             )
         }}

      {:error, _} ->
        {:error, "Profile not found: #{profile_id}"}
    end
  end

  # Helper functions

  defp build_messages(%{"messages" => messages}) when is_list(messages) do
    Enum.map(messages, fn msg ->
      %{
        role: String.to_existing_atom(Map.get(msg, "role", "user")),
        content: Map.get(msg, "content", "")
      }
    end)
  end

  defp build_messages(%{"prompt" => prompt}) when is_binary(prompt) do
    [%{role: :user, content: prompt}]
  end

  defp build_messages(_), do: []

  defp maybe_add_model(opts, nil), do: opts
  defp maybe_add_model(opts, model), do: Keyword.put(opts, :model, model)

  defp maybe_add_params(opts, params) when map_size(params) == 0, do: opts
  defp maybe_add_params(opts, params), do: Keyword.put(opts, :params, params)

  defp extract_content(%{content: content}) when is_binary(content), do: content
  defp extract_content(%{"content" => content}) when is_binary(content), do: content

  defp extract_content(%{"choices" => [%{"message" => %{"content" => content}} | _]}),
    do: content

  defp extract_content(response) when is_binary(response), do: response
  defp extract_content(response), do: inspect(response)

  defp format_error(%{error: error}), do: inspect(error)
  defp format_error(error), do: inspect(error)

  defp get_ollama_models do
    # Dynamic module call to avoid cross-app compile dependency
    adapter_module = Module.concat([PrismaticWeb, LLM, Providers, OllamaAdapter])

    if Code.ensure_loaded?(adapter_module) do
      case apply(adapter_module, :list_models, []) do
        {:ok, models} -> models
        _ -> []
      end
    else
      []
    end
  rescue
    _ -> []
  end

  defp get_lmstudio_models do
    # Dynamic module call to avoid cross-app compile dependency
    adapter_module = Module.concat([PrismaticWeb, LLM, Providers, LMStudioAdapter])

    if Code.ensure_loaded?(adapter_module) do
      case apply(adapter_module, :list_models, []) do
        {:ok, models} -> Enum.map(models, & &1["id"])
        _ -> []
      end
    else
      []
    end
  rescue
    _ -> []
  end
end
