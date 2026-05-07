defmodule PrismaticCzechAutocrawler.L1Pattern.PatternEngine do
  @moduledoc """
  L1 Pattern Recognition Engine for Czech Registry Autocrawler.

  Implements low-level pattern detection and data extraction for Czech registries.
  Focuses on structural patterns, validation, and quality assessment.

  ## Features

  - Czech IČO/DIČ validation patterns
  - HTML structure pattern recognition with adaptive parsing
  - Data quality assessment and scoring
  - Czech language processing with diacritics support
  - Rate limit pattern detection and optimization

  ## Usage

      {:ok, pid} = PatternEngine.start_link()
      {:ok, result} = PatternEngine.analyze_entity(pid, entity_data)

  """

  use GenServer
  require Logger

  alias PrismaticCzechAutocrawler.L1Pattern.CzechValidators
  alias PrismaticCzechAutocrawler.L1Pattern.HTMLAnalyzer
  alias PrismaticCzechAutocrawler.L1Pattern.QualityAssessor
  alias PrismaticCzechAutocrawler.L1Pattern.LanguageProcessor

  @type pattern_result :: %{
          patterns_detected: [atom()],
          validation_score: float(),
          quality_score: float(),
          language_features: map(),
          html_structure: map() | nil,
          confidence: float()
        }

  @type entity_data :: %{
          ico: String.t() | nil,
          dic: String.t() | nil,
          name: String.t() | nil,
          html_content: String.t() | nil,
          source: atom(),
          raw_data: map()
        }

  @type state :: %{
          patterns_cache: map(),
          quality_thresholds: map(),
          language_config: map(),
          html_patterns: map(),
          stats: %{
            entities_analyzed: non_neg_integer(),
            patterns_detected: non_neg_integer(),
            validation_errors: non_neg_integer(),
            avg_quality_score: float()
          }
        }

  ## Public API

  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec analyze_entity(pid(), entity_data()) :: {:ok, pattern_result()} | {:error, term()}
  def analyze_entity(pid \\ __MODULE__, entity_data) do
    GenServer.call(pid, {:analyze_entity, entity_data}, 5_000)
  end

  @spec validate_ico(String.t()) :: {:ok, boolean()} | {:error, term()}
  def validate_ico(ico) do
    CzechValidators.validate_ico(ico)
  end

  @spec validate_dic(String.t()) :: {:ok, boolean()} | {:error, term()}
  def validate_dic(dic) do
    CzechValidators.validate_dic(dic)
  end

  @spec analyze_html_structure(String.t()) :: {:ok, map()} | {:error, term()}
  def analyze_html_structure(html_content) do
    HTMLAnalyzer.analyze_structure(html_content)
  end

  @spec assess_data_quality(map()) :: {:ok, float()} | {:error, term()}
  def assess_data_quality(data) do
    QualityAssessor.assess_quality(data)
  end

  @spec process_czech_text(String.t()) :: {:ok, map()} | {:error, term()}
  def process_czech_text(text) do
    LanguageProcessor.process_text(text)
  end

  @spec get_pattern_stats(pid()) :: map()
  def get_pattern_stats(pid \\ __MODULE__) do
    GenServer.call(pid, :get_stats, 5_000)
  end

  @spec reset_pattern_cache(pid()) :: :ok
  def reset_pattern_cache(pid \\ __MODULE__) do
    GenServer.cast(pid, :reset_cache)
  end

  ## GenServer Implementation

  @impl true
  @spec init(keyword()) :: {:ok, state()}
  def init(opts) do
    Logger.info("[PatternEngine] Initializing L1 Pattern Recognition Engine")

    initial_state = %{
      patterns_cache: %{},
      quality_thresholds: configure_quality_thresholds(opts),
      language_config: configure_language_processing(opts),
      html_patterns: configure_html_patterns(opts),
      stats: %{
        entities_analyzed: 0,
        patterns_detected: 0,
        validation_errors: 0,
        avg_quality_score: 0.0
      }
    }

    {:ok, initial_state}
  end

  @impl true
  def handle_call({:analyze_entity, entity_data}, _from, state) do
    Logger.debug(
      "[PatternEngine] Analyzing entity: #{inspect(entity_data.ico || entity_data.name)}"
    )

    try do
      result = perform_pattern_analysis(entity_data, state)
      updated_state = update_stats(state, result)

      {:reply, {:ok, result}, updated_state}
    rescue
      error ->
        Logger.error("[PatternEngine] Analysis failed: #{inspect(error)}")
        {:reply, {:error, {:analysis_failed, error}}, state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, state.stats, state}
  end

  @impl true
  def handle_cast(:reset_cache, state) do
    Logger.info("[PatternEngine] Resetting pattern cache")
    updated_state = %{state | patterns_cache: %{}}
    {:noreply, updated_state}
  end

  ## Private Functions

  @spec perform_pattern_analysis(entity_data(), state()) :: pattern_result()
  defp perform_pattern_analysis(entity_data, state) do
    # 1. IČO/DIČ Validation Patterns
    ico_validation = validate_entity_ico(entity_data.ico)
    dic_validation = validate_entity_dic(entity_data.dic)

    # 2. Name Pattern Analysis
    name_patterns = analyze_name_patterns(entity_data.name)

    # 3. HTML Structure Analysis
    html_analysis = analyze_entity_html(entity_data.html_content)

    # 4. Data Quality Assessment
    quality_score = assess_entity_quality(entity_data, state.quality_thresholds)

    # 5. Language Processing
    language_features = process_entity_language(entity_data, state.language_config)

    # 6. Calculate Overall Confidence
    confidence =
      calculate_confidence([
        ico_validation.confidence,
        dic_validation.confidence,
        quality_score,
        language_features.confidence
      ])

    # Compile Results
    %{
      patterns_detected:
        [
          ico_validation.pattern,
          dic_validation.pattern,
          name_patterns.pattern,
          html_analysis.pattern
        ]
        |> Enum.filter(& &1),
      validation_score: (ico_validation.score + dic_validation.score) / 2,
      quality_score: quality_score,
      language_features: language_features,
      html_structure: html_analysis.structure,
      confidence: confidence
    }
  end

  @spec validate_entity_ico(String.t() | nil) :: %{
          pattern: atom() | nil,
          score: float(),
          confidence: float()
        }
  defp validate_entity_ico(nil), do: %{pattern: nil, score: 0.0, confidence: 0.0}

  defp validate_entity_ico(ico) do
    case CzechValidators.validate_ico(ico) do
      {:ok, true} ->
        %{pattern: :valid_ico, score: 1.0, confidence: 1.0}

      {:ok, false} ->
        %{pattern: :invalid_ico, score: 0.0, confidence: 1.0}

      {:error, _} ->
        %{pattern: :ico_error, score: 0.0, confidence: 0.5}
    end
  end

  @spec validate_entity_dic(String.t() | nil) :: %{
          pattern: atom() | nil,
          score: float(),
          confidence: float()
        }
  defp validate_entity_dic(nil), do: %{pattern: nil, score: 0.0, confidence: 0.0}

  defp validate_entity_dic(dic) do
    case CzechValidators.validate_dic(dic) do
      {:ok, true} ->
        %{pattern: :valid_dic, score: 1.0, confidence: 1.0}

      {:ok, false} ->
        %{pattern: :invalid_dic, score: 0.0, confidence: 1.0}

      {:error, _} ->
        %{pattern: :dic_error, score: 0.0, confidence: 0.5}
    end
  end

  @spec analyze_name_patterns(String.t() | nil) :: %{pattern: atom() | nil, features: map()}
  defp analyze_name_patterns(nil), do: %{pattern: nil, features: %{}}

  defp analyze_name_patterns(name) do
    features = %{
      has_legal_form: contains_czech_legal_form?(name),
      has_diacritics: contains_diacritics?(name),
      length: String.length(name),
      word_count: length(String.split(name))
    }

    pattern =
      cond do
        features.has_legal_form -> :company_name_with_legal_form
        features.word_count > 1 -> :multi_word_name
        true -> :simple_name
      end

    %{pattern: pattern, features: features}
  end

  @spec analyze_entity_html(String.t() | nil) :: %{pattern: atom() | nil, structure: map() | nil}
  defp analyze_entity_html(nil), do: %{pattern: nil, structure: nil}

  defp analyze_entity_html(html_content) do
    case HTMLAnalyzer.analyze_structure(html_content) do
      {:ok, structure} ->
        pattern = determine_html_pattern(structure)
        %{pattern: pattern, structure: structure}

      {:error, _} ->
        %{pattern: :html_analysis_failed, structure: nil}
    end
  end

  @spec assess_entity_quality(entity_data(), map()) :: float()
  defp assess_entity_quality(entity_data, thresholds) do
    case QualityAssessor.assess_quality(entity_data, thresholds) do
      {:ok, score} -> score
      {:error, _} -> 0.0
    end
  end

  @spec process_entity_language(entity_data(), map()) :: map()
  defp process_entity_language(entity_data, language_config) do
    text =
      [entity_data.name, Map.get(entity_data.raw_data, :description)]
      |> Enum.filter(& &1)
      |> Enum.join(" ")

    case LanguageProcessor.process_text(text, language_config) do
      {:ok, features} -> Map.put(features, :confidence, 0.9)
      {:error, _} -> %{confidence: 0.1}
    end
  end

  @spec determine_html_pattern(map()) :: atom()
  defp determine_html_pattern(structure) do
    cond do
      Map.get(structure, :forms, 0) > 0 -> :interactive_html
      Map.get(structure, :tables, 0) > 2 -> :data_rich_html
      Map.get(structure, :paragraphs, 0) > 5 -> :content_rich_html
      true -> :simple_html
    end
  end

  @spec contains_czech_legal_form?(String.t()) :: boolean()
  defp contains_czech_legal_form?(name) do
    legal_forms = [
      "s.r.o.",
      "s. r. o.",
      "spol. s r.o.",
      "společnost s ručením omezeným",
      "a.s.",
      "a. s.",
      "akciová společnost",
      "v.o.s.",
      "v. o. s.",
      "veřejná obchodní společnost",
      "k.s.",
      "k. s.",
      "komanditní společnost",
      "družstvo",
      "o.p.s.",
      "obecně prospěšná společnost"
    ]

    name_lower = String.downcase(name)
    Enum.any?(legal_forms, &String.contains?(name_lower, &1))
  end

  @spec contains_diacritics?(String.t()) :: boolean()
  defp contains_diacritics?(text) do
    czech_chars = ~w[á č ď é ě í ň ó ř š ť ú ů ý ž]
    text_normalized = String.downcase(text)
    Enum.any?(czech_chars, &String.contains?(text_normalized, &1))
  end

  @spec calculate_confidence([float()]) :: float()
  defp calculate_confidence(scores) do
    valid_scores = Enum.filter(scores, &(&1 > 0))

    case valid_scores do
      [_ | _] -> Enum.sum(valid_scores) / length(valid_scores)
      [] -> 0.0
    end
  end

  @spec update_stats(state(), pattern_result()) :: state()
  defp update_stats(state, result) do
    current_stats = state.stats
    entity_count = current_stats.entities_analyzed + 1

    new_avg_quality =
      (current_stats.avg_quality_score * current_stats.entities_analyzed +
         result.quality_score) / entity_count

    updated_stats = %{
      entities_analyzed: entity_count,
      patterns_detected: current_stats.patterns_detected + length(result.patterns_detected),
      validation_errors: current_stats.validation_errors + count_validation_errors(result),
      avg_quality_score: new_avg_quality
    }

    %{state | stats: updated_stats}
  end

  @spec count_validation_errors(pattern_result()) :: non_neg_integer()
  defp count_validation_errors(result) do
    error_patterns = [:invalid_ico, :invalid_dic, :ico_error, :dic_error, :html_analysis_failed]
    Enum.count(result.patterns_detected, &(&1 in error_patterns))
  end

  @spec configure_quality_thresholds(keyword()) :: map()
  defp configure_quality_thresholds(opts) do
    Keyword.get(opts, :quality_thresholds, %{
      completeness_threshold: 0.8,
      accuracy_threshold: 0.9,
      freshness_threshold: 0.7,
      consistency_threshold: 0.85
    })
  end

  @spec configure_language_processing(keyword()) :: map()
  defp configure_language_processing(opts) do
    Keyword.get(opts, :language_config, %{
      normalize_diacritics: true,
      extract_entities: true,
      sentiment_analysis: false,
      language_detection: true
    })
  end

  @spec configure_html_patterns(keyword()) :: map()
  defp configure_html_patterns(opts) do
    Keyword.get(opts, :html_patterns, %{
      detect_forms: true,
      analyze_tables: true,
      extract_metadata: true,
      track_changes: true
    })
  end
end
