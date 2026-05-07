defmodule Prismatic.Agents.Validation.NablaMCPTools do
  @moduledoc """
  Model Context Protocol (MCP) tools for Nabla Infinity confidence scoring and uncertainty quantification.

  This module exposes Nabla confidence scoring capabilities through MCP tools,
  allowing external systems and LLMs to perform epistemic confidence assessment,
  uncertainty quantification, and meta-epistemic analysis.

  ## Available MCP Tools

  - `nabla.score_confidence` - Calculate epistemic confidence for findings
  - `nabla.quantify_uncertainty` - Measure and propagate uncertainty
  - `nabla.bayesian_update` - Update confidence based on new evidence
  - `nabla.meta_analysis` - Perform meta-epistemic reliability assessment
  - `nabla.aggregate_confidence` - Combine confidence from multiple sources
  - `nabla.get_stats` - Get confidence scoring engine statistics

  ## Usage

  These tools are automatically registered with the MCP server when the
  NablaAgent is started and can be called by external MCP clients.

  ## Tool Schemas

  Each tool has a defined JSON schema for input validation and documentation
  generation for LLM consumption.
  """

  require Logger

  @doc """
  Registers all Nabla MCP tools with the MCP server.

  ## Parameters

  - `mcp_server` - MCP server process
  - `nabla_agent` - NablaAgent process for handling requests

  ## Examples

      :ok = NablaMCPTools.register_tools(mcp_server, nabla_agent)
  """
  @spec register_tools(pid(), pid()) :: :ok | {:error, term()}
  def register_tools(mcp_server, nabla_agent) do
    tools = [
      score_confidence_tool(),
      quantify_uncertainty_tool(),
      bayesian_update_tool(),
      meta_analysis_tool(),
      aggregate_confidence_tool(),
      get_stats_tool()
    ]

    Enum.each(tools, fn tool ->
      case register_tool(mcp_server, tool, nabla_agent) do
        :ok ->
          Logger.info("Registered Nabla MCP tool: #{tool.name}")

        {:error, reason} ->
          Logger.error("Failed to register tool #{tool.name}: #{inspect(reason)}")
      end
    end)

    :ok
  end

  ## Tool Definitions

  defp score_confidence_tool do
    %{
      name: "nabla.score_confidence",
      description:
        "Calculate epistemic confidence scores for investigation findings using multiple methodologies",
      input_schema: %{
        type: "object",
        properties: %{
          findings: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                type: %{
                  type: "string",
                  description: "Finding type (person, transaction, connection, etc.)"
                },
                name: %{type: "string", description: "Finding identifier or name"},
                evidence: %{
                  type: "array",
                  items: %{type: "string"},
                  description: "List of evidence sources"
                },
                confidence: %{
                  type: "number",
                  minimum: 0.0,
                  maximum: 1.0,
                  description: "Initial confidence score"
                },
                source_reliability: %{
                  type: "number",
                  minimum: 0.0,
                  maximum: 1.0,
                  description: "Source reliability score"
                },
                created_at: %{
                  type: "string",
                  format: "date-time",
                  description: "Finding creation timestamp"
                }
              },
              required: ["type"]
            },
            description: "List of investigation findings to score"
          },
          method: %{
            type: "string",
            description: "Confidence scoring method",
            enum: ["bayesian", "frequentist", "fuzzy", "dempster_shafer", "information_theoretic"],
            default: "bayesian"
          },
          domain: %{
            type: "string",
            description: "Domain context for scoring",
            enum: ["osint", "financial", "legal", "compliance", "threat_analysis", "general"],
            default: "general"
          },
          prior_knowledge: %{
            type: "object",
            description: "Prior knowledge for Bayesian scoring",
            additionalProperties: %{type: "number"}
          },
          evidence_strength: %{
            type: "number",
            description: "Evidence strength weighting factor",
            minimum: 0.0,
            maximum: 2.0,
            default: 1.0
          },
          temporal_decay: %{
            type: "number",
            description: "Temporal decay factor for time-based confidence",
            minimum: 0.0,
            maximum: 1.0,
            default: 1.0
          },
          include_meta_analysis: %{
            type: "boolean",
            description: "Include meta-epistemic confidence analysis",
            default: true
          }
        },
        required: ["findings"]
      },
      handler: &handle_score_confidence/2
    }
  end

  defp quantify_uncertainty_tool do
    %{
      name: "nabla.quantify_uncertainty",
      description:
        "Quantify uncertainty in investigation findings using multiple uncertainty types and propagation methods",
      input_schema: %{
        type: "object",
        properties: %{
          findings: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                type: %{type: "string", description: "Finding type"},
                confidence: %{
                  type: "number",
                  minimum: 0.0,
                  maximum: 1.0,
                  description: "Confidence score"
                },
                evidence: %{
                  type: "array",
                  items: %{type: "string"},
                  description: "Evidence sources"
                },
                source_reliability: %{
                  type: "number",
                  minimum: 0.0,
                  maximum: 1.0,
                  description: "Source reliability"
                }
              },
              required: ["type", "confidence"]
            },
            description: "List of findings to analyze for uncertainty"
          },
          uncertainty_types: %{
            type: "array",
            items: %{
              type: "string",
              enum: ["aleatory", "epistemic", "model", "measurement"]
            },
            description: "Types of uncertainty to quantify",
            default: ["aleatory", "epistemic", "model", "measurement"]
          },
          propagation_method: %{
            type: "string",
            description: "Uncertainty propagation method",
            enum: ["monte_carlo", "analytical", "hybrid"],
            default: "monte_carlo"
          },
          confidence_intervals: %{
            type: "array",
            items: %{type: "number", minimum: 0.0, maximum: 1.0},
            description: "Confidence interval levels to calculate",
            default: [0.68, 0.95, 0.99]
          },
          samples: %{
            type: "integer",
            description: "Number of Monte Carlo samples",
            minimum: 1000,
            maximum: 100_000,
            default: 10_000
          }
        },
        required: ["findings"]
      },
      handler: &handle_quantify_uncertainty/2
    }
  end

  defp bayesian_update_tool do
    %{
      name: "nabla.bayesian_update",
      description: "Update confidence scores using Bayesian inference based on new evidence",
      input_schema: %{
        type: "object",
        properties: %{
          prior_findings: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                type: %{type: "string", description: "Finding type"},
                name: %{type: "string", description: "Finding identifier"},
                confidence: %{
                  type: "number",
                  minimum: 0.0,
                  maximum: 1.0,
                  description: "Prior confidence"
                }
              },
              required: ["type", "confidence"]
            },
            description: "Previous findings with confidence scores"
          },
          new_evidence: %{
            type: "object",
            properties: %{
              finding_id: %{type: "string", description: "ID of finding to update"},
              type: %{type: "string", description: "Evidence type"},
              result: %{
                type: "string",
                enum: ["confirmed", "refuted", "uncertain"],
                description: "Evidence result"
              },
              confidence: %{
                type: "number",
                minimum: 0.0,
                maximum: 1.0,
                description: "Evidence confidence"
              },
              source: %{type: "string", description: "Evidence source"},
              timestamp: %{type: "string", format: "date-time", description: "Evidence timestamp"}
            },
            required: ["finding_id", "type", "result", "confidence"]
          },
          update_method: %{
            type: "string",
            description: "Bayesian update method",
            enum: ["standard", "variational", "mcmc"],
            default: "standard"
          },
          evidence_weight: %{
            type: "number",
            description: "Weight of new evidence",
            minimum: 0.0,
            maximum: 1.0,
            default: 1.0
          },
          temporal_factor: %{
            type: "number",
            description: "Temporal weighting factor",
            minimum: 0.0,
            maximum: 1.0,
            default: 1.0
          }
        },
        required: ["prior_findings", "new_evidence"]
      },
      handler: &handle_bayesian_update/2
    }
  end

  defp meta_analysis_tool do
    %{
      name: "nabla.meta_analysis",
      description: "Perform meta-epistemic analysis of confidence reliability and calibration",
      input_schema: %{
        type: "object",
        properties: %{
          confidence_scores: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                confidence: %{
                  type: "number",
                  minimum: 0.0,
                  maximum: 1.0,
                  description: "Predicted confidence"
                },
                actual_outcome: %{type: "boolean", description: "Actual outcome (true/false)"},
                finding_type: %{type: "string", description: "Type of finding"},
                timestamp: %{
                  type: "string",
                  format: "date-time",
                  description: "Prediction timestamp"
                }
              },
              required: ["confidence", "actual_outcome"]
            },
            description: "Historical confidence scores with actual outcomes"
          },
          analysis_types: %{
            type: "array",
            items: %{
              type: "string",
              enum: ["calibration", "overconfidence", "underconfidence", "reliability"]
            },
            description: "Types of meta-epistemic analysis to perform",
            default: ["calibration", "overconfidence", "underconfidence", "reliability"]
          },
          calibration_bins: %{
            type: "integer",
            description: "Number of calibration bins for reliability diagram",
            minimum: 5,
            maximum: 20,
            default: 10
          },
          bootstrap_samples: %{
            type: "integer",
            description: "Bootstrap samples for reliability estimation",
            minimum: 100,
            maximum: 10_000,
            default: 1000
          }
        },
        required: ["confidence_scores"]
      },
      handler: &handle_meta_analysis/2
    }
  end

  defp aggregate_confidence_tool do
    %{
      name: "nabla.aggregate_confidence",
      description:
        "Aggregate confidence scores from multiple validation sources with conflict resolution",
      input_schema: %{
        type: "object",
        properties: %{
          confidence_sources: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                source: %{
                  type: "string",
                  description: "Source identifier (e.g., 'prolog_agent', 'lean4_agent')"
                },
                confidence: %{
                  type: "number",
                  minimum: 0.0,
                  maximum: 1.0,
                  description: "Confidence score from source"
                },
                weight: %{
                  type: "number",
                  minimum: 0.0,
                  maximum: 1.0,
                  description: "Source weight"
                },
                reliability: %{
                  type: "number",
                  minimum: 0.0,
                  maximum: 1.0,
                  description: "Source reliability"
                },
                timestamp: %{type: "string", format: "date-time", description: "Score timestamp"}
              },
              required: ["source", "confidence"]
            },
            description: "List of confidence scores from different sources"
          },
          aggregation_method: %{
            type: "string",
            description: "Confidence aggregation method",
            enum: ["weighted_average", "bayesian_fusion", "dempster_shafer", "fuzzy_fusion"],
            default: "weighted_average"
          },
          source_weights: %{
            type: "object",
            description: "Custom weights for specific sources",
            additionalProperties: %{type: "number", minimum: 0.0, maximum: 1.0}
          },
          conflict_resolution: %{
            type: "string",
            description: "How to handle conflicting evidence",
            enum: ["ignore", "downweight", "investigate"],
            default: "downweight"
          }
        },
        required: ["confidence_sources"]
      },
      handler: &handle_aggregate_confidence/2
    }
  end

  defp get_stats_tool do
    %{
      name: "nabla.get_stats",
      description: "Get Nabla confidence scoring engine statistics and performance metrics",
      input_schema: %{
        type: "object",
        properties: %{},
        required: []
      },
      handler: &handle_get_stats/2
    }
  end

  ## Tool Handlers

  defp handle_score_confidence(params, nabla_agent) do
    findings = Map.get(params, "findings", [])
    method = Map.get(params, "method", "bayesian")
    domain = Map.get(params, "domain", "general")
    prior_knowledge = Map.get(params, "prior_knowledge", %{})
    evidence_strength = Map.get(params, "evidence_strength", 1.0)
    temporal_decay = Map.get(params, "temporal_decay", 1.0)
    include_meta_analysis = Map.get(params, "include_meta_analysis", true)

    task = %{
      type: "score_confidence",
      findings: findings,
      domain: domain,
      scoring_requirements: %{
        "method" => method,
        "prior_knowledge" => prior_knowledge,
        "evidence_strength" => evidence_strength,
        "temporal_decay" => temporal_decay,
        "include_meta_analysis" => include_meta_analysis
      }
    }

    case GenServer.call(nabla_agent, {:execute_task, task}, 60_000) do
      {:ok, result} ->
        {:ok,
         %{
           success: true,
           findings_count: result.findings_count,
           method: result.method,
           domain: result.domain,
           overall_confidence: result.overall_confidence,
           individual_scores: result.individual_scores,
           meta_confidence: result.meta_confidence,
           network_complexity: result.network_complexity,
           computation_time_ms: result.computation_time_ms,
           scored_at: result.scored_at
         }}

      {:error, reason} ->
        {:error,
         %{
           success: false,
           error: inspect(reason),
           message: "Confidence scoring failed"
         }}
    end
  end

  defp handle_quantify_uncertainty(params, nabla_agent) do
    findings = Map.get(params, "findings", [])

    uncertainty_types =
      Map.get(params, "uncertainty_types", ["aleatory", "epistemic", "model", "measurement"])

    propagation_method = Map.get(params, "propagation_method", "monte_carlo")
    confidence_intervals = Map.get(params, "confidence_intervals", [0.68, 0.95, 0.99])
    samples = Map.get(params, "samples", 10_000)

    # SECURITY: Validate and convert uncertainty types with whitelist (fixes String.to_atom memory safety)
    uncertainty_types_atoms =
      Enum.flat_map(uncertainty_types, fn type_str ->
        type_normalized = String.downcase(to_string(type_str))

        case type_normalized do
          "aleatory" ->
            [:aleatory]

          "epistemic" ->
            [:epistemic]

          "model" ->
            [:model]

          "measurement" ->
            [:measurement]

          "ontological" ->
            [:ontological]

          other ->
            Logger.warning("Invalid uncertainty type rejected: #{other}",
              mcp_tool: "quantify_uncertainty",
              validation: "uncertainty_types",
              security: "atom_exhaustion_prevention"
            )

            []
        end
      end)

    # Fallback to defaults if validation produced empty list
    uncertainty_types_atoms =
      if Enum.empty?(uncertainty_types_atoms),
        do: [:aleatory, :epistemic, :model, :measurement],
        else: uncertainty_types_atoms

    task = %{
      type: "quantify_uncertainty",
      findings: findings,
      uncertainty_requirements: %{
        "uncertainty_types" => uncertainty_types_atoms,
        "propagation_method" => propagation_method,
        "confidence_intervals" => confidence_intervals,
        "samples" => samples
      }
    }

    case GenServer.call(nabla_agent, {:execute_task, task}, 60_000) do
      {:ok, result} ->
        {:ok,
         %{
           success: true,
           findings_count: result.findings_count,
           aleatory_uncertainty: result.aleatory_uncertainty,
           epistemic_uncertainty: result.epistemic_uncertainty,
           model_uncertainty: result.model_uncertainty,
           measurement_uncertainty: result.measurement_uncertainty,
           total_uncertainty: result.total_uncertainty,
           confidence_intervals: result.confidence_intervals,
           propagation_method: result.propagation_method,
           computation_time_ms: result.computation_time_ms,
           quantified_at: result.quantified_at
         }}

      {:error, reason} ->
        {:error,
         %{
           success: false,
           error: inspect(reason),
           message: "Uncertainty quantification failed"
         }}
    end
  end

  defp handle_bayesian_update(params, nabla_agent) do
    prior_findings = Map.get(params, "prior_findings", [])
    new_evidence = Map.get(params, "new_evidence")
    update_method = Map.get(params, "update_method", "standard")
    evidence_weight = Map.get(params, "evidence_weight", 1.0)
    temporal_factor = Map.get(params, "temporal_factor", 1.0)

    task = %{
      type: "bayesian_update",
      prior_findings: prior_findings,
      new_evidence: new_evidence,
      update_requirements: %{
        "update_method" => update_method,
        "evidence_weight" => evidence_weight,
        "temporal_factor" => temporal_factor
      }
    }

    case GenServer.call(nabla_agent, {:execute_task, task}, 60_000) do
      {:ok, result} ->
        {:ok,
         %{
           success: true,
           prior_findings_count: result.prior_findings_count,
           target_finding_id: result.target_finding_id,
           evidence_incorporated: result.evidence_incorporated,
           updated_findings: result.updated_findings,
           update_method: result.update_method,
           evidence_weight: result.evidence_weight,
           temporal_factor: result.temporal_factor,
           computation_time_ms: result.computation_time_ms,
           updated_at: result.updated_at
         }}

      {:error, reason} ->
        {:error,
         %{
           success: false,
           error: inspect(reason),
           message: "Bayesian update failed"
         }}
    end
  end

  defp handle_meta_analysis(params, nabla_agent) do
    confidence_scores = Map.get(params, "confidence_scores", [])

    analysis_types =
      Map.get(params, "analysis_types", [
        "calibration",
        "overconfidence",
        "underconfidence",
        "reliability"
      ])

    calibration_bins = Map.get(params, "calibration_bins", 10)
    bootstrap_samples = Map.get(params, "bootstrap_samples", 1000)

    # SECURITY: Validate and convert analysis types with whitelist (fixes String.to_atom memory safety)
    analysis_types_atoms =
      Enum.flat_map(analysis_types, fn type_str ->
        type_normalized = String.downcase(to_string(type_str))

        case type_normalized do
          "calibration" ->
            [:calibration]

          "overconfidence" ->
            [:overconfidence]

          "underconfidence" ->
            [:underconfidence]

          "reliability" ->
            [:reliability]

          "accuracy" ->
            [:accuracy]

          "discrimination" ->
            [:discrimination]

          other ->
            Logger.warning("Invalid analysis type rejected: #{other}",
              mcp_tool: "meta_analysis",
              validation: "analysis_types",
              security: "atom_exhaustion_prevention"
            )

            []
        end
      end)

    # Fallback to defaults if validation produced empty list
    analysis_types_atoms =
      if Enum.empty?(analysis_types_atoms),
        do: [:calibration, :overconfidence, :underconfidence, :reliability],
        else: analysis_types_atoms

    task = %{
      type: "meta_analysis",
      confidence_scores: confidence_scores,
      analysis_requirements: %{
        "analysis_types" => analysis_types_atoms,
        "calibration_bins" => calibration_bins,
        "bootstrap_samples" => bootstrap_samples
      }
    }

    case GenServer.call(nabla_agent, {:execute_task, task}, 60_000) do
      {:ok, result} ->
        {:ok,
         %{
           success: true,
           data_points: result.data_points,
           calibration_score: result.calibration_score,
           overconfidence_bias: result.overconfidence_bias,
           underconfidence_bias: result.underconfidence_bias,
           reliability_index: result.reliability_index,
           brier_score: result.brier_score,
           analysis_types: result.analysis_types,
           computation_time_ms: result.computation_time_ms,
           analyzed_at: result.analyzed_at
         }}

      {:error, reason} ->
        {:error,
         %{
           success: false,
           error: inspect(reason),
           message: "Meta-epistemic analysis failed"
         }}
    end
  end

  defp handle_aggregate_confidence(params, nabla_agent) do
    confidence_sources = Map.get(params, "confidence_sources", [])
    aggregation_method = Map.get(params, "aggregation_method", "weighted_average")
    source_weights = Map.get(params, "source_weights", %{})
    conflict_resolution = Map.get(params, "conflict_resolution", "downweight")

    task = %{
      type: "aggregate_confidence",
      confidence_sources: confidence_sources,
      aggregation_requirements: %{
        "aggregation_method" => aggregation_method,
        "source_weights" => source_weights,
        "conflict_resolution" => conflict_resolution
      }
    }

    case GenServer.call(nabla_agent, {:execute_task, task}, 60_000) do
      {:ok, result} ->
        {:ok,
         %{
           success: true,
           source_count: result.source_count,
           aggregated_confidence: result.aggregated_confidence,
           aggregation_method: result.aggregation_method,
           conflicts_detected: result.conflicts_detected,
           conflicts_resolved: result.conflicts_resolved,
           source_contributions: result.source_contributions,
           computation_time_ms: result.computation_time_ms,
           aggregated_at: result.aggregated_at
         }}

      {:error, reason} ->
        {:error,
         %{
           success: false,
           error: inspect(reason),
           message: "Confidence aggregation failed"
         }}
    end
  end

  defp handle_get_stats(_params, nabla_agent) do
    case GenServer.call(nabla_agent, :health_check, 5_000) do
      {:ok, health} ->
        {:ok,
         %{
           success: true,
           status: health.status,
           nabla_engine: health.nabla_engine,
           scoring_count: health.scoring_count,
           uncertainty_count: health.uncertainty_count,
           bayesian_update_count: health.bayesian_update_count,
           meta_analysis_count: health.meta_analysis_count,
           aggregation_count: health.aggregation_count,
           confidence_models_loaded: health.confidence_models_loaded,
           consciousness_level: health.consciousness_level,
           engine_stats: health.engine_stats,
           performance_metrics: health.performance_metrics,
           last_scoring: health.last_scoring
         }}

      {:error, reason} ->
        {:error,
         %{
           success: false,
           error: inspect(reason),
           message: "Failed to get agent statistics"
         }}
    end
  end

  ## Private Helper Functions

  defp register_tool(mcp_server, tool, nabla_agent) do
    # Register tool with MCP server
    # This would integrate with the actual MCP server implementation
    case GenServer.call(
           mcp_server,
           {:register_tool, tool.name, tool.description, tool.input_schema},
           5_000
         ) do
      :ok ->
        # Register handler
        GenServer.call(
          mcp_server,
          {:register_handler, tool.name,
           fn params ->
             tool.handler.(params, nabla_agent)
           end},
          5_000
        )

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error ->
      Logger.error("Failed to register MCP tool #{tool.name}: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Example usage of Nabla MCP tools for documentation and testing.

  ## Score Confidence Example

      # Via MCP client
      result = mcp_client.call_tool("nabla.score_confidence", %{
        "findings" => [
          %{
            "type" => "person",
            "name" => "alice",
            "evidence" => ["email", "social_media"],
            "confidence" => 0.8,
            "source_reliability" => 0.9
          },
          %{
            "type" => "connection",
            "name" => "alice_bob_connection",
            "evidence" => ["linkedin"],
            "confidence" => 0.6,
            "source_reliability" => 0.7
          }
        ],
        "method" => "bayesian",
        "domain" => "osint",
        "include_meta_analysis" => true
      })

  ## Quantify Uncertainty Example

      # Via MCP client
      result = mcp_client.call_tool("nabla.quantify_uncertainty", %{
        "findings" => [
          %{"type" => "person", "confidence" => 0.8, "evidence" => ["email", "social"]},
          %{"type" => "transaction", "confidence" => 0.6, "evidence" => ["bank_record"]}
        ],
        "uncertainty_types" => ["aleatory", "epistemic", "model"],
        "propagation_method" => "monte_carlo",
        "samples" => 10000
      })

  ## Bayesian Update Example

      # Via MCP client
      result = mcp_client.call_tool("nabla.bayesian_update", %{
        "prior_findings" => [
          %{"type" => "person", "name" => "alice", "confidence" => 0.7}
        ],
        "new_evidence" => %{
          "finding_id" => "person_alice",
          "type" => "verification",
          "result" => "confirmed",
          "confidence" => 0.95,
          "source" => "official_document"
        },
        "update_method" => "standard",
        "evidence_weight" => 0.8
      })

  ## Meta-Analysis Example

      # Via MCP client
      result = mcp_client.call_tool("nabla.meta_analysis", %{
        "confidence_scores" => [
          %{"confidence" => 0.8, "actual_outcome" => true},
          %{"confidence" => 0.6, "actual_outcome" => false},
          %{"confidence" => 0.9, "actual_outcome" => true},
          %{"confidence" => 0.4, "actual_outcome" => false}
        ],
        "analysis_types" => ["calibration", "reliability"],
        "calibration_bins" => 10
      })

  ## Aggregate Confidence Example

      # Via MCP client
      result = mcp_client.call_tool("nabla.aggregate_confidence", %{
        "confidence_sources" => [
          %{"source" => "prolog_agent", "confidence" => 0.85, "weight" => 0.3},
          %{"source" => "lean4_agent", "confidence" => 0.92, "weight" => 0.4},
          %{"source" => "human_expert", "confidence" => 0.78, "weight" => 0.3}
        ],
        "aggregation_method" => "bayesian_fusion",
        "conflict_resolution" => "downweight"
      })

  ## Get Statistics Example

      # Via MCP client
      result = mcp_client.call_tool("nabla.get_stats", %{})
  """
  def example_usage, do: :ok

  @doc """
  Validates MCP tool input parameters against the schema.

  ## Parameters

  - `tool_name` - Name of the MCP tool
  - `params` - Input parameters to validate

  ## Returns

  - `:ok` if validation passes
  - `{:error, reason}` if validation fails

  ## Examples

      :ok = NablaMCPTools.validate_params("nabla.score_confidence", %{"findings" => [...]})
      {:error, :missing_required_field} = NablaMCPTools.validate_params("nabla.score_confidence", %{})
  """
  @spec validate_params(String.t(), map()) :: :ok | {:error, term()}
  def validate_params(tool_name, params) do
    case get_tool_schema(tool_name) do
      {:ok, schema} ->
        validate_against_schema(params, schema)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_tool_schema("nabla.score_confidence"), do: {:ok, score_confidence_tool().input_schema}

  defp get_tool_schema("nabla.quantify_uncertainty"),
    do: {:ok, quantify_uncertainty_tool().input_schema}

  defp get_tool_schema("nabla.bayesian_update"), do: {:ok, bayesian_update_tool().input_schema}
  defp get_tool_schema("nabla.meta_analysis"), do: {:ok, meta_analysis_tool().input_schema}

  defp get_tool_schema("nabla.aggregate_confidence"),
    do: {:ok, aggregate_confidence_tool().input_schema}

  defp get_tool_schema("nabla.get_stats"), do: {:ok, get_stats_tool().input_schema}
  defp get_tool_schema(_), do: {:error, :unknown_tool}

  defp validate_against_schema(params, schema) do
    required_fields = Map.get(schema, :required, [])

    # Check required fields
    missing_fields =
      Enum.filter(required_fields, fn field ->
        not Map.has_key?(params, field)
      end)

    if Enum.empty?(missing_fields) do
      :ok
    else
      {:error, {:missing_required_fields, missing_fields}}
    end
  end

  @doc """
  Advanced MCP tool usage examples for complex confidence scoring scenarios.

  ## Multi-Domain Investigation Confidence Scoring

      # Score confidence across multiple domains with domain-specific priors
      result = mcp_client.call_tool("nabla.score_confidence", %{
        "findings" => [
          %{
            "type" => "person",
            "name" => "john_doe",
            "evidence" => ["passport", "utility_bill", "employment_record"],
            "confidence" => 0.85,
            "source_reliability" => 0.9,
            "created_at" => "2024-01-15T10:30:00Z"
          },
          %{
            "type" => "financial_transaction",
            "name" => "suspicious_transfer",
            "evidence" => ["bank_statement", "swift_message"],
            "confidence" => 0.7,
            "source_reliability" => 0.95,
            "created_at" => "2024-01-15T14:22:00Z"
          },
          %{
            "type" => "legal_entity",
            "name" => "offshore_company",
            "evidence" => ["company_registry", "beneficial_ownership"],
            "confidence" => 0.6,
            "source_reliability" => 0.8,
            "created_at" => "2024-01-14T16:45:00Z"
          }
        ],
        "method" => "bayesian",
        "domain" => "financial",
        "prior_knowledge" => %{
          "person_john_doe" => 0.7,
          "financial_transaction_suspicious_transfer" => 0.4
        },
        "evidence_strength" => 1.2,
        "temporal_decay" => 0.95,
        "include_meta_analysis" => true
      })

  ## Comprehensive Uncertainty Analysis

      # Perform full uncertainty quantification with all uncertainty types
      result = mcp_client.call_tool("nabla.quantify_uncertainty", %{
        "findings" => [
          %{
            "type" => "threat_indicator",
            "confidence" => 0.75,
            "evidence" => ["network_traffic", "malware_signature"],
            "source_reliability" => 0.85
          },
          %{
            "type" => "attribution",
            "confidence" => 0.45,
            "evidence" => ["ip_geolocation"],
            "source_reliability" => 0.6
          }
        ],
        "uncertainty_types" => ["aleatory", "epistemic", "model", "measurement"],
        "propagation_method" => "hybrid",
        "confidence_intervals" => [0.68, 0.90, 0.95, 0.99],
        "samples" => 50000
      })

  ## Sequential Bayesian Updates

      # Perform multiple sequential updates as new evidence arrives

      # Initial findings
      initial_findings = [
        %{"type" => "identity", "name" => "target_person", "confidence" => 0.6}
      ]

      # First update - email verification
      update1 = mcp_client.call_tool("nabla.bayesian_update", %{
        "prior_findings" => initial_findings,
        "new_evidence" => %{
          "finding_id" => "identity_target_person",
          "type" => "email_verification",
          "result" => "confirmed",
          "confidence" => 0.9,
          "source" => "email_provider_api"
        },
        "evidence_weight" => 0.8
      })

      # Second update - document verification
      update2 = mcp_client.call_tool("nabla.bayesian_update", %{
        "prior_findings" => update1["updated_findings"],
        "new_evidence" => %{
          "finding_id" => "identity_target_person",
          "type" => "document_verification",
          "result" => "confirmed",
          "confidence" => 0.95,
          "source" => "government_database"
        },
        "evidence_weight" => 0.9,
        "temporal_factor" => 0.98
      })

  ## Multi-Source Confidence Aggregation with Conflict Resolution

      # Aggregate confidence from multiple validation agents with conflict detection
      result = mcp_client.call_tool("nabla.aggregate_confidence", %{
        "confidence_sources" => [
          %{
            "source" => "prolog_logical_validation",
            "confidence" => 0.88,
            "weight" => 0.25,
            "reliability" => 0.95,
            "timestamp" => "2024-01-15T10:30:00Z"
          },
          %{
            "source" => "lean4_formal_verification",
            "confidence" => 0.94,
            "weight" => 0.35,
            "reliability" => 0.98,
            "timestamp" => "2024-01-15T10:32:00Z"
          },
          %{
            "source" => "human_expert_assessment",
            "confidence" => 0.72,
            "weight" => 0.20,
            "reliability" => 0.85,
            "timestamp" => "2024-01-15T11:15:00Z"
          },
          %{
            "source" => "automated_osint_analysis",
            "confidence" => 0.65,
            "weight" => 0.20,
            "reliability" => 0.75,
            "timestamp" => "2024-01-15T09:45:00Z"
          }
        ],
        "aggregation_method" => "bayesian_fusion",
        "source_weights" => %{
          "lean4_formal_verification" => 0.4,
          "prolog_logical_validation" => 0.3,
          "human_expert_assessment" => 0.2,
          "automated_osint_analysis" => 0.1
        },
        "conflict_resolution" => "investigate"
      })

  ## Comprehensive Meta-Epistemic Analysis

      # Analyze confidence calibration and reliability over time
      historical_confidence_data = [
        %{"confidence" => 0.9, "actual_outcome" => true, "finding_type" => "identity"},
        %{"confidence" => 0.8, "actual_outcome" => true, "finding_type" => "identity"},
        %{"confidence" => 0.7, "actual_outcome" => false, "finding_type" => "connection"},
        %{"confidence" => 0.6, "actual_outcome" => true, "finding_type" => "transaction"},
        %{"confidence" => 0.5, "actual_outcome" => false, "finding_type" => "transaction"},
        %{"confidence" => 0.4, "actual_outcome" => false, "finding_type" => "connection"},
        %{"confidence" => 0.3, "actual_outcome" => false, "finding_type" => "identity"},
        %{"confidence" => 0.85, "actual_outcome" => true, "finding_type" => "legal_entity"},
        %{"confidence" => 0.75, "actual_outcome" => true, "finding_type" => "legal_entity"},
        %{"confidence" => 0.65, "actual_outcome" => false, "finding_type" => "threat"}
      ]

      result = mcp_client.call_tool("nabla.meta_analysis", %{
        "confidence_scores" => historical_confidence_data,
        "analysis_types" => ["calibration", "overconfidence", "underconfidence", "reliability"],
        "calibration_bins" => 10,
        "bootstrap_samples" => 5000
      })
  """
  def advanced_usage_examples, do: :ok
end
