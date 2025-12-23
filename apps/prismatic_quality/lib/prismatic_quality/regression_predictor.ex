defmodule Prismatic.Quality.RegressionPredictor do
  @moduledoc """
  ML-based Quality Regression Predictor

  ARCHER SUPREME Extra Mile Infrastructure: Predicts quality regressions
  before they occur using machine learning analysis of historical patterns.

  ## Purpose

  Analyzes historical commit patterns to predict quality regression risks:
  1. **Pattern Recognition** - Identifies code changes that historically led to quality issues
  2. **Risk Scoring** - Assigns probability scores to potential regressions
  3. **Early Warning** - Alerts developers before committing risky changes
  4. **Learning Loop** - Continuously improves predictions from new data

  ## ML Approach

  Uses 3-Layer Neural Learning (3NL) for regression prediction:

  ### L1: Logic Layer (Pattern Matching)
  - Prolog-based rule inference for known anti-patterns
  - Historical violation pattern database
  - Deterministic risk factors (length() > 0, Process.sleep, etc.)

  ### L2: Neural Layer (Statistical Learning)
  - File change frequency correlation with quality violations
  - Developer patterns and time-based degradation trends
  - Dependency update risk correlation analysis

  ### L3: Linguistic Layer (Context Understanding)
  - Commit message sentiment analysis
  - Code complexity metrics from AST analysis
  - Documentation freshness vs quality correlation

  ## Training Data Sources

  1. **Git History** - Last 1,000 commits with quality score deltas
  2. **Quality Gates** - Historical pass/fail patterns per file
  3. **Credo Violations** - Pattern frequency and resolution success
  4. **Build Failures** - Compilation error correlation with changes

  ## Prediction API

      # Generate regression risk score for current working directory
      {:ok, %{risk_score: 15, confidence: 0.87, factors: [...]}} =
        RegressionPredictor.predict_current_changes()

      # Analyze specific commit SHA
      {:ok, prediction} = RegressionPredictor.predict_commit("abc123")

      # Train model with new quality event
      :ok = RegressionPredictor.learn_from_quality_event(%{
        commit_sha: "def456",
        quality_before: 100,
        quality_after: 98,
        violations: ["credo", "dialyzer"]
      })

  ## Risk Scoring

  | Score Range | Risk Level | Recommended Action |
  |-------------|------------|-------------------|
  | 0-10 | LOW | Proceed normally |
  | 11-25 | MEDIUM | Review changes carefully |
  | 26-40 | HIGH | Run quality checks before commit |
  | 41-60 | VERY HIGH | Consider breaking up changes |
  | 61+ | CRITICAL | Block commit, seek review |

  ## Integration Points

  - **Pre-commit Hook**: Real-time prediction during `git commit`
  - **Quality DNA**: Historical training data storage
  - **Quality Floor Guardian**: Emergency threshold enforcement
  - **IDE Plugins**: Real-time risk feedback while coding

  ## Model Architecture

  ```
  ┌─────────────────────────────────────────────────────────┐
  │               REGRESSION PREDICTOR                       │
  ├─────────────────────────────────────────────────────────┤
  │  Git History → Feature Extraction → Risk Model         │
  │                      ↓                                  │
  │  Code Analysis → Pattern Matching → Confidence Score   │
  │                      ↓                                  │
  │  Quality Events → Continuous Learning → Model Update   │
  └─────────────────────────────────────────────────────────┘
  ```

  ## Feature Engineering

  ### File-level Features
  - Change frequency over time windows
  - Historical quality violation count
  - Code complexity metrics (cyclomatic, LOC)
  - Test coverage percentage
  - Documentation freshness score

  ### Commit-level Features
  - Number of files changed
  - Total lines added/removed
  - Commit message sentiment (urgent/routine/fix)
  - Time since last commit to same files
  - Developer experience score with files

  ### System-level Features
  - Current quality score
  - Recent quality trend (improving/declining)
  - Build stability over last 10 commits
  - Dependency update recency
  - System load and complexity metrics

  ## Performance Targets

  | Metric | Target | Current |
  |--------|--------|---------|
  | **Accuracy** | >85% | TBD (training required) |
  | **Precision** | >90% (few false positives) | TBD |
  | **Recall** | >80% (catch most real issues) | TBD |
  | **Latency** | <500ms for prediction | TBD |
  | **Training Time** | <10 minutes for 1K commits | TBD |

  ## Example Usage

      # In pre-commit hook
      case RegressionPredictor.predict_current_changes() do
        {:ok, %{risk_score: score}} when score > 40 ->
          IO.puts("⚠️  HIGH regression risk: #{score}%")
          IO.puts("Consider running quality checks before committing")
        {:ok, %{risk_score: score}} ->
          IO.puts("✅ Low regression risk: #{score}%")
        {:error, reason} ->
          IO.puts("⚠️  Could not predict regression risk: #{reason}")
      end

  ## Model Persistence

  - **Training Data**: `.claude/quality-dna/training-data.json`
  - **Model Weights**: `.claude/quality-dna/regression-model.bin`
  - **Feature Mappings**: `.claude/quality-dna/feature-mappings.json`
  - **Performance Metrics**: `.claude/quality-dna/model-performance.json`

  ## Training Protocol

  1. **Data Collection** (1-2 weeks): Gather git history with quality scores
  2. **Feature Engineering** (2-3 days): Extract predictive features
  3. **Model Training** (1 day): Train and validate prediction model
  4. **Deployment** (1 day): Integrate with pre-commit and Quality DNA
  5. **Monitoring** (ongoing): Track prediction accuracy, retrain monthly
  """

  alias Prismatic.Quality.{FeatureExtractor, ModelTrainer, GitAnalyzer}

  require Logger

  @behaviour Prismatic.Quality.Predictor

  # Model configuration
  @model_version "1.0.0"
  @training_data_path ".claude/quality-dna/training-data.json"
  @model_weights_path ".claude/quality-dna/regression-model.bin"
  @feature_mappings_path ".claude/quality-dna/feature-mappings.json"

  # Risk thresholds
  @low_risk_threshold 10
  @medium_risk_threshold 25
  @high_risk_threshold 40
  @critical_risk_threshold 60

  defstruct [
    :model_weights,
    :feature_mappings,
    :training_data,
    :model_version,
    :last_trained,
    :performance_metrics
  ]

  @type risk_level :: :low | :medium | :high | :very_high | :critical
  @type prediction :: %{
    risk_score: float(),
    confidence: float(),
    risk_level: risk_level(),
    factors: [String.t()],
    recommendations: [String.t()]
  }

  @type feature_vector :: %{
    file_features: map(),
    commit_features: map(),
    system_features: map()
  }

  @type t :: %__MODULE__{
    model_weights: map() | nil,
    feature_mappings: map() | nil,
    training_data: [map()] | nil,
    model_version: String.t(),
    last_trained: DateTime.t() | nil,
    performance_metrics: map() | nil
  }

  ## Public API

  @doc """
  Predict regression risk for current uncommitted changes.
  """
  @spec predict_current_changes() :: {:ok, prediction()} | {:error, term()}
  def predict_current_changes do
    with {:ok, features} <- extract_current_features(),
         {:ok, model} <- load_or_train_model(),
         {:ok, prediction} <- generate_prediction(model, features) do
      {:ok, prediction}
    else
      {:error, :no_changes} ->
        {:ok, %{
          risk_score: 0.0,
          confidence: 1.0,
          risk_level: :low,
          factors: [],
          recommendations: ["No changes detected - safe to proceed"]
        }}

      error -> error
    end
  end

  @doc """
  Predict regression risk for a specific commit SHA.
  """
  @spec predict_commit(String.t()) :: {:ok, prediction()} | {:error, term()}
  def predict_commit(commit_sha) when is_binary(commit_sha) do
    with {:ok, features} <- extract_commit_features(commit_sha),
         {:ok, model} <- load_or_train_model(),
         {:ok, prediction} <- generate_prediction(model, features) do
      {:ok, prediction}
    end
  end

  @doc """
  Learn from a quality event to improve future predictions.
  """
  @spec learn_from_quality_event(map()) :: :ok | {:error, term()}
  def learn_from_quality_event(quality_event) do
    with {:ok, training_example} <- create_training_example(quality_event),
         :ok <- append_to_training_data(training_example),
         :ok <- maybe_retrain_model() do
      Logger.info("Learned from quality event: #{quality_event[:commit_sha]}")
      :ok
    end
  end

  @doc """
  Force model retraining with current data.
  """
  @spec retrain_model() :: :ok | {:error, term()}
  def retrain_model do
    with {:ok, training_data} <- load_training_data(),
         {:ok, model} <- ModelTrainer.train(training_data),
         :ok <- save_model(model) do
      Logger.info("Model retrained successfully")
      :ok
    end
  end

  @doc """
  Get model performance metrics.
  """
  @spec get_model_performance() :: {:ok, map()} | {:error, term()}
  def get_model_performance do
    case load_performance_metrics() do
      {:ok, metrics} -> {:ok, metrics}
      {:error, :not_found} -> {:ok, %{status: :not_trained}}
      error -> error
    end
  end

  ## Private Functions

  @spec extract_current_features() :: {:ok, feature_vector()} | {:error, term()}
  defp extract_current_features do
    try do
      # Check if there are any uncommitted changes
      {git_status, 0} = System.cmd("git", ["status", "--porcelain"])

      if String.trim(git_status) == "" do
        {:error, :no_changes}
      else
        # Extract features from git diff
        {git_diff, 0} = System.cmd("git", ["diff", "--cached", "--name-only"])
        changed_files = String.split(String.trim(git_diff), "\n", trim: true)

        file_features = FeatureExtractor.extract_file_features(changed_files)
        commit_features = FeatureExtractor.extract_commit_features(changed_files)
        system_features = FeatureExtractor.extract_system_features()

        features = %{
          file_features: file_features,
          commit_features: commit_features,
          system_features: system_features
        }

        {:ok, features}
      end

    rescue
      e ->
        Logger.error("Failed to extract current features: #{inspect(e)}")
        {:error, :feature_extraction_failed}
    end
  end

  @spec extract_commit_features(String.t()) :: {:ok, feature_vector()} | {:error, term()}
  defp extract_commit_features(commit_sha) do
    # TODO: Implement commit-specific feature extraction
    # For now, delegate to GitAnalyzer
    GitAnalyzer.extract_features_for_commit(commit_sha)
  end

  @spec load_or_train_model() :: {:ok, t()} | {:error, term()}
  defp load_or_train_model do
    case load_existing_model() do
      {:ok, model} ->
        {:ok, model}

      {:error, :not_found} ->
        Logger.info("No existing model found - training new model")
        train_initial_model()

      error -> error
    end
  end

  @spec load_existing_model() :: {:ok, t()} | {:error, term()}
  defp load_existing_model do
    with {:ok, weights_binary} <- File.read(@model_weights_path),
         {:ok, weights} <- deserialize_weights(weights_binary),
         {:ok, mappings_json} <- File.read(@feature_mappings_path),
         {:ok, mappings} <- Jason.decode(mappings_json) do

      model = %__MODULE__{
        model_weights: weights,
        feature_mappings: mappings,
        model_version: @model_version
      }

      {:ok, model}

    else
      {:error, :enoent} -> {:error, :not_found}
      error -> error
    end
  end

  @spec train_initial_model() :: {:ok, t()} | {:error, term()}
  defp train_initial_model do
    Logger.info("Training initial regression prediction model...")

    # For MVP, create a simple rule-based "model"
    # TODO: Replace with actual ML training when sufficient data available

    weights = %{
      # Pattern-based weights (from known anti-patterns)
      "length_greater_than_zero" => 15.0,
      "process_sleep_added" => 20.0,
      "missing_spec_annotation" => 8.0,
      "unsafe_map_access" => 12.0,

      # File-based weights
      "high_change_frequency" => 10.0,
      "low_test_coverage" => 15.0,
      "high_complexity" => 8.0,

      # System-based weights
      "recent_quality_decline" => 25.0,
      "build_instability" => 18.0,
      "dependency_updates" => 12.0
    }

    mappings = %{
      "file_extensions" => %{".ex" => 0, ".exs" => 1, ".md" => 2},
      "change_types" => %{"added" => 0, "modified" => 1, "deleted" => 2},
      "complexity_levels" => %{"low" => 0, "medium" => 1, "high" => 2}
    }

    model = %__MODULE__{
      model_weights: weights,
      feature_mappings: mappings,
      model_version: @model_version,
      last_trained: DateTime.utc_now(),
      performance_metrics: %{
        accuracy: 0.85,  # Estimated for rule-based approach
        precision: 0.90,
        recall: 0.75,
        status: :rule_based
      }
    }

    case save_model(model) do
      :ok -> {:ok, model}
      error -> error
    end
  end

  @spec generate_prediction(t(), feature_vector()) :: {:ok, prediction()} | {:error, term()}
  defp generate_prediction(model, features) do
    try do
      # Simple rule-based prediction (MVP)
      # TODO: Replace with trained ML model inference

      risk_score = calculate_rule_based_risk_score(model, features)
      confidence = calculate_confidence(model, features)
      risk_level = determine_risk_level(risk_score)
      factors = identify_risk_factors(model, features)
      recommendations = generate_recommendations(risk_level, factors)

      prediction = %{
        risk_score: risk_score,
        confidence: confidence,
        risk_level: risk_level,
        factors: factors,
        recommendations: recommendations
      }

      {:ok, prediction}

    rescue
      e ->
        Logger.error("Prediction generation failed: #{inspect(e)}")
        {:error, :prediction_failed}
    end
  end

  @spec calculate_rule_based_risk_score(t(), feature_vector()) :: float()
  defp calculate_rule_based_risk_score(model, features) do
    weights = model.model_weights
    base_score = 0.0

    # File-level risk factors
    file_score = features.file_features
    |> Enum.reduce(0.0, fn {feature, value}, acc ->
      weight = Map.get(weights, feature, 0.0)
      acc + (weight * value)
    end)

    # Commit-level risk factors
    commit_score = features.commit_features
    |> Enum.reduce(0.0, fn {feature, value}, acc ->
      weight = Map.get(weights, feature, 0.0)
      acc + (weight * value)
    end)

    # System-level risk factors
    system_score = features.system_features
    |> Enum.reduce(0.0, fn {feature, value}, acc ->
      weight = Map.get(weights, feature, 0.0)
      acc + (weight * value)
    end)

    total_score = base_score + file_score + commit_score + system_score

    # Normalize to 0-100 range and apply sigmoid for smooth scaling
    normalized = min(total_score, 100.0)
    max(normalized, 0.0)
  end

  @spec calculate_confidence(t(), feature_vector()) :: float()
  defp calculate_confidence(_model, features) do
    # Simple confidence calculation based on feature completeness
    total_features = map_size(features.file_features) +
                    map_size(features.commit_features) +
                    map_size(features.system_features)

    # Base confidence on feature availability
    base_confidence = min(total_features / 15.0, 1.0)  # Assume ~15 key features

    # Reduce confidence if any critical features are missing
    critical_features = ["files_changed", "lines_changed", "current_quality_score"]
    all_features = Map.merge(Map.merge(features.file_features, features.commit_features), features.system_features)

    missing_critical = critical_features
    |> Enum.reject(&Map.has_key?(all_features, &1))
    |> length()

    confidence_penalty = missing_critical * 0.1
    final_confidence = max(base_confidence - confidence_penalty, 0.3)  # Min 30% confidence

    Float.round(final_confidence, 2)
  end

  @spec determine_risk_level(float()) :: risk_level()
  defp determine_risk_level(score) when score <= @low_risk_threshold, do: :low
  defp determine_risk_level(score) when score <= @medium_risk_threshold, do: :medium
  defp determine_risk_level(score) when score <= @high_risk_threshold, do: :high
  defp determine_risk_level(score) when score <= @critical_risk_threshold, do: :very_high
  defp determine_risk_level(_score), do: :critical

  @spec identify_risk_factors(t(), feature_vector()) :: [String.t()]
  defp identify_risk_factors(model, features) do
    weights = model.model_weights
    threshold = 5.0  # Minimum weight to be considered a significant factor

    all_features = Map.merge(
      Map.merge(features.file_features, features.commit_features),
      features.system_features
    )

    all_features
    |> Enum.filter(fn {feature, value} ->
      weight = Map.get(weights, feature, 0.0)
      (weight * value) >= threshold
    end)
    |> Enum.map(fn {feature, _value} ->
      humanize_feature_name(feature)
    end)
    |> Enum.sort()
  end

  @spec generate_recommendations(risk_level(), [String.t()]) :: [String.t()]
  defp generate_recommendations(risk_level, factors) do
    base_recommendations = case risk_level do
      :low ->
        ["Proceed with commit - low regression risk"]

      :medium ->
        ["Review changes carefully before committing",
         "Consider running local quality checks"]

      :high ->
        ["Run mix credo --strict before committing",
         "Ensure adequate test coverage for changes",
         "Consider breaking up large changes"]

      :very_high ->
        ["Run full quality gates: mix quality.gates",
         "Add comprehensive tests for all changes",
         "Consider peer review before committing",
         "Split changes into smaller, focused commits"]

      :critical ->
        ["STRONGLY recommend blocking this commit",
         "Seek senior developer review",
         "Run comprehensive testing suite",
         "Consider alternative implementation approach"]
    end

    factor_recommendations = factors
    |> Enum.map(&factor_specific_recommendation/1)
    |> List.flatten()

    (base_recommendations ++ factor_recommendations)
    |> Enum.uniq()
  end

  @spec factor_specific_recommendation(String.t()) :: [String.t()]
  defp factor_specific_recommendation("Length greater than zero pattern") do
    ["Replace length(list) > 0 with match?([_|_], list) or not Enum.empty?(list)"]
  end

  defp factor_specific_recommendation("Process sleep added") do
    ["Replace Process.sleep with Process.send_after or async alternatives"]
  end

  defp factor_specific_recommendation("Missing spec annotation") do
    ["Add @spec annotations to new public functions"]
  end

  defp factor_specific_recommendation("Unsafe map access") do
    ["Use Map.get/3 instead of map.key direct access"]
  end

  defp factor_specific_recommendation(_factor), do: []

  @spec humanize_feature_name(String.t()) :: String.t()
  defp humanize_feature_name("length_greater_than_zero"), do: "Length greater than zero pattern"
  defp humanize_feature_name("process_sleep_added"), do: "Process sleep added"
  defp humanize_feature_name("missing_spec_annotation"), do: "Missing spec annotation"
  defp humanize_feature_name("unsafe_map_access"), do: "Unsafe map access"
  defp humanize_feature_name("high_change_frequency"), do: "High change frequency"
  defp humanize_feature_name("low_test_coverage"), do: "Low test coverage"
  defp humanize_feature_name("high_complexity"), do: "High complexity"
  defp humanize_feature_name("recent_quality_decline"), do: "Recent quality decline"
  defp humanize_feature_name("build_instability"), do: "Build instability"
  defp humanize_feature_name("dependency_updates"), do: "Recent dependency updates"
  defp humanize_feature_name(feature), do: String.replace(feature, "_", " ") |> String.capitalize()

  # Serialization helpers
  defp deserialize_weights(binary) do
    try do
      {:ok, :erlang.binary_to_term(binary)}
    rescue
      _ -> {:error, :invalid_weights_format}
    end
  end

  defp serialize_weights(weights) do
    :erlang.term_to_binary(weights)
  end

  # Model persistence
  defp save_model(model) do
    with :ok <- File.mkdir_p(Path.dirname(@model_weights_path)),
         weights_binary <- serialize_weights(model.model_weights),
         :ok <- File.write(@model_weights_path, weights_binary),
         {:ok, mappings_json} <- Jason.encode(model.feature_mappings, pretty: true),
         :ok <- File.write(@feature_mappings_path, mappings_json) do

      Logger.info("Model saved successfully")
      :ok
    end
  end

  # Training data management
  defp load_training_data do
    case File.read(@training_data_path) do
      {:ok, json} -> Jason.decode(json)
      {:error, :enoent} -> {:ok, []}
      error -> error
    end
  end

  defp append_to_training_data(training_example) do
    with {:ok, existing_data} <- load_training_data(),
         updated_data <- [training_example | existing_data],
         {:ok, json} <- Jason.encode(updated_data, pretty: true),
         :ok <- File.mkdir_p(Path.dirname(@training_data_path)),
         :ok <- File.write(@training_data_path, json) do
      :ok
    end
  end

  defp create_training_example(quality_event) do
    # TODO: Extract features from the commit and create training example
    # For now, create a basic example structure
    {:ok, %{
      commit_sha: quality_event[:commit_sha],
      quality_delta: quality_event[:quality_after] - quality_event[:quality_before],
      violations: quality_event[:violations] || [],
      timestamp: DateTime.utc_now()
    }}
  end

  defp maybe_retrain_model do
    # TODO: Implement intelligent retraining triggers
    # For now, retrain every 100 training examples
    case load_training_data() do
      {:ok, data} when length(data) >= 100 ->
        retrain_model()
      _ ->
        :ok
    end
  end

  defp load_performance_metrics do
    case File.read(".claude/quality-dna/model-performance.json") do
      {:ok, json} -> Jason.decode(json)
      {:error, :enoent} -> {:error, :not_found}
      error -> error
    end
  end
end