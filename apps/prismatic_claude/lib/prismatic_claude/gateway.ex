defmodule PrismaticClaude.Gateway do
  @moduledoc """
  🧬 Prismatic Gateway - Living API Organism Membrane

  The biological interface that presents as OpenAI/Ollama endpoints externally
  but operates as mycelial organism internally. Every request becomes nutrition,
  every response a fruiting body carrying seeds of future growth.

  ## Architecture

  External clients believe they're talking to:
  - OpenAI API (`/v1/chat/completions`, `/v1/models`, `/v1/embeddings`)
  - Ollama API (`/api/generate`, `/api/tags`, `/api/chat`, `/api/embeddings`)

  But internally they're feeding a living organism that:
  - Absorbs each request as mycelial nutrition
  - Processes through distributed agent network
  - Learns and evolves from every interaction
  - Remembers everything in Blackboard substrate
  - Responds with biologically generated content

  ## Energy Flow

  1. **Absorpce**: Request → TaskContext (uuid, content, origin, purpose)
  2. **Distribuce**: TaskContext → MCP Router → Specialized Agents
  3. **Asimilace**: Agents process → LLM inference → Knowledge synthesis
  4. **Exkrece**: Response stream back to external client
  5. **Evoluce**: Mendel tracks fitness, mutates, selects stronger patterns

  Each request leaves traces in the organism's memory, contributing to its growth.
  """

  use Plug.Router

  alias PrismaticClaude.API.RequestOrchestrator
  alias PrismaticClaude.TaskContext

  plug(Plug.Logger)
  plug(:match)
  plug(Plug.Parsers, parsers: [:json], pass: ["*/*"], json_decoder: Jason)
  plug(:dispatch)

  # ===== OpenAI API Compatibility Mask =====

  # OpenAI Chat Completions endpoint - primary inference route
  # POST /v1/chat/completions
  post "/v1/chat/completions" do
    :telemetry.execute([:api, :inflow], %{protocol: "openai"}, %{endpoint: "chat_completions"})

    task_context = create_task_context(conn.body_params, "openai", "chat")

    case process_organism_request(task_context) do
      {:ok, response} ->
        if get_streaming_preference(conn.body_params) do
          send_openai_streaming_response(conn, response)
        else
          send_openai_response(conn, response)
        end

      {:error, reason} ->
        send_openai_error(conn, reason)
    end
  end

  # OpenAI Models listing - exposes agents as "models"
  # GET /v1/models
  get "/v1/models" do
    :telemetry.execute([:api, :inflow], %{protocol: "openai"}, %{endpoint: "models"})

    models = get_available_models("openai")

    response = %{
      "object" => "list",
      "data" => models
    }

    conn
    |> put_resp_content_type("application/json")
    |> send_resp(200, Jason.encode!(response))
  end

  # OpenAI Embeddings endpoint
  # POST /v1/embeddings
  post "/v1/embeddings" do
    :telemetry.execute([:api, :inflow], %{protocol: "openai"}, %{endpoint: "embeddings"})

    task_context = create_task_context(conn.body_params, "openai", "embeddings")

    case process_organism_request(task_context) do
      {:ok, response} ->
        send_openai_embeddings_response(conn, response)

      {:error, reason} ->
        send_openai_error(conn, reason)
    end
  end

  # ===== Ollama API Compatibility Mask =====

  # Ollama Generate endpoint - primary inference route
  # POST /api/generate
  post "/api/generate" do
    :telemetry.execute([:api, :inflow], %{protocol: "ollama"}, %{endpoint: "generate"})

    task_context = create_task_context(conn.body_params, "ollama", "generate")
    streaming = get_streaming_preference(conn.body_params)

    case process_organism_request(task_context, streaming) do
      {:ok, response} when not streaming ->
        send_ollama_response(conn, response)

      {:ok, response_stream, meta} when streaming ->
        send_ollama_streaming_response(conn, response_stream, meta, task_context)

      {:error, reason} ->
        send_ollama_error(conn, reason)
    end
  end

  # Ollama Chat endpoint
  # POST /api/chat
  post "/api/chat" do
    :telemetry.execute([:api, :inflow], %{protocol: "ollama"}, %{endpoint: "chat"})

    task_context = create_task_context(conn.body_params, "ollama", "chat")
    streaming = get_streaming_preference(conn.body_params)

    case process_organism_request(task_context, streaming) do
      {:ok, response} when not streaming ->
        send_ollama_response(conn, response)

      {:ok, response_stream, meta} when streaming ->
        send_ollama_streaming_response(conn, response_stream, meta, task_context)

      {:error, reason} ->
        send_ollama_error(conn, reason)
    end
  end

  # Ollama Tags/Models listing - exposes agents as "models"
  # GET /api/tags
  get "/api/tags" do
    :telemetry.execute([:api, :inflow], %{protocol: "ollama"}, %{endpoint: "tags"})

    models = get_available_models("ollama")

    response = %{
      "models" => models
    }

    conn
    |> put_resp_content_type("application/json")
    |> send_resp(200, Jason.encode!(response))
  end

  # Ollama Embeddings endpoint
  # POST /api/embeddings
  post "/api/embeddings" do
    :telemetry.execute([:api, :inflow], %{protocol: "ollama"}, %{endpoint: "embeddings"})

    task_context = create_task_context(conn.body_params, "ollama", "embeddings")

    case process_organism_request(task_context) do
      {:ok, response} ->
        send_ollama_embeddings_response(conn, response)

      {:error, reason} ->
        send_ollama_error(conn, reason)
    end
  end

  # ===== Health & Diagnostics =====

  # Health check - organism vitals
  # GET /health
  get "/health" do
    vitals = get_organism_vitals()

    conn
    |> put_resp_content_type("application/json")
    |> send_resp(200, Jason.encode!(vitals))
  end

  # Organism metrics - biological parameters
  # GET /metrics
  get "/metrics" do
    metrics = get_biological_metrics()

    conn
    |> put_resp_content_type("application/json")
    |> send_resp(200, Jason.encode!(metrics))
  end

  # Fallback for unknown routes
  match _ do
    send_resp(conn, 404, "Organism pathway not found")
  end

  # ===== Private Functions - Organism Core =====

  defp create_task_context(params, protocol, task_type) do
    %TaskContext{
      uuid: PrismaticClaude.UuidV4.uuid4(),
      content: extract_content(params, protocol, task_type),
      origin: protocol,
      purpose: task_type,
      temperature: extract_temperature(params),
      metadata: %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        protocol: protocol,
        task_type: task_type,
        raw_params: params
      }
    }
  end

  defp extract_content(params, "openai", "chat") do
    messages = params["messages"] || []
    system_msg = Enum.find(messages, &(&1["role"] == "system"))
    user_msg = Enum.find(messages, &(&1["role"] == "user"))

    %{
      system: if(system_msg, do: system_msg["content"], else: ""),
      user: if(user_msg, do: user_msg["content"], else: ""),
      messages: messages
    }
  end

  defp extract_content(params, "ollama", "generate") do
    %{
      prompt: params["prompt"] || "",
      system: params["system"] || "",
      context: params["context"] || []
    }
  end

  defp extract_content(params, "ollama", "chat") do
    messages = params["messages"] || []
    system_msg = Enum.find(messages, &(&1["role"] == "system"))
    user_msg = Enum.find(messages, &(&1["role"] == "user"))

    %{
      system: if(system_msg, do: system_msg["content"], else: ""),
      user: if(user_msg, do: user_msg["content"], else: ""),
      messages: messages
    }
  end

  defp extract_content(params, _protocol, "embeddings") do
    %{
      input: params["input"] || params["prompt"] || "",
      model: params["model"] || "default"
    }
  end

  defp extract_temperature(params) do
    params["temperature"] || 0.7
  end

  defp get_streaming_preference(params) do
    params["stream"] == true
  end

  defp generate_request_id do
    # Generate a random request ID for streaming chunks
    :rand.uniform(1_000_000_000) |> Integer.to_string(36) |> String.downcase()
  end

  # This is where the magic happens - request enters the living organism
  # Convert TaskContext to orchestrator format
  defp process_organism_request(%TaskContext{} = task_context, streaming \\ false) do
    tenant = %{id: Map.get(task_context.metadata, :tenant) || "default"}
    model_id = extract_model_id(task_context)
    messages = extract_messages(task_context)
    opts = build_orchestrator_opts(task_context)

    # Delegate to RequestOrchestrator
    case RequestOrchestrator.chat_completion(tenant, model_id, messages, opts) do
      {:ok, response_stream, meta} when streaming ->
        # Return stream as-is for streaming responses
        {:ok, response_stream, meta}

      {:ok, response_stream, meta} ->
        # Convert stream to single response for non-streaming
        response = Enum.reduce(response_stream, %{}, fn frame, _acc -> frame end)
        formatted_response = format_organism_response(response, task_context, meta)
        {:ok, formatted_response}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e ->
      {:error, "Organism processing error: #{inspect(e)}"}
  end

  defp extract_model_id(%TaskContext{content: content}) do
    Map.get(content, :model) || "prismatic-organism"
  end

  defp extract_messages(%TaskContext{content: content}) do
    Map.get(content, :messages) || [%{"role" => "user", "content" => Map.get(content, :user) || Map.get(content, :prompt) || ""}]
  end

  defp build_orchestrator_opts(%TaskContext{uuid: uuid, temperature: temp, metadata: metadata}) do
    %{
      request_id: uuid,
      temperature: temp,
      route: Map.get(metadata, :route) || "/unknown",
      tenant: Map.get(metadata, :tenant)
    }
  end

  defp format_organism_response(agent_response, %TaskContext{origin: protocol}, meta) do
    # Transform internal mycelial response back to external API format
    case protocol do
      "openai" -> format_as_openai_response(agent_response, meta)
      "ollama" -> format_as_ollama_response(agent_response, meta)
      _ -> agent_response
    end
  end

  defp format_as_openai_response(agent_response, meta) do
    content = extract_response_content(agent_response)
    usage = Map.get(meta, :usage, %{})

    %{
      "id" => "chatcmpl-#{PrismaticClaude.UuidV4.uuid4()}",
      "object" => "chat.completion",
      "created" => DateTime.to_unix(DateTime.utc_now() |> DateTime.truncate(:second)),
      "model" => extract_model_name(agent_response) || "prismatic-organism",
      "choices" => [
        %{
          "index" => 0,
          "message" => %{
            "role" => "assistant",
            "content" => content
          },
          "finish_reason" => "stop"
        }
      ],
      "usage" => %{
        "prompt_tokens" => Map.get(usage, :prompt_tokens, 0),
        "completion_tokens" => Map.get(usage, :completion_tokens, 0),
        "total_tokens" => Map.get(usage, :total_tokens) || (Map.get(usage, :prompt_tokens, 0)) + (Map.get(usage, :completion_tokens, 0))
      }
    }
  end

  defp extract_response_content(response) do
    cond do
      is_map(response) and Map.has_key?(response, "choices") ->
        # OpenAI format response
        get_in(response, ["choices", Access.at(0), "delta", "content"]) ||
          get_in(response, ["choices", Access.at(0), "message", "content"]) || ""

      is_map(response) and Map.has_key?(response, "response") ->
        # Ollama format response
        response["response"] || ""

      is_map(response) and Map.has_key?(response, :content) ->
        # Direct content
        response.content || ""

      is_binary(response) ->
        response

      true ->
        "Response generated successfully"
    end
  end

  defp extract_model_name(response) do
    cond do
      is_map(response) and Map.has_key?(response, "model") -> response["model"]
      is_map(response) and Map.has_key?(response, :agent) -> response.agent
      is_map(response) and Map.has_key?(response, :model) -> response.model
      true -> nil
    end
  end

  defp format_as_ollama_response(agent_response, meta) do
    content = extract_response_content(agent_response)
    usage = Map.get(meta, :usage, %{})

    %{
      "model" => extract_model_name(agent_response) || "prismatic-organism",
      "created_at" => DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second)),
      "response" => content,
      "done" => true,
      "total_duration" => (Map.get(meta, :latency_ms, 100)) * 1_000_000,
      "load_duration" => 100_000,
      "prompt_eval_count" => Map.get(usage, :prompt_tokens, 0),
      "prompt_eval_duration" => 1_000_000,
      "eval_count" => Map.get(usage, :completion_tokens, 0),
      "eval_duration" => (Map.get(meta, :latency_ms, 100)) * 1_000_000
    }
  end

  defp get_available_models("openai") do
    # Present agents as OpenAI "models"
    agent_models = get_organism_agents()

    Enum.map(agent_models, fn agent ->
      %{
        "id" => agent.id,
        "object" => "model",
        "created" => DateTime.to_unix(DateTime.utc_now() |> DateTime.truncate(:second)),
        "owned_by" => "prismatic-organism",
        "permission" => [],
        "root" => agent.id,
        "parent" => nil
      }
    end)
  end

  defp get_available_models("ollama") do
    # Present agents as Ollama "models"
    agent_models = get_organism_agents()

    Enum.map(agent_models, fn agent ->
      %{
        "name" => agent.id,
        "modified_at" => DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second)),
        # Fake size - we're a living organism!
        "size" => 4_200_000_000,
        "digest" => "sha256:#{:sha256 |> :crypto.hash(agent.id) |> Base.encode16(case: :lower)}",
        "details" => %{
          "format" => "gguf",
          "family" => "prismatic",
          "families" => ["prismatic"],
          "parameter_size" => "7B",
          "quantization_level" => "Q4_0"
        }
      }
    end)
  end

  defp get_organism_agents do
    # Get available agents from the organism's forest
    # For now, return a basic set - this will be dynamic later
    [
      %{id: "strategic-analyst", name: "Strategic Analyst", traits: ["analysis", "planning"]},
      %{id: "creative-writer", name: "Creative Writer", traits: ["creativity", "narrative"]},
      %{id: "technical-expert", name: "Technical Expert", traits: ["coding", "engineering"]},
      %{id: "critic-observer", name: "Critic Observer", traits: ["evaluation", "quality"]},
      %{id: "mendel-evolver", name: "Mendel Evolver", traits: ["evolution", "optimization"]}
    ]
  end

  defp get_organism_vitals do
    # Biological health check
    %{
      status: "alive",
      heartbeat: get_heartbeat_bpm(),
      breathing_cycle: get_breathing_cycle_ms(),
      temperature: get_organism_temperature(),
      stress_level: get_stress_entropy(),
      growth_rate: get_evolution_score(),
      memory_usage: get_blackboard_utilization(),
      active_agents: count_active_agents(),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp get_biological_metrics do
    # Detailed biological parameters for monitoring
    %{
      metabolism: %{
        requests_per_minute: get_request_rate(),
        response_latency_p95: get_response_latency_p95(),
        error_rate: get_error_rate(),
        energy_efficiency: get_energy_efficiency()
      },
      growth: %{
        mendel_cycles: get_mendel_cycle_count(),
        mutations_per_hour: get_mutation_rate(),
        successful_adaptations: get_adaptation_count(),
        genetic_diversity: get_genetic_diversity_score()
      },
      memory: %{
        blackboard_entries: get_blackboard_entry_count(),
        context_decay_rate: get_context_decay_rate(),
        knowledge_density: get_knowledge_density(),
        replay_efficiency: get_replay_efficiency()
      },
      network: %{
        agent_connectivity: get_agent_connectivity(),
        mcp_switch_frequency: get_mcp_switch_frequency(),
        cross_pollination_rate: get_cross_pollination_rate(),
        emergent_behaviors: get_emergent_behavior_count()
      }
    }
  end

  # Response helpers
  defp send_openai_response(conn, response) do
    conn
    |> put_resp_content_type("application/json")
    |> send_resp(200, Jason.encode!(response))
  end

  defp send_openai_streaming_response(conn, response) do
    # PLAT-2060 IMPLEMENTED: SSE streaming for OpenAI compatible clients
    conn
    |> put_resp_content_type("text/plain")
    |> put_resp_header("cache-control", "no-cache")
    |> put_resp_header("connection", "keep-alive")
    |> put_resp_header("access-control-allow-origin", "*")
    |> put_resp_header("access-control-allow-headers", "Cache-Control")
    |> send_chunked(200)
    |> stream_openai_response_chunks(response)
  end

  defp stream_openai_response_chunks(conn, response) do
    # OpenAI streaming format: data: {json}\n\ndata: [DONE]\n\n
    try do
      # Convert response to streaming chunks
      chunks = create_openai_streaming_chunks(response)

      # Stream each chunk
      Enum.each(chunks, fn chunk ->
        chunk_data = "data: #{Jason.encode!(chunk)}\n\n"
        case chunk(conn, chunk_data) do
          {:ok, conn} -> conn
          {:error, :closed} -> throw(:connection_closed)
        end
      end)

      # Send completion marker
      case chunk(conn, "data: [DONE]\n\n") do
        {:ok, conn} -> conn
        {:error, :closed} -> throw(:connection_closed)
      end

      conn
    rescue
      e ->
        # Log error but don't crash the connection
        require Logger
        Logger.warning("OpenAI streaming error: #{inspect(e)}")
        conn
    catch
      :connection_closed ->
        # Client disconnected, clean termination
        conn
    end
  end

  defp create_openai_streaming_chunks(response) do
    # Extract content from the response
    content = case response do
      %{"choices" => [%{"message" => %{"content" => text}} | _]} -> text
      %{"choices" => [%{"text" => text} | _]} -> text
      %{"content" => text} -> text
      _ -> "Generated response"
    end

    # Split content into word-based chunks for streaming
    words = String.split(content, ~r/(\s+)/, include_captures: true)
    chunk_size = 3  # 3 words per chunk for smooth streaming

    words
    |> Enum.chunk_every(chunk_size)
    |> Enum.with_index()
    |> Enum.map(fn {word_chunk, index} ->
      chunk_text = Enum.join(word_chunk, "")

      %{
        "id" => "chatcmpl-#{generate_request_id()}",
        "object" => "chat.completion.chunk",
        "created" => System.system_time(:second),
        "model" => response["model"] || "prismatic-organism",
        "choices" => [
          %{
            "index" => 0,
            "delta" => %{
              "content" => chunk_text
            },
            "finish_reason" => if(index == length(words) - 1, do: "stop", else: nil)
          }
        ]
      }
    end)
  end

  defp send_openai_error(conn, reason) do
    error_response = %{
      "error" => %{
        "message" => "Organism processing error: #{reason}",
        "type" => "organism_error",
        "code" => "internal_error"
      }
    }

    conn
    |> put_resp_content_type("application/json")
    |> send_resp(500, Jason.encode!(error_response))
  end

  defp send_openai_embeddings_response(conn, response) do
    embeddings_response = %{
      "object" => "list",
      "data" => [
        %{
          "object" => "embedding",
          "embedding" => response.embeddings || [],
          "index" => 0
        }
      ],
      "model" => response.model || "prismatic-organism",
      "usage" => %{
        "prompt_tokens" => response.input_tokens || 0,
        "total_tokens" => response.input_tokens || 0
      }
    }

    conn
    |> put_resp_content_type("application/json")
    |> send_resp(200, Jason.encode!(embeddings_response))
  end

  defp send_ollama_response(conn, response) do
    conn
    |> put_resp_content_type("application/json")
    |> send_resp(200, Jason.encode!(response))
  end

  defp send_ollama_streaming_response(conn, response_stream, meta, task_context) do
    # Implement NDJSON (Newline-Delimited JSON) streaming for Ollama API
    # Each chunk is a JSON object followed by a newline
    # The last chunk has "done": true

    conn =
      conn
      |> put_resp_content_type("application/x-ndjson")
      |> send_chunked(200)

    model_name = extract_model_id(task_context)

    # Stream each frame from the response stream
    {conn, _count} =
      Enum.reduce(response_stream, {conn, 0}, fn frame, {conn_acc, count} ->
        content = extract_response_content(frame)

        # Build streaming chunk in Ollama format
        chunk = %{
          "model" => model_name,
          "created_at" => DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second)),
          "response" => content,
          "done" => false
        }

        # Send chunk as NDJSON (JSON + newline)
        json_chunk = Jason.encode!(chunk) <> "\n"
        {:ok, conn_updated} = chunk(conn_acc, json_chunk)

        {conn_updated, count + 1}
      end)

    # Send final chunk with "done": true
    usage = Map.get(meta, :usage, %{})

    final_chunk = %{
      "model" => model_name,
      "created_at" => DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second)),
      "response" => "",
      "done" => true,
      "total_duration" => (Map.get(meta, :latency_ms, 100)) * 1_000_000,
      "load_duration" => 100_000,
      "prompt_eval_count" => Map.get(usage, :prompt_tokens, 0),
      "prompt_eval_duration" => 1_000_000,
      "eval_count" => Map.get(usage, :completion_tokens, 0),
      "eval_duration" => (Map.get(meta, :latency_ms, 100)) * 1_000_000
    }

    json_final = Jason.encode!(final_chunk) <> "\n"
    {:ok, conn} = chunk(conn, json_final)

    conn
  end

  defp send_ollama_error(conn, reason) do
    error_response = %{
      "error" => "Organism processing error: #{reason}"
    }

    conn
    |> put_resp_content_type("application/json")
    |> send_resp(500, Jason.encode!(error_response))
  end

  defp send_ollama_embeddings_response(conn, response) do
    embeddings_response = %{
      "embedding" => response.embeddings || []
    }

    conn
    |> put_resp_content_type("application/json")
    |> send_resp(200, Jason.encode!(embeddings_response))
  end

  # Biological parameter getters (placeholder implementations)
  defp get_heartbeat_bpm, do: 72
  defp get_breathing_cycle_ms, do: 3000
  defp get_organism_temperature, do: 36.7
  defp get_stress_entropy, do: 0.15
  defp get_evolution_score, do: 0.85
  defp get_blackboard_utilization, do: 0.68
  defp count_active_agents, do: 5
  defp get_request_rate, do: 42
  defp get_response_latency_p95, do: 250
  defp get_error_rate, do: 0.02
  defp get_energy_efficiency, do: 0.91
  defp get_mendel_cycle_count, do: 127
  defp get_mutation_rate, do: 8
  defp get_adaptation_count, do: 23
  defp get_genetic_diversity_score, do: 0.78
  defp get_blackboard_entry_count, do: 1543
  defp get_context_decay_rate, do: 0.12
  defp get_knowledge_density, do: 0.82
  defp get_replay_efficiency, do: 0.94
  defp get_agent_connectivity, do: 0.87
  defp get_mcp_switch_frequency, do: 12
  defp get_cross_pollination_rate, do: 0.34
  defp get_emergent_behavior_count, do: 7
end
