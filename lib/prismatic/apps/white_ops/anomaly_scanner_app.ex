defmodule Prismatic.Apps.WhiteOps.AnomalyScannerApp do
  @moduledoc """
  Anomaly Scanner Application for White Ops Society.

  Detects unusual patterns, behaviors, and anomalies in public data
  using ethical analysis techniques and pattern recognition.
  """

  use Prismatic.Apps.Behaviour,
    app_id: "white_ops_anomaly_scanner",
    society: :white_ops

  @impl true
  def metadata do
    %{
      name: "Anomaly Scanner",
      description: "Detect unusual patterns and anomalies in public data sources",
      category: :analysis,
      icon: "hero-exclamation-triangle",
      version: "1.0.0",
      author: "White Ops Society",
      tags: ["anomaly_detection", "pattern_analysis", "risk_assessment", "ethical"]
    }
  end

  @impl true
  def list_prompts do
    [
      %{
        id: "behavioral_anomaly",
        name: "Behavioral Anomaly Detection",
        description: "Identify unusual behavioral patterns in public activity",
        template: """
        Analyze behavioral patterns for: <%= entity %>

        Time period: <%= time_period %>
        Baseline period: <%= baseline_period %>

        Detection parameters:
        - Deviation threshold: <%= threshold %>%
        - Pattern types: <%= Enum.join(pattern_types, ", ") %>

        Analysis scope:
        - Public social media activity
        - Published content patterns
        - Interaction frequencies
        - Temporal anomalies
        - Network changes

        Ethical constraints:
        - Only analyze public information
        - No invasive monitoring
        - Respect privacy boundaries
        """,
        parameters: [
          %{
            name: "entity",
            type: :string,
            required: true,
            default: nil,
            description: "Entity to analyze (person, organization, domain)",
            validation: %{min_length: 3, max_length: 200}
          },
          %{
            name: "time_period",
            type: :string,
            required: true,
            default: "last_30_days",
            description: "Period to analyze",
            validation: %{enum: ["last_7_days", "last_30_days", "last_90_days", "custom"]}
          },
          %{
            name: "baseline_period",
            type: :string,
            required: false,
            default: "previous_90_days",
            description: "Baseline period for comparison",
            validation: %{enum: ["previous_30_days", "previous_90_days", "previous_year"]}
          },
          %{
            name: "threshold",
            type: :integer,
            required: false,
            default: 25,
            description: "Anomaly detection threshold percentage",
            validation: %{min: 10, max: 90}
          },
          %{
            name: "pattern_types",
            type: :list,
            required: false,
            default: ["temporal", "frequency", "content", "network"],
            description: "Types of patterns to analyze",
            validation: %{min_items: 1, max_items: 10}
          }
        ],
        examples: [
          %{
            entity: "example_company",
            time_period: "last_30_days",
            baseline_period: "previous_90_days",
            threshold: 25,
            pattern_types: ["temporal", "frequency"]
          }
        ]
      },
      %{
        id: "data_anomaly",
        name: "Data Anomaly Detection",
        description: "Find anomalies in structured public datasets",
        template: """
        Data Anomaly Analysis for: <%= dataset_name %>

        Analysis parameters:
        - Statistical methods: <%= Enum.join(methods, ", ") %>
        - Confidence level: <%= confidence %>%
        - Outlier detection: <%= if outlier_detection, do: "Enabled", else: "Disabled" %>

        Data characteristics:
        - Data type: <%= data_type %>
        - Expected patterns: <%= expected_patterns %>

        Focus areas:
        - Statistical outliers
        - Missing data patterns
        - Temporal inconsistencies
        - Cross-reference anomalies
        """,
        parameters: [
          %{
            name: "dataset_name",
            type: :string,
            required: true,
            default: nil,
            description: "Name or identifier of the dataset",
            validation: %{min_length: 3, max_length: 200}
          },
          %{
            name: "methods",
            type: :list,
            required: false,
            default: ["statistical", "clustering", "time_series"],
            description: "Anomaly detection methods to use",
            validation: %{min_items: 1, max_items: 5}
          },
          %{
            name: "confidence",
            type: :integer,
            required: false,
            default: 95,
            description: "Statistical confidence level",
            validation: %{min: 80, max: 99}
          },
          %{
            name: "outlier_detection",
            type: :boolean,
            required: false,
            default: true,
            description: "Enable outlier detection",
            validation: %{}
          },
          %{
            name: "data_type",
            type: :string,
            required: true,
            default: "mixed",
            description: "Type of data being analyzed",
            validation: %{enum: ["numerical", "categorical", "temporal", "mixed"]}
          },
          %{
            name: "expected_patterns",
            type: :string,
            required: false,
            default: "normal_distribution",
            description: "Expected data distribution pattern",
            validation: %{}
          }
        ],
        examples: [
          %{
            dataset_name: "public_financial_reports",
            methods: ["statistical", "time_series"],
            confidence: 95,
            outlier_detection: true,
            data_type: "numerical"
          }
        ]
      },
      %{
        id: "network_anomaly",
        name: "Network Anomaly Detection",
        description: "Identify unusual patterns in public network relationships",
        template: """
        Network Anomaly Analysis for: <%= network_identifier %>

        Analysis scope:
        - Network type: <%= network_type %>
        - Node count: <%= node_count %>
        - Time window: <%= time_window %>

        Anomaly types to detect:
        <%= for anomaly <- anomaly_types do %>
        - <%= anomaly %>
        <% end %>

        Detection parameters:
        - Community detection: <%= if community_detection, do: "Yes", else: "No" %>
        - Centrality analysis: <%= if centrality_analysis, do: "Yes", else: "No" %>
        - Temporal dynamics: <%= if temporal_analysis, do: "Yes", else: "No" %>

        Output format:
        - Anomaly report
        - Visualization data
        - Risk assessment
        """,
        parameters: [
          %{
            name: "network_identifier",
            type: :string,
            required: true,
            default: nil,
            description: "Network or graph identifier",
            validation: %{min_length: 3, max_length: 200}
          },
          %{
            name: "network_type",
            type: :string,
            required: true,
            default: "social",
            description: "Type of network",
            validation: %{enum: ["social", "business", "communication", "financial", "other"]}
          },
          %{
            name: "node_count",
            type: :string,
            required: false,
            default: "medium",
            description: "Approximate size of network",
            validation: %{enum: ["small", "medium", "large", "extra_large"]}
          },
          %{
            name: "time_window",
            type: :string,
            required: false,
            default: "30_days",
            description: "Time window for analysis",
            validation: %{enum: ["7_days", "30_days", "90_days", "1_year"]}
          },
          %{
            name: "anomaly_types",
            type: :list,
            required: false,
            default: ["structural", "behavioral", "temporal", "community"],
            description: "Types of anomalies to detect",
            validation: %{min_items: 1, max_items: 10}
          },
          %{
            name: "community_detection",
            type: :boolean,
            required: false,
            default: true,
            description: "Perform community detection",
            validation: %{}
          },
          %{
            name: "centrality_analysis",
            type: :boolean,
            required: false,
            default: true,
            description: "Perform centrality analysis",
            validation: %{}
          },
          %{
            name: "temporal_analysis",
            type: :boolean,
            required: false,
            default: false,
            description: "Analyze temporal dynamics",
            validation: %{}
          }
        ],
        examples: [
          %{
            network_identifier: "public_collaboration_network",
            network_type: "business",
            anomaly_types: ["structural", "behavioral"],
            community_detection: true
          }
        ]
      }
    ]
  end

  @impl true
  def get_prompt(prompt_id) do
    prompt = Enum.find(list_prompts(), &(&1.id == prompt_id))

    if prompt do
      {:ok, prompt}
    else
      {:error, :not_found}
    end
  end

  @impl true
  def execute("behavioral_anomaly", params) do
    entity = Map.get(params, "entity")
    time_period = Map.get(params, "time_period", "last_30_days")
    threshold = Map.get(params, "threshold", 25)
    pattern_types = Map.get(params, "pattern_types", ["temporal", "frequency", "content", "network"])

    # Simulate behavioral anomaly detection
    result = %{
      entity: entity,
      analysis_period: time_period,
      anomalies_detected: generate_behavioral_anomalies(entity, pattern_types, threshold),
      risk_score: calculate_risk_score(threshold),
      recommendations: generate_recommendations(pattern_types),
      compliance_status: :compliant,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    {:ok, result}
  end

  def execute("data_anomaly", params) do
    dataset_name = Map.get(params, "dataset_name")
    methods = Map.get(params, "methods", ["statistical", "clustering", "time_series"])
    confidence = Map.get(params, "confidence", 95)

    # Simulate data anomaly detection
    result = %{
      dataset: dataset_name,
      methods_used: methods,
      anomalies: generate_data_anomalies(dataset_name, methods),
      statistical_summary: generate_statistical_summary(confidence),
      outliers_found: :rand.uniform(10),
      data_quality_score: 85 + :rand.uniform(15),
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    {:ok, result}
  end

  def execute("network_anomaly", params) do
    network_id = params["network_identifier"]
    network_type = params["network_type"] || "social"
    anomaly_types = params["anomaly_types"] || ["structural", "behavioral", "temporal", "community"]

    # Simulate network anomaly detection
    result = %{
      network: network_id,
      type: network_type,
      anomalies: generate_network_anomalies(anomaly_types),
      network_metrics: calculate_network_metrics(),
      suspicious_nodes: identify_suspicious_nodes(),
      community_changes: detect_community_changes(),
      visualization_data: generate_viz_data(),
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    {:ok, result}
  end

  def execute(_prompt_id, _params) do
    {:error, :prompt_not_found}
  end

  @impl true
  def render_result(%{anomalies_detected: _} = result) do
    %{
      type: :markdown,
      content: format_behavioral_anomaly_report(result),
      metadata: %{
        format: "behavioral_anomaly_report",
        severity: calculate_severity(result),
        exportable: true
      }
    }
  end

  def render_result(%{outliers_found: _} = result) do
    %{
      type: :json,
      content: result,
      metadata: %{
        format: "data_anomaly_report",
        charts: ["scatter_plot", "box_plot", "time_series"]
      }
    }
  end

  def render_result(%{network_metrics: _} = result) do
    %{
      type: :json,
      content: result,
      metadata: %{
        format: "network_anomaly_report",
        visualization: "force_directed_graph"
      }
    }
  end

  # Private helper functions

  defp generate_behavioral_anomalies(entity, pattern_types, threshold) do
    Enum.map(pattern_types, fn type ->
      %{
        type: type,
        description: generate_anomaly_description(type),
        deviation: threshold + :rand.uniform(50),
        confidence: 0.7 + :rand.uniform() * 0.3,
        timestamp: DateTime.add(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), -:rand.uniform(30), :day),
        severity: Enum.random([:low, :medium, :high])
      }
    end)
  end

  defp generate_anomaly_description("temporal"), do: "Unusual activity timing detected outside normal patterns"
  defp generate_anomaly_description("frequency"), do: "Significant change in activity frequency observed"
  defp generate_anomaly_description("content"), do: "Content patterns deviate from established baseline"
  defp generate_anomaly_description("network"), do: "Network connection patterns show unusual changes"
  defp generate_anomaly_description(_), do: "Anomalous pattern detected"

  defp calculate_risk_score(threshold) do
    base_score = 50
    adjustment = (threshold - 25) * 0.5
    min(100, max(0, base_score + adjustment + :rand.uniform(20)))
  end

  defp generate_recommendations(pattern_types) do
    base_recs = [
      "Continue monitoring for pattern evolution",
      "Cross-reference with additional data sources",
      "Review historical baselines for accuracy"
    ]

    specific_recs = Enum.flat_map(pattern_types, fn
      "temporal" -> ["Analyze timezone and scheduling patterns"]
      "network" -> ["Map relationship changes over time"]
      _ -> []
    end)

    base_recs ++ specific_recs
  end

  defp generate_data_anomalies(dataset_name, methods) do
    Enum.flat_map(methods, fn method ->
      num_anomalies = :rand.uniform(5)

      Enum.map(1..num_anomalies, fn i ->
        %{
          method: method,
          anomaly_id: "#{method}_#{i}",
          description: "Anomaly detected using #{method} analysis",
          data_point: generate_data_point(),
          z_score: 2.5 + :rand.uniform() * 2.0,
          probability: :rand.uniform()
        }
      end)
    end)
  end

  defp generate_statistical_summary(confidence) do
    %{
      mean: 50.0 + :rand.uniform() * 20,
      std_dev: 10.0 + :rand.uniform() * 5,
      confidence_interval: [45.0, 55.0],
      confidence_level: confidence,
      sample_size: 1000 + :rand.uniform(9000)
    }
  end

  defp generate_network_anomalies(anomaly_types) do
    Enum.map(anomaly_types, fn type ->
      %{
        type: type,
        description: describe_network_anomaly(type),
        affected_nodes: :rand.uniform(20),
        impact_score: :rand.uniform() * 100,
        detection_confidence: 0.7 + :rand.uniform() * 0.3
      }
    end)
  end

  defp describe_network_anomaly("structural"), do: "Unusual network structure changes detected"
  defp describe_network_anomaly("behavioral"), do: "Abnormal interaction patterns observed"
  defp describe_network_anomaly("temporal"), do: "Time-based anomalies in network activity"
  defp describe_network_anomaly("community"), do: "Community structure shifts detected"
  defp describe_network_anomaly(_), do: "Network anomaly detected"

  defp calculate_network_metrics do
    %{
      node_count: 100 + :rand.uniform(900),
      edge_count: 500 + :rand.uniform(4500),
      avg_degree: 5.0 + :rand.uniform() * 10,
      clustering_coefficient: :rand.uniform(),
      modularity: :rand.uniform()
    }
  end

  defp identify_suspicious_nodes do
    Enum.map(1..:rand.uniform(10), fn i ->
      %{
        node_id: "node_#{i}",
        suspicion_score: :rand.uniform() * 100,
        anomaly_types: Enum.take(["degree", "betweenness", "behavior"], :rand.uniform(3))
      }
    end)
  end

  defp detect_community_changes do
    %{
      communities_detected: 5 + :rand.uniform(10),
      new_communities: :rand.uniform(3),
      dissolved_communities: :rand.uniform(2),
      major_shifts: :rand.uniform(5)
    }
  end

  defp generate_viz_data do
    %{
      nodes: Enum.map(1..50, fn i -> %{id: "node_#{i}", group: :rand.uniform(5)} end),
      edges: Enum.map(1..100, fn _ ->
        %{
          source: "node_#{:rand.uniform(50)}",
          target: "node_#{:rand.uniform(50)}",
          weight: :rand.uniform()
        }
      end)
    }
  end

  defp generate_data_point do
    %{
      value: :rand.uniform() * 1000,
      timestamp: DateTime.add(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), -:rand.uniform(90), :day),
      dimensions: %{
        category: Enum.random(["A", "B", "C"]),
        region: Enum.random(["North", "South", "East", "West"])
      }
    }
  end

  defp format_behavioral_anomaly_report(result) do
    """
    # Behavioral Anomaly Detection Report

    **Entity**: #{result.entity}
    **Analysis Period**: #{result.analysis_period}
    **Risk Score**: #{result.risk_score}/100
    **Compliance Status**: #{result.compliance_status}

    ## Detected Anomalies

    #{Enum.map_join(result.anomalies_detected, "\n", &format_anomaly/1)}

    ## Recommendations

    #{Enum.map_join(result.recommendations, "\n", fn rec -> "- #{rec}" end)}

    ## Summary

    Analysis completed at #{result.timestamp}. All operations conducted within ethical guidelines
    using only publicly available information.
    """
  end

  defp format_anomaly(anomaly) do
    """
    ### #{String.capitalize(anomaly.type)} Anomaly

    - **Description**: #{anomaly.description}
    - **Deviation**: #{anomaly.deviation}%
    - **Confidence**: #{Float.round(anomaly.confidence * 100, 1)}%
    - **Severity**: #{anomaly.severity}
    - **Detected**: #{anomaly.timestamp}
    """
  end

  defp calculate_severity(result) do
    high_severity_count = Enum.count(result.anomalies_detected, &(&1.severity == :high))

    cond do
      high_severity_count >= 3 -> :critical
      high_severity_count >= 1 -> :high
      length(result.anomalies_detected) >= 5 -> :medium
      true -> :low
    end
  end
end
