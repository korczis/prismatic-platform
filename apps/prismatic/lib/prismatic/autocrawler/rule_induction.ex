defmodule Prismatic.AutoCrawler.RuleInduction do
  @moduledoc """
  AutoCrawler Rule Induction Engine - Automatic extraction rule generation.

  Intelligent rule induction system for automatically learning extraction patterns from:
  - Structural HTML analysis and pattern recognition
  - Successful extraction history and result validation
  - Versioned site profiles with evolutionary learning
  - Rule performance monitoring and optimization
  - Pattern generalization across similar page types

  This engine eliminates brittle hand-coded selectors by automatically discovering
  robust extraction patterns from page structures and content signals.

  ## Rule Induction Philosophy

  Instead of brittle CSS selectors, the engine learns:
  - **Structural Patterns** - DOM tree relationships and element positioning
  - **Content Patterns** - Text distribution and semantic indicators
  - **Context Patterns** - Page type and domain-specific extraction rules
  - **Quality Patterns** - High-confidence extraction characteristics

  ## Usage

      # Initialize rule induction engine
      {:ok, pid} = RuleInduction.start_link([])

      # Learn from successful extraction
      extraction_result = %{content: "...", confidence: 0.95, patterns: [...]}
      :ok = RuleInduction.learn_from_extraction(pid, url, feature_vector, extraction_result)

      # Generate extraction rules for new page
      {:ok, rules} = RuleInduction.induce_rules(pid, feature_vector, page_type)
      # => {:ok, [%{pattern: "...", confidence: 0.87, rule_id: "rule_123"}]}

      # Apply rules to extract content
      {:ok, extracted} = RuleInduction.apply_rules(pid, html_content, rules)

  ## Configuration

      config :prismatic, Prismatic.AutoCrawler.RuleInduction,
        max_rules_per_site: 50,
        min_confidence_threshold: 0.7,
        pattern_learning_window: 1000,
        rule_evolution_interval: :timer.hours(6),
        generalization_threshold: 0.8

  """

  use GenServer

  require Logger

  @typedoc "Extraction rule pattern"
  @type extraction_rule :: %{
          rule_id: String.t(),
          pattern_type: :structural | :textual | :semantic | :hybrid,
          pattern_description: String.t(),
          selector_pattern: map(),
          confidence: float(),
          success_rate: float(),
          usage_count: non_neg_integer(),
          page_types: [atom()],
          domain_pattern: String.t() | nil,
          version: String.t(),
          created_at: DateTime.t(),
          last_used: DateTime.t()
        }

  @typedoc "Site profile with learned rules"
  @type site_profile :: %{
          domain: String.t(),
          page_type_rules: %{atom() => [extraction_rule()]},
          global_patterns: [map()],
          quality_metrics: map(),
          learning_history: [map()],
          profile_version: String.t(),
          last_updated: DateTime.t()
        }

  @typedoc "Extraction result from rule application"
  @type extraction_result :: %{
          content: String.t() | map(),
          confidence: float(),
          rules_applied: [String.t()],
          extraction_metadata: map()
        }

  @typedoc "Rule induction state"
  @type state :: %{
          site_profiles: %{String.t() => site_profile()},
          global_rules: [extraction_rule()],
          pattern_cache: :ets.tid(),
          learning_buffer: [map()],
          config: map(),
          stats: %{
            rules_induced: non_neg_integer(),
            extractions_learned: non_neg_integer(),
            avg_rule_confidence: float(),
            pattern_evolution_cycles: non_neg_integer()
          }
        }

  # Pattern types for rule classification
  # @pattern_types [:structural, :textual, :semantic, :hybrid]

  # Page types that can have specific rules
  # @page_types [:home, :category, :product, :article, :search, :error, :other]

  # Default configuration
  @default_config %{
    max_rules_per_site: 50,
    min_confidence_threshold: 0.7,
    pattern_learning_window: 1000,
    rule_evolution_interval: :timer.hours(6),
    generalization_threshold: 0.8,
    rule_version: "1.0.0"
  }

  ## Public API

  @doc """
  Start the RuleInduction GenServer.

  ## Options

    * `:name` - Process name (default: `__MODULE__`)
    * `:config` - Configuration overrides

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Learn extraction patterns from a successful extraction result.

  ## Parameters

    * `engine` - RuleInduction GenServer PID or name
    * `url` - URL where extraction was performed
    * `feature_vector` - Structural features of the page
    * `extraction_result` - Successful extraction with metadata

  """
  @spec learn_from_extraction(GenServer.server(), String.t(), map(), map()) :: :ok
  def learn_from_extraction(engine, url, feature_vector, extraction_result) do
    GenServer.cast(engine, {:learn_extraction, url, feature_vector, extraction_result})
  end

  @doc """
  Induce extraction rules for a new page based on learned patterns.

  ## Parameters

    * `engine` - RuleInduction GenServer PID or name
    * `feature_vector` - Page structural features
    * `page_type` - Classified page type for rule selection

  Returns `{:ok, [extraction_rule]}` with applicable rules.
  """
  @spec induce_rules(GenServer.server(), map(), atom()) ::
          {:ok, [extraction_rule()]} | {:error, atom()}
  def induce_rules(engine, feature_vector, page_type) do
    GenServer.call(engine, {:induce_rules, feature_vector, page_type}, 5_000)
  end

  @doc """
  Apply extraction rules to HTML content for content extraction.

  ## Parameters

    * `engine` - RuleInduction GenServer PID or name
    * `html_content` - Raw HTML content to extract from
    * `rules` - List of extraction rules to apply

  Returns `{:ok, extraction_result}` with extracted content.
  """
  @spec apply_rules(GenServer.server(), String.t(), [extraction_rule()]) ::
          {:ok, extraction_result()} | {:error, atom()}
  def apply_rules(engine, html_content, rules) do
    GenServer.call(engine, {:apply_rules, html_content, rules}, 5_000)
  end

  @doc """
  Get site profile for a specific domain.
  """
  @spec get_site_profile(GenServer.server(), String.t()) ::
          {:ok, site_profile()} | {:error, :not_found}
  def get_site_profile(engine, domain) do
    GenServer.call(engine, {:get_site_profile, domain}, 5_000)
  end

  @doc """
  Get rule induction statistics and performance metrics.
  """
  @spec get_stats(GenServer.server()) :: map()
  def get_stats(engine) do
    GenServer.call(engine, :get_stats, 5_000)
  end

  @doc """
  Trigger manual rule evolution and optimization cycle.
  """
  @spec evolve_rules(GenServer.server()) :: :ok
  def evolve_rules(engine) do
    GenServer.cast(engine, :evolve_rules)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(opts) do
    config =
      @default_config
      |> Map.merge(Keyword.get(opts, :config, %{}))

    # Create pattern cache
    cache =
      :ets.new(:rule_induction_cache, [
        :set,
        :private,
        {:read_concurrency, true}
      ])

    state = %{
      site_profiles: %{},
      global_rules: [],
      pattern_cache: cache,
      learning_buffer: [],
      config: config,
      stats: %{
        rules_induced: 0,
        extractions_learned: 0,
        avg_rule_confidence: 0.0,
        pattern_evolution_cycles: 0
      }
    }

    Logger.info("RuleInduction engine started with config: #{inspect(config)}")

    # Schedule rule evolution
    schedule_rule_evolution(config.rule_evolution_interval)

    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:learn_extraction, url, feature_vector, extraction_result}, state) do
    new_state = process_learning_example(url, feature_vector, extraction_result, state)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast(:evolve_rules, state) do
    Logger.info("Starting rule evolution cycle")
    evolved_state = evolve_rule_patterns(state)
    Logger.info("Rule evolution cycle completed")
    {:noreply, evolved_state}
  end

  @impl GenServer
  def handle_call({:induce_rules, feature_vector, page_type}, _from, state) do
    try do
      rules = generate_rules_for_page(feature_vector, page_type, state)
      {:reply, {:ok, rules}, state}
    rescue
      e ->
        Logger.error("Rule induction failed: #{inspect(e)}")
        {:reply, {:error, :induction_failed}, state}
    end
  end

  @impl GenServer
  def handle_call({:apply_rules, html_content, rules}, _from, state) do
    try do
      result = execute_extraction_rules(html_content, rules, state)
      updated_state = update_rule_usage_stats(rules, state)
      {:reply, {:ok, result}, updated_state}
    rescue
      e ->
        Logger.error("Rule application failed: #{inspect(e)}")
        {:reply, {:error, :application_failed}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_site_profile, domain}, _from, state) do
    case Map.get(state.site_profiles, domain) do
      nil -> {:reply, {:error, :not_found}, state}
      profile -> {:reply, {:ok, profile}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        active_site_profiles: map_size(state.site_profiles),
        global_rules_count: Enum.count(state.global_rules),
        learning_buffer_size: Enum.count(state.learning_buffer),
        cache_size: :ets.info(state.pattern_cache, :size)
      })

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_info(:evolve_rules, state) do
    GenServer.cast(self(), :evolve_rules)
    schedule_rule_evolution(state.config.rule_evolution_interval)
    {:noreply, state}
  end

  ## Private Functions - Learning and Pattern Recognition

  @spec process_learning_example(String.t(), map(), map(), state()) :: state()
  defp process_learning_example(url, feature_vector, extraction_result, state) do
    domain = extract_domain(url)
    page_type = classify_page_type(feature_vector)

    # Add to learning buffer
    learning_example = %{
      url: url,
      domain: domain,
      page_type: page_type,
      feature_vector: feature_vector,
      extraction_result: extraction_result,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    updated_buffer =
      [learning_example | state.learning_buffer]
      |> Enum.take(state.config.pattern_learning_window)

    # Extract patterns from this example
    patterns = extract_patterns_from_example(learning_example)

    # Update or create site profile
    updated_profiles = update_site_profile(domain, page_type, patterns, state.site_profiles)

    # Update global rules if pattern is generalizable
    updated_global_rules =
      maybe_add_global_rule(patterns, page_type, state.global_rules, state.config)

    # Update statistics
    updated_stats = %{
      state.stats
      | extractions_learned: state.stats.extractions_learned + 1,
        avg_rule_confidence: update_avg_confidence(state.stats, extraction_result.confidence)
    }

    %{
      state
      | site_profiles: updated_profiles,
        global_rules: updated_global_rules,
        learning_buffer: updated_buffer,
        stats: updated_stats
    }
  end

  @spec extract_patterns_from_example(map()) :: [map()]
  defp extract_patterns_from_example(example) do
    feature_vector = example.feature_vector
    extraction_result = example.extraction_result

    patterns = []

    # Structural patterns
    structural_patterns = extract_structural_patterns(feature_vector, extraction_result)
    patterns = patterns ++ structural_patterns

    # Content patterns
    content_patterns = extract_content_patterns(feature_vector, extraction_result)
    patterns = patterns ++ content_patterns

    # Semantic patterns (if available)
    semantic_patterns = extract_semantic_patterns(feature_vector, extraction_result)
    patterns = patterns ++ semantic_patterns

    patterns
  end

  @spec extract_structural_patterns(map(), map()) :: [map()]
  defp extract_structural_patterns(feature_vector, extraction_result) do
    dom_features = feature_vector.features.dom_structural

    patterns = []

    # Element count patterns
    patterns =
      if dom_features.element_count > 100 and extraction_result.confidence > 0.8 do
        [
          %{
            type: :structural,
            pattern: :high_element_count,
            threshold: dom_features.element_count,
            confidence: extraction_result.confidence
          }
          | patterns
        ]
      else
        patterns
      end

    # Heading structure patterns
    patterns =
      if dom_features.heading_count > 3 do
        [
          %{
            type: :structural,
            pattern: :rich_heading_structure,
            heading_count: dom_features.heading_count,
            confidence: min(1.0, dom_features.heading_count / 6.0)
          }
          | patterns
        ]
      else
        patterns
      end

    # List structure patterns
    patterns =
      if dom_features.list_count > 2 do
        [
          %{
            type: :structural,
            pattern: :list_heavy_content,
            list_count: dom_features.list_count,
            confidence: min(1.0, dom_features.list_count / 5.0)
          }
          | patterns
        ]
      else
        patterns
      end

    # Form patterns (for interactive content)
    patterns =
      if dom_features.form_count > 0 do
        [
          %{
            type: :structural,
            pattern: :interactive_content,
            form_count: dom_features.form_count,
            confidence: 0.7
          }
          | patterns
        ]
      else
        patterns
      end

    # Image density patterns
    image_density = dom_features.image_count / max(1, dom_features.element_count) * 100

    if image_density > 5.0 do
      [
        %{
          type: :structural,
          pattern: :image_rich_content,
          image_density: image_density,
          confidence: min(1.0, image_density / 20.0)
        }
        | patterns
      ]
    else
      patterns
    end
  end

  @spec extract_content_patterns(map(), map()) :: [map()]
  defp extract_content_patterns(feature_vector, _extraction_result) do
    text_features = feature_vector.features.text_content

    patterns = []

    # Word count patterns
    patterns =
      if text_features.word_count > 500 do
        [
          %{
            type: :textual,
            pattern: :long_form_content,
            word_count: text_features.word_count,
            confidence: min(1.0, text_features.word_count / 2000.0)
          }
          | patterns
        ]
      else
        patterns
      end

    # Readability patterns
    patterns =
      if text_features.readability_score > 60.0 do
        [
          %{
            type: :textual,
            pattern: :high_readability,
            readability_score: text_features.readability_score,
            confidence: text_features.readability_score / 100.0
          }
          | patterns
        ]
      else
        patterns
      end

    # Language patterns
    patterns =
      if text_features.language_detected do
        [
          %{
            type: :semantic,
            pattern: :language_specific,
            language: text_features.language_detected,
            confidence: 0.8
          }
          | patterns
        ]
      else
        patterns
      end

    # Content category patterns
    categories_count = Enum.count(text_features.content_categories)

    if categories_count > 2 do
      [
        %{
          type: :semantic,
          pattern: :multi_category_content,
          categories: text_features.content_categories,
          confidence: min(1.0, categories_count / 5.0)
        }
        | patterns
      ]
    else
      patterns
    end
  end

  @spec extract_semantic_patterns(map(), map()) :: [map()]
  defp extract_semantic_patterns(feature_vector, _extraction_result) do
    # Semantic patterns based on URL structure and content organization
    url = feature_vector.url
    uri = URI.parse(url)

    patterns = []

    # URL path patterns
    patterns =
      if uri.path do
        path_segments = String.split(uri.path, "/", trim: true)
        segments_count = Enum.count(path_segments)

        if segments_count > 2 do
          [
            %{
              type: :semantic,
              pattern: :deep_url_structure,
              path_depth: segments_count,
              confidence: min(1.0, segments_count / 5.0)
            }
            | patterns
          ]
        else
          patterns
        end
      else
        patterns
      end

    # Domain authority patterns
    domain = uri.host

    if domain do
      authority_score = calculate_domain_authority(domain)

      if authority_score > 0.7 do
        [
          %{
            type: :semantic,
            pattern: :high_authority_domain,
            authority_score: authority_score,
            confidence: authority_score
          }
          | patterns
        ]
      else
        patterns
      end
    else
      patterns
    end
  end

  @spec update_site_profile(String.t(), atom(), [map()], map()) :: map()
  defp update_site_profile(domain, page_type, patterns, site_profiles) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    existing_profile =
      Map.get(site_profiles, domain, %{
        domain: domain,
        page_type_rules: %{},
        global_patterns: [],
        quality_metrics: %{},
        learning_history: [],
        profile_version: "1.0.0",
        last_updated: now
      })

    # Add patterns to page type rules
    updated_page_rules =
      Map.update(
        existing_profile.page_type_rules,
        page_type,
        patterns,
        fn existing_patterns ->
          merge_patterns(existing_patterns, patterns)
        end
      )

    # Update learning history
    history_entry = %{
      timestamp: now,
      page_type: page_type,
      patterns_learned: Enum.count(patterns)
    }

    updated_history =
      [history_entry | existing_profile.learning_history]
      # Keep last 100 learning events
      |> Enum.take(100)

    updated_profile = %{
      existing_profile
      | page_type_rules: updated_page_rules,
        learning_history: updated_history,
        last_updated: now
    }

    Map.put(site_profiles, domain, updated_profile)
  end

  @spec merge_patterns([map()], [map()]) :: [map()]
  defp merge_patterns(existing_patterns, new_patterns) do
    # Simple pattern merging - could be enhanced with similarity clustering
    all_patterns = existing_patterns ++ new_patterns

    # Group by pattern type and merge similar patterns
    all_patterns
    |> Enum.group_by(& &1.pattern)
    |> Enum.map(fn {_pattern_type, pattern_group} ->
      # Take the pattern with highest confidence
      Enum.max_by(pattern_group, & &1.confidence)
    end)
  end

  @spec maybe_add_global_rule([map()], atom(), [extraction_rule()], map()) :: [extraction_rule()]
  defp maybe_add_global_rule(patterns, page_type, global_rules, config) do
    # Check if patterns are generalizable across domains
    high_confidence_patterns =
      Enum.filter(patterns, fn pattern ->
        pattern.confidence >= config.generalization_threshold
      end)

    new_global_rules =
      Enum.map(high_confidence_patterns, fn pattern ->
        %{
          rule_id: generate_rule_id(),
          pattern_type: pattern.type,
          pattern_description: describe_pattern(pattern),
          selector_pattern: pattern,
          confidence: pattern.confidence,
          success_rate: 1.0,
          usage_count: 1,
          page_types: [page_type],
          # Global rule
          domain_pattern: nil,
          version: config.rule_version,
          created_at: DateTime.utc_now() |> DateTime.truncate(:second),
          last_used: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      end)

    (global_rules ++ new_global_rules)
    # Limit global rules
    |> Enum.take(100)
  end

  ## Private Functions - Rule Generation and Application

  @spec generate_rules_for_page(map(), atom(), state()) :: [extraction_rule()]
  defp generate_rules_for_page(feature_vector, page_type, state) do
    domain = extract_domain(feature_vector.url)

    # Get domain-specific rules
    domain_rules =
      case Map.get(state.site_profiles, domain) do
        nil ->
          []

        profile ->
          page_type_rules = Map.get(profile.page_type_rules, page_type, [])
          convert_patterns_to_rules(page_type_rules, domain)
      end

    # Add applicable global rules
    global_rules =
      state.global_rules
      |> Enum.filter(fn rule ->
        page_type in rule.page_types and rule.confidence >= state.config.min_confidence_threshold
      end)

    # Generate feature-based rules
    feature_rules = generate_feature_based_rules(feature_vector, page_type, state.config)

    # Combine all rules, sort by confidence and take top rules
    (domain_rules ++ global_rules ++ feature_rules)
    |> Enum.sort_by(& &1.confidence, :desc)
    # Limit rules per page
    |> Enum.take(10)
  end

  @spec convert_patterns_to_rules([map()], String.t()) :: [extraction_rule()]
  defp convert_patterns_to_rules(patterns, domain) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    Enum.map(patterns, fn pattern ->
      %{
        rule_id: generate_rule_id(),
        pattern_type: pattern.type,
        pattern_description: describe_pattern(pattern),
        selector_pattern: pattern,
        confidence: pattern.confidence,
        # Initial assumption
        success_rate: 0.9,
        usage_count: 0,
        # Will be updated
        page_types: [:other],
        domain_pattern: domain,
        version: "1.0.0",
        created_at: now,
        last_used: now
      }
    end)
  end

  @spec generate_feature_based_rules(map(), atom(), map()) :: [extraction_rule()]
  defp generate_feature_based_rules(feature_vector, page_type, config) do
    dom_features = feature_vector.features.dom_structural
    text_features = feature_vector.features.text_content

    rules = []

    # High element count rule
    rules =
      if dom_features.element_count > 200 do
        [
          create_feature_rule(
            :structural,
            "high_element_count_extraction",
            %{type: :element_count, threshold: dom_features.element_count},
            0.7,
            page_type,
            config
          )
          | rules
        ]
      else
        rules
      end

    # Rich heading structure rule
    rules =
      if dom_features.heading_count > 3 do
        [
          create_feature_rule(
            :structural,
            "heading_structure_extraction",
            %{type: :heading_count, count: dom_features.heading_count},
            0.8,
            page_type,
            config
          )
          | rules
        ]
      else
        rules
      end

    # Long-form content rule
    if text_features.word_count > 1000 do
      [
        create_feature_rule(
          :textual,
          "long_form_content_extraction",
          %{type: :word_count, threshold: text_features.word_count},
          0.75,
          page_type,
          config
        )
        | rules
      ]
    else
      rules
    end
  end

  @spec create_feature_rule(atom(), String.t(), map(), float(), atom(), map()) ::
          extraction_rule()
  defp create_feature_rule(
         pattern_type,
         description,
         selector_pattern,
         confidence,
         page_type,
         config
       ) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %{
      rule_id: generate_rule_id(),
      pattern_type: pattern_type,
      pattern_description: description,
      selector_pattern: selector_pattern,
      confidence: confidence,
      # Initial assumption
      success_rate: 0.8,
      usage_count: 0,
      page_types: [page_type],
      # Feature-based, not domain-specific
      domain_pattern: nil,
      version: config.rule_version,
      created_at: now,
      last_used: now
    }
  end

  @spec execute_extraction_rules(String.t(), [extraction_rule()], state()) :: extraction_result()
  defp execute_extraction_rules(html_content, rules, _state) do
    # Parse HTML for rule application
    case Floki.parse_document(html_content) do
      {:ok, document} ->
        # Apply each rule and collect results
        extractions =
          Enum.map(rules, fn rule ->
            apply_single_rule(document, rule)
          end)
          |> Enum.filter(&(&1 != nil))

        # Combine extraction results
        combined_content = combine_extraction_results(extractions)
        overall_confidence = calculate_overall_confidence(extractions, rules)
        rules_applied = Enum.map(rules, & &1.rule_id)

        %{
          content: combined_content,
          confidence: overall_confidence,
          rules_applied: rules_applied,
          extraction_metadata: %{
            rules_count: Enum.count(rules),
            successful_extractions: Enum.count(extractions),
            extraction_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          }
        }

      {:error, _reason} ->
        %{
          content: "",
          confidence: 0.0,
          rules_applied: [],
          extraction_metadata: %{error: "html_parse_failed"}
        }
    end
  end

  @spec apply_single_rule(Floki.html_tree(), extraction_rule()) :: map() | nil
  defp apply_single_rule(document, rule) do
    case rule.pattern_type do
      :structural ->
        apply_structural_rule(document, rule)

      :textual ->
        apply_textual_rule(document, rule)

      :semantic ->
        apply_semantic_rule(document, rule)

      :hybrid ->
        apply_hybrid_rule(document, rule)
    end
  end

  @spec apply_structural_rule(Floki.html_tree(), extraction_rule()) :: map() | nil
  defp apply_structural_rule(document, rule) do
    pattern = rule.selector_pattern

    case pattern.type do
      :element_count ->
        # Extract based on element count patterns
        content = document |> Floki.text() |> String.slice(0, 1000)
        %{content: content, confidence: rule.confidence, rule_id: rule.rule_id}

      :heading_count ->
        # Extract heading-based structure
        headings = document |> Floki.find("h1, h2, h3, h4, h5, h6") |> Floki.text()
        %{content: headings, confidence: rule.confidence, rule_id: rule.rule_id}

      _ ->
        nil
    end
  end

  @spec apply_textual_rule(Floki.html_tree(), extraction_rule()) :: map() | nil
  defp apply_textual_rule(document, rule) do
    pattern = rule.selector_pattern

    case pattern.type do
      :word_count ->
        # Extract main content based on word count
        main_content =
          document
          |> Floki.find("main, article, .content, #content")
          |> case do
            [] -> document |> Floki.find("body")
            content -> content
          end
          |> Floki.text()

        %{content: main_content, confidence: rule.confidence, rule_id: rule.rule_id}

      _ ->
        nil
    end
  end

  @spec apply_semantic_rule(Floki.html_tree(), extraction_rule()) :: map() | nil
  defp apply_semantic_rule(document, rule) do
    # Semantic extraction based on content understanding
    content = document |> Floki.text() |> String.slice(0, 2000)
    %{content: content, confidence: rule.confidence * 0.8, rule_id: rule.rule_id}
  end

  @spec apply_hybrid_rule(Floki.html_tree(), extraction_rule()) :: map() | nil
  defp apply_hybrid_rule(document, rule) do
    # Combination of structural and textual approaches
    content = document |> Floki.text() |> String.slice(0, 1500)
    %{content: content, confidence: rule.confidence * 0.9, rule_id: rule.rule_id}
  end

  @spec combine_extraction_results([map()]) :: String.t()
  defp combine_extraction_results([]), do: ""

  defp combine_extraction_results(extractions) do
    # Take the highest confidence extraction as primary
    primary = Enum.max_by(extractions, & &1.confidence)
    primary.content
  end

  @spec calculate_overall_confidence([map()], [extraction_rule()]) :: float()
  defp calculate_overall_confidence([], _rules), do: 0.0

  defp calculate_overall_confidence(extractions, rules) do
    if !Enum.empty?(extractions) do
      extractions_count = Enum.count(extractions)
      rules_count = Enum.count(rules)

      avg_extraction_confidence =
        extractions
        |> Enum.map(& &1.confidence)
        |> Enum.sum()
        |> Kernel./(extractions_count)

      # Boost confidence if multiple rules agreed
      agreement_boost = min(0.2, extractions_count / rules_count)

      min(1.0, avg_extraction_confidence + agreement_boost)
    else
      0.0
    end
  end

  @spec update_rule_usage_stats([extraction_rule()], state()) :: state()
  defp update_rule_usage_stats(rules, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Update global rules usage
    updated_global_rules =
      Enum.map(state.global_rules, fn global_rule ->
        if Enum.any?(rules, &(&1.rule_id == global_rule.rule_id)) do
          %{global_rule | usage_count: global_rule.usage_count + 1, last_used: now}
        else
          global_rule
        end
      end)

    %{state | global_rules: updated_global_rules}
  end

  ## Private Functions - Rule Evolution

  @spec evolve_rule_patterns(state()) :: state()
  defp evolve_rule_patterns(state) do
    # Analyze rule performance and evolve patterns
    evolved_global_rules = evolve_global_rules(state.global_rules)
    evolved_site_profiles = evolve_site_profiles(state.site_profiles)

    updated_stats = %{
      state.stats
      | pattern_evolution_cycles: state.stats.pattern_evolution_cycles + 1
    }

    %{
      state
      | global_rules: evolved_global_rules,
        site_profiles: evolved_site_profiles,
        stats: updated_stats
    }
  end

  @spec evolve_global_rules([extraction_rule()]) :: [extraction_rule()]
  defp evolve_global_rules(global_rules) do
    global_rules
    |> Enum.map(&evolve_single_rule/1)
    # Remove poorly performing rules
    |> Enum.filter(&(&1.success_rate > 0.5))
    |> Enum.sort_by(&(&1.confidence * &1.success_rate), :desc)
    # Limit global rules
    |> Enum.take(50)
  end

  @spec evolve_single_rule(extraction_rule()) :: extraction_rule()
  defp evolve_single_rule(rule) do
    # Calculate success rate based on usage
    success_rate =
      if rule.usage_count > 0 do
        # Simplified success rate calculation
        min(1.0, rule.confidence + rule.usage_count / 100.0)
      else
        # Decay unused rules
        rule.success_rate * 0.95
      end

    %{rule | success_rate: success_rate}
  end

  @spec evolve_site_profiles(map()) :: map()
  defp evolve_site_profiles(site_profiles) do
    # Evolve each site profile independently
    Enum.into(site_profiles, %{}, fn {domain, profile} ->
      evolved_profile = evolve_site_profile(profile)
      {domain, evolved_profile}
    end)
  end

  @spec evolve_site_profile(site_profile()) :: site_profile()
  defp evolve_site_profile(profile) do
    # Update quality metrics based on learning history
    quality_metrics = calculate_profile_quality_metrics(profile)

    %{
      profile
      | quality_metrics: quality_metrics,
        profile_version: increment_version(profile.profile_version)
    }
  end

  @spec calculate_profile_quality_metrics(site_profile()) :: map()
  defp calculate_profile_quality_metrics(profile) do
    recent_history = profile.learning_history |> Enum.take(20)

    if !Enum.empty?(recent_history) do
      recent_history_count = Enum.count(recent_history)
      learning_history_count = Enum.count(profile.learning_history)

      avg_patterns_learned =
        recent_history
        |> Enum.map(& &1.patterns_learned)
        |> Enum.sum()
        |> Kernel./(recent_history_count)

      %{
        learning_velocity: avg_patterns_learned,
        pattern_diversity: map_size(profile.page_type_rules),
        profile_maturity: min(1.0, learning_history_count / 50.0)
      }
    else
      %{learning_velocity: 0.0, pattern_diversity: 0.0, profile_maturity: 0.0}
    end
  end

  ## Utility Functions

  @spec extract_domain(String.t()) :: String.t()
  defp extract_domain(url) do
    url
    |> URI.parse()
    |> Map.get(:host, "unknown")
  end

  @spec classify_page_type(map()) :: atom()
  defp classify_page_type(feature_vector) do
    # Simple page type classification based on features
    # In production, this would use the PageClassifier
    dom_features = feature_vector.features.dom_structural

    cond do
      dom_features.form_count > 2 -> :search
      dom_features.image_count > 20 -> :category
      dom_features.heading_count > 5 -> :article
      dom_features.link_count > 50 -> :category
      true -> :other
    end
  end

  @spec calculate_domain_authority(String.t()) :: float()
  defp calculate_domain_authority(domain) do
    # Simplified domain authority calculation
    authority_domains = %{
      "wikipedia.org" => 0.95,
      "github.com" => 0.90,
      "stackoverflow.com" => 0.88,
      "medium.com" => 0.75
    }

    Map.get(authority_domains, domain, 0.5)
  end

  @spec generate_rule_id() :: String.t()
  defp generate_rule_id do
    timestamp = System.system_time(:millisecond)
    random = :rand.uniform(999_999)
    "rule_#{timestamp}_#{random}"
  end

  @spec describe_pattern(map()) :: String.t()
  defp describe_pattern(pattern) do
    case pattern.pattern do
      :high_element_count -> "High element count extraction pattern"
      :rich_heading_structure -> "Rich heading structure pattern"
      :list_heavy_content -> "List-heavy content pattern"
      :interactive_content -> "Interactive content pattern"
      :image_rich_content -> "Image-rich content pattern"
      :long_form_content -> "Long-form content pattern"
      :high_readability -> "High readability pattern"
      :language_specific -> "Language-specific pattern"
      :multi_category_content -> "Multi-category content pattern"
      :deep_url_structure -> "Deep URL structure pattern"
      :high_authority_domain -> "High authority domain pattern"
      _ -> "Generic extraction pattern"
    end
  end

  @spec update_avg_confidence(map(), float()) :: float()
  defp update_avg_confidence(stats, new_confidence) do
    count = stats.extractions_learned
    current_avg = stats.avg_rule_confidence

    if count > 0 do
      (current_avg * count + new_confidence) / (count + 1)
    else
      new_confidence
    end
  end

  @spec increment_version(String.t()) :: String.t()
  defp increment_version(version) do
    case String.split(version, ".") do
      [major, minor, patch] ->
        new_patch = (String.to_integer(patch) + 1) |> Integer.to_string()
        "#{major}.#{minor}.#{new_patch}"

      _ ->
        "1.0.1"
    end
  end

  @spec schedule_rule_evolution(pos_integer()) :: reference()
  defp schedule_rule_evolution(interval) do
    Process.send_after(self(), :evolve_rules, interval)
  end
end
