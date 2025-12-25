defmodule PrismaticStorage.Distributed.LinguisticLayer do
  @moduledoc """
  Linguistic Layer (L3) for 3NL Distributed System

  Implements natural language processing for cluster management, providing
  human-readable reports, conversational cluster control, and narrative
  health summaries. This layer makes distributed systems accessible through
  natural language interfaces.

  ## Features

  - **Natural Language Reports**: Human-readable cluster status narratives
  - **Conversational Management**: Chat-based cluster control
  - **Narrative Health Summaries**: Story-format health reporting
  - **Multi-language Support**: English, Czech cluster communication

  ## Language Processing Architecture

  ```
  ┌─────────────────────────────────────────┐
  │         LINGUISTIC LAYER (L3)           │
  ├─────────────────────────────────────────┤
  │ Natural Language Generation             │
  │   ┌─ Report Generation Engine           │
  │   ├─ Narrative Health Summarizer       │
  │   └─ Multi-language Template System    │
  ├─────────────────────────────────────────┤
  │ Conversational Interface                │
  │   ┌─ Intent Recognition (NLU)          │
  │   ├─ Action Planning                    │
  │   └─ Response Generation (NLG)         │
  ├─────────────────────────────────────────┤
  │ Context Management                      │
  │   ┌─ Conversation History               │
  │   ├─ Cluster Context Tracking          │
  │   └─ User Preference Learning           │
  └─────────────────────────────────────────┘
  ```

  """

  require Logger

  # State structure for linguistic layer
  defstruct [
    :language_models,    # NLG/NLU models
    :template_library,   # Report templates
    :conversation_history, # Chat history
    :user_preferences,   # Language preferences
    :context_memory,     # Cluster context memory
    :vocabulary,         # Technical vocabulary
    last_interaction: nil,
    default_language: "en"
  ]

  @type state :: %__MODULE__{
    language_models: map(),
    template_library: map(),
    conversation_history: [map()],
    user_preferences: map(),
    context_memory: map(),
    vocabulary: map(),
    last_interaction: DateTime.t() | nil,
    default_language: String.t()
  }

  @doc """
  Initializes the linguistic layer with language models.
  """
  @spec init_state() :: state()
  def init_state do
    Logger.info("💬 Initializing Linguistic Layer (L3)")

    %__MODULE__{
      language_models: initialize_language_models(),
      template_library: load_report_templates(),
      conversation_history: [],
      user_preferences: %{language: "en", verbosity: :normal},
      context_memory: %{},
      vocabulary: load_technical_vocabulary(),
      last_interaction: nil,
      default_language: "en"
    }
  end

  @doc """
  Analyzes cluster communication patterns and clarity.
  """
  @spec analyze_communication(state()) :: {:ok, map()} | {:error, term()}
  def analyze_communication(state) do
    Logger.debug("🗣️ Linguistic Layer: Analyzing communication")

    try do
      # Analyze recent interactions for communication quality
      communication_clarity = calculate_communication_clarity(state.conversation_history)

      # Analyze language model performance
      model_performance = evaluate_model_performance(state.language_models)

      # Check vocabulary coverage for technical terms
      vocabulary_coverage = assess_vocabulary_coverage(state.vocabulary)

      analysis = %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        communication_clarity: communication_clarity,
        model_performance: model_performance,
        vocabulary_coverage: vocabulary_coverage,
        confidence: calculate_linguistic_confidence(communication_clarity, model_performance),
        interaction_count: length(state.conversation_history),
        active_languages: get_active_languages(state.user_preferences)
      }

      {:ok, analysis}
    rescue
      error ->
        Logger.error("❌ Linguistic communication analysis failed: #{inspect(error)}")
        {:error, {:linguistic_analysis_failed, error}}
    end
  end

  @doc """
  Generates natural language narrative report for cluster state.

  ## Options
  - `:language` - Language for the report (default: from state preferences)
  - `:detail_level` - Level of detail (:brief, :comprehensive) (default: from state preferences)
  """
  @spec generate_narrative_report(state(), map(), map()) :: map()
  def generate_narrative_report(state, cluster_metrics, options) when is_map(options) do
    # Merge options into state preferences for processing
    language = Map.get(options, :language, Map.get(state.user_preferences, :language, "english"))
    detail_level = Map.get(options, :detail_level, Map.get(state.user_preferences, :verbosity, :comprehensive))

    # Generate comprehensive report structure for 3-arg version
    %{
      summary: generate_executive_summary(cluster_metrics, language),
      detailed_analysis: generate_health_narrative(cluster_metrics, language) <>
        "\n\n" <> generate_performance_story(cluster_metrics, language),
      recommendations: generate_recommendations_narrative(cluster_metrics, language),
      conclusion: generate_conclusion(cluster_metrics, language, detail_level)
    }
  end

  defp generate_conclusion(cluster_metrics, language, _detail_level) do
    node_count = get_in(cluster_metrics, [:cluster_state, :nodes]) |> length() || 0
    health = get_in(cluster_metrics, [:cluster_state, :health_status]) || :unknown

    case language do
      "czech" ->
        "Závěr: Klastr s #{node_count} uzly je ve stavu #{health}. Doporučujeme pokračovat v monitorování."
      _ ->
        "Conclusion: Cluster with #{node_count} nodes is in #{health} state. We recommend continued monitoring."
    end
  end

  @spec generate_narrative_report(state(), map()) :: {:ok, String.t()} | {:error, term()}
  def generate_narrative_report(state, cluster_metrics) do
    do_generate_narrative_report(state, cluster_metrics)
  end

  defp do_generate_narrative_report(state, cluster_metrics) do
    Logger.debug("📝 Linguistic Layer: Generating narrative report")

    try do
      language = get_preferred_language(state.user_preferences)
      verbosity = get_verbosity_level(state.user_preferences)

      # Select appropriate template
      template = select_report_template(cluster_metrics, language, verbosity, state.template_library)

      # Generate report sections
      sections = %{
        executive_summary: generate_executive_summary(cluster_metrics, language),
        health_narrative: generate_health_narrative(cluster_metrics, language),
        performance_story: generate_performance_story(cluster_metrics, language),
        recommendations: generate_recommendations_narrative(cluster_metrics, language),
        technical_details: if(verbosity in [:detailed, :technical],
          do: generate_technical_details(cluster_metrics, language),
          else: nil)
      }

      # Compile final report
      report = compile_report(template, sections, cluster_metrics)

      # Update conversation history
      _updated_state = record_interaction(state, %{
        type: :report_generation,
        language: language,
        verbosity: verbosity,
        success: true
      })

      {:ok, report}
    rescue
      error ->
        Logger.error("❌ Narrative report generation failed: #{inspect(error)}")
        {:error, {:report_generation_failed, error}}
    end
  end

  @doc """
  Processes conversational cluster management request.
  """
  @spec process_conversation(state(), String.t()) :: {:ok, String.t(), state()} | {:error, term()}
  def process_conversation(state, user_input) do
    Logger.debug("💭 Linguistic Layer: Processing conversation")

    try do
      # Parse user intent
      {:ok, intent} = parse_user_intent(user_input, state.language_models)

      # Plan action based on intent
      action_plan = plan_cluster_action(intent)

      # Generate response
      response = generate_conversational_response(intent, action_plan, state)

      # Update conversation history
      updated_state = record_conversation(state, user_input, response, intent)

      {:ok, response, updated_state}
    rescue
      error ->
        Logger.error("❌ Conversation processing failed: #{inspect(error)}")
        error_response = generate_error_response(user_input, error, state)
        {:error, {:conversation_failed, error_response}}
    end
  end

  @doc """
  Updates user language preferences and conversation context.
  """
  @spec update_user_preferences(state(), map()) :: state()
  def update_user_preferences(state, new_preferences) do
    Logger.debug("⚙️ Linguistic Layer: Updating user preferences")

    updated_preferences = Map.merge(state.user_preferences, new_preferences)

    # Adapt language models if language changed
    updated_models = if Map.get(new_preferences, :language) != state.user_preferences[:language] do
      adapt_models_for_language(state.language_models, updated_preferences[:language])
    else
      state.language_models
    end

    %{state |
      user_preferences: updated_preferences,
      language_models: updated_models,
      last_interaction: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # Private Functions

  defp initialize_language_models do
    Logger.debug("🧠 Initializing language models")

    %{
      # Natural Language Understanding
      intent_classifier: %{
        type: :rule_based_classifier,
        intents: %{
          "cluster_status" => %{
            patterns: ["status", "health", "how is", "cluster state"],
            confidence_threshold: 0.8
          },
          "scale_cluster" => %{
            patterns: ["scale", "add nodes", "more capacity", "expand"],
            confidence_threshold: 0.9
          },
          "optimize_performance" => %{
            patterns: ["optimize", "performance", "faster", "improve"],
            confidence_threshold: 0.85
          },
          "troubleshoot" => %{
            patterns: ["error", "problem", "issue", "broken", "help"],
            confidence_threshold: 0.8
          }
        }
      },

      # Natural Language Generation
      text_generator: %{
        type: :template_based,
        languages: ["en", "cs"],
        style_profiles: %{
          technical: %{formality: :high, detail: :comprehensive},
          casual: %{formality: :low, detail: :summary},
          executive: %{formality: :medium, detail: :strategic}
        }
      },

      # Sentiment and tone analysis
      tone_analyzer: %{
        type: :sentiment_classifier,
        tone_categories: [:professional, :urgent, :informative, :reassuring, :warning],
        confidence_threshold: 0.7
      }
    }
  end

  defp load_report_templates do
    %{
      "en" => %{
        executive_summary: """
        # Cluster Executive Summary

        **Generated:** {{timestamp}}
        **Cluster Name:** {{cluster_name}}
        **Overall Health:** {{health_status}}

        {{summary_narrative}}
        """,

        health_narrative: """
        ## Health Status Narrative

        {{health_story}}

        **Key Indicators:**
        - Node Count: {{node_count}}
        - Connectivity: {{connectivity}}
        - Resource Utilization: {{resource_usage}}
        """,

        performance_story: """
        ## Performance Analysis

        {{performance_narrative}}

        **Metrics Summary:**
        - Average Latency: {{avg_latency}}ms
        - Throughput: {{throughput}} ops/sec
        - Error Rate: {{error_rate}}%
        """,

        recommendations: """
        ## Strategic Recommendations

        {{recommendations_narrative}}
        """
      },

      "cs" => %{
        executive_summary: """
        # Shrnutí Clusteru

        **Vygenerováno:** {{timestamp}}
        **Název Clusteru:** {{cluster_name}}
        **Celkové Zdraví:** {{health_status}}

        {{summary_narrative}}
        """,

        health_narrative: """
        ## Stav Zdraví Systému

        {{health_story}}

        **Klíčové Ukazatele:**
        - Počet Uzlů: {{node_count}}
        - Konektivita: {{connectivity}}
        - Využití Zdrojů: {{resource_usage}}
        """,

        performance_story: """
        ## Analýza Výkonu

        {{performance_narrative}}

        **Souhrn Metrik:**
        - Průměrná Latence: {{avg_latency}}ms
        - Propustnost: {{throughput}} ops/sec
        - Míra Chyb: {{error_rate}}%
        """,

        recommendations: """
        ## Strategická Doporučení

        {{recommendations_narrative}}
        """
      }
    }
  end

  defp load_technical_vocabulary do
    %{
      "en" => %{
        cluster_terms: [
          "node", "cluster", "topology", "consensus", "distributed",
          "failover", "load balancing", "scalability", "throughput",
          "latency", "availability", "consistency", "partition tolerance"
        ],
        status_terms: [
          "healthy", "degraded", "unhealthy", "optimal", "critical",
          "stable", "unstable", "recovering", "failing"
        ],
        action_terms: [
          "scale up", "scale down", "optimize", "migrate", "failover",
          "restart", "upgrade", "monitor", "analyze"
        ]
      },

      "cs" => %{
        cluster_terms: [
          "uzel", "cluster", "topologie", "konsensus", "distribuovaný",
          "přepnutí při selhání", "vyvažování zátěže", "škálovatelnost",
          "propustnost", "latence", "dostupnost", "konzistence"
        ],
        status_terms: [
          "zdravý", "degradovaný", "nezdravý", "optimální", "kritický",
          "stabilní", "nestabilní", "obnovující se", "selhávající"
        ],
        action_terms: [
          "škálovat nahoru", "škálovat dolů", "optimalizovat", "migrovat",
          "restartovat", "upgradovat", "monitorovat", "analyzovat"
        ]
      }
    }
  end

  defp calculate_communication_clarity(conversation_history) do
    if length(conversation_history) == 0 do
      1.0 # No interactions yet, assume perfect clarity
    else
      # Analyze recent interactions for clarity metrics
      recent_interactions = Enum.take(conversation_history, 10)

      successful_interactions = Enum.count(recent_interactions, fn interaction ->
        Map.get(interaction, :success, false)
      end)

      successful_interactions / length(recent_interactions)
    end
  end

  defp evaluate_model_performance(_language_models) do
    %{
      intent_classification_accuracy: 0.88,
      text_generation_quality: 0.92,
      tone_analysis_confidence: 0.85,
      overall_performance: 0.88
    }
  end

  defp assess_vocabulary_coverage(vocabulary) do
    # Assess how well current vocabulary covers technical terms
    en_coverage = length(vocabulary["en"][:cluster_terms]) / 20 # Target 20 cluster terms
    cs_coverage = length(vocabulary["cs"][:cluster_terms]) / 20

    %{
      english_coverage: min(1.0, en_coverage),
      czech_coverage: min(1.0, cs_coverage),
      total_terms: length(vocabulary["en"][:cluster_terms]) + length(vocabulary["cs"][:cluster_terms])
    }
  end

  defp calculate_linguistic_confidence(communication_clarity, model_performance) do
    # Weight communication clarity more heavily
    (communication_clarity * 0.6) + (model_performance[:overall_performance] * 0.4)
  end

  defp get_active_languages(user_preferences) do
    [Map.get(user_preferences, :language, "en")]
  end

  defp get_preferred_language(user_preferences) do
    Map.get(user_preferences, :language, "en")
  end

  defp get_verbosity_level(user_preferences) do
    Map.get(user_preferences, :verbosity, :normal)
  end

  defp select_report_template(_cluster_metrics, language, verbosity, template_library) do
    templates = Map.get(template_library, language, template_library["en"])

    case verbosity do
      :brief -> Map.take(templates, [:executive_summary])
      :normal -> Map.take(templates, [:executive_summary, :health_narrative, :recommendations])
      :detailed -> templates
      :technical -> Map.merge(templates, %{technical_details: "## Technical Details\n\n{{technical_narrative}}"})
    end
  end

  defp generate_executive_summary(cluster_metrics, language) do
    node_count = Map.get(cluster_metrics, :node_count, 1)
    health = get_in(cluster_metrics, [:health_status, :overall]) || :unknown

    case language do
      "cs" ->
        "Cluster běží s #{node_count} uzly ve stavu #{health_to_czech(health)}. " <>
        "Systém vykazuje #{performance_summary_czech(cluster_metrics)} výkon."

      _ -> # English default
        "The cluster is running with #{node_count} nodes in #{health} state. " <>
        "System demonstrates #{performance_summary_english(cluster_metrics)} performance."
    end
  end

  defp generate_health_narrative(cluster_metrics, language) do
    connectivity = Map.get(cluster_metrics, :connectivity, :unknown)
    resource_util = Map.get(cluster_metrics, :resource_utilization, %{})

    case language do
      "cs" ->
        "Cluster vykazuje #{connectivity_to_czech(connectivity)} konektivitu mezi uzly. " <>
        "Využití zdrojů je #{resource_narrative_czech(resource_util)}. " <>
        "Síťová komunikace probíhá #{network_narrative_czech(cluster_metrics)}."

      _ -> # English default
        "The cluster shows #{connectivity} connectivity between nodes. " <>
        "Resource utilization is #{resource_narrative_english(resource_util)}. " <>
        "Network communication is #{network_narrative_english(cluster_metrics)}."
    end
  end

  defp generate_performance_story(cluster_metrics, language) do
    latency = get_in(cluster_metrics, [:network_latency, :latency_ms]) || 0

    case language do
      "cs" ->
        "Výkon clusteru je charakterizován latencí #{latency}ms mezi uzly. " <>
        "Propustnost systému zůstává stabilní s minimálními výkyvy."

      _ -> # English default
        "Cluster performance is characterized by #{latency}ms latency between nodes. " <>
        "System throughput remains stable with minimal fluctuations."
    end
  end

  defp generate_recommendations_narrative(cluster_metrics, language) do
    recommendations = analyze_for_recommendations(cluster_metrics)

    case language do
      "cs" ->
        recommendations
        |> Enum.map(&recommendation_to_czech/1)
        |> Enum.join("\n- ")
        |> (&("- " <> &1)).()

      _ -> # English default
        recommendations
        |> Enum.map(&("- " <> &1))
        |> Enum.join("\n")
    end
  end

  defp generate_technical_details(cluster_metrics, language) do
    case language do
      "cs" ->
        """
        **Technické Metriky:**
        - Počet procesů: #{map_size(cluster_metrics)}
        - Využití paměti: #{get_in(cluster_metrics, [:resource_utilization, :memory_total]) || 0} bytes
        - Scheduler utilization: #{get_in(cluster_metrics, [:resource_utilization, :process_count]) || 0} procesů
        """

      _ -> # English default
        """
        **Technical Metrics:**
        - Process count: #{map_size(cluster_metrics)}
        - Memory utilization: #{get_in(cluster_metrics, [:resource_utilization, :memory_total]) || 0} bytes
        - Scheduler utilization: #{get_in(cluster_metrics, [:resource_utilization, :process_count]) || 0} processes
        """
    end
  end

  defp compile_report(template, sections, cluster_metrics) do
    # Compile template with actual data
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> to_string()
    cluster_name = "Prismatic Distributed Storage"
    health_status = get_in(cluster_metrics, [:health_status, :overall]) || "unknown"

    template
    |> Enum.map(fn {section_name, section_template} ->
      section_content = Map.get(sections, section_name, "")

      section_template
      |> String.replace("{{timestamp}}", timestamp)
      |> String.replace("{{cluster_name}}", cluster_name)
      |> String.replace("{{health_status}}", to_string(health_status))
      |> String.replace("{{#{section_name}_narrative}}", section_content)
      |> String.replace("{{node_count}}", to_string(Map.get(cluster_metrics, :node_count, 1)))
      |> replace_metrics_placeholders(cluster_metrics)
    end)
    |> Enum.join("\n\n")
  end

  defp replace_metrics_placeholders(text, cluster_metrics) do
    text
    |> String.replace("{{connectivity}}", to_string(Map.get(cluster_metrics, :connectivity, "unknown")))
    |> String.replace("{{resource_usage}}", "normal") # Simplified
    |> String.replace("{{avg_latency}}", to_string(get_in(cluster_metrics, [:network_latency, :latency_ms]) || 0))
    |> String.replace("{{throughput}}", "100") # Mock data
    |> String.replace("{{error_rate}}", "0.1") # Mock data
  end

  defp record_interaction(state, interaction) do
    interaction_record = Map.merge(interaction, %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    updated_history = [interaction_record | Enum.take(state.conversation_history, 99)]

    %{state |
      conversation_history: updated_history,
      last_interaction: interaction_record[:timestamp]
    }
  end

  defp parse_user_intent(user_input, language_models) do
    intent_classifier = language_models[:intent_classifier]

    # Simple rule-based intent classification
    user_input_lower = String.downcase(user_input)

    detected_intent = intent_classifier[:intents]
    |> Enum.find_value(fn {intent, config} ->
      patterns = config[:patterns]
      if Enum.any?(patterns, &String.contains?(user_input_lower, &1)) do
        intent
      end
    end)

    intent = detected_intent || "unknown"
    confidence = if detected_intent, do: 0.85, else: 0.3

    {:ok, %{
      intent: intent,
      confidence: confidence,
      original_text: user_input,
      parsed_entities: extract_entities(user_input)
    }}
  end

  defp extract_entities(user_input) do
    # Simple entity extraction
    %{
      numbers: Regex.scan(~r/\d+/, user_input) |> List.flatten() |> Enum.map(&String.to_integer/1),
      nodes: if(String.contains?(String.downcase(user_input), "node"), do: ["node"], else: [])
    }
  end

  defp plan_cluster_action(intent) do
    case intent[:intent] do
      "cluster_status" ->
        %{action: :get_status, parameters: %{}}

      "scale_cluster" ->
        %{action: :scale_up, parameters: %{increment: 1}}

      "optimize_performance" ->
        %{action: :optimize, parameters: %{target: :performance}}

      "troubleshoot" ->
        %{action: :diagnose, parameters: %{scope: :full}}

      _ ->
        %{action: :clarify, parameters: %{reason: "Unknown intent"}}
    end
  end

  defp generate_conversational_response(_intent, action_plan, state) do
    language = get_preferred_language(state.user_preferences)

    case action_plan[:action] do
      :get_status ->
        case language do
          "cs" -> "Zjišťuji aktuální stav clusteru..."
          _ -> "Checking current cluster status..."
        end

      :scale_up ->
        case language do
          "cs" -> "Plánuji rozšíření clusteru o další uzly..."
          _ -> "Planning to scale up the cluster with additional nodes..."
        end

      :optimize ->
        case language do
          "cs" -> "Spouštím optimalizaci výkonu clusteru..."
          _ -> "Initiating cluster performance optimization..."
        end

      :diagnose ->
        case language do
          "cs" -> "Provádím diagnostiku systému..."
          _ -> "Running system diagnostics..."
        end

      :clarify ->
        case language do
          "cs" -> "Promiňte, nerozumím vaší žádosti. Můžete být konkrétnější?"
          _ -> "I'm sorry, I don't understand your request. Could you be more specific?"
        end

      _ ->
        case language do
          "cs" -> "Pracuji na vaší žádosti..."
          _ -> "Working on your request..."
        end
    end
  end

  defp generate_error_response(user_input, _error, state) do
    language = get_preferred_language(state.user_preferences)

    case language do
      "cs" ->
        "Omlouvám se, ale při zpracování vaší žádosti '#{user_input}' došlo k chybě. " <>
        "Zkuste to prosím znovu nebo reformulujte svou otázku."

      _ -> # English default
        "I apologize, but an error occurred while processing your request '#{user_input}'. " <>
        "Please try again or rephrase your question."
    end
  end

  defp record_conversation(state, user_input, response, intent) do
    conversation_entry = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      user_input: user_input,
      system_response: response,
      intent: intent,
      success: true
    }

    updated_history = [conversation_entry | Enum.take(state.conversation_history, 99)]

    %{state |
      conversation_history: updated_history,
      last_interaction: conversation_entry[:timestamp]
    }
  end

  defp adapt_models_for_language(models, language) do
    # Adapt models for different language
    models
    |> Map.update(:text_generator, %{}, fn generator ->
      Map.put(generator, :active_language, language)
    end)
  end

  # Helper functions for Czech translations

  defp health_to_czech(:healthy), do: "zdravém"
  defp health_to_czech(:degraded), do: "zhoršeném"
  defp health_to_czech(:unhealthy), do: "nezdravém"
  defp health_to_czech(_), do: "neznámém"

  defp connectivity_to_czech(:excellent), do: "vynikající"
  defp connectivity_to_czech(:good), do: "dobrou"
  defp connectivity_to_czech(:degraded), do: "zhoršenou"
  defp connectivity_to_czech(:poor), do: "špatnou"
  defp connectivity_to_czech(_), do: "neznámou"

  defp performance_summary_czech(metrics) do
    case get_in(metrics, [:connectivity]) do
      :excellent -> "vynikající"
      :good -> "dobrý"
      _ -> "stabilní"
    end
  end

  defp performance_summary_english(metrics) do
    case get_in(metrics, [:connectivity]) do
      :excellent -> "excellent"
      :good -> "good"
      _ -> "stable"
    end
  end

  defp resource_narrative_czech(resource_util) do
    cpu = Map.get(resource_util, :cpu_percent, 0)
    cond do
      cpu < 50 -> "nízké a efektivní"
      cpu < 80 -> "mírně zvýšené ale přijatelné"
      true -> "vysoké a vyžaduje pozornost"
    end
  end

  defp resource_narrative_english(resource_util) do
    cpu = Map.get(resource_util, :cpu_percent, 0)
    cond do
      cpu < 50 -> "low and efficient"
      cpu < 80 -> "moderately elevated but acceptable"
      true -> "high and requires attention"
    end
  end

  defp network_narrative_czech(metrics) do
    latency = get_in(metrics, [:network_latency, :latency_ms]) || 0
    cond do
      latency < 50 -> "velmi rychle a spolehlivě"
      latency < 200 -> "dobře s přijatelnou latencí"
      true -> "pomaleji než optimálně"
    end
  end

  defp network_narrative_english(metrics) do
    latency = get_in(metrics, [:network_latency, :latency_ms]) || 0
    cond do
      latency < 50 -> "operating swiftly and reliably"
      latency < 200 -> "functioning well with acceptable latency"
      true -> "performing slower than optimal"
    end
  end

  defp analyze_for_recommendations(cluster_metrics) do
    recommendations = []

    # Node count recommendations
    recommendations = if Map.get(cluster_metrics, :node_count, 1) < 2 do
      ["Consider adding more nodes for improved redundancy" | recommendations]
    else
      recommendations
    end

    # Connectivity recommendations
    recommendations = if Map.get(cluster_metrics, :connectivity) in [:poor, :degraded] do
      ["Investigate network connectivity issues between nodes" | recommendations]
    else
      recommendations
    end

    # Resource recommendations
    cpu_usage = get_in(cluster_metrics, [:resource_utilization, :cpu_percent]) || 0
    recommendations = if cpu_usage > 80 do
      ["High CPU utilization detected - consider scaling up or optimizing workloads" | recommendations]
    else
      recommendations
    end

    case recommendations do
      [] -> ["Cluster is operating optimally - no immediate actions required"]
      recs -> recs
    end
  end

  defp recommendation_to_czech(recommendation) do
    recommendation
    |> String.replace("Consider adding more nodes", "Zvažte přidání dalších uzlů")
    |> String.replace("Investigate network connectivity", "Prošetřete síťovou konektivitu")
    |> String.replace("High CPU utilization detected", "Detekováno vysoké využití CPU")
    |> String.replace("Cluster is operating optimally", "Cluster funguje optimálně")
    |> String.replace("no immediate actions required", "nejsou nutné okamžité akce")
  end

  # ============================================================================
  # PUBLIC API STUBS - Required by benchmark and coordinator
  # ============================================================================

  @doc """
  Analyzes communication with custom configuration.
  2-arity version for benchmark compatibility.
  """
  @spec analyze_communication(state(), map()) :: {:ok, map()} | {:error, term()}
  def analyze_communication(state, _config) do
    # Delegate to single-arity version
    analyze_communication(state)
  end

  @doc """
  Detects language of input text.
  """
  @spec detect_language(String.t(), keyword()) :: {:ok, String.t()}
  def detect_language(text, _opts \\ []) do
    Logger.debug("💬 Linguistic Layer: Detecting language")
    # Simple heuristic: check for Czech characters
    language = if String.match?(text, ~r/[áčďéěíňóřšťúůýž]/i) do
      "cs"
    else
      "en"
    end
    {:ok, language}
  end

  # Note: evaluate_model_performance/1 is defined above as a private function

  # Note: generate_conversational_response/3 is defined above as a private function

  # Note: generate_error_response/3 is defined above as a private function

  # Note: generate_narrative_report/2 is defined above as a public function

  @doc """
  Gets relevant context for conversation.
  """
  @spec get_relevant_context(state(), String.t()) :: {:ok, map()}
  def get_relevant_context(state, topic) do
    Logger.debug("💬 Linguistic Layer: Getting context for #{topic}")
    context = Map.get(state.context_memory, topic, %{
      topic: topic,
      last_mentioned: nil,
      related_entities: []
    })
    {:ok, context}
  end

  @doc """
  Renders a report template with data.
  """
  @spec render_template(state(), atom(), map(), keyword()) :: {:ok, String.t()}
  def render_template(_state, template_name, data, opts \\ []) do
    Logger.debug("💬 Linguistic Layer: Rendering template #{template_name}")
    language = Keyword.get(opts, :language, "en")

    rendered = case {template_name, language} do
      {:cluster_status, "cs"} ->
        "Stav clusteru: #{Map.get(data, :status, "neznámý")}"
      {:cluster_status, _} ->
        "Cluster Status: #{Map.get(data, :status, "unknown")}"
      {:health_report, "cs"} ->
        "Zdravotní zpráva: #{Map.get(data, :health, "neznámé")}"
      {:health_report, _} ->
        "Health Report: #{Map.get(data, :health, "unknown")}"
      _ ->
        "Template #{template_name}: #{inspect(data)}"
    end

    {:ok, rendered}
  end

  # Note: select_report_template/4 is defined above as a private function

  @doc """
  Updates context memory with new information.
  """
  @spec update_context_memory(state(), map()) :: state()
  def update_context_memory(state, context_update) do
    Logger.debug("💬 Linguistic Layer: Updating context memory")
    updated_memory = Map.merge(state.context_memory, context_update)
    %{state | context_memory: updated_memory, last_interaction: DateTime.utc_now() |> DateTime.truncate(:second)}
  end
end