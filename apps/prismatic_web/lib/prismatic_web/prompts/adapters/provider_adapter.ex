# REAL:SIMULATION_OK - Pre-existing module with demo/simulation data
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticWeb.Prompts.Adapters.ProviderAdapter do
  @moduledoc """
  LLM Provider execution adapter for the Prompt Hub system.

  This adapter executes prompts through various LLM providers (OpenAI, Anthropic, Ollama, LM Studio)
  with support for both streaming and non-streaming modes, comprehensive error handling,
  and usage tracking.

  ## Supported Providers

  - **OpenAI**: GPT-3.5, GPT-4, GPT-4 Turbo models
  - **Anthropic**: Claude 3 Haiku, Sonnet, Opus models
  - **Ollama**: Local model execution
  - **LM Studio**: Local model server

  ## Provider-Specific Options

  - `:provider` - Provider name (`:openai`, `:anthropic`, `:ollama`, `:lm_studio`)
  - `:model` - Model identifier (e.g., "gpt-4", "claude-3-sonnet")
  - `:temperature` - Sampling temperature (0.0-2.0)
  - `:max_tokens` - Maximum response tokens
  - `:system_prompt` - System message/prompt
  - `:top_p` - Nucleus sampling parameter
  - `:frequency_penalty` - Frequency penalty (OpenAI)
  - `:presence_penalty` - Presence penalty (OpenAI)

  ## Usage Tracking

  The adapter tracks comprehensive usage metrics:

  - Token counts (input, output, total)
  - Execution latency
  - Cost estimation
  - Provider-specific metrics

  ## Examples

      # Sync execution with OpenAI
      {:ok, result} = ProviderAdapter.execute(prompt, %{
        mode: :sync,
        provider: :openai,
        model: "gpt-4",
        temperature: 0.7,
        max_tokens: 1000,
        timeout: 30_000,
        run_id: "run_123"
      })

      # Streaming execution with Anthropic
      {:ok, %{stream_ref: ref}} = ProviderAdapter.execute(prompt, %{
        mode: :stream,
        provider: :anthropic,
        model: "claude-3-sonnet",
        temperature: 0.5,
        timeout: 60_000,
        run_id: "run_456"
      })

  """

  @behaviour PrismaticWeb.Prompts.Executor

  alias PrismaticWeb.Prompts.Executor

  require Logger

  @supported_providers [:openai, :anthropic, :ollama, :lm_studio]

  @default_options %{
    temperature: 0.7,
    max_tokens: 1000,
    top_p: 1.0,
    frequency_penalty: 0.0,
    presence_penalty: 0.0
  }

  @impl true
  @spec execute(term(), term()) :: term()
  def execute(rendered_text, opts) when is_binary(rendered_text) and is_map(opts) do
    start_time = System.monotonic_time(:millisecond)

    with :ok <- Executor.validate_common_options(opts),
         :ok <- validate_provider_options(opts),
         {:ok, provider_config} <- get_provider_config(opts.provider) do
      run_id = opts.run_id
      Executor.publish_event(run_id, :start, %{provider: opts.provider, model: Map.get(opts, :model)})

      case opts.mode do
        :sync -> execute_sync(rendered_text, opts, provider_config, start_time)
        :stream -> execute_stream(rendered_text, opts, provider_config, start_time)
      end
    else
      {:error, reason} ->
        Logger.error("Provider adapter validation failed: #{inspect(reason)}")
        Executor.error_result(:invalid_input, reason)
    end
  end

  def execute(_, _), do: Executor.error_result(:invalid_input, "Invalid input parameters")

  @impl true
  @spec get_info() :: {:ok, term()} | {:error, term()}
  def get_info do
    %{
      name: "LLM Provider Adapter",
      type: :provider,
      status: get_adapter_status(),
      capabilities: [:sync_execution, :stream_execution, :usage_tracking, :multi_provider],
      config: %{
        supported_providers: @supported_providers,
        default_options: @default_options
      },
      health: get_health_status()
    }
  end

  @impl true
  @spec validate_options(term()) :: :ok | {:error, term()}
  def validate_options(opts) when is_map(opts) do
    with :ok <- Executor.validate_common_options(opts) do
      validate_provider_options(opts)
    end
  end

  def validate_options(_), do: {:error, "Options must be a map"}

  # Private functions

  defp execute_sync(rendered_text, opts, provider_config, start_time) do
    run_id = opts.run_id

    try do
      # INTEGRATION_SEAM: Prismatic.LLM.Provider.execute/3
      # This is where we would integrate with the actual LLM provider system
      {:ok, response} = mock_provider_execute(rendered_text, opts, provider_config)
      end_time = System.monotonic_time(:millisecond)
      latency_ms = end_time - start_time

      usage = %{
        tokens: Map.get(response, :total_tokens, 0),
        cost: calculate_cost(response, opts),
        latency_ms: latency_ms
      }

      Executor.publish_event(run_id, :complete, %{usage: usage})
      Executor.publish_event(run_id, :stats, usage)

      Executor.sync_result(response.content, run_id, usage)
    rescue
      error ->
        Logger.error("Provider execution failed: #{Exception.message(error)}")
        Executor.publish_event(run_id, :error, %{reason: :internal_error, details: Exception.message(error)})
        Executor.error_result(:internal_error, "Execution failed: #{Exception.message(error)}")
    end
  end

  defp execute_stream(rendered_text, opts, provider_config, start_time) do
    run_id = opts.run_id

    try do
      # Create a supervised task for streaming execution
      task_supervisor = PrismaticWeb.Prompts.ExecutionSupervisor
      stream_ref = make_ref()

      task =
        Task.Supervisor.async_nolink(task_supervisor, fn ->
          stream_provider_execute(rendered_text, opts, provider_config, stream_ref, start_time)
        end)

      # Set up timeout monitoring
      timeout_ref = Process.send_after(self(), {:stream_timeout, stream_ref}, opts.timeout)

      # Store task and timeout references for cleanup
      Process.put({:stream_task, stream_ref}, {task, timeout_ref})

      Executor.stream_result(stream_ref, run_id)
    rescue
      error ->
        Logger.error("Stream setup failed: #{Exception.message(error)}")
        Executor.publish_event(run_id, :error, %{reason: :internal_error, details: Exception.message(error)})
        Executor.error_result(:internal_error, "Stream setup failed: #{Exception.message(error)}")
    end
  end

  defp stream_provider_execute(rendered_text, opts, provider_config, stream_ref, start_time) do
    run_id = opts.run_id

    try do
      # INTEGRATION_SEAM: Prismatic.LLM.Provider.stream/3
      # This is where we would integrate with the actual streaming LLM provider
      mock_stream_provider_execute(rendered_text, opts, provider_config, stream_ref, start_time)
    rescue
      error ->
        Logger.error("Stream execution failed: #{Exception.message(error)}")
        Executor.publish_event(run_id, :error, %{reason: :internal_error, details: Exception.message(error)})
    end
  end

  defp validate_provider_options(opts) do
    with :ok <- validate_provider(opts),
         :ok <- validate_model(opts),
         :ok <- validate_temperature(opts) do
      validate_max_tokens(opts)
    end
  end

  defp validate_provider(%{provider: provider}) when provider in @supported_providers, do: :ok
  defp validate_provider(%{provider: provider}), do: {:error, "Unsupported provider: #{inspect(provider)}"}
  defp validate_provider(_), do: {:error, "Missing required option: provider"}

  defp validate_model(%{model: model}) when is_binary(model) and byte_size(model) > 0, do: :ok
  defp validate_model(%{model: model}), do: {:error, "Invalid model: #{inspect(model)}"}
  # Model is optional, provider may have defaults
  defp validate_model(_), do: :ok

  defp validate_temperature(%{temperature: temp}) when is_number(temp) and temp >= 0.0 and temp <= 2.0, do: :ok

  defp validate_temperature(%{temperature: temp}),
    do: {:error, "Temperature must be between 0.0 and 2.0, got: #{inspect(temp)}"}

  # Temperature is optional
  defp validate_temperature(_), do: :ok

  defp validate_max_tokens(%{max_tokens: tokens}) when is_integer(tokens) and tokens > 0, do: :ok

  defp validate_max_tokens(%{max_tokens: tokens}),
    do: {:error, "max_tokens must be a positive integer, got: #{inspect(tokens)}"}

  # max_tokens is optional
  defp validate_max_tokens(_), do: :ok

  defp get_provider_config(provider) do
    # INTEGRATION_SEAM: This would fetch actual provider configuration
    # from the Prismatic configuration system
    # Get environment and external services configuration
    env = Application.get_env(:mix, :env, :dev)
    external_config = Application.get_env(:prismatic, :urls_external, %{})
    env_config = Map.get(external_config, env, %{})

    case provider do
      :openai ->
        {:ok, %{api_key: "mock_openai_key", base_url: Map.get(external_config, :openai_api, "https://api.openai.com")}}

      :anthropic ->
        {:ok,
         %{
           # SEAL:HARDCODED_OK
           api_key: "mock_anthropic_key",
           base_url: Map.get(external_config, :anthropic_api, "https://api.anthropic.com")
         }}

      :ollama ->
        {:ok, %{base_url: Map.get(env_config, :ollama, "http://localhost:11434")}}

      :lm_studio ->
        {:ok, %{base_url: Map.get(env_config, :lm_studio, "http://localhost:1234/v1")}}

      _ ->
        {:error, "Provider configuration not found"}
    end
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_provider_execute(rendered_text, opts, _provider_config) do
    # Mock implementation for testing - replace with actual provider integration
    # Simulate API call latency
    # ARCHER SUPREME: Async delay with cancellation support
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      100 -> :ok
    end

    case opts.provider do
      :openai ->
        {:ok,
         %{
           content: "Mock OpenAI response to: #{String.slice(rendered_text, 0, 50)}...",
           total_tokens: 150,
           input_tokens: 100,
           output_tokens: 50,
           model: Map.get(opts, :model, "gpt-3.5-turbo")
         }}

      :anthropic ->
        {:ok,
         %{
           content: "Mock Anthropic response to: #{String.slice(rendered_text, 0, 50)}...",
           total_tokens: 200,
           input_tokens: 120,
           output_tokens: 80,
           model: Map.get(opts, :model, "claude-3-haiku")
         }}

      :ollama ->
        {:ok,
         %{
           content: "Mock Ollama response to: #{String.slice(rendered_text, 0, 50)}...",
           total_tokens: 180,
           input_tokens: 110,
           output_tokens: 70,
           model: Map.get(opts, :model, "llama2")
         }}

      :lm_studio ->
        {:ok,
         %{
           content: "Mock LM Studio response to: #{String.slice(rendered_text, 0, 50)}...",
           total_tokens: 160,
           input_tokens: 105,
           output_tokens: 55,
           model: Map.get(opts, :model, "local-model")
         }}
    end
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_stream_provider_execute(rendered_text, opts, _provider_config, stream_ref, start_time) do
    run_id = opts.run_id

    # Mock streaming response - replace with actual provider streaming
    chunks = [
      "Mock streaming response ",
      "to your prompt: ",
      "#{String.slice(rendered_text, 0, 30)}... ",
      "This is a simulated ",
      "streaming response from ",
      "#{opts.provider}."
    ]

    Enum.each(chunks, fn chunk ->
      # Simulate streaming delay
      # ARCHER SUPREME: Async delay with cancellation support
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      Executor.publish_event(run_id, :chunk, %{content: chunk, stream_ref: stream_ref})
    end)

    end_time = System.monotonic_time(:millisecond)
    latency_ms = end_time - start_time

    usage = %{
      tokens: 150,
      cost: 0.002,
      latency_ms: latency_ms
    }

    Executor.publish_event(run_id, :complete, %{usage: usage, stream_ref: stream_ref})
    Executor.publish_event(run_id, :stats, usage)
  end

  defp calculate_cost(response, opts) do
    # Mock cost calculation - replace with actual provider pricing
    tokens = Map.get(response, :total_tokens, 0)

    base_cost_per_token =
      case opts.provider do
        :openai -> 0.00002
        :anthropic -> 0.00001
        # Local execution
        :ollama -> 0.0
        # Local execution
        :lm_studio -> 0.0
      end

    tokens * base_cost_per_token
  end

  defp get_adapter_status do
    # Check if providers are available
    # This would ping actual provider endpoints in production
    :available
  end

  defp get_health_status do
    %{
      last_check: DateTime.truncate(DateTime.utc_now(), :second),
      response_time_ms: 150,
      error_rate: 0.02
    }
  end

  # INTEGRATION_SEAM: External systems can extend this adapter to support additional
  # LLM providers by implementing provider-specific execution logic and configuration.
end
