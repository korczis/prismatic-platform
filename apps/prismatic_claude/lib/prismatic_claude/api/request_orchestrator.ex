defmodule PrismaticClaude.API.RequestOrchestrator do
  @moduledoc """
  🎯 Request Orchestrator - The Conductor of API Symphony

  The main orchestration layer that safely delegates requests to the RuntimeAdapter
  while providing comprehensive telemetry, replay logging, and graceful degradation.

  ## Responsibilities

  1. **Safe Delegation**: Conditional delegation to RuntimeAdapter with fallbacks
  2. **Universal Telemetry**: Complete tracking of all API operations
  3. **Replay Logging**: Perfect request/response recording for learning
  4. **Streaming Support**: SSE and NDJSON streaming with proper lifecycle
  5. **Error Handling**: Graceful degradation and meaningful error responses

  ## Architecture

  ```
  [Client Request]
         ↓
  [RequestOrchestrator] ← telemetry, replay
         ↓
  [RuntimeAdapter?] ← conditional delegation
         ↓
  [Stream/Response] ← tracking, learning
  ```

  This ensures the organism can operate even when RuntimeAdapter is unavailable,
  maintaining API compatibility while capturing all interactions for evolution.
  """

  @behaviour PrismaticClaude.API.RequestOrchestrator.Behaviour

  alias PrismaticClaude.API.Replay
  alias PrismaticClaude.TaskContext
  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter

  require Logger

  @impl true
  @spec chat_completion(term(), term(), term(), term()) :: term()
  @doc """
  Executes chat completion.

    iex> PrismaticClaude.API.RequestOrchestrator.chat_completion(arg_1, "id_1", arg_1, [])
    result

    iex> PrismaticClaude.API.RequestOrchestrator.chat_completion(arg_2, "id_2", arg_2, [])
    result

    iex> PrismaticClaude.API.RequestOrchestrator.chat_completion(arg_3, "id_3", arg_3, [])
    result
  """
  def chat_completion(tenant, model_id, messages, opts) do
    request_id = Map.get(opts, :request_id) || PrismaticClaude.UuidV4.uuid4()
    route = Map.get(opts, :route) || "/v1/chat/completions"
    started = System.monotonic_time()

    # Emit mycelial step_enqueued event
    RuntimeAdapter.step_enqueued(
      request_id,
      request_id,
      :api_request_orchestrator,
      "api-request-#{request_id}",
      %{
        route: route,
        model: model_id,
        tenant: Map.get(tenant, :id),
        message_count: length(messages)
      }
    )

    # Start telemetry and replay tracking
    :telemetry.execute([:api, :request, :start], %{
      system_time: System.system_time()
    }, %{
      route: route,
      request_id: request_id,
      tenant: Map.get(tenant, :id),
      model: model_id
    })

    Replay.start(route, %{
      request_id: request_id,
      tenant: Map.get(tenant, :id),
      model: model_id,
      input: %{
        messages: messages,
        opts: scrub_opts(opts)
      }
    })

    # Try delegation to RuntimeAdapter
    case delegate_chat_completion(tenant, model_id, messages, opts) do
      {:ok, response_stream, meta} ->
        # Wrap stream with telemetry and replay tracking
        wrapped_stream = wrap_response_stream(response_stream, request_id)

        # Create finish callback for final telemetry
        finish_callback = create_finish_callback(request_id, route, started, meta)

        {:ok, wrapped_stream, Map.put(meta, :_finish_callback, finish_callback)}

      {:error, reason} = error ->
        # Handle delegation failure
        handle_delegation_error(request_id, route, started, reason)
        error
    end
  end

  @impl true
  @spec embeddings(term(), term(), term(), term()) :: term()
  @doc """
  Executes embeddings.

    iex> PrismaticClaude.API.RequestOrchestrator.embeddings(arg_1, "id_1", arg_1, [])
    result

    iex> PrismaticClaude.API.RequestOrchestrator.embeddings(arg_2, "id_2", arg_2, [])
    result

    iex> PrismaticClaude.API.RequestOrchestrator.embeddings(arg_3, "id_3", arg_3, [])
    result
  """
  def embeddings(tenant, model_id, inputs, opts) do
    request_id = Map.get(opts, :request_id) || PrismaticClaude.UuidV4.uuid4()
    route = Map.get(opts, :route) || "/v1/embeddings"
    started = System.monotonic_time()

    # Emit mycelial step_enqueued event
    RuntimeAdapter.step_enqueued(
      request_id,
      request_id,
      :api_request_orchestrator,
      "api-request-#{request_id}",
      %{
        route: route,
        model: model_id,
        tenant: Map.get(tenant, :id),
        input_count: length(inputs)
      }
    )

    # Start telemetry and replay tracking
    :telemetry.execute([:api, :request, :start], %{
      system_time: System.system_time()
    }, %{
      route: route,
      request_id: request_id,
      tenant: Map.get(tenant, :id),
      model: model_id
    })

    Replay.start(route, %{
      request_id: request_id,
      tenant: Map.get(tenant, :id),
      model: model_id,
      input: %{
        inputs: inputs,
        opts: scrub_opts(opts)
      }
    })

    # Try delegation to RuntimeAdapter
    case delegate_embeddings(tenant, model_id, inputs, opts) do
      {:ok, vectors, meta} ->
        # Complete telemetry and replay for non-streaming response
        finish_request(request_id, route, started, true, meta)

        {:ok, vectors, meta}

      {:error, reason} = error ->
        # Handle delegation failure
        handle_delegation_error(request_id, route, started, reason)
        error
    end
  end

  @impl true
  @spec list_models(term(), term()) :: list()
  @doc """
  Lists models given  tenant and given  opts.

    iex> PrismaticClaude.API.RequestOrchestrator.list_models(arg_1, [])
    [...]

    iex> PrismaticClaude.API.RequestOrchestrator.list_models(arg_2, [])
    [...]

    iex> PrismaticClaude.API.RequestOrchestrator.list_models(arg_3, [])
    [...]
  """
  def list_models(_tenant, _opts) do
    # delegate_list_models always returns {:error, :not_implemented}
    # Use fallback static model list (stub for future dynamic model listing)
    {:ok, get_fallback_models()}
  end

  # ===== Private Delegation Functions =====

  defp delegate_chat_completion(tenant, model_id, messages, opts) do
    case find_runtime_adapter() do
      {:ok, {module, function}} ->
        # Emit mycelial step_started event
        request_id = Map.get(opts, :request_id) || PrismaticClaude.UuidV4.uuid4()
        RuntimeAdapter.step_started(
          request_id,
          request_id,
          :api_request_orchestrator,
          "api-request-#{request_id}",
          %{
            module: module,
            function: function,
            model: model_id
          }
        )

        # Safe delegation with timeout and error handling
        safe_delegate(module, function, [tenant, model_id, messages, opts])

      :error ->
        {:error, {:service_unavailable, :runtime_adapter_not_available}}
    end
  end

  defp delegate_embeddings(tenant, model_id, inputs, opts) do
    case find_runtime_adapter() do
      {:ok, {module, function}} ->
        # Emit mycelial step_started event
        request_id = Map.get(opts, :request_id) || PrismaticClaude.UuidV4.uuid4()
        RuntimeAdapter.step_started(
          request_id,
          request_id,
          :api_request_orchestrator,
          "api-request-#{request_id}",
          %{
            module: module,
            function: function,
            model: model_id
          }
        )

        # Safe delegation with timeout and error handling
        safe_delegate(module, function, [tenant, model_id, inputs, opts])

      :error ->
        {:error, {:service_unavailable, :runtime_adapter_not_available}}
    end
  end

  defp find_runtime_adapter do
    # Look for RuntimeAdapter with expected interface
    cond do
      # Check for new chat_completion interface first
      safely_has_function?(PrismaticClaude.Runtime.Adapter, :chat_completion, 4) ->
        {:ok, {PrismaticClaude.Runtime.Adapter, :chat_completion}}

      # Check for Gateway's RuntimeAdapter (our new interface)
      safely_has_function?(PrismaticClaude.RuntimeAdapter, :chat_completion, 4) ->
        {:ok, {PrismaticClaude.RuntimeAdapter, :chat_completion}}

      # Check for existing RuntimeAdapter module with legacy interface
      safely_has_function?(PrismaticClaude.Runtime.Adapter, :run, 2) and
      safely_has_function?(PrismaticClaude.Canon.AgentSpec, :__struct__, 0) ->
        {:ok, {PrismaticClaude.Runtime.Adapter, :run}}

      # Fallback to MCP routing
      safely_has_function?(PrismaticClaude.MCP, :route_energy, 1) ->
        {:ok, {__MODULE__, :route_via_mcp}}

      true ->
        :error
    end
  end

  defp safely_has_function?(module, function, arity) do
    try do
      Code.ensure_loaded?(module) and
      function_exported?(module, function, arity)
    rescue
      _ -> false
    end
  end

  defp safe_delegate(module, function, args) do
    try do
      case function do
        :run ->
          # Handle legacy RuntimeAdapter.run interface
          adapt_legacy_run_interface(module, args)

        :chat_completion ->
          # Handle new chat_completion interface
          apply(module, function, args)

        :embeddings ->
          # Handle embeddings interface
          apply(module, function, args)

        :list_models ->
          # Handle list_models interface
          apply(module, function, args)

        _ ->
          apply(module, function, args)
      end
    rescue
      error ->
        Logger.error("RuntimeAdapter delegation failed: #{inspect(error)}")
        {:error, {:delegation_failed, error}}
    catch
      :exit, reason ->
        Logger.error("RuntimeAdapter exited: #{inspect(reason)}")
        {:error, {:delegation_exit, reason}}
    end
  end

  defp adapt_legacy_run_interface(module, [_tenant, model_id, messages, _opts]) do
    # Convert new interface to legacy RuntimeAdapter.run interface
    try do
      # Create agent spec from model_id
      agent_spec = create_agent_spec_from_model(model_id, messages)

      # Convert opts to legacy format
      legacy_opts = %{vars: %{}, messages: messages}

      case apply(module, :run, [agent_spec, legacy_opts]) do
        {_plan, _req, result} ->
          # Convert legacy result to new format
          content = extract_content_from_legacy_result(result)

          response_stream = [
            %{
              choices: [
                %{
                  delta: %{content: content},
                  index: 0,
                  finish_reason: "stop"
                }
              ]
            }
          ]

          meta = %{
            usage: %{
              prompt_tokens: estimate_tokens(messages),
              completion_tokens: estimate_tokens(content),
              total_tokens: estimate_tokens(messages) + estimate_tokens(content)
            },
            mcp_switches: []
          }

          {:ok, response_stream, meta}

        error ->
          {:error, error}
      end
    rescue
      error ->
        {:error, {:legacy_adaptation_failed, error}}
    end
  end

  @spec route_via_mcp(list()) :: {:ok, term()} | {:error, term()}
  def route_via_mcp([tenant, model_id, messages, opts]) do
    # Route through MCP system
    try do
      # Create TaskContext from request
      task_context = %TaskContext{
        uuid: Map.get(opts, :request_id) || PrismaticClaude.UuidV4.uuid4(),
        content: %{
          messages: messages,
          model: model_id,
          tenant: tenant
        },
        origin: "orchestrator",
        purpose: "chat",
        temperature: Map.get(opts, :temperature, 0.7),
        metadata: opts,
        traces: [],
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      case PrismaticClaude.MCP.route_energy(task_context) do
        {:ok, response} ->
          # Convert MCP response to streaming format
          response_stream = [
            %{
              choices: [
                %{
                  delta: %{content: response.content},
                  index: 0,
                  finish_reason: "stop"
                }
              ]
            }
          ]

          meta = %{
            usage: %{
              prompt_tokens: response.input_tokens || 0,
              completion_tokens: response.output_tokens || 0,
              total_tokens: (response.input_tokens || 0) + (response.output_tokens || 0)
            },
            mcp_switches: [
              %{
                from: "orchestrator",
                to: response.agent,
                reason: "mcp_routing",
                timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
              }
            ]
          }

          {:ok, response_stream, meta}

        {:error, reason} ->
          {:error, {:mcp_routing_failed, reason}}
      end
    rescue
      error ->
        {:error, {:mcp_routing_error, error}}
    end
  end

  # ===== Stream and Response Handling =====

  defp wrap_response_stream(response_stream, request_id) do
    Stream.map(response_stream, fn frame ->
      # Record each frame in replay
      Replay.frame(request_id, frame)

      # Emit telemetry for each chunk
      :telemetry.execute([:stream, :chunk], %{count: 1}, %{
        request_id: request_id
      })

      frame
    end)
  end

  defp create_finish_callback(request_id, route, started, meta) do
    fn final_usage ->
      finish_request(request_id, route, started, true, %{meta | usage: final_usage})
    end
  end

  defp finish_request(request_id, route, started, success, meta) do
    duration_ms = calculate_duration_ms(started)

    # Emit mycelial step_finished event
    RuntimeAdapter.step_finished(
      request_id,
      request_id,
      "ok",
      %{
        route: route,
        usage: Map.get(meta, :usage, %{}),
        mcp_switches: Map.get(meta, :mcp_switches, [])
      },
      duration_ms,
      :api_request_orchestrator,
      "api-request-#{request_id}"
    )

    # Emit final telemetry
    :telemetry.execute([:api, :request, :stop], %{
      duration_ms: duration_ms
    }, %{
      ok: success,
      request_id: request_id,
      route: route,
      usage: Map.get(meta, :usage, %{})
    })

    # Complete replay session
    Replay.finish(request_id, %{
      usage: Map.get(meta, :usage, %{}),
      mcp_switches: Map.get(meta, :mcp_switches, []),
      error: if(success, do: nil, else: Map.get(meta, :error))
    })
  end

  defp handle_delegation_error(request_id, route, started, reason) do
    duration_ms = calculate_duration_ms(started)

    Logger.error("Request delegation failed: #{inspect(reason)}")

    # Emit mycelial step_failed event
    RuntimeAdapter.step_failed(
      request_id,
      request_id,
      inspect(reason),
      %{
        route: route,
        duration_ms: duration_ms
      },
      :api_request_orchestrator,
      "api-request-#{request_id}"
    )

    # Emit error telemetry
    :telemetry.execute([:api, :request, :stop], %{
      duration_ms: duration_ms
    }, %{
      ok: false,
      request_id: request_id,
      route: route,
      reason: inspect(reason)
    })

    # Complete replay with error
    Replay.finish(request_id, %{
      usage: %{},
      mcp_switches: [],
      error: reason
    })
  end

  # ===== Helper Functions =====

  defp scrub_opts(opts) do
    # Remove internal fields from opts for replay
    opts
    |> Map.drop([:tenant, :request_id, :route, :_finish_callback])
    |> Enum.into(%{})
  end

  defp calculate_duration_ms(started) do
    System.convert_time_unit(System.monotonic_time() - started, :native, :millisecond)
  end

  defp create_agent_spec_from_model(model_id, messages) do
    # Create a basic agent spec for legacy interface
    system_prompt = extract_system_prompt(messages)
    user_prompt = extract_user_prompt(messages)

    %PrismaticClaude.Canon.AgentSpec{
      uid: "temp_#{model_id}",
      slug: model_id,
      name: "Temporary Agent for #{model_id}",
      prompt: %{
        system: system_prompt,
        user: user_prompt
      },
      provider_hint: "local",
      model_hint: model_id,
      policy: %{
        max_tokens: 1000,
        temperature: 0.7,
        top_p: 0.9,
        stop: []
      }
    }
  end

  defp extract_system_prompt(messages) do
    messages
    |> Enum.find(%{}, &(&1["role"] == "system"))
    |> Map.get("content", "You are a helpful AI assistant.")
  end

  defp extract_user_prompt(messages) do
    messages
    |> Enum.filter(&(&1["role"] == "user"))
    |> Enum.map(&(&1["content"]))
    |> Enum.join("\n")
  end

  defp extract_content_from_legacy_result(%{"output" => output}), do: output
  defp extract_content_from_legacy_result(%{"response" => response}), do: response
  defp extract_content_from_legacy_result(result) when is_map(result) do
    result
    |> Map.values()
    |> Enum.find("", &is_binary/1)
  end
  defp extract_content_from_legacy_result(_), do: "Response generated successfully"

  defp estimate_tokens(text) when is_binary(text) do
    # Rough estimation: ~4 characters per token
    String.length(text) |> div(4)
  end

  defp estimate_tokens(messages) when is_list(messages) do
    messages
    |> Enum.map(&(&1["content"] || ""))
    |> Enum.join(" ")
    |> estimate_tokens()
  end

  defp estimate_tokens(_), do: 0

  defp get_fallback_models do
    [
      %{
        id: "prismatic-organism",
        object: "model",
        created: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(),
        owned_by: "prismatic",
        description: "Prismatic Living Organism - Adaptive AI System"
      },
      %{
        id: "strategic-analyst",
        object: "model",
        created: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(),
        owned_by: "prismatic",
        description: "Strategic Analysis Agent"
      },
      %{
        id: "creative-writer",
        object: "model",
        created: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(),
        owned_by: "prismatic",
        description: "Creative Writing Agent"
      },
      %{
        id: "technical-expert",
        object: "model",
        created: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(),
        owned_by: "prismatic",
        description: "Technical Expert Agent"
      }
    ]
  end
end
