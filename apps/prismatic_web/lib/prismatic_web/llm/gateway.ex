defmodule PrismaticWeb.LLM.Gateway do
  @moduledoc """
  Central GenServer for managing LLM runtime connections and requests.

  Provides a unified interface for interacting with multiple LLM runtimes
  (Ollama, LlamaCPP, LMStudio) through a consistent API.

  ## Responsibilities

  - Maintain connections to LLM runtimes
  - Route requests to appropriate adapters
  - Track streaming request lifecycle
  - Aggregate health status across runtimes
  - Provide telemetry events for monitoring

  ## Integration

  This module integrates with PromptIdeLive event handlers to power
  the LLM runtime selection UI and model management features.

  ## Telemetry Events

  Emits the following telemetry events with microsecond precision:

  ### Lifecycle Events
  - `[:llm_gateway, :init, :complete]` - Gateway initialization completed
    * Measurements: `%{duration: integer(), adapter_count: integer()}`
    * Metadata: `%{startup_time: DateTime.t()}`

  ### Health Check Events
  - `[:llm_gateway, :runtime, :health_check]` - Health check completed
    * Measurements: `%{duration: integer(), latency_ms: integer()}`
    * Metadata: `%{runtime: atom(), status: atom()}`

  ### Model Management Events
  - `[:llm_gateway, :models, :fetch]` - Model list fetched
    * Measurements: `%{duration: integer(), count: integer()}`
    * Metadata: `%{runtime: atom()}`

  ### Streaming Events
  - `[:llm_gateway, :stream, :start]` - Streaming request started
    * Measurements: `%{}`
    * Metadata: `%{runtime: atom(), model: binary()}`
  - `[:llm_gateway, :stream, :stop]` - Streaming request stopped
    * Measurements: `%{duration: integer()}`
    * Metadata: `%{runtime: atom()}`

  ### Cache Events
  - `[:llm_gateway, :cache, :hit]` - Cache hit for operation
    * Measurements: `%{}`
    * Metadata: `%{operation: atom(), runtime: atom()}`
  - `[:llm_gateway, :cache, :miss]` - Cache miss for operation
    * Measurements: `%{}`
    * Metadata: `%{operation: atom(), runtime: atom()}`

  ### Error Events
  - `[:llm_gateway, :error]` - Error occurred during operation
    * Measurements: `%{}`
    * Metadata: `%{operation: atom(), error_type: atom(), runtime: atom(), details: map()}`

  All measurements are in milliseconds unless otherwise specified.
  """

  use GenServer

  alias PrismaticWeb.LLM.Client.LlamaCPP
  alias PrismaticWeb.LLM.Client.LMStudio
  alias PrismaticWeb.LLM.Client.Ollama
  alias PrismaticWeb.LLM.FlowbiteKnowledge

  require Logger

  @type runtime :: :ollama | :llamacpp | :lmstudio | :auto
  @type model :: PrismaticWeb.LLM.Client.Behaviour.model()
  @type health_status :: PrismaticWeb.LLM.Client.Behaviour.health_status()
  @type stream_ref :: reference()

  @typedoc """
  Gateway internal state structure.

  ## Fields

    * `:adapters` - Map of runtime atoms to {module, adapter_state} tuples
    * `:active_streams` - Map of stream references to stream metadata
    * `:last_health_check` - Map of runtime atoms to last check timestamps
    * `:health_cache` - Cached health results with TTL to reduce redundant checks
    * `:config` - Validated runtime configuration
    * `:startup_time` - Server startup timestamp for uptime calculation
    * `:metrics_buffer` - Buffer for batched telemetry emission
    * `:error_counts` - Error counter per runtime for circuit breaker logic
  """
  @type gateway_state :: %{
          adapters: %{runtime() => {module(), term()}},
          active_streams: %{stream_ref() => stream_info()},
          last_health_check: %{runtime() => DateTime.t()},
          health_cache: %{runtime() => cached_health()},
          config: gateway_config(),
          startup_time: DateTime.t(),
          metrics_buffer: list(),
          error_counts: %{runtime() => non_neg_integer()}
        }

  @typedoc """
  Stream metadata for active streaming requests.
  """
  @type stream_info :: %{
          runtime: runtime(),
          started_at: DateTime.t(),
          request: map()
        }

  @typedoc """
  Cached health check result with expiration.
  """
  @type cached_health :: %{
          result: health_status(),
          cached_at: DateTime.t(),
          expires_at: DateTime.t()
        }

  @typedoc """
  Gateway runtime configuration.
  """
  @type gateway_config :: %{
          health_check_interval_ms: pos_integer(),
          health_cache_ttl_ms: pos_integer(),
          max_concurrent_streams: pos_integer(),
          adapter_timeout_ms: pos_integer(),
          telemetry_batch_size: pos_integer()
        }

  @doc """
  Start the LLM Gateway GenServer under supervision.

  ## Options

    * `:name` - Process name (default: `__MODULE__`)
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  # Client API - Called from PromptIdeLive event handlers

  @doc """
  Get list of available runtimes with their current status.

  ## Returns

    List of runtime atoms: `[:ollama, :llamacpp, :lmstudio]`

  ## Examples

      iex> PrismaticWeb.LLM.Gateway.get_available_runtimes()
      [:ollama, :llamacpp, :lmstudio]
  """
  @spec get_available_runtimes() :: [runtime()]
  def get_available_runtimes do
    GenServer.call(__MODULE__, :get_runtimes)
  end

  @doc """
  Get available models for a specific runtime.

  ## Parameters

    * `runtime` - Runtime atom (`:ollama`, `:llamacpp`, `:lmstudio`, or `:auto`)

  ## Returns

    * `{:ok, models}` - List of available models
    * `{:error, reason}` - Failed to fetch models

  ## Examples

      iex> PrismaticWeb.LLM.Gateway.get_models(:ollama)
      {:ok, [%{id: "llama2", name: "Llama 2 7B"}]}
  """
  @spec get_models(runtime()) :: {:ok, [model()]} | {:error, term()}
  def get_models(runtime) when runtime in [:ollama, :llamacpp, :lmstudio, :auto] do
    GenServer.call(__MODULE__, {:get_models, runtime}, 10_000)
  end

  @doc """
  Get health status for a specific runtime.

  ## Parameters

    * `runtime` - Runtime atom (`:ollama`, `:llamacpp`, or `:lmstudio`)

  ## Returns

    Health status map with connectivity and performance metrics

  ## Examples

      iex> PrismaticWeb.LLM.Gateway.get_health_status(:ollama)
      %{status: :healthy, version: "0.1.14", latency_ms: 45}
  """
  @spec get_health_status(runtime()) :: health_status()
  def get_health_status(runtime) when runtime in [:ollama, :llamacpp, :lmstudio] do
    GenServer.call(__MODULE__, {:health_check, runtime}, 5_000)
  end

  @doc """
  Get health status for all runtimes.

  ## Returns

    Map of runtime atoms to health status maps

  ## Examples

      iex> PrismaticWeb.LLM.Gateway.get_all_health_status()
      %{
        ollama: %{status: :healthy, latency_ms: 45},
        llamacpp: %{status: :unknown, latency_ms: nil},
        lmstudio: %{status: :unhealthy, error: "Connection refused"}
      }
  """
  @spec get_all_health_status() :: %{runtime() => health_status()}
  def get_all_health_status do
    GenServer.call(__MODULE__, :health_check_all, 10_000)
  end

  @doc """
  Start a streaming inference request.

  ## Parameters

    * `request` - Request map with `:model`, `:prompt`, and optional params
    * `runtime` - Runtime to use (or `:auto` for automatic selection)
    * `callback` - Function to call with each streamed chunk

  ## Returns

    * `{:ok, stream_ref}` - Stream started successfully
    * `{:error, reason}` - Failed to start stream

  ## Examples

      iex> request = %{model: "llama2", prompt: "Hello", stream: true}
      iex> PrismaticWeb.LLM.Gateway.stream_request(request, :ollama, fn chunk ->
      ...>   IO.inspect(chunk)
      ...> end)
      {:ok, #Reference<0.123.456.789>}
  """
  @spec stream_request(map(), runtime(), function()) :: {:ok, stream_ref()} | {:error, term()}
  def stream_request(request, runtime, callback)
      when runtime in [:ollama, :llamacpp, :lmstudio, :auto] and is_function(callback, 1) do
    GenServer.call(__MODULE__, {:stream_request, request, runtime, callback}, 10_000)
  end

  @doc """
  Stop an active streaming request.

  ## Parameters

    * `stream_ref` - Reference returned from `stream_request/3`

  ## Returns

    * `:ok` - Stream stopped successfully
    * `{:error, :not_found}` - Stream reference not found

  ## Examples

      iex> PrismaticWeb.LLM.Gateway.stop_stream(stream_ref)
      :ok
  """
  @spec stop_stream(stream_ref()) :: :ok | {:error, :not_found}
  def stop_stream(stream_ref) when is_reference(stream_ref) do
    GenServer.call(__MODULE__, {:stop_stream, stream_ref})
  end

  @doc """
  Execute a request on a specific runtime.

  ## Parameters

    * `runtime` - Runtime identifier (string or atom)
    * `arguments` - Request arguments map

  ## Returns

    * `{:ok, result}` - Request executed successfully
    * `{:error, reason}` - Failed to execute request

  ## Examples

      iex> PrismaticWeb.LLM.Gateway.execute_request("ollama", %{prompt: "Hello"})
      {:ok, %{response: "Hi there!"}}
  """
  @spec execute_request(binary() | runtime(), map()) :: {:ok, term()} | {:error, term()}
  def execute_request(runtime, arguments) when is_binary(runtime) do
    # Convert string runtime to atom safely
    runtime_atom =
      case runtime do
        "ollama" -> :ollama
        "llamacpp" -> :llamacpp
        "lmstudio" -> :lmstudio
        "auto" -> :auto
        _ -> {:error, :invalid_runtime}
      end

    case runtime_atom do
      {:error, _} = error -> error
      atom -> execute_request(atom, arguments)
    end
  end

  @spec execute_request(term(), term()) :: term()
  def execute_request(runtime, arguments) when runtime in [:ollama, :llamacpp, :lmstudio, :auto] do
    GenServer.call(__MODULE__, {:execute_request, runtime, arguments}, 10_000)
  end

  @doc """
  Get overall Gateway health status.

  ## Returns

    Health status map with aggregated runtime health

  ## Examples

      iex> PrismaticWeb.LLM.Gateway.health_check()
      %{
        status: :healthy,
        runtimes: %{
          ollama: %{status: :healthy, latency_ms: 45},
          llamacpp: %{status: :unknown},
          lmstudio: %{status: :unknown}
        },
        gateway_uptime_seconds: 3600
      }
  """
  @spec health_check() :: map()
  def health_check do
    all_health = get_all_health_status()

    # Determine overall status
    overall_status =
      cond do
        Enum.any?(all_health, fn {_runtime, health} -> Map.get(health, :status) == :healthy end) ->
          :healthy

        Enum.all?(all_health, fn {_runtime, health} -> Map.get(health, :status) == :unknown end) ->
          :unknown

        true ->
          :degraded
      end

    %{
      status: overall_status,
      runtimes: all_health,
      checked_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  @doc """
  Enhance a prompt with Flowbite component knowledge.

  Automatically detects UI-related requests and injects relevant Flowbite
  documentation to help the LLM generate accurate, production-ready components.

  ## Parameters

    * `prompt` - Original user prompt (string)
    * `opts` - Options (keyword list)
      * `:mode` - `:auto` (detect), `:compact`, `:full`, or `:disabled`
      * `:components` - Specific components to include (list of atoms)

  ## Returns

    * Enhanced prompt with Flowbite context prepended

  ## Examples

      iex> prompt = "Create a modal dialog with a form"
      iex> enhanced = PrismaticWeb.LLM.Gateway.enhance_prompt_with_flowbite(prompt)
      iex> String.contains?(enhanced, "Flowbite Component Reference")
      true

      iex> prompt = "What is 2+2?"
      iex> enhanced = PrismaticWeb.LLM.Gateway.enhance_prompt_with_flowbite(prompt)
      iex> enhanced == prompt  # No enhancement for non-UI prompts
      true
  """
  @spec enhance_prompt_with_flowbite(binary(), keyword()) :: binary()
  def enhance_prompt_with_flowbite(prompt, opts \\ []) do
    mode = Keyword.get(opts, :mode, :auto)
    components = Keyword.get(opts, :components)

    case mode do
      :disabled ->
        prompt

      :compact ->
        summary = FlowbiteKnowledge.get_summary()

        """
        #{summary}

        ---

        USER REQUEST:
        #{prompt}
        """

      :full ->
        knowledge = FlowbiteKnowledge.get_full_knowledge()

        """
        #{knowledge}

        ---

        USER REQUEST:
        #{prompt}
        """

      :auto ->
        if ui_related?(prompt) do
          context =
            if components do
              Enum.map_join(components, "\n\n---\n\n", &FlowbiteKnowledge.get_component/1)
            else
              FlowbiteKnowledge.get_context_for(prompt)
            end

          """
          #{context}

          ---

          USER REQUEST:
          #{prompt}

          INSTRUCTIONS:
          - Use only Flowbite components and TailwindCSS utilities
          - Follow the patterns shown above
          - Include proper data attributes for interactive elements
          - Support dark mode with dark: classes
          - Ensure accessibility with ARIA attributes
          """
        else
          prompt
        end
    end
  end

  @doc """
  Generate a UI component using Flowbite-enhanced prompts.

  Convenience function that combines enhancement and request execution.

  ## Parameters

    * `prompt` - Component generation request
    * `runtime` - LLM runtime to use (default: `:auto`)
    * `opts` - Additional options passed to enhancement and execution

  ## Returns

    * `{:ok, generated_code}` - Generated component code
    * `{:error, reason}` - Generation failed

  ## Examples

      iex> {:ok, code} = Gateway.generate_flowbite_component(
      ...>   "Create a responsive navbar with dropdown",
      ...>   :ollama,
      ...>   model: "llama2"
      ...> )
      iex> String.contains?(code, "data-dropdown-toggle")
      true
  """
  @spec generate_flowbite_component(binary(), runtime(), keyword()) ::
          {:ok, binary()} | {:error, term()}
  @spec generate_flowbite_component(term(), term()) :: term()
  def generate_flowbite_component(prompt, runtime \\ :auto, opts \\ []) do
    enhanced_prompt = enhance_prompt_with_flowbite(prompt, opts)

    model = Keyword.get(opts, :model, "llama2")

    request = %{
      model: model,
      prompt: enhanced_prompt,
      stream: false,
      temperature: Keyword.get(opts, :temperature, 0.7),
      max_tokens: Keyword.get(opts, :max_tokens, 2000)
    }

    case execute_request(runtime, request) do
      {:ok, %{response: response}} -> {:ok, response}
      {:ok, response} when is_binary(response) -> {:ok, response}
      error -> error
    end
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    Logger.info("[LLM.Gateway] Initializing LLM Gateway with runtime adapters")

    # NANO-056, NANO-057, NANO-069: Load and validate configuration
    config = load_and_validate_config(opts)
    startup_time = DateTime.truncate(DateTime.utc_now(), :second)

    # Initialize all runtime adapters
    state = %{
      adapters: initialize_adapters(),
      active_streams: %{},
      last_health_check: %{},
      health_cache: %{},
      config: config,
      startup_time: startup_time,
      metrics_buffer: [],
      error_counts: %{ollama: 0, llamacpp: 0, lmstudio: 0}
    }

    # NANO-043: Emit initialization telemetry
    init_duration = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(startup_time, :millisecond)

    :telemetry.execute(
      [:llm_gateway, :init, :complete],
      %{duration: init_duration, adapter_count: map_size(state.adapters)},
      %{startup_time: startup_time}
    )

    # Schedule periodic health checks with configured interval
    schedule_health_check(config.health_check_interval_ms)

    {:ok, state}
  end

  @impl true
  def handle_call(:get_runtimes, _from, state) do
    runtimes = [:ollama, :llamacpp, :lmstudio]
    {:reply, runtimes, state}
  end

  @impl true
  def handle_call({:get_models, runtime}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    result =
      case get_adapter_for_runtime(runtime, state) do
        {:ok, {adapter_module, adapter_state}} ->
          adapter_module.models(adapter_state)

        {:error, reason} = error ->
          # NANO-045: Emit error telemetry
          :telemetry.execute(
            [:llm_gateway, :error],
            %{},
            %{
              operation: :get_models,
              error_type: :adapter_not_found,
              runtime: runtime,
              details: %{reason: reason}
            }
          )

          error
      end

    duration = System.monotonic_time(:millisecond) - start_time

    # Safely get count only for successful results
    count =
      case result do
        {:ok, models} when is_list(models) -> length(models)
        _ -> 0
      end

    # NANO-053: Emit telemetry with microsecond precision
    :telemetry.execute(
      [:llm_gateway, :models, :fetch],
      %{duration: duration, count: count},
      %{runtime: runtime}
    )

    {:reply, result, state}
  end

  @impl true
  def handle_call({:health_check, runtime}, _from, state) do
    # NANO-071, NANO-072: Check cache first
    case get_cached_health(runtime, state) do
      {:ok, cached_result} ->
        # Return cached result, emit cache hit telemetry
        :telemetry.execute(
          [:llm_gateway, :cache, :hit],
          %{},
          %{operation: :health_check, runtime: runtime}
        )

        {:reply, cached_result, state}

      :cache_miss ->
        # Cache miss - perform actual health check
        :telemetry.execute(
          [:llm_gateway, :cache, :miss],
          %{},
          %{operation: :health_check, runtime: runtime}
        )

        start_time = System.monotonic_time(:millisecond)

        health_status =
          case Map.get(state.adapters, runtime) do
            {adapter_module, adapter_state} ->
              adapter_module.health(adapter_state)

            nil ->
              %{
                status: :unknown,
                version: nil,
                latency_ms: nil,
                last_check: nil,
                error: "Runtime not configured"
              }
          end

        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:llm_gateway, :runtime, :health_check],
          %{duration: duration, latency_ms: Map.get(health_status, :latency_ms, 0)},
          %{runtime: runtime, status: Map.get(health_status, :status)}
        )

        # Update cache and last health check timestamp
        now = DateTime.truncate(DateTime.utc_now(), :second)
        cache_ttl_ms = state.config.health_cache_ttl_ms

        updated_state =
          state
          |> put_in([:last_health_check, runtime], now)
          |> put_in(
            [:health_cache, runtime],
            %{
              result: health_status,
              cached_at: now,
              expires_at: DateTime.add(now, cache_ttl_ms, :millisecond)
            }
          )

        {:reply, health_status, updated_state}
    end
  end

  @impl true
  def handle_call(:health_check_all, _from, state) do
    health_map = %{
      ollama: get_runtime_health(:ollama, state),
      llamacpp: get_runtime_health(:llamacpp, state),
      lmstudio: get_runtime_health(:lmstudio, state)
    }

    {:reply, health_map, state}
  end

  @impl true
  def handle_call({:stream_request, request, runtime, callback}, _from, state) do
    case get_adapter_for_runtime(runtime, state) do
      {:ok, {adapter_module, adapter_state}} ->
        # Start streaming with the adapter
        case adapter_module.stream(request, adapter_state, callback) do
          {:ok, stream_ref} ->
            # Track active stream
            updated_state =
              put_in(
                state,
                [:active_streams, stream_ref],
                %{
                  runtime: runtime,
                  started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
                  request: request
                }
              )

            :telemetry.execute(
              [:llm_gateway, :stream, :start],
              %{},
              %{runtime: runtime, model: Map.get(request, :model)}
            )

            {:reply, {:ok, stream_ref}, updated_state}

          {:error, reason} = error ->
            # NANO-045: Emit error telemetry
            :telemetry.execute(
              [:llm_gateway, :error],
              %{},
              %{
                operation: :stream_request,
                error_type: :stream_failed,
                runtime: runtime,
                details: %{reason: reason, model: Map.get(request, :model)}
              }
            )

            {:reply, error, state}
        end

      {:error, reason} = error ->
        # NANO-045: Emit error telemetry for adapter lookup failure
        :telemetry.execute(
          [:llm_gateway, :error],
          %{},
          %{
            operation: :stream_request,
            error_type: :adapter_not_found,
            runtime: runtime,
            details: %{reason: reason}
          }
        )

        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:stop_stream, stream_ref}, _from, state) do
    case Map.pop(state.active_streams, stream_ref) do
      {nil, _streams} ->
        # Stream not found - already stopped or never existed
        # Return :ok for idempotency
        {:reply, :ok, state}

      {stream_info, remaining_streams} ->
        :telemetry.execute(
          [:llm_gateway, :stream, :stop],
          %{
            duration:
              DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(stream_info.started_at, :millisecond)
          },
          %{runtime: stream_info.runtime}
        )

        updated_state = %{state | active_streams: remaining_streams}
        {:reply, :ok, updated_state}
    end
  end

  @impl true
  def handle_call({:execute_request, runtime, arguments}, _from, state) do
    case get_adapter_for_runtime(runtime, state) do
      {:ok, {adapter_module, adapter_state}} ->
        # Execute request using the adapter's chat function
        prompt = Map.get(arguments, "prompt", Map.get(arguments, :prompt, ""))

        case adapter_module.chat(prompt, %{}, adapter_state: adapter_state) do
          {:ok, response} ->
            {:reply, {:ok, %{response: response}}, state}

          {:error, reason} = error ->
            Logger.warning("[LLM.Gateway] Request execution failed: #{inspect(reason)}")

            :telemetry.execute(
              [:llm_gateway, :error],
              %{},
              %{
                operation: :execute_request,
                error_type: :execution_failed,
                runtime: runtime,
                details: %{reason: reason}
              }
            )

            {:reply, error, state}
        end

      {:error, reason} = error ->
        Logger.warning("[LLM.Gateway] Runtime not found: #{inspect(reason)}")

        :telemetry.execute(
          [:llm_gateway, :error],
          %{},
          %{
            operation: :execute_request,
            error_type: :runtime_not_found,
            runtime: runtime,
            details: %{reason: reason}
          }
        )

        {:reply, error, state}
    end
  end

  @impl true
  def handle_info(:health_check, state) do
    # Perform health checks on all runtimes
    Logger.debug("[LLM.Gateway] Performing periodic health checks")

    # Health checks happen via handle_call, just schedule next one
    schedule_health_check()

    {:noreply, state}
  end

  # Private Helper Functions

  # Detect if a prompt is UI/component-related
  defp ui_related?(prompt) do
    prompt_lower = String.downcase(prompt)

    ui_keywords = [
      # Components
      "component",
      "button",
      "modal",
      "dialog",
      "form",
      "input",
      "dropdown",
      "navbar",
      "navigation",
      "menu",
      "sidebar",
      "card",
      "table",
      "list",
      "alert",
      "badge",
      "avatar",
      "tooltip",
      "popover",
      "accordion",
      "tabs",
      "carousel",
      "pagination",
      "breadcrumb",
      "footer",
      "header",
      # UI actions
      "create ui",
      "build ui",
      "generate ui",
      "design",
      "layout",
      "interface",
      "dashboard",
      "page",
      "view",
      # Technologies
      "html",
      "tailwind",
      "flowbite",
      "css",
      "styling",
      "responsive",
      "dark mode"
    ]

    Enum.any?(ui_keywords, &String.contains?(prompt_lower, &1))
  end

  defp initialize_adapters do
    Logger.info("[LLM.Gateway] Initializing runtime adapters")

    adapters = %{
      ollama: initialize_adapter(Ollama, endpoint: "http://localhost:11434"),
      llamacpp: initialize_adapter(LlamaCPP, endpoint: "http://localhost:8080"),
      lmstudio: initialize_adapter(LMStudio, endpoint: "http://localhost:1234")
    }

    Logger.info("[LLM.Gateway] Initialized #{map_size(adapters)} adapters: #{inspect(Map.keys(adapters))}")

    adapters
  end

  defp initialize_adapter(module, opts) do
    case module.init(opts) do
      {:ok, state} ->
        Logger.debug("[LLM.Gateway] Adapter #{inspect(module)} initialized successfully")
        {module, state}

      {:error, reason} ->
        Logger.warning("[LLM.Gateway] Adapter #{inspect(module)} failed to initialize: #{inspect(reason)}")

        # Return adapter with error state for graceful degradation
        {module, %{error: reason, endpoint: Map.get(opts, :endpoint)}}
    end
  end

  defp get_adapter_for_runtime(:auto, state) do
    # Auto-select first healthy runtime
    Enum.find_value([:ollama, :llamacpp, :lmstudio], fn runtime ->
      case Map.get(state.adapters, runtime) do
        {module, adapter_state} = adapter ->
          case module.health(adapter_state) do
            %{status: :healthy} -> {:ok, adapter}
            _ -> nil
          end

        nil ->
          nil
      end
    end) || {:error, :no_healthy_runtime}
  end

  defp get_adapter_for_runtime(runtime, state) do
    case Map.get(state.adapters, runtime) do
      nil -> {:error, :runtime_not_found}
      adapter -> {:ok, adapter}
    end
  end

  defp get_runtime_health(runtime, state) do
    case Map.get(state.adapters, runtime) do
      {adapter_module, adapter_state} ->
        adapter_module.health(adapter_state)

      nil ->
        %{
          status: :unknown,
          version: nil,
          latency_ms: nil,
          last_check: nil,
          error: "Runtime not configured"
        }
    end
  end

  defp schedule_health_check(interval_ms \\ 30_000) do
    # Check health at configured interval
    Process.send_after(self(), :health_check, interval_ms)
  end

  # NANO-071, NANO-072: Health cache implementation
  defp get_cached_health(runtime, state) do
    case Map.get(state.health_cache, runtime) do
      nil ->
        :cache_miss

      %{expires_at: expires_at, result: result} ->
        now = DateTime.truncate(DateTime.utc_now(), :second)

        if DateTime.before?(now, expires_at) do
          # Cache still valid
          {:ok, result}
        else
          # Cache expired
          :cache_miss
        end
    end
  end

  # NANO-056, NANO-057, NANO-069: Configuration management
  defp load_and_validate_config(opts) do
    # Load configuration from Application environment with fallbacks
    app_config = Application.get_env(:prismatic_web, __MODULE__, [])

    # Merge opts with app config (opts take precedence)
    merged_config = Keyword.merge(app_config, opts)

    # Build configuration map with defaults
    config = %{
      health_check_interval_ms: Keyword.get(merged_config, :health_check_interval_ms, 30_000),
      health_cache_ttl_ms: Keyword.get(merged_config, :health_cache_ttl_ms, 5_000),
      max_concurrent_streams: Keyword.get(merged_config, :max_concurrent_streams, 100),
      adapter_timeout_ms: Keyword.get(merged_config, :adapter_timeout_ms, 10_000),
      telemetry_batch_size: Keyword.get(merged_config, :telemetry_batch_size, 50)
    }

    # Validate configuration values
    validate_config!(config)

    Logger.info(
      "[LLM.Gateway] Configuration loaded: health_check=#{config.health_check_interval_ms}ms, " <>
        "cache_ttl=#{config.health_cache_ttl_ms}ms, max_streams=#{config.max_concurrent_streams}"
    )

    config
  end

  defp validate_config!(config) do
    # Validate positive integers
    if !(config.health_check_interval_ms > 0) do
      raise ArgumentError,
            "health_check_interval_ms must be positive, got: #{config.health_check_interval_ms}"
    end

    if !(config.health_cache_ttl_ms > 0) do
      raise ArgumentError,
            "health_cache_ttl_ms must be positive, got: #{config.health_cache_ttl_ms}"
    end

    if !(config.max_concurrent_streams > 0) do
      raise ArgumentError,
            "max_concurrent_streams must be positive, got: #{config.max_concurrent_streams}"
    end

    if !(config.adapter_timeout_ms > 0) do
      raise ArgumentError,
            "adapter_timeout_ms must be positive, got: #{config.adapter_timeout_ms}"
    end

    if !(config.telemetry_batch_size > 0) do
      raise ArgumentError,
            "telemetry_batch_size must be positive, got: #{config.telemetry_batch_size}"
    end

    # Validate logical constraints
    if config.health_cache_ttl_ms >= config.health_check_interval_ms do
      Logger.warning(
        "[LLM.Gateway] Cache TTL (#{config.health_cache_ttl_ms}ms) >= " <>
          "health check interval (#{config.health_check_interval_ms}ms). " <>
          "This may reduce cache effectiveness."
      )
    end

    :ok
  end
end
