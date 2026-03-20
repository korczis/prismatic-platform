# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Mycelium.PatternEncoder do
  @moduledoc """
  Pattern encoding and normalization for mycelial propagation.

  This module transforms raw agent success data into standardized patterns
  suitable for cross-domain propagation. It handles normalization of
  different data formats from various agents into a common pattern schema.

  ## Features

  - Success metrics normalization (0.0-1.0 scale)
  - Context extraction and standardization
  - Agent-specific pattern recognition
  - Cross-domain compatibility validation
  - Deterministic pattern fingerprinting

  ## Pattern Schema

  A pattern represents a successful execution configuration that can be
  propagated across domains:

      %{
        domain: :osint | :nabla | :catch | :societies,
        agent_id: "agent-identifier",
        pattern_type: :configuration | :workflow | :optimization | :strategy,
        success_metrics: %{
          accuracy: 0.0..1.0,
          speed: non_neg_integer(),  # milliseconds
          completeness: 0.0..1.0,
          efficiency: 0.0..1.0
        },
        context: %{
          # Domain-specific context data
        },
        fingerprint: "sha256-hash",
        encoding_version: "1.0.0"
      }

  ## Usage

      # Encode raw agent success data
      raw_data = %{
        domain: :osint,
        agent_id: "email-intelligence-specialist",
        success_metrics: %{
          investigation_accuracy: 0.95,
          processing_time_ms: 1200,
          data_completeness: 0.88
        },
        context: %{
          investigation_type: :email_breach,
          target_domain: "example.com", # REAL:DOCTEST_OK - documentation/test example
          data_sources: ["haveibeenpwned", "hunter.io"]
        }
      }

      {:ok, pattern} = Prismatic.Mycelium.PatternEncoder.encode_pattern(raw_data)

  ## Domain-Specific Encoding

  Each domain has specialized encoding rules:

  ### OSINT Domain
  - Investigation patterns (email, domain, IP analysis)
  - Data source optimization patterns
  - Query efficiency patterns

  ### Nabla Domain
  - Mathematical optimization patterns
  - Algorithm convergence patterns
  - Computational efficiency patterns

  ### CATCH Domain
  - Security protocol patterns
  - Threat detection patterns
  - Defense strategy patterns

  ### Societies Domain
  - Multi-agent coordination patterns
  - Consensus mechanism patterns
  - Resource allocation patterns

  ## Compatibility Matrix

  Patterns can be adapted across compatible domains:

      OSINT → Nabla: Query optimization patterns
      OSINT → CATCH: Threat intelligence patterns
      Nabla → CATCH: Algorithmic defense patterns
      Societies → All: Coordination patterns
  """

  require Logger

  # Current encoding version for compatibility tracking
  @encoding_version "1.0.0"

  # Supported domains
  @supported_domains [:osint, :nabla, :catch, :societies]

  # Metric normalization constants
  # 10 seconds considered maximum
  @max_processing_time 10_000

  @type domain :: :osint | :nabla | :catch | :societies
  @type pattern_type :: :configuration | :workflow | :optimization | :strategy
  @type normalized_metrics :: %{
          accuracy: float(),
          speed: non_neg_integer(),
          completeness: float(),
          efficiency: float()
        }

  @type encoded_pattern :: %{
          domain: domain(),
          agent_id: String.t(),
          pattern_type: pattern_type(),
          success_metrics: normalized_metrics(),
          context: map(),
          fingerprint: String.t(),
          encoding_version: String.t()
        }

  @doc """
  Encodes raw agent success data into a standardized pattern.

  ## Parameters

  - `raw_data` - Raw success data from agent execution

  ## Returns

  - `{:ok, pattern}` - Successfully encoded pattern
  - `{:error, reason}` - Encoding failed with reason

  ## Examples

      # OSINT investigation pattern
      raw_data = %{
        domain: :osint,
        agent_id: "email-intelligence-specialist",
        success_metrics: %{
          investigation_accuracy: 0.95,
          processing_time_ms: 1200,
          data_completeness: 0.88,
          source_reliability: 0.92
        },
        context: %{
          investigation_type: :email_breach,
          target_domain: "example.com", # REAL:DOCTEST_OK - documentation/test example
          data_sources: ["haveibeenpwned", "hunter.io"],
          breach_count: 3
        }
      }

      {:ok, pattern} = encode_pattern(raw_data)
      # => %{
      #   domain: :osint,
      #   agent_id: "email-intelligence-specialist",
      #   pattern_type: :workflow,
      #   success_metrics: %{
      #     accuracy: 0.95,
      #     speed: 1200,
      #     completeness: 0.88,
      #     efficiency: 0.92
      #   },
      #   context: %{...},
      #   fingerprint: "a1b2c3...",
      #   encoding_version: "1.0.0"
      # }
  """
  @spec encode_pattern(map()) :: {:ok, encoded_pattern()} | {:error, term()}
  def encode_pattern(raw_data) do
    with {:ok, domain} <- validate_domain(raw_data),
         {:ok, agent_id} <- validate_agent_id(raw_data),
         {:ok, pattern_type} <- infer_pattern_type(raw_data),
         {:ok, normalized_metrics} <- normalize_success_metrics(raw_data, domain),
         {:ok, standardized_context} <- standardize_context(raw_data, domain),
         {:ok, fingerprint} <- generate_fingerprint(raw_data) do
      pattern = %{
        domain: domain,
        agent_id: agent_id,
        pattern_type: pattern_type,
        success_metrics: normalized_metrics,
        context: standardized_context,
        fingerprint: fingerprint,
        encoding_version: @encoding_version
      }

      # Emit encoding telemetry
      :telemetry.execute(
        [:prismatic, :mycelium, :pattern, :encoded],
        %{
          accuracy: normalized_metrics.accuracy,
          speed: normalized_metrics.speed,
          completeness: normalized_metrics.completeness
        },
        %{
          domain: domain,
          agent_id: agent_id,
          pattern_type: pattern_type,
          fingerprint: String.slice(fingerprint, 0, 8)
        }
      )

      {:ok, pattern}
    end
  end

  ## Private Functions

  defp validate_domain(%{domain: domain}) when domain in @supported_domains do
    {:ok, domain}
  end

  defp validate_domain(%{domain: domain}) do
    {:error, {:unsupported_domain, domain}}
  end

  defp validate_domain(_) do
    {:error, :missing_domain}
  end

  defp validate_agent_id(%{agent_id: agent_id}) when is_binary(agent_id) and agent_id != "" do
    {:ok, agent_id}
  end

  defp validate_agent_id(_) do
    {:error, :invalid_agent_id}
  end

  defp infer_pattern_type(%{success_metrics: metrics, context: context} = data)
       when is_map(metrics) do
    # Infer pattern type based on metrics and context
    cond do
      # Workflow patterns: have processing time and multiple steps
      Map.has_key?(metrics, :processing_time_ms) and Map.has_key?(context, :workflow_steps) ->
        {:ok, :workflow}

      # Optimization patterns: focus on efficiency improvements
      Map.has_key?(metrics, :efficiency) or Map.has_key?(metrics, :optimization_ratio) ->
        {:ok, :optimization}

      # Strategy patterns: complex decision-making contexts
      Map.has_key?(context, :strategy) or Map.has_key?(context, :decision_tree) ->
        {:ok, :strategy}

      # Configuration patterns: parameter tuning success
      Map.has_key?(context, :parameters) or Map.has_key?(context, :configuration) ->
        {:ok, :configuration}

      # Default to workflow for OSINT/investigation patterns
      Map.get(data, :domain) == :osint ->
        {:ok, :workflow}

      # Default fallback
      true ->
        {:ok, :configuration}
    end
  end

  defp infer_pattern_type(_), do: {:error, :missing_success_metrics}

  defp normalize_success_metrics(%{success_metrics: metrics}, domain) do
    normalized = %{
      accuracy: normalize_accuracy(metrics, domain),
      speed: normalize_speed(metrics),
      completeness: normalize_completeness(metrics),
      efficiency: normalize_efficiency(metrics)
    }

    {:ok, normalized}
  rescue
    e ->
      {:error, {:normalization_failed, Exception.message(e)}}
  end

  defp normalize_success_metrics(_, _), do: {:error, :missing_success_metrics}

  defp normalize_accuracy(metrics, domain) do
    # Extract accuracy-related metrics based on domain
    accuracy_value =
      case domain do
        :osint ->
          Map.get(metrics, :investigation_accuracy) || Map.get(metrics, :accuracy) ||
            Map.get(metrics, :data_reliability, 0.5)

        :nabla ->
          Map.get(metrics, :computational_accuracy) || Map.get(metrics, :convergence_rate) ||
            Map.get(metrics, :accuracy, 0.5)

        :catch ->
          Map.get(metrics, :detection_accuracy) || Map.get(metrics, :threat_accuracy) ||
            Map.get(metrics, :accuracy, 0.5)

        :societies ->
          Map.get(metrics, :consensus_accuracy) || Map.get(metrics, :coordination_success) ||
            Map.get(metrics, :accuracy, 0.5)
      end

    # Ensure value is in 0.0..1.0 range
    cond do
      accuracy_value > 1.0 -> 1.0
      accuracy_value < 0.0 -> 0.0
      true -> Float.round(accuracy_value, 3)
    end
  end

  defp normalize_speed(metrics) do
    # Extract processing time and normalize to milliseconds
    # Default 1 second
    processing_time =
      Map.get(metrics, :processing_time_ms) ||
        Map.get(metrics, :execution_time) ||
        Map.get(metrics, :response_time) ||
        1000

    # Ensure reasonable bounds
    cond do
      processing_time < 0 -> 0
      processing_time > @max_processing_time -> @max_processing_time
      true -> round(processing_time)
    end
  end

  defp normalize_completeness(metrics) do
    # Extract completeness/coverage metrics
    # Default reasonable completeness
    completeness =
      Map.get(metrics, :data_completeness) ||
        Map.get(metrics, :coverage) ||
        Map.get(metrics, :completeness) ||
        Map.get(metrics, :result_completeness) ||
        0.7

    # Ensure 0.0..1.0 range
    cond do
      completeness > 1.0 -> 1.0
      completeness < 0.0 -> 0.0
      true -> Float.round(completeness, 3)
    end
  end

  defp normalize_efficiency(metrics) do
    # Extract efficiency-related metrics
    # Default efficiency
    efficiency =
      Map.get(metrics, :efficiency) ||
        Map.get(metrics, :resource_efficiency) ||
        Map.get(metrics, :optimization_ratio) ||
        Map.get(metrics, :source_reliability) ||
        0.6

    # Calculate composite efficiency if multiple factors available
    efficiency =
      case {Map.get(metrics, :cpu_usage), Map.get(metrics, :memory_usage)} do
        {cpu, memory} when is_number(cpu) and is_number(memory) ->
          # Inverse efficiency: lower usage = higher efficiency
          cpu_eff = max(0.0, 1.0 - cpu / 100.0)
          mem_eff = max(0.0, 1.0 - memory / 100.0)
          (cpu_eff + mem_eff + efficiency) / 3.0

        _ ->
          efficiency
      end

    # Ensure 0.0..1.0 range
    cond do
      efficiency > 1.0 -> 1.0
      efficiency < 0.0 -> 0.0
      true -> Float.round(efficiency, 3)
    end
  end

  defp standardize_context(%{context: context}, domain) when is_map(context) do
    # Standardize context based on domain
    standardized =
      case domain do
        :osint ->
          standardize_osint_context(context)

        :nabla ->
          standardize_nabla_context(context)

        :catch ->
          standardize_catch_context(context)

        :societies ->
          standardize_societies_context(context)
      end

    {:ok, standardized}
  end

  defp standardize_context(_, _) do
    {:error, :missing_context}
  end

  defp standardize_osint_context(context) do
    %{
      investigation_type: Map.get(context, :investigation_type, :general),
      target_identifier:
        Map.get(context, :target_domain) || Map.get(context, :target_email) ||
          Map.get(context, :target_ip),
      data_sources: Map.get(context, :data_sources, []),
      query_parameters: Map.get(context, :query_parameters, %{}),
      result_count: Map.get(context, :breach_count) || Map.get(context, :result_count, 0),
      time_range: Map.get(context, :time_range, "recent"),
      confidence_threshold: Map.get(context, :confidence_threshold, 0.7)
    }
  end

  defp standardize_nabla_context(context) do
    %{
      computation_type: Map.get(context, :computation_type, :optimization),
      algorithm: Map.get(context, :algorithm, "unknown"),
      parameters: Map.get(context, :parameters, %{}),
      convergence_criteria: Map.get(context, :convergence_criteria, %{}),
      iteration_count: Map.get(context, :iteration_count, 0),
      optimization_target: Map.get(context, :optimization_target, "minimize_error")
    }
  end

  defp standardize_catch_context(context) do
    %{
      security_domain: Map.get(context, :security_domain, :general),
      threat_type: Map.get(context, :threat_type, :unknown),
      detection_method: Map.get(context, :detection_method, "heuristic"),
      severity_level: Map.get(context, :severity_level, :medium),
      indicators: Map.get(context, :indicators, []),
      mitigation_strategy: Map.get(context, :mitigation_strategy, "default")
    }
  end

  defp standardize_societies_context(context) do
    %{
      coordination_type: Map.get(context, :coordination_type, :consensus),
      agent_count: Map.get(context, :agent_count, 1),
      interaction_pattern: Map.get(context, :interaction_pattern, :direct),
      consensus_mechanism: Map.get(context, :consensus_mechanism, :majority),
      resource_allocation: Map.get(context, :resource_allocation, :equal),
      task_distribution: Map.get(context, :task_distribution, :random)
    }
  end

  defp generate_fingerprint(raw_data) do
    # Generate deterministic fingerprint for pattern deduplication
    content_hash =
      raw_data
      # Remove non-deterministic fields
      |> Map.drop([:timestamp, :session_id, :request_id])
      |> Jason.encode!()
      |> then(&:crypto.hash(:sha256, &1))
      |> Base.encode16(case: :lower)

    fingerprint = "pattern_" <> String.slice(content_hash, 0, 16)
    {:ok, fingerprint}
  end
end
