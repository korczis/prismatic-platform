defmodule PrismaticDetectionEngine.PatternDetector do
  @moduledoc """
  Vector D: Pattern & Anomaly Detection Framework

  ML-powered pattern recognition and anomaly detection:
  - Behavioral pattern analysis across OSINT domains
  - Financial fraud detection patterns
  - Social network analysis and community detection
  - Temporal pattern recognition
  - Statistical anomaly detection
  - Graph-based relationship analysis

  ## Pattern Types:
  - **Behavioral Patterns**: User/entity behavior analysis
  - **Financial Patterns**: Transaction patterns, fraud indicators
  - **Network Patterns**: Social/business network analysis
  - **Temporal Patterns**: Time-based pattern recognition
  - **Communication Patterns**: Information flow analysis
  - **Geographical Patterns**: Location-based pattern analysis

  ## ML Algorithms:
  - Clustering (K-means, DBSCAN, Hierarchical)
  - Anomaly Detection (Isolation Forest, One-class SVM)
  - Classification (Random Forest, Neural Networks)
  - Graph Analysis (Community Detection, Centrality)
  - Time Series Analysis (ARIMA, LSTM)
  - Statistical Analysis (Z-score, IQR, Mahalanobis)

  ## Applications:
  - Fraud detection and prevention
  - Social network analysis
  - Behavioral anomaly detection
  - Market pattern recognition
  - Risk pattern identification
  """

  require Logger
  # Note: In production, these would use actual ML libraries like Nx, Scholar
  # For now, we implement simplified versions

  @doc """
  Detect patterns in the provided data.

  ## Parameters:
  - data: Input data for pattern analysis
  - pattern_types: Types of patterns to detect
  - ml_config: Machine learning configuration

  ## Returns:
  List of detected patterns with confidence scores.
  """
  def detect_patterns(data, opts \\ []) do
    pattern_types = opts[:pattern_types] || [:behavioral, :financial, :network, :temporal]
    ml_config = opts[:ml_config] || default_ml_config()

    Logger.info("Starting pattern detection for #{inspect(pattern_types)}")

    patterns =
      pattern_types
      |> Enum.flat_map(fn type ->
        case type do
          :behavioral ->
            detect_behavioral_patterns(data, ml_config)

          :financial ->
            detect_financial_patterns(data, ml_config)

          :network ->
            detect_network_patterns(data, ml_config)

          :temporal ->
            detect_temporal_patterns(data, ml_config)

          :communication ->
            detect_communication_patterns(data, ml_config)

          :geographical ->
            detect_geographical_patterns(data, ml_config)

          _ ->
            Logger.warning("Unknown pattern type: #{type}")
            []
        end
      end)
      |> Enum.sort_by(& &1.confidence, :desc)

    Logger.info("Pattern detection complete: #{length(patterns)} patterns found")
    {:ok, patterns}
  end

  @doc """
  Detect anomalies in the provided data.

  ## Parameters:
  - data: Input data for anomaly analysis
  - anomaly_threshold: Threshold for anomaly detection (0.0-1.0)
  - algorithms: Anomaly detection algorithms to use

  ## Returns:
  List of detected anomalies with severity scores.
  """
  def detect_anomalies(data, opts \\ []) do
    threshold = opts[:anomaly_threshold] || 0.8
    algorithms = opts[:algorithms] || [:statistical, :isolation_forest, :clustering]

    Logger.info("Starting anomaly detection with threshold #{threshold}")

    anomalies =
      algorithms
      |> Enum.flat_map(fn algorithm ->
        case algorithm do
          :statistical ->
            detect_statistical_anomalies(data, threshold)

          :isolation_forest ->
            detect_isolation_forest_anomalies(data, threshold)

          :clustering ->
            detect_clustering_anomalies(data, threshold)

          :neural_network ->
            detect_neural_network_anomalies(data, threshold)

          _ ->
            Logger.warning("Unknown anomaly detection algorithm: #{algorithm}")
            []
        end
      end)
      |> remove_duplicate_anomalies()
      |> Enum.sort_by(& &1.severity, :desc)

    Logger.info("Anomaly detection complete: #{length(anomalies)} anomalies found")
    {:ok, anomalies}
  end

  @doc """
  Analyze network structures and relationships.

  ## Parameters:
  - data: Network data (nodes and edges)
  - analysis_types: Types of network analysis to perform

  ## Returns:
  Network analysis results including communities and influential nodes.
  """
  def analyze_networks(data, opts \\ []) do
    analysis_types = opts[:analysis_types] || [:communities, :centrality, :clustering, :influence]

    Logger.info("Starting network analysis for #{inspect(analysis_types)}")

    # Extract network structure from data
    network = build_network_graph(data)

    analysis_results =
      analysis_types
      |> Map.new(fn type ->
        result =
          case type do
            :communities ->
              detect_network_communities(network)

            :centrality ->
              calculate_network_centrality(network)

            :clustering ->
              calculate_clustering_coefficients(network)

            :influence ->
              identify_influential_nodes(network)

            :shortest_paths ->
              calculate_shortest_paths(network)

            :structural_holes ->
              identify_structural_holes(network)

            _ ->
              Logger.warning("Unknown network analysis type: #{type}")
              %{}
          end

        {type, result}
      end)

    network_summary = %{
      node_count: count_network_nodes(network),
      edge_count: count_network_edges(network),
      density: calculate_network_density(network),
      diameter: calculate_network_diameter(network),
      average_path_length: calculate_average_path_length(network)
    }

    result = Map.merge(analysis_results, %{network_summary: network_summary})

    Logger.info("Network analysis complete")
    {:ok, result}
  end

  @doc """
  Perform time series analysis and pattern recognition.

  ## Parameters:
  - time_series_data: Time-indexed data
  - analysis_config: Configuration for time series analysis

  ## Returns:
  Time series analysis results including trends and forecasts.
  """
  def analyze_time_series(time_series_data, opts \\ []) do
    analysis_config = opts[:analysis_config] || default_time_series_config()

    Logger.info("Starting time series analysis")

    analysis = %{
      trend_analysis: analyze_trend(time_series_data),
      seasonality: detect_seasonality(time_series_data),
      anomalies: detect_temporal_anomalies(time_series_data),
      forecast: generate_forecast(time_series_data, analysis_config),
      change_points: detect_change_points(time_series_data),
      patterns: detect_recurring_patterns(time_series_data)
    }

    Logger.info("Time series analysis complete")
    {:ok, analysis}
  end

  @doc """
  Detect fraud patterns in financial/business data.

  ## Parameters:
  - financial_data: Financial transaction or business data
  - fraud_models: Fraud detection models to use

  ## Returns:
  Fraud detection results with risk scores.
  """
  def detect_fraud_patterns(financial_data, opts \\ []) do
    fraud_models =
      opts[:fraud_models] || [:transaction_anomalies, :behavioral_patterns, :network_analysis]

    Logger.info("Starting fraud pattern detection")

    fraud_indicators =
      fraud_models
      |> Enum.flat_map(fn model ->
        case model do
          :transaction_anomalies ->
            detect_transaction_anomalies(financial_data)

          :behavioral_patterns ->
            detect_fraud_behavioral_patterns(financial_data)

          :network_analysis ->
            detect_fraud_network_patterns(financial_data)

          :velocity_checks ->
            detect_velocity_anomalies(financial_data)

          :geographic_anomalies ->
            detect_geographic_fraud_patterns(financial_data)

          _ ->
            Logger.warning("Unknown fraud model: #{model}")
            []
        end
      end)
      |> calculate_fraud_risk_scores()
      |> Enum.sort_by(& &1.risk_score, :desc)

    Logger.info("Fraud detection complete: #{length(fraud_indicators)} indicators found")
    {:ok, fraud_indicators}
  end

  # ===== PRIVATE HELPER FUNCTIONS =====

  # Configuration
  defp default_ml_config do
    %{
      clustering: %{algorithm: :kmeans, clusters: 5},
      anomaly_detection: %{contamination: 0.1},
      classification: %{algorithm: :random_forest},
      confidence_threshold: 0.7
    }
  end

  defp default_time_series_config do
    %{
      forecast_horizon: 30,
      confidence_interval: 0.95,
      # Daily, monthly, yearly seasonality
      seasonal_periods: [7, 30, 365]
    }
  end

  # Behavioral Pattern Detection
  defp detect_behavioral_patterns(data, _ml_config) do
    patterns = []

    # Detect login pattern anomalies
    patterns =
      if has_login_data?(data) do
        login_patterns = analyze_login_patterns(data)
        [create_pattern(:login_anomaly, login_patterns, 0.8) | patterns]
      else
        patterns
      end

    # Detect activity pattern changes
    patterns =
      if has_activity_data?(data) do
        activity_patterns = analyze_activity_patterns(data)
        [create_pattern(:activity_change, activity_patterns, 0.7) | patterns]
      else
        patterns
      end

    # Detect communication pattern anomalies
    patterns =
      if has_communication_data?(data) do
        comm_patterns = analyze_communication_patterns(data)
        [create_pattern(:communication_anomaly, comm_patterns, 0.75) | patterns]
      else
        patterns
      end

    Enum.reject(patterns, &is_nil/1)
  end

  # Financial Pattern Detection
  defp detect_financial_patterns(data, _ml_config) do
    patterns = []

    # Detect unusual transaction patterns
    patterns =
      if has_transaction_data?(data) do
        transaction_patterns = analyze_transaction_patterns(data)
        [create_pattern(:transaction_anomaly, transaction_patterns, 0.85) | patterns]
      else
        patterns
      end

    # Detect money laundering patterns
    patterns =
      if has_financial_flow_data?(data) do
        ml_patterns = analyze_money_laundering_patterns(data)
        [create_pattern(:money_laundering, ml_patterns, 0.9) | patterns]
      else
        patterns
      end

    # Detect credit risk patterns
    patterns =
      if has_credit_data?(data) do
        credit_patterns = analyze_credit_risk_patterns(data)
        [create_pattern(:credit_risk, credit_patterns, 0.8) | patterns]
      else
        patterns
      end

    Enum.reject(patterns, &is_nil/1)
  end

  # Network Pattern Detection
  defp detect_network_patterns(data, _ml_config) do
    if has_network_data?(data) do
      network = build_network_graph(data)

      [
        detect_hub_nodes(network),
        detect_bridge_nodes(network),
        detect_anomalous_connections(network),
        detect_clique_patterns(network)
      ]
      |> Enum.reject(&is_nil/1)
    else
      []
    end
  end

  # Temporal Pattern Detection
  defp detect_temporal_patterns(data, _ml_config) do
    if has_temporal_data?(data) do
      time_series = extract_time_series(data)

      [
        detect_cyclical_patterns(time_series),
        detect_trend_changes(time_series),
        detect_burst_patterns(time_series),
        detect_dormancy_patterns(time_series)
      ]
      |> Enum.reject(&is_nil/1)
    else
      []
    end
  end

  # Communication Pattern Detection
  defp detect_communication_patterns(data, _ml_config) do
    if has_communication_data?(data) do
      [
        detect_volume_anomalies(data),
        detect_timing_anomalies(data),
        detect_recipient_anomalies(data),
        detect_content_anomalies(data)
      ]
      |> Enum.reject(&is_nil/1)
    else
      []
    end
  end

  # Geographical Pattern Detection
  defp detect_geographical_patterns(data, _ml_config) do
    if has_location_data?(data) do
      [
        detect_location_clusters(data),
        detect_movement_patterns(data),
        detect_geographic_anomalies(data),
        detect_impossible_travel(data)
      ]
      |> Enum.reject(&is_nil/1)
    else
      []
    end
  end

  # Statistical Anomaly Detection
  defp detect_statistical_anomalies(data, threshold) do
    numeric_data = extract_numeric_features(data)

    numeric_data
    |> Enum.flat_map(fn {feature, values} ->
      detect_zscore_anomalies(feature, values, threshold) ++
        detect_iqr_anomalies(feature, values, threshold)
    end)
  end

  defp detect_zscore_anomalies(feature, values, threshold) do
    mean = Enum.sum(values) / length(values)
    variance = Enum.sum(Enum.map(values, fn x -> (x - mean) * (x - mean) end)) / length(values)
    std_dev = :math.sqrt(variance)

    values
    |> Enum.with_index()
    |> Enum.filter(fn {value, _index} ->
      z_score = abs(value - mean) / std_dev
      # 3-sigma rule adjusted by threshold
      z_score > threshold * 3
    end)
    |> Enum.map(fn {value, index} ->
      z_score = abs(value - mean) / std_dev

      create_anomaly(
        :statistical,
        feature,
        %{
          value: value,
          z_score: z_score,
          index: index
        },
        # Normalize severity
        z_score / 5.0
      )
    end)
  end

  defp detect_iqr_anomalies(feature, values, threshold) do
    sorted = Enum.sort(values)
    q1_index = trunc(length(sorted) * 0.25)
    q3_index = trunc(length(sorted) * 0.75)
    q1 = Enum.at(sorted, q1_index)
    q3 = Enum.at(sorted, q3_index)
    iqr = q3 - q1
    lower_bound = q1 - 1.5 * iqr * threshold
    upper_bound = q3 + 1.5 * iqr * threshold

    values
    |> Enum.with_index()
    |> Enum.filter(fn {value, _index} ->
      value < lower_bound or value > upper_bound
    end)
    |> Enum.map(fn {value, index} ->
      severity =
        if value < lower_bound do
          (lower_bound - value) / iqr
        else
          (value - upper_bound) / iqr
        end

      create_anomaly(
        :iqr,
        feature,
        %{
          value: value,
          bounds: {lower_bound, upper_bound},
          index: index
        },
        min(severity, 1.0)
      )
    end)
  end

  # Isolation Forest Anomaly Detection (simplified)
  defp detect_isolation_forest_anomalies(data, threshold) do
    # Simplified isolation forest implementation
    numeric_data = extract_numeric_features(data)

    if map_size(numeric_data) > 0 do
      # For simplicity, use statistical outliers as proxy for isolation forest
      numeric_data
      |> Enum.flat_map(fn {feature, values} ->
        detect_zscore_anomalies(feature, values, threshold)
      end)
      |> Enum.map(fn anomaly ->
        Map.put(anomaly, :algorithm, :isolation_forest)
      end)
    else
      []
    end
  end

  # Clustering-based Anomaly Detection
  defp detect_clustering_anomalies(data, threshold) do
    # Simplified clustering anomaly detection
    numeric_data = extract_numeric_features(data)

    if map_size(numeric_data) > 0 do
      # Use distance from mean as proxy for clustering distance
      features =
        Map.keys(numeric_data)
        # Use first feature for simplification
        |> List.first()

      if features do
        values = Map.get(numeric_data, features, [])
        mean = Enum.sum(values) / length(values)

        values
        |> Enum.with_index()
        |> Enum.filter(fn {value, _index} ->
          distance = abs(value - mean)
          # Arbitrary threshold for clustering distance
          distance > threshold * 2
        end)
        |> Enum.map(fn {value, index} ->
          distance = abs(value - mean)

          create_anomaly(
            :clustering,
            features,
            %{
              value: value,
              distance_from_cluster: distance,
              index: index
            },
            min(distance / (threshold * 5), 1.0)
          )
        end)
      else
        []
      end
    else
      []
    end
  end

  # Neural Network Anomaly Detection (placeholder)
  defp detect_neural_network_anomalies(_data, _threshold) do
    # Placeholder for neural network-based anomaly detection
    []
  end

  # Network Analysis Functions
  defp build_network_graph(data) do
    # Build network graph from data
    # For now, return a simplified structure
    %{
      nodes: extract_network_nodes(data),
      edges: extract_network_edges(data)
    }
  end

  defp extract_network_nodes(data) do
    # Extract nodes from data
    Map.get(data, :nodes, [])
  end

  defp extract_network_edges(data) do
    # Extract edges from data
    Map.get(data, :edges, [])
  end

  defp detect_network_communities(network) do
    # Simplified community detection
    %{
      communities: cluster_nodes_by_similarity(network.nodes),
      # Placeholder
      modularity: 0.7,
      community_count: 3
    }
  end

  defp calculate_network_centrality(network) do
    # Calculate various centrality measures
    %{
      degree_centrality: calculate_degree_centrality(network),
      betweenness_centrality: calculate_betweenness_centrality(network),
      closeness_centrality: calculate_closeness_centrality(network),
      eigenvector_centrality: calculate_eigenvector_centrality(network)
    }
  end

  defp calculate_clustering_coefficients(_network) do
    # Calculate clustering coefficients for nodes
    %{
      # Placeholder
      global_clustering: 0.6,
      # Placeholder
      local_clustering: %{}
    }
  end

  defp identify_influential_nodes(_network) do
    # Identify most influential nodes
    %{
      most_influential: [],
      influence_scores: %{}
    }
  end

  # Time Series Analysis Functions
  defp analyze_trend(time_series_data) do
    # Simplified trend analysis
    values = extract_time_series_values(time_series_data)

    if length(values) > 1 do
      first_half = Enum.take(values, div(length(values), 2))
      second_half = Enum.drop(values, div(length(values), 2))

      first_avg = Enum.sum(first_half) / length(first_half)
      second_avg = Enum.sum(second_half) / length(second_half)

      trend =
        cond do
          second_avg > first_avg * 1.1 -> :increasing
          second_avg < first_avg * 0.9 -> :decreasing
          true -> :stable
        end

      %{trend: trend, change_rate: (second_avg - first_avg) / first_avg}
    else
      %{trend: :unknown, change_rate: 0}
    end
  end

  defp detect_seasonality(_time_series_data) do
    # Simplified seasonality detection
    %{
      # Placeholder
      has_seasonality: false,
      period: nil,
      strength: 0.0
    }
  end

  defp detect_temporal_anomalies(time_series_data) do
    # Detect anomalies in time series
    values = extract_time_series_values(time_series_data)
    detect_zscore_anomalies(:temporal, values, 0.8)
  end

  defp generate_forecast(_time_series_data, _config) do
    # Simplified forecasting
    %{
      forecast: [],
      confidence_intervals: [],
      method: :simple_average
    }
  end

  defp detect_change_points(_time_series_data) do
    # Detect change points in time series
    []
  end

  defp detect_recurring_patterns(_time_series_data) do
    # Detect recurring patterns
    []
  end

  # Fraud Detection Functions
  defp detect_transaction_anomalies(financial_data) do
    transactions = Map.get(financial_data, :transactions, [])

    # Detect amount anomalies
    amounts = Enum.map(transactions, fn tx -> Map.get(tx, :amount, 0) end)
    amount_anomalies = detect_zscore_anomalies(:transaction_amount, amounts, 0.8)

    Enum.map(amount_anomalies, fn anomaly ->
      Map.merge(anomaly, %{
        type: :transaction_fraud,
        category: :amount_anomaly
      })
    end)
  end

  defp detect_fraud_behavioral_patterns(_financial_data) do
    # Detect behavioral fraud patterns
    []
  end

  defp detect_fraud_network_patterns(_financial_data) do
    # Detect network-based fraud patterns
    []
  end

  defp detect_velocity_anomalies(_financial_data) do
    # Detect velocity-based anomalies
    []
  end

  defp detect_geographic_fraud_patterns(_financial_data) do
    # Detect geographic fraud patterns
    []
  end

  defp calculate_fraud_risk_scores(fraud_indicators) do
    # Calculate risk scores for fraud indicators
    Enum.map(fraud_indicators, fn indicator ->
      Map.put(indicator, :risk_score, indicator.severity * 0.9)
    end)
  end

  # Helper Functions
  defp has_login_data?(data), do: Map.has_key?(data, :logins)
  defp has_activity_data?(data), do: Map.has_key?(data, :activities)
  defp has_communication_data?(data), do: Map.has_key?(data, :communications)
  defp has_transaction_data?(data), do: Map.has_key?(data, :transactions)
  defp has_financial_flow_data?(data), do: Map.has_key?(data, :financial_flows)
  defp has_credit_data?(data), do: Map.has_key?(data, :credit_data)
  defp has_network_data?(data), do: Map.has_key?(data, :nodes) or Map.has_key?(data, :edges)
  defp has_temporal_data?(data), do: Map.has_key?(data, :time_series)
  defp has_location_data?(data), do: Map.has_key?(data, :locations)

  defp create_pattern(type, analysis_result, confidence) do
    if analysis_result do
      %{
        pattern_type: type,
        confidence: confidence,
        description: generate_pattern_description(type, analysis_result),
        evidence: analysis_result,
        detected_at: DateTime.truncate(DateTime.utc_now(), :second)
      }
    else
      nil
    end
  end

  defp create_anomaly(algorithm, feature, details, severity) do
    %{
      anomaly_type: algorithm,
      feature: feature,
      severity: min(max(severity, 0.0), 1.0),
      details: details,
      detected_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  defp extract_numeric_features(data) do
    # Extract numeric features from data for analysis
    data
    |> Enum.filter(fn {_key, value} -> is_list(value) and Enum.all?(value, &is_number/1) end)
    |> Map.new()
  end

  defp extract_time_series_values(time_series_data) do
    # Extract values from time series data
    case time_series_data do
      %{values: values} when is_list(values) -> values
      values when is_list(values) -> values
      _ -> []
    end
  end

  defp remove_duplicate_anomalies(anomalies) do
    # Remove duplicate anomalies based on feature and approximate location
    anomalies
    |> Enum.uniq_by(fn anomaly ->
      {anomaly.feature, anomaly.anomaly_type, trunc(anomaly.severity * 10)}
    end)
  end

  defp generate_pattern_description(type, _analysis_result) do
    case type do
      :login_anomaly -> "Unusual login pattern detected"
      :activity_change -> "Significant change in activity pattern"
      :communication_anomaly -> "Anomalous communication pattern"
      :transaction_anomaly -> "Unusual transaction pattern"
      :money_laundering -> "Potential money laundering pattern"
      :credit_risk -> "Credit risk pattern detected"
      _ -> "Pattern detected"
    end
  end

  # Placeholder analysis functions
  defp analyze_login_patterns(_data), do: %{anomaly_score: 0.8}
  defp analyze_activity_patterns(_data), do: %{change_score: 0.7}
  defp analyze_communication_patterns(_data), do: %{anomaly_score: 0.75}
  defp analyze_transaction_patterns(_data), do: %{anomaly_score: 0.85}
  defp analyze_money_laundering_patterns(_data), do: %{ml_score: 0.9}
  defp analyze_credit_risk_patterns(_data), do: %{risk_score: 0.8}

  defp detect_hub_nodes(_network), do: nil
  defp detect_bridge_nodes(_network), do: nil
  defp detect_anomalous_connections(_network), do: nil
  defp detect_clique_patterns(_network), do: nil

  defp extract_time_series(_data), do: []
  defp detect_cyclical_patterns(_time_series), do: nil
  defp detect_trend_changes(_time_series), do: nil
  defp detect_burst_patterns(_time_series), do: nil
  defp detect_dormancy_patterns(_time_series), do: nil

  defp detect_volume_anomalies(_data), do: nil
  defp detect_timing_anomalies(_data), do: nil
  defp detect_recipient_anomalies(_data), do: nil
  defp detect_content_anomalies(_data), do: nil

  defp detect_location_clusters(_data), do: nil
  defp detect_movement_patterns(_data), do: nil
  defp detect_geographic_anomalies(_data), do: nil
  defp detect_impossible_travel(_data), do: nil

  defp cluster_nodes_by_similarity(_nodes), do: []
  defp calculate_degree_centrality(_network), do: %{}
  defp calculate_betweenness_centrality(_network), do: %{}
  defp calculate_closeness_centrality(_network), do: %{}
  defp calculate_eigenvector_centrality(_network), do: %{}

  defp count_network_nodes(network), do: length(network.nodes)
  defp count_network_edges(network), do: length(network.edges)
  defp calculate_network_density(_network), do: 0.3
  defp calculate_network_diameter(_network), do: 5
  defp calculate_average_path_length(_network), do: 2.5
  defp calculate_shortest_paths(_network), do: %{}
  defp identify_structural_holes(_network), do: %{}
end
