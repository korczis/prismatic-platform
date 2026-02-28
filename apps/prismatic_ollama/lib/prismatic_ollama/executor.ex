defmodule PrismaticOllama.Executor do
  @moduledoc """
  Executor for Ollama-based lab sessions.

  Provides a sandboxed execution loop for PrismaticLabs integration,
  dispatching operations to the PrismaticOllama facade. Follows the
  same spawn pattern as PlaybookExecutor and other lab executors.

  ## Supported Operations

    * `"chat"` - Chat completion via `PrismaticOllama.chat/2`
    * `"generate"` - Text generation via `PrismaticOllama.generate/2`
    * `"embed"` - Vector embedding via `PrismaticOllama.embed/2`
    * `"list_models"` - Model listing via `PrismaticOllama.list_models/0`
    * `"health"` - Health check via `PrismaticOllama.health/0`
  """

  require Logger

  @doc """
  Main execution loop for Ollama sandbox.

  Initializes state from the provided config and enters the receive loop
  to process execution messages from the SandboxManager.

  ## Parameters

    * `config` - Map with `:session_id` and `:config` keys
  """
  @spec run_loop(map()) :: :ok
  def run_loop(config) do
    Logger.info("Starting Ollama executor for session #{config.session_id}")

    state = %{
      session_id: config.session_id,
      config: config.config,
      execution_count: 0,
      history: []
    }

    execution_loop(state)
  end

  @doc """
  Executes a single Ollama operation.

  Dispatches to the appropriate `PrismaticOllama` function based on the
  `"operation"` field in the input data.

  ## Parameters

    * `input_data` - Map with `"operation"` key and operation-specific fields
    * `config` - Session configuration (unused for most operations)

  ## Returns

    * `{:ok, result}` - Operation result map
    * `{:error, reason}` - Operation failure reason
  """
  @spec execute(map(), map()) :: {:ok, map()} | {:error, term()}
  def execute(input_data, _config) do
    case Map.get(input_data, "operation") do
      "chat" ->
        execute_chat(input_data)

      "generate" ->
        execute_generate(input_data)

      "embed" ->
        execute_embed(input_data)

      "list_models" ->
        execute_list_models()

      "health" ->
        execute_health()

      nil ->
        {:error, "Missing required field: operation"}

      unknown ->
        {:error, "Unsupported operation: #{unknown}"}
    end
  end

  @spec execution_loop(map()) :: :ok
  defp execution_loop(state) do
    receive do
      {:execute, execution} ->
        case execute(execution.input_data, state.config) do
          {:ok, result} ->
            updated_state = update_state(state, execution, result)
            send(execution.reply_to, {:execution_result, {:ok, result}})
            execution_loop(updated_state)

          {:error, reason} ->
            send(execution.reply_to, {:execution_result, {:error, reason}})
            execution_loop(state)
        end

      :terminate ->
        Logger.info("Terminating Ollama executor for session #{state.session_id}")
        :ok

      unknown ->
        Logger.warning("Unknown message in Ollama executor: #{inspect(unknown)}")
        execution_loop(state)
    end
  end

  @spec execute_chat(map()) :: {:ok, map()} | {:error, term()}
  defp execute_chat(input_data) do
    prompt = Map.get(input_data, "prompt", "")
    opts = build_opts(input_data, [:model, :system, :temperature])

    case PrismaticOllama.chat(prompt, opts) do
      {:ok, response} ->
        {:ok,
         %{
           "operation" => "chat",
           "content" => response.content,
           "model" => response.model,
           "latency_ms" => response.latency_ms
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec execute_generate(map()) :: {:ok, map()} | {:error, term()}
  defp execute_generate(input_data) do
    prompt = Map.get(input_data, "prompt", "")
    opts = build_opts(input_data, [:model, :temperature])

    case PrismaticOllama.generate(prompt, opts) do
      {:ok, response} ->
        {:ok,
         %{
           "operation" => "generate",
           "text" => response.text,
           "model" => response.model,
           "latency_ms" => response.latency_ms
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec execute_embed(map()) :: {:ok, map()} | {:error, term()}
  defp execute_embed(input_data) do
    text = Map.get(input_data, "text", "")
    opts = build_opts(input_data, [:model])

    case PrismaticOllama.embed(text, opts) do
      {:ok, embedding} ->
        {:ok,
         %{
           "operation" => "embed",
           "embedding" => embedding,
           "dimensions" => length(embedding)
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec execute_list_models() :: {:ok, map()} | {:error, term()}
  defp execute_list_models do
    case PrismaticOllama.list_models() do
      {:ok, models} ->
        serialized =
          Enum.map(models, fn model ->
            Map.drop(model, [:__struct__])
          end)

        {:ok,
         %{
           "operation" => "list_models",
           "models" => serialized,
           "count" => length(models)
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec execute_health() :: {:ok, map()} | {:error, term()}
  defp execute_health do
    case PrismaticOllama.health() do
      {:ok, health} ->
        {:ok,
         %{
           "operation" => "health",
           "status" => to_string(health.status),
           "version" => health.version,
           "models_count" => health.models_count
         }}
    end
  end

  @spec build_opts(map(), [atom()]) :: keyword()
  defp build_opts(input_data, keys) do
    Enum.reduce(keys, [], fn key, acc ->
      case Map.get(input_data, to_string(key)) do
        nil -> acc
        value -> Keyword.put(acc, key, value)
      end
    end)
  end

  @doc false
  @spec update_state(map(), map(), map()) :: map()
  def update_state(state, execution, result) do
    history_entry = %{
      execution_id: execution.id,
      input: execution.input_data,
      result: result,
      timestamp: DateTime.utc_now()
    }

    %{
      state
      | execution_count: state.execution_count + 1,
        history: [history_entry | state.history]
    }
  end
end
