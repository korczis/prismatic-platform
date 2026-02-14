defmodule AppAiDrift.Governance.IntentClassifier do
  @moduledoc """
  Change Intent Classification System for AI Drift Governance.

  Classifies detected drift events by their governance intent, enabling
  appropriate notification routing and regulatory compliance reporting.

  ## Classification Categories

  - **Routine Maintenance**: Regular model updates, retraining, tuning
  - **Performance Optimization**: Accuracy improvements, speed enhancements
  - **Policy Change**: Business rule updates, threshold adjustments
  - **Emergency Response**: Critical fixes, security patches
  - **Regulatory Compliance**: Compliance-driven changes
  - **Data Distribution Shift**: Natural drift from changing data patterns
  - **Unknown/Unclassified**: Requires human review

  ## Governance Intent

  This module supports HRAiME compliance by:
  - Providing transparent classification of AI system changes
  - Enabling appropriate stakeholder notification
  - Creating audit trails for regulatory review
  - Maintaining non-interventionist monitoring stance
  """

  use GenServer
  require Logger

  @type intent_category ::
          :routine_maintenance
          | :performance_optimization
          | :policy_change
          | :emergency_response
          | :regulatory_compliance
          | :data_distribution_shift
          | :experimental_update
          | :unclassified

  @type classification_result :: %{
          category: intent_category(),
          confidence: float(),
          sub_category: String.t() | nil,
          evidence: list(map()),
          governance_tags: list(String.t()),
          notification_priority: :low | :medium | :high | :critical,
          requires_review: boolean()
        }

  @type state :: %{
          rules: list(classification_rule()),
          patterns: map(),
          classification_history: list(map()),
          confidence_threshold: float()
        }

  @type classification_rule :: %{
          id: String.t(),
          name: String.t(),
          conditions: list(map()),
          category: intent_category(),
          confidence_boost: float(),
          tags: list(String.t())
        }

  # Client API

  @doc """
  Starts the Intent Classifier GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Classifies a drift event by its intent.

  ## Examples

      iex> classify_intent(drift_event, system_context)
      {:ok, %{
        category: :performance_optimization,
        confidence: 0.85,
        notification_priority: :medium
      }}
  """
  @spec classify_intent(map(), map()) :: {:ok, classification_result()} | {:error, term()}
  def classify_intent(drift_event, system_context) do
    GenServer.call(__MODULE__, {:classify_intent, drift_event, system_context})
  end

  @doc """
  Adds or updates a classification rule.
  """
  @spec add_rule(classification_rule()) :: :ok
  def add_rule(rule) do
    GenServer.cast(__MODULE__, {:add_rule, rule})
  end

  @doc """
  Retrieves classification statistics.
  """
  @spec get_statistics(String.t() | nil) :: {:ok, map()}
  def get_statistics(system_id \\ nil) do
    GenServer.call(__MODULE__, {:get_statistics, system_id})
  end

  @doc """
  Generates governance classification report.
  """
  @spec generate_classification_report(DateTime.t(), DateTime.t()) :: {:ok, map()}
  def generate_classification_report(from_date, to_date) do
    GenServer.call(__MODULE__, {:generate_classification_report, from_date, to_date})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      rules: load_default_rules(),
      patterns: load_intent_patterns(),
      classification_history: [],
      confidence_threshold: 0.7
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:classify_intent, drift_event, system_context}, _from, state) do
    # Extract features from drift event
    features = extract_classification_features(drift_event, system_context)

    # Apply rule-based classification
    rule_results = apply_classification_rules(features, state.rules)

    # Apply pattern matching
    pattern_results = match_intent_patterns(features, state.patterns)

    # Combine results with weighted voting
    combined_result = combine_classification_results(rule_results, pattern_results)

    # Determine final classification
    classification = finalize_classification(combined_result, state.confidence_threshold)

    # Add to history
    history_entry = %{
      timestamp: DateTime.utc_now(),
      drift_event_id: Map.get(drift_event, :id),
      system_id: Map.get(system_context, :system_id),
      classification: classification,
      features: features
    }

    new_state = %{
      state
      | classification_history: [history_entry | Enum.take(state.classification_history, 999)]
    }

    Logger.info(
      "[IntentClassifier] Classified drift as #{classification.category} with confidence #{classification.confidence}"
    )

    {:reply, {:ok, classification}, new_state}
  end

  @impl true
  def handle_call({:get_statistics, system_id}, _from, state) do
    relevant_history =
      if system_id do
        Enum.filter(state.classification_history, &(&1.system_id == system_id))
      else
        state.classification_history
      end

    stats = calculate_classification_statistics(relevant_history)

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call({:generate_classification_report, from_date, to_date}, _from, state) do
    relevant_history =
      state.classification_history
      |> Enum.filter(fn entry ->
        DateTime.compare(entry.timestamp, from_date) != :lt &&
          DateTime.compare(entry.timestamp, to_date) != :gt
      end)

    report = %{
      period: %{from: from_date, to: to_date},
      total_classifications: length(relevant_history),
      category_breakdown: group_by_category(relevant_history),
      confidence_distribution: calculate_confidence_distribution(relevant_history),
      high_priority_events: filter_high_priority(relevant_history),
      governance_insights: generate_governance_insights(relevant_history),
      generated_at: DateTime.utc_now()
    }

    {:reply, {:ok, report}, state}
  end

  @impl true
  def handle_cast({:add_rule, rule}, state) do
    new_rules = [rule | state.rules]
    {:noreply, %{state | rules: new_rules}}
  end

  # Private Functions

  defp extract_classification_features(drift_event, system_context) do
    # Handle nil drift_event gracefully
    event = drift_event || %{}

    %{
      # Drift characteristics
      drift_magnitude: Map.get(event, :magnitude, 0.0),
      drift_type: Map.get(event, :drift_type),
      confidence_delta: Map.get(event, :confidence_delta, 0.0),
      temporal_pattern: Map.get(event, :temporal_pattern),

      # System context
      system_version: Map.get(system_context, :version),
      last_update_days: calculate_days_since_update(system_context),
      deployment_stage: Map.get(system_context, :deployment_stage, :production),
      recent_changes: Map.get(system_context, :recent_changes, []),

      # Timing context
      time_of_day: extract_time_category(Map.get(event, :timestamp)),
      day_of_week: Date.day_of_week(Map.get(event, :timestamp, DateTime.utc_now())),
      is_business_hours: is_business_hours?(Map.get(event, :timestamp)),

      # Metadata
      has_deployment_marker: has_deployment_marker?(event),
      has_maintenance_window: in_maintenance_window?(Map.get(event, :timestamp)),
      error_rate_change: Map.get(event, :error_rate_change, 0.0)
    }
  end

  defp apply_classification_rules(features, rules) do
    rules
    |> Enum.map(fn rule ->
      if evaluate_rule_conditions(rule.conditions, features) do
        %{
          category: rule.category,
          confidence: rule.confidence_boost,
          tags: rule.tags,
          rule_id: rule.id
        }
      else
        nil
      end
    end)
    |> Enum.filter(& &1)
  end

  defp evaluate_rule_conditions(conditions, features) do
    Enum.all?(conditions, fn condition ->
      evaluate_single_condition(condition, features)
    end)
  end

  defp evaluate_single_condition(%{field: field, operator: op, value: value}, features) do
    feature_value = Map.get(features, field)

    case op do
      :eq -> feature_value == value
      :neq -> feature_value != value
      :gt -> feature_value > value
      :gte -> feature_value >= value
      :lt -> feature_value < value
      :lte -> feature_value <= value
      :in -> feature_value in value
      :contains -> String.contains?(to_string(feature_value), value)
      _ -> false
    end
  end

  defp match_intent_patterns(features, patterns) do
    patterns
    |> Enum.map(fn {pattern_name, pattern_def} ->
      score = calculate_pattern_score(features, pattern_def)

      if score > 0.5 do
        %{
          category: pattern_def.category,
          confidence: score,
          pattern: pattern_name
        }
      else
        nil
      end
    end)
    |> Enum.filter(& &1)
  end

  defp calculate_pattern_score(features, pattern_def) do
    pattern_def.weights
    |> Enum.map(fn {feature, weight} ->
      feature_match =
        calculate_feature_match(Map.get(features, feature), pattern_def.expected[feature])

      feature_match * weight
    end)
    |> Enum.sum()
    |> min(1.0)
  end

  defp calculate_feature_match(nil, _expected), do: 0.0
  defp calculate_feature_match(actual, expected) when actual == expected, do: 1.0

  defp calculate_feature_match(actual, expected) when is_number(actual) and is_number(expected) do
    1.0 - min(abs(actual - expected) / max(abs(expected), 1.0), 1.0)
  end

  defp calculate_feature_match(_actual, _expected), do: 0.0

  defp combine_classification_results(rule_results, pattern_results) do
    all_results = rule_results ++ pattern_results

    if Enum.empty?(all_results) do
      %{category: :unclassified, confidence: 0.0, evidence: []}
    else
      # Group by category and calculate weighted confidence
      all_results
      |> Enum.group_by(& &1.category)
      |> Enum.map(fn {category, results} ->
        total_confidence = Enum.sum(Enum.map(results, & &1.confidence))
        avg_confidence = total_confidence / length(results)

        %{
          category: category,
          confidence: avg_confidence,
          evidence: results
        }
      end)
      |> Enum.max_by(& &1.confidence)
    end
  end

  defp finalize_classification(combined_result, confidence_threshold) do
    category =
      if combined_result.confidence >= confidence_threshold do
        combined_result.category
      else
        :unclassified
      end

    %{
      category: category,
      confidence: combined_result.confidence,
      sub_category: determine_sub_category(category, combined_result.evidence),
      evidence: combined_result.evidence,
      governance_tags: collect_governance_tags(combined_result.evidence),
      notification_priority: determine_priority(category, combined_result.confidence),
      requires_review: requires_human_review?(category, combined_result.confidence)
    }
  end

  defp determine_sub_category(:routine_maintenance, evidence) do
    cond do
      Enum.any?(evidence, &(Map.get(&1, :tags) && "retraining" in Map.get(&1, :tags))) ->
        "model_retraining"

      Enum.any?(evidence, &(Map.get(&1, :tags) && "tuning" in Map.get(&1, :tags))) ->
        "hyperparameter_tuning"

      true ->
        "general_maintenance"
    end
  end

  defp determine_sub_category(_category, _evidence), do: nil

  defp collect_governance_tags(evidence) do
    evidence
    |> Enum.flat_map(&Map.get(&1, :tags, []))
    |> Enum.uniq()
  end

  defp determine_priority(:emergency_response, _), do: :critical
  defp determine_priority(:regulatory_compliance, _), do: :high
  defp determine_priority(:policy_change, _), do: :high
  defp determine_priority(:performance_optimization, conf) when conf > 0.8, do: :medium
  defp determine_priority(:data_distribution_shift, conf) when conf > 0.9, do: :medium
  defp determine_priority(:unclassified, _), do: :high
  defp determine_priority(_, _), do: :low

  defp requires_human_review?(:unclassified, _), do: true
  defp requires_human_review?(:emergency_response, _), do: true
  defp requires_human_review?(:regulatory_compliance, _), do: true
  defp requires_human_review?(_, confidence) when confidence < 0.5, do: true
  defp requires_human_review?(_, _), do: false

  defp load_default_rules do
    [
      %{
        id: "rule_maintenance_window",
        name: "Scheduled Maintenance Detection",
        conditions: [
          %{field: :has_maintenance_window, operator: :eq, value: true},
          %{field: :drift_magnitude, operator: :lt, value: 0.3}
        ],
        category: :routine_maintenance,
        confidence_boost: 0.9,
        tags: ["scheduled", "planned"]
      },
      %{
        id: "rule_emergency_drift",
        name: "Emergency Response Detection",
        conditions: [
          %{field: :drift_magnitude, operator: :gt, value: 0.8},
          %{field: :confidence_delta, operator: :lt, value: -0.3},
          %{field: :is_business_hours, operator: :eq, value: true}
        ],
        category: :emergency_response,
        confidence_boost: 0.95,
        tags: ["critical", "immediate"]
      },
      %{
        id: "rule_deployment_marker",
        name: "Deployment-Based Change",
        conditions: [
          %{field: :has_deployment_marker, operator: :eq, value: true}
        ],
        category: :performance_optimization,
        confidence_boost: 0.8,
        tags: ["deployment", "release"]
      },
      %{
        id: "rule_gradual_drift",
        name: "Natural Data Distribution Shift",
        conditions: [
          %{field: :temporal_pattern, operator: :eq, value: :gradual},
          %{field: :drift_magnitude, operator: :lte, value: 0.5},
          %{field: :last_update_days, operator: :gt, value: 30}
        ],
        category: :data_distribution_shift,
        confidence_boost: 0.85,
        tags: ["natural", "gradual"]
      }
    ]
  end

  defp load_intent_patterns do
    %{
      performance_optimization: %{
        category: :performance_optimization,
        weights: %{
          confidence_delta: 0.3,
          error_rate_change: 0.3,
          drift_magnitude: 0.2,
          deployment_stage: 0.2
        },
        expected: %{
          confidence_delta: 0.1,
          error_rate_change: -0.1,
          drift_magnitude: 0.2,
          deployment_stage: :staging
        }
      },
      policy_change: %{
        category: :policy_change,
        weights: %{
          drift_magnitude: 0.4,
          temporal_pattern: 0.3,
          is_business_hours: 0.3
        },
        expected: %{
          drift_magnitude: 0.4,
          temporal_pattern: :sudden,
          is_business_hours: true
        }
      }
    }
  end

  defp calculate_days_since_update(system_context) do
    if Map.get(system_context, :last_update) do
      DateTime.diff(DateTime.utc_now(), Map.get(system_context, :last_update), :day)
    else
      999
    end
  end

  defp extract_time_category(timestamp) do
    hour = timestamp.hour

    cond do
      hour >= 22 or hour < 6 -> :night
      hour >= 6 and hour < 12 -> :morning
      hour >= 12 and hour < 18 -> :afternoon
      true -> :evening
    end
  end

  defp is_business_hours?(timestamp) do
    hour = timestamp.hour
    day = Date.day_of_week(timestamp)

    # Monday-Friday, 9 AM - 6 PM
    day in [1, 2, 3, 4, 5] and hour >= 9 and hour < 18
  end

  defp has_deployment_marker?(drift_event) do
    markers = Map.get(Map.get(drift_event, :metadata, %{}), :deployment_markers, [])
    not Enum.empty?(markers)
  end

  defp in_maintenance_window?(timestamp) do
    # Check if timestamp falls within configured maintenance windows
    # For MVP, check if it's Sunday 2-6 AM
    Date.day_of_week(timestamp) == 7 and timestamp.hour >= 2 and timestamp.hour < 6
  end

  defp calculate_classification_statistics(history) do
    total = length(history)

    if total == 0 do
      %{total: 0, by_category: %{}, confidence_avg: 0.0}
    else
      by_category =
        history
        |> Enum.group_by(& &1.classification.category)
        |> Enum.map(fn {category, entries} ->
          {category, length(entries)}
        end)
        |> Map.new()

      confidence_avg =
        history
        |> Enum.map(& &1.classification.confidence)
        |> Enum.sum()
        |> Kernel./(total)

      %{
        total: total,
        by_category: by_category,
        confidence_avg: Float.round(confidence_avg, 3)
      }
    end
  end

  defp group_by_category(history) do
    history
    |> Enum.group_by(& &1.classification.category)
    |> Enum.map(fn {category, entries} ->
      {category,
       %{
         count: length(entries),
         percentage: Float.round(length(entries) / length(history) * 100, 1)
       }}
    end)
    |> Map.new()
  end

  defp calculate_confidence_distribution(history) do
    if Enum.empty?(history) do
      %{}
    else
      confidences = Enum.map(history, & &1.classification.confidence)

      %{
        min: Enum.min(confidences),
        max: Enum.max(confidences),
        mean: Float.round(Enum.sum(confidences) / length(confidences), 3),
        median: calculate_median(confidences)
      }
    end
  end

  defp calculate_median(list) when length(list) == 0, do: 0.0

  defp calculate_median(list) do
    sorted = Enum.sort(list)
    mid = div(length(sorted), 2)

    if rem(length(sorted), 2) == 0 do
      (Enum.at(sorted, mid - 1) + Enum.at(sorted, mid)) / 2
    else
      Enum.at(sorted, mid)
    end
  end

  defp filter_high_priority(history) do
    history
    |> Enum.filter(&(&1.classification.notification_priority in [:high, :critical]))
    |> Enum.map(fn entry ->
      %{
        timestamp: entry.timestamp,
        system_id: entry.system_id,
        category: entry.classification.category,
        confidence: entry.classification.confidence,
        priority: entry.classification.notification_priority
      }
    end)
  end

  defp generate_governance_insights(history) do
    %{
      requires_review_count: Enum.count(history, & &1.classification.requires_review),
      emergency_responses:
        Enum.count(history, &(&1.classification.category == :emergency_response)),
      compliance_related:
        Enum.count(history, &(&1.classification.category == :regulatory_compliance)),
      unclassified_percentage: calculate_unclassified_percentage(history)
    }
  end

  defp calculate_unclassified_percentage(history) do
    if Enum.empty?(history) do
      0.0
    else
      unclassified = Enum.count(history, &(&1.classification.category == :unclassified))
      Float.round(unclassified / length(history) * 100, 1)
    end
  end
end
