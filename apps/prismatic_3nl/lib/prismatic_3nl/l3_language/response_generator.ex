defmodule Prismatic3NL.L3Language.ResponseGenerator do
  @moduledoc """
  Dynamic Response Generation for the L3 Language Layer.

  Generates natural language responses based on:
  - Intent classification results
  - Context and conversation history
  - User preferences and profile
  - Domain-specific templates
  - LLM integration for complex responses

  ## Architecture

  Uses a multi-stage response planning pipeline:
  1. Response strategy selection
  2. Content planning
  3. Template or LLM generation
  4. Post-processing and formatting
  5. Streaming output (optional)

  ## Response Types

  - **Template-based**: Fast, deterministic responses for common patterns
  - **LLM-generated**: Dynamic responses for complex queries
  - **Hybrid**: Template structure with LLM-filled content
  - **Streaming**: Real-time token-by-token output

  ## Performance

  - <100ms for template responses
  - <200ms for LLM responses (first token)
  - Streaming support for long responses
  - Response caching for repeated queries
  """

  use GenServer

  require Logger

  @type response_plan :: %{
          strategy: atom(),
          template: String.t() | nil,
          variables: map(),
          llm_config: map() | nil,
          post_processors: list(atom())
        }

  @type generation_result :: %{
          content: String.t(),
          format: atom(),
          metadata: map()
        }

  # Template responses for common intents
  @response_templates %{
    greeting: [
      "Hello! How can I help you today?",
      "Hi there! What can I do for you?",
      "Good to see you! How may I assist you?",
      "Hey! I'm here to help. What do you need?"
    ],
    farewell: [
      "Goodbye! Have a great day!",
      "See you later! Take care!",
      "Bye! Feel free to come back anytime.",
      "Farewell! It was nice helping you."
    ],
    thanks: [
      "You're welcome!",
      "Happy to help!",
      "Anytime! Is there anything else you need?",
      "Glad I could assist!"
    ],
    apology: [
      "No worries!",
      "That's alright, no problem at all.",
      "It's okay, don't worry about it.",
      "No need to apologize!"
    ],
    help_request: [
      "I'd be happy to help! What do you need assistance with?",
      "Of course! Please tell me what you're looking for.",
      "I'm here to help. What can I do for you?",
      "Sure thing! What would you like help with?"
    ],
    confirm_yes: [
      "Great! Let me proceed with that.",
      "Perfect! I'll go ahead.",
      "Understood. Moving forward.",
      "Excellent! Processing your request."
    ],
    confirm_no: [
      "Alright, I won't proceed with that.",
      "Understood. Let me know if you need anything else.",
      "No problem. Is there something else I can help with?",
      "Got it. What would you like to do instead?"
    ],
    clarification_request: [
      "Let me clarify that for you.",
      "I'll explain in more detail.",
      "Here's a clearer explanation:",
      "Let me break that down for you."
    ],
    cancel: [
      "Cancelled. Is there anything else you need?",
      "Operation cancelled. How else can I help?",
      "Done. What would you like to do instead?",
      "Cancelled as requested."
    ],
    unknown: [
      "I'm not sure I understand. Could you please rephrase that?",
      "I didn't quite catch that. Could you try again?",
      "I'm having trouble understanding. Can you explain differently?",
      "Could you provide more details? I want to make sure I help you correctly."
    ]
  }

  # Response format templates
  @format_templates %{
    list: "Here are the results:\n{{#items}}\n- {{.}}\n{{/items}}",
    table:
      "| {{#headers}}{{.}} | {{/headers}}\n|{{#headers}}---|{{/headers}}\n{{#rows}}\n| {{#.}}{{.}} | {{/.}}\n{{/rows}}",
    card: "## {{title}}\n\n{{description}}\n\n{{#details}}\n**{{key}}**: {{value}}\n{{/details}}",
    error: "I encountered an issue: {{message}}\n\n{{#suggestion}}Try: {{suggestion}}{{/suggestion}}",
    success: "{{message}}\n\n{{#details}}Details: {{details}}{{/details}}"
  }

  # Client API

  @doc """
  Starts the Response Generator GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Generate a response for the given input and context.

  ## Options

    * `:intent` - Pre-classified intent (skips classification)
    * `:format` - Response format (:text, :markdown, :html, :json)
    * `:max_tokens` - Maximum response tokens
    * `:temperature` - Generation temperature (0.0-1.0)
    * `:stream` - Enable streaming output
    * `:stream_callback` - Callback function for streaming chunks
    * `:language` - Response language
  """
  @spec generate(String.t(), map(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def generate(prompt, context \\ %{}, opts \\ []) do
    GenServer.call(__MODULE__, {:generate, prompt, context, opts}, timeout_for(opts))
  end

  @doc """
  Plan a response without generating it.

  Returns the response plan that would be used.
  """
  @spec plan(String.t(), map(), keyword()) :: {:ok, response_plan()} | {:error, term()}
  def plan(prompt, context \\ %{}, opts \\ []) do
    GenServer.call(__MODULE__, {:plan, prompt, context, opts}, 15_000)
  end

  @doc """
  Generate a response from a template.
  """
  @spec from_template(atom(), map()) :: {:ok, String.t()} | {:error, term()}
  def from_template(template_name, variables \\ %{}) do
    GenServer.call(__MODULE__, {:from_template, template_name, variables}, 15_000)
  end

  @doc """
  Stream a response to the given callback.
  """
  @spec stream(String.t(), map(), (String.t() -> any()), keyword()) :: {:ok, map()} | {:error, term()}
  def stream(prompt, context, callback, opts \\ []) do
    opts = Keyword.put(opts, :stream, true)
    opts = Keyword.put(opts, :stream_callback, callback)
    generate(prompt, context, opts)
  end

  @doc """
  Get generator information and statistics.
  """
  @spec info() :: map()
  def info do
    GenServer.call(__MODULE__, :info, 15_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      started_at: System.system_time(:millisecond),
      generation_count: 0,
      total_tokens_generated: 0,
      cache: %{},
      cache_hits: 0
    }

    Logger.info("[ResponseGenerator] Initialized with #{map_size(@response_templates)} templates")

    {:ok, state}
  end

  @impl true
  def handle_call({:generate, prompt, context, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Check cache
    cache_key = generate_cache_key(prompt, context, opts)
    cached = Map.get(state.cache, cache_key)

    result =
      if cached && !Keyword.get(opts, :bypass_cache, false) do
        {:ok, cached, true}
      else
        case do_generate(prompt, context, opts) do
          {:ok, response} -> {:ok, response, false}
          {:error, reason} -> {:error, reason}
        end
      end

    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, response, was_cached} ->
        new_state = update_stats(state, response, was_cached, cache_key)
        emit_generation_telemetry(prompt, response, duration, was_cached)
        {:reply, {:ok, response}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:plan, prompt, context, opts}, _from, state) do
    plan = create_response_plan(prompt, context, opts)
    {:reply, {:ok, plan}, state}
  end

  @impl true
  def handle_call({:from_template, template_name, variables}, _from, state) do
    result = render_template(template_name, variables)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:info, _from, state) do
    info = %{
      started_at: state.started_at,
      uptime_ms: System.system_time(:millisecond) - state.started_at,
      generation_count: state.generation_count,
      total_tokens_generated: state.total_tokens_generated,
      cache_size: map_size(state.cache),
      cache_hits: state.cache_hits,
      template_count: map_size(@response_templates),
      format_templates: Map.keys(@format_templates)
    }

    {:reply, info, state}
  end

  # Private Implementation

  defp do_generate(prompt, context, opts) do
    # Create response plan
    plan = create_response_plan(prompt, context, opts)

    # Execute plan
    case execute_plan(plan, prompt, context, opts) do
      {:ok, response} ->
        # Apply post-processors
        processed = apply_post_processors(response, plan.post_processors, opts)
        {:ok, processed}

      error ->
        error
    end
  rescue
    e ->
      Logger.error("[ResponseGenerator] Generation failed: #{inspect(e)}")
      {:error, {:generation_failed, e}}
  end

  defp create_response_plan(prompt, context, opts) do
    intent = Keyword.get(opts, :intent) || get_intent_from_context(context)
    language = Keyword.get(opts, :language, :en)
    format = Keyword.get(opts, :format, :text)

    # Determine strategy
    strategy = determine_strategy(intent, prompt, context)

    # Select template if applicable
    template =
      case strategy do
        :template -> select_template(intent, language)
        :hybrid -> select_template(intent, language)
        _ -> nil
      end

    # Configure LLM if needed
    llm_config =
      case strategy do
        :llm -> build_llm_config(prompt, context, opts)
        :hybrid -> build_llm_config(prompt, context, opts)
        _ -> nil
      end

    # Determine post-processors
    post_processors = determine_post_processors(format, opts)

    %{
      strategy: strategy,
      intent: intent,
      template: template,
      variables: extract_variables(prompt, context),
      llm_config: llm_config,
      post_processors: post_processors,
      language: language,
      format: format
    }
  end

  defp get_intent_from_context(context) do
    case get_in(context, [:last_analysis, :intent]) do
      %{intent: intent} -> intent
      intent when is_atom(intent) -> intent
      _ -> :unknown
    end
  end

  defp determine_strategy(intent, _prompt, _context) do
    # Use template for known simple intents
    template_intents = Map.keys(@response_templates)

    cond do
      intent in template_intents -> :template
      intent in [:query_what, :query_who, :query_where, :query_when, :query_why, :query_how] -> :llm
      intent in [:command_create, :command_update, :command_delete] -> :hybrid
      intent in [:general_question, :general_request] -> :llm
      true -> :template
    end
  end

  defp select_template(intent, _language) do
    templates = Map.get(@response_templates, intent, Map.get(@response_templates, :unknown))
    Enum.random(templates)
  end

  defp build_llm_config(_prompt, _context, opts) do
    %{
      max_tokens: Keyword.get(opts, :max_tokens, 1024),
      temperature: Keyword.get(opts, :temperature, 0.7),
      stream: Keyword.get(opts, :stream, false),
      model: Keyword.get(opts, :model, "default")
    }
  end

  defp determine_post_processors(format, opts) do
    processors = []

    # Format-specific processors
    processors =
      case format do
        :markdown -> [:markdown_format | processors]
        :html -> [:html_escape, :html_format | processors]
        :json -> [:json_encode | processors]
        _ -> processors
      end

    # Language-specific processors
    language = Keyword.get(opts, :language, :en)

    processors =
      if language == :en do
        processors
      else
        [:localize | processors]
      end

    Enum.reverse(processors)
  end

  defp extract_variables(prompt, context) do
    # Extract relevant variables for template rendering
    %{
      user_name: get_in(context, [:user_profile, :name]),
      language: Map.get(context, :language, :en),
      entities: Map.get(context, :entities, []),
      prompt: prompt,
      timestamp: System.system_time(:second)
    }
  end

  defp execute_plan(plan, prompt, context, opts) do
    stream = Keyword.get(opts, :stream, false)
    callback = Keyword.get(opts, :stream_callback)

    case plan.strategy do
      :template ->
        # Pure template response
        response = render_template_string(plan.template, plan.variables)

        # If streaming requested, simulate streaming for template responses too
        if stream && callback do
          stream_template_response(response, callback)
        end

        {:ok, response}

      :llm ->
        # Pure LLM generation
        generate_with_llm(prompt, context, plan.llm_config, opts)

      :hybrid ->
        # Template with LLM-generated content
        llm_result = generate_with_llm(prompt, context, plan.llm_config, opts)

        case llm_result do
          {:ok, llm_content} ->
            variables = Map.put(plan.variables, :llm_content, llm_content)
            response = render_template_string(plan.template || "{{llm_content}}", variables)
            {:ok, response}

          _error ->
            # Fallback to template
            {:ok, plan.template}
        end
    end
  end

  defp stream_template_response(response, callback) do
    # Simulate streaming by chunking the response
    chunks = chunk_response(response, 10)

    Enum.each(chunks, fn chunk ->
      callback.(chunk)
    end)
  end

  defp render_template(template_name, variables) do
    case Map.get(@response_templates, template_name) do
      nil ->
        {:error, {:template_not_found, template_name}}

      templates when is_list(templates) ->
        template = Enum.random(templates)
        {:ok, render_template_string(template, variables)}

      template when is_binary(template) ->
        {:ok, render_template_string(template, variables)}
    end
  end

  defp render_template_string(template, variables) do
    # NMND DOCTRINE: Functional mustache-like template variable interpolation
    Enum.reduce(variables, template, fn {key, value}, acc ->
      template_variable = "{{#{key}}}"
      String.replace(acc, template_variable, value_to_string(value))
    end)
  end

  defp value_to_string(nil), do: ""
  defp value_to_string(value) when is_binary(value), do: value
  defp value_to_string(value) when is_atom(value), do: Atom.to_string(value)
  defp value_to_string(value) when is_number(value), do: to_string(value)
  defp value_to_string(value) when is_list(value) or is_map(value), do: inspect(value)
  defp value_to_string(value), do: inspect(value)

  defp generate_with_llm(prompt, context, config, opts) do
    stream = Map.get(config, :stream, false)
    callback = Keyword.get(opts, :stream_callback)

    if stream && callback do
      # Streaming generation
      stream_llm_response(prompt, context, config, callback)
    else
      # Synchronous generation
      sync_llm_response(prompt, context, config)
    end
  end

  defp sync_llm_response(prompt, context, config) do
    # Placeholder for LLM integration
    # In production, this would call the actual LLM service

    Logger.debug("[ResponseGenerator] LLM generation for: #{String.slice(prompt, 0, 50)}...")

    # Build context-aware response
    response = build_contextual_response(prompt, context, config)

    {:ok, response}
  end

  defp stream_llm_response(prompt, context, config, callback) do
    # Placeholder for streaming LLM integration

    Logger.debug("[ResponseGenerator] Streaming LLM generation...")

    response = build_contextual_response(prompt, context, config)

    # Simulate streaming by chunking the response
    chunks = chunk_response(response, 10)

    Enum.each(chunks, fn chunk ->
      callback.(chunk)
      # Simulate streaming delay using non-blocking receive/after pattern
      receive do
      after
        20 -> :ok
      end
    end)

    {:ok, response}
  end

  defp build_contextual_response(prompt, context, _config) do
    # Build a contextual response based on available information
    entities = Map.get(context, :entities, [])
    history = get_in(context, [:history]) || []

    # Check for specific patterns in prompt
    prompt_lower = String.downcase(prompt)

    cond do
      String.contains?(prompt_lower, "weather") ->
        location = find_entity(entities, :location)

        "I'd be happy to help with weather information#{if location, do: " for #{location}", else: ""}. However, I would need to integrate with a weather service to provide accurate forecasts."

      String.contains?(prompt_lower, "translate") ->
        "I can help with translations. Please provide the text you'd like translated and specify the target language."

      String.contains?(prompt_lower, ["explain", "what is", "what are"]) ->
        topic = extract_topic(prompt)

        "Let me explain #{topic || "that"} for you. #{topic || "This"} refers to a concept that involves multiple aspects. Would you like me to go into more detail about any specific aspect?"

      String.contains?(prompt_lower, ["how to", "how do"]) ->
        action = extract_action(prompt)

        "Here's how to #{action || "accomplish that"}:\n\n1. First, identify your requirements\n2. Prepare the necessary resources\n3. Follow the standard procedure\n4. Verify the results\n\nWould you like more specific guidance?"

      not Enum.empty?(history) ->
        "Based on our conversation, I understand you're interested in this topic. Let me provide a helpful response that builds on what we've discussed."

      true ->
        "I understand your query about \"#{String.slice(prompt, 0, 50)}...\". Let me help you with that."
    end
  end

  defp find_entity(entities, type) when is_list(entities) do
    entity =
      Enum.find(entities, fn entity ->
        case entity do
          %{type: entity_type} -> entity_type == type
          %{"type" => entity_type} -> entity_type == type or to_string(entity_type) == to_string(type)
          _ -> false
        end
      end)

    case entity do
      %{value: value} -> value
      %{"value" => value} -> value
      _ -> nil
    end
  end

  defp find_entity(_, _type), do: nil

  defp extract_topic(prompt) do
    case Regex.run(
           ~r/(?:what\s+(?:is|are)\s+(?:the\s+)?|explain\s+(?:the\s+)?|tell\s+me\s+about\s+(?:the\s+)?)(.+?)(?:\?|$)/i,
           prompt
         ) do
      [_, topic] -> String.trim(topic)
      _ -> nil
    end
  end

  defp extract_action(prompt) do
    case Regex.run(~r/how\s+(?:to|do\s+I|can\s+I)\s+(.+?)(?:\?|$)/i, prompt) do
      [_, action] -> String.trim(action)
      _ -> nil
    end
  end

  defp chunk_response(response, chunk_size) do
    response
    |> String.graphemes()
    |> Enum.chunk_every(chunk_size)
    |> Enum.map(&Enum.join/1)
  end

  defp apply_post_processors(response, processors, opts) do
    Enum.reduce(processors, response, fn processor, acc ->
      apply_processor(processor, acc, opts)
    end)
  end

  defp apply_processor(:markdown_format, response, _opts) do
    # Ensure proper markdown formatting
    response
    |> String.replace(~r/\n{3,}/, "\n\n")
    |> String.trim()
  end

  defp apply_processor(:html_escape, response, _opts) do
    response
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
  end

  defp apply_processor(:html_format, response, _opts) do
    # Convert markdown-like formatting to HTML
    response
    |> String.replace(~r/\*\*(.+?)\*\*/, "<strong>\\1</strong>")
    |> String.replace(~r/\*(.+?)\*/, "<em>\\1</em>")
    |> String.replace(~r/\n/, "<br>\n")
  end

  defp apply_processor(:json_encode, response, _opts) do
    Jason.encode!(%{content: response, timestamp: System.system_time(:second)})
  end

  defp apply_processor(:localize, response, opts) do
    language = Keyword.get(opts, :language, :en)
    # Placeholder for localization
    Logger.debug("[ResponseGenerator] Localization to #{language} requested")
    response
  end

  defp apply_processor(unknown, response, _opts) do
    Logger.warning("[ResponseGenerator] Unknown processor: #{unknown}")
    response
  end

  defp generate_cache_key(prompt, context, opts) do
    intent = Keyword.get(opts, :intent) || get_intent_from_context(context)
    language = Keyword.get(opts, :language, :en)

    :crypto.hash(:sha256, "#{prompt}:#{intent}:#{language}")
    |> Base.encode16()
    |> String.slice(0, 16)
  end

  defp update_stats(state, response, was_cached, cache_key) do
    tokens = estimate_tokens(response)

    new_cache =
      if !was_cached && String.length(response) < 1000 do
        # Only cache shorter responses
        Map.put(state.cache, cache_key, response)
        # Max 100 cached responses
        |> prune_cache(100)
      else
        state.cache
      end

    %{
      state
      | generation_count: state.generation_count + 1,
        total_tokens_generated: state.total_tokens_generated + tokens,
        cache: new_cache,
        cache_hits: if(was_cached, do: state.cache_hits + 1, else: state.cache_hits)
    }
  end

  defp estimate_tokens(text) do
    # Rough estimate: ~4 characters per token
    div(String.length(text), 4) + 1
  end

  defp prune_cache(cache, max_size) when map_size(cache) > max_size do
    # Remove oldest entries (simple FIFO for now)
    cache
    |> Enum.take(max_size)
    |> Map.new()
  end

  defp prune_cache(cache, _max_size), do: cache

  defp timeout_for(opts) do
    Keyword.get(opts, :timeout, 30_000)
  end

  defp emit_generation_telemetry(prompt, response, duration, was_cached) do
    :telemetry.execute(
      [:prismatic_3nl, :response_generator, :generate],
      %{
        duration_ms: duration,
        input_length: String.length(prompt),
        output_length: String.length(response)
      },
      %{
        cached: was_cached,
        tokens: estimate_tokens(response)
      }
    )
  end
end
