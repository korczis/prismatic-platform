defmodule Sparkline.Analysis.CoreContract do
  @moduledoc """
  CORE Analysis Contract - FROZEN API v1.0.0

  ⚠️ WARNING: This API is FROZEN for UI development compatibility.
  Changes to this contract require version bump and migration strategy.

  The CORE engine extends LITE with advanced deterministic analysis:
  - Early Distribution Simulator (Monte Carlo with deterministic seeds)
  - Platform Decision Gates (LinkedIn, X, Instagram, TikTok)
  - Counterfactual Engine (top 2 scenarios)
  - Audience Resonance Modeling (abstract archetypes)
  - Epistemic Confidence Split (content vs model confidence)

  DETERMINISTIC GUARANTEE:
  Same input ALWAYS produces same output. All randomness uses deterministic seeds.
  """

  @api_version "1.0.0"
  @contract_frozen_date ~U[2024-12-29 00:00:00Z]

  defmodule CoreAnalysisInput do
    @moduledoc """
    Input structure for CORE analysis (extends LITE inputs).
    """
    use Ecto.Schema
    import Ecto.Changeset

    @primary_key false
    embedded_schema do
      # Required fields from LITE
      field :content, :string
      field :platform, :string
      field :analysis_type, :string, default: "core"

      # Optional LITE compatibility fields
      field :input_metadata, :map, default: %{}
      field :workspace_id, :binary_id

      # CORE-specific required fields
      field :deterministic_seed, :integer
      # "general", "professional", "technical", "creative"
      field :target_audience, :string
      # "engagement", "education", "conversion", "awareness"
      field :content_goal, :string

      # CORE-specific optional fields
      field :simulation_iterations, :integer, default: 1000
      field :counterfactual_depth, :integer, default: 2
      field :audience_archetypes, {:array, :string}, default: []
      field :platform_priorities, :map, default: %{}
      field :time_constraints, :map, default: %{}
    end

    def changeset(input, attrs) do
      input
      |> cast(attrs, [
        :content,
        :platform,
        :analysis_type,
        :input_metadata,
        :workspace_id,
        :deterministic_seed,
        :target_audience,
        :content_goal,
        :simulation_iterations,
        :counterfactual_depth,
        :audience_archetypes,
        :platform_priorities,
        :time_constraints
      ])
      |> validate_required([:content, :platform, :deterministic_seed])
      |> validate_inclusion(:platform, [
        "x",
        "twitter",
        "linkedin",
        "instagram",
        "tiktok",
        "threads",
        "facebook"
      ])
      |> validate_inclusion(:analysis_type, ["lite", "core", "pro"])
      |> validate_inclusion(:target_audience, ["general", "professional", "technical", "creative"])
      |> validate_inclusion(:content_goal, ["engagement", "education", "conversion", "awareness"])
      |> validate_number(:simulation_iterations,
        greater_than_or_equal_to: 100,
        less_than_or_equal_to: 10_000
      )
      |> validate_number(:counterfactual_depth,
        greater_than_or_equal_to: 1,
        less_than_or_equal_to: 5
      )
      |> validate_number(:deterministic_seed, greater_than_or_equal_to: 0)
      |> validate_content_length()
    end

    defp validate_content_length(changeset) do
      case get_field(changeset, :content) do
        nil ->
          changeset

        content when is_binary(content) ->
          if String.length(content) > 10_000 do
            add_error(changeset, :content, "content too long (max 10000 chars)")
          else
            changeset
          end

        _non_binary_content ->
          # If content is not a binary, add an error
          add_error(changeset, :content, "must be a string")
      end
    end
  end

  defmodule CoreAnalysisResult do
    @moduledoc """
    Result structure for CORE analysis (includes LITE outputs + CORE features).
    """
    use Ecto.Schema

    @primary_key false
    embedded_schema do
      # Metadata
      field :api_version, :string
      field :analysis_mode, :string
      field :processing_time_ms, :integer
      field :deterministic_seed, :integer
      field :timestamp, :utc_datetime_usec

      # LITE-compatible outputs
      field :confidence_score, :float
      field :top_reasons, {:array, :string}
      field :weak_signals, {:array, :map}
      field :epistemic, :map
      field :recommendations, :map

      # CORE-specific outputs
      embeds_one :distribution_simulation, DistributionSimulation, on_replace: :delete do
        field :iterations_run, :integer
        field :convergence_achieved, :boolean
        # 0-6 hours metrics
        field :early_hours_performance, :map
        # optimal posting time
        field :peak_performance_window, :map
        field :viral_probability, :float
        # percentiles: p10, p25, p50, p75, p90
        field :engagement_distribution, :map
        field :reach_forecast, :map
      end

      embeds_one :platform_gates, PlatformGates, on_replace: :delete do
        field :primary_platform, :string
        # platform => score mapping
        field :platform_scores, :map
        field :cross_posting_strategy, :map
        field :platform_specific_edits, :map
        field :optimal_sequence, {:array, :string}
      end

      embeds_one :counterfactuals, Counterfactuals, on_replace: :delete do
        field :scenario_count, :integer

        embeds_many :scenarios, Scenario, on_replace: :delete do
          field :description, :string
          field :modification_type, :string
          field :predicted_improvement, :float
          field :confidence, :float
          field :specific_changes, {:array, :string}
        end
      end

      embeds_one :audience_resonance, AudienceResonance, on_replace: :delete do
        field :primary_archetype, :string
        field :archetype_scores, :map
        field :resonance_factors, {:array, :string}
        field :cultural_signals, {:array, :string}
        field :generational_alignment, :map
      end

      embeds_one :epistemic_split, EpistemicSplit, on_replace: :delete do
        # confidence in content quality
        field :content_confidence, :float
        # confidence in model predictions
        field :model_confidence, :float
        # weighted combination
        field :total_confidence, :float
        field :uncertainty_sources, {:array, :string}
        field :confidence_factors, :map
      end
    end
  end

  @doc """
  Returns the JSON Schema for CORE Analysis Input.
  """
  def input_schema do
    %{
      "$schema" => "http://json-schema.org/draft-07/schema#",
      "$id" => "https://sparkline.app/schemas/core-analysis-input/v1.0.0",
      "title" => "CORE Analysis Input",
      "description" => "Input schema for SPARKLINE CORE analysis engine",
      "type" => "object",
      "required" => ["content", "platform", "deterministic_seed"],
      "properties" => %{
        "content" => %{
          "type" => "string",
          "description" => "Content to analyze",
          "minLength" => 1,
          "maxLength" => 10_000
        },
        "platform" => %{
          "type" => "string",
          "enum" => ["x", "twitter", "linkedin", "instagram", "tiktok", "threads", "facebook"],
          "description" => "Target social media platform"
        },
        "analysis_type" => %{
          "type" => "string",
          "enum" => ["lite", "core", "pro"],
          "default" => "core",
          "description" => "Analysis mode to use"
        },
        "deterministic_seed" => %{
          "type" => "integer",
          "minimum" => 0,
          "description" => "Seed for deterministic random number generation"
        },
        "target_audience" => %{
          "type" => "string",
          "enum" => ["general", "professional", "technical", "creative"],
          "default" => "general",
          "description" => "Primary target audience type"
        },
        "content_goal" => %{
          "type" => "string",
          "enum" => ["engagement", "education", "conversion", "awareness"],
          "default" => "engagement",
          "description" => "Primary goal of the content"
        },
        "simulation_iterations" => %{
          "type" => "integer",
          "minimum" => 100,
          "maximum" => 10_000,
          "default" => 1000,
          "description" => "Number of Monte Carlo simulation iterations"
        },
        "counterfactual_depth" => %{
          "type" => "integer",
          "minimum" => 1,
          "maximum" => 5,
          "default" => 2,
          "description" => "Number of counterfactual scenarios to generate"
        },
        "audience_archetypes" => %{
          "type" => "array",
          "items" => %{"type" => "string"},
          "description" => "Specific audience archetypes to model"
        },
        "platform_priorities" => %{
          "type" => "object",
          "additionalProperties" => %{"type" => "number", "minimum" => 0, "maximum" => 1},
          "description" => "Platform priority weights (0-1)"
        },
        "time_constraints" => %{
          "type" => "object",
          "properties" => %{
            "earliest_post_time" => %{"type" => "string", "format" => "date-time"},
            "latest_post_time" => %{"type" => "string", "format" => "date-time"},
            "timezone" => %{"type" => "string"}
          },
          "description" => "Time constraints for posting"
        },
        "workspace_id" => %{
          "type" => "string",
          "format" => "uuid",
          "description" => "Workspace identifier"
        },
        "input_metadata" => %{
          "type" => "object",
          "description" => "Additional metadata for analysis"
        }
      }
    }
  end

  @doc """
  Returns the JSON Schema for CORE Analysis Result.
  """
  def result_schema do
    %{
      "$schema" => "http://json-schema.org/draft-07/schema#",
      "$id" => "https://sparkline.app/schemas/core-analysis-result/v1.0.0",
      "title" => "CORE Analysis Result",
      "description" => "Result schema for SPARKLINE CORE analysis engine",
      "type" => "object",
      "required" => ["api_version", "analysis_mode", "deterministic_seed", "confidence_score"],
      "properties" => %{
        "api_version" => %{
          "type" => "string",
          "const" => @api_version,
          "description" => "API version (frozen)"
        },
        "analysis_mode" => %{
          "type" => "string",
          "enum" => ["lite", "core", "pro"],
          "description" => "Analysis mode used"
        },
        "processing_time_ms" => %{
          "type" => "integer",
          "description" => "Total processing time in milliseconds"
        },
        "deterministic_seed" => %{
          "type" => "integer",
          "description" => "Seed used for deterministic generation"
        },
        "timestamp" => %{
          "type" => "string",
          "format" => "date-time",
          "description" => "Analysis timestamp"
        },
        "confidence_score" => %{
          "type" => "number",
          "minimum" => 0,
          "maximum" => 1,
          "description" => "Overall confidence score (0-1)"
        },
        "top_reasons" => %{
          "type" => "array",
          "items" => %{"type" => "string"},
          "description" => "Top reasons for the confidence score"
        },
        "weak_signals" => %{
          "type" => "array",
          "items" => %{
            "type" => "object",
            "properties" => %{
              "type" => %{"type" => "string"},
              "impact" => %{"type" => "string"},
              "confidence" => %{"type" => "number"},
              "description" => %{"type" => "string"}
            }
          },
          "description" => "Detected weak signals"
        },
        "epistemic" => %{
          "type" => "object",
          "description" => "Epistemic analysis results"
        },
        "recommendations" => %{
          "type" => "object",
          "description" => "Platform-specific recommendations"
        },
        "distribution_simulation" => %{
          "type" => "object",
          "properties" => %{
            "iterations_run" => %{"type" => "integer"},
            "convergence_achieved" => %{"type" => "boolean"},
            "early_hours_performance" => %{
              "type" => "object",
              "description" => "Performance metrics for first 0-6 hours"
            },
            "peak_performance_window" => %{
              "type" => "object",
              "properties" => %{
                "start_hour" => %{"type" => "integer"},
                "end_hour" => %{"type" => "integer"},
                "expected_engagement" => %{"type" => "number"}
              }
            },
            "viral_probability" => %{
              "type" => "number",
              "minimum" => 0,
              "maximum" => 1,
              "description" => "Probability of viral spread"
            },
            "engagement_distribution" => %{
              "type" => "object",
              "properties" => %{
                "p10" => %{"type" => "number"},
                "p25" => %{"type" => "number"},
                "p50" => %{"type" => "number"},
                "p75" => %{"type" => "number"},
                "p90" => %{"type" => "number"}
              },
              "description" => "Engagement percentiles"
            },
            "reach_forecast" => %{
              "type" => "object",
              "description" => "Reach forecast over time"
            }
          },
          "description" => "Monte Carlo distribution simulation results"
        },
        "platform_gates" => %{
          "type" => "object",
          "properties" => %{
            "primary_platform" => %{"type" => "string"},
            "platform_scores" => %{
              "type" => "object",
              "additionalProperties" => %{"type" => "number"}
            },
            "cross_posting_strategy" => %{
              "type" => "object",
              "description" => "Optimal cross-posting strategy"
            },
            "platform_specific_edits" => %{
              "type" => "object",
              "additionalProperties" => %{
                "type" => "array",
                "items" => %{"type" => "string"}
              }
            },
            "optimal_sequence" => %{
              "type" => "array",
              "items" => %{"type" => "string"},
              "description" => "Optimal platform posting sequence"
            }
          },
          "description" => "Platform decision gates analysis"
        },
        "counterfactuals" => %{
          "type" => "object",
          "properties" => %{
            "scenario_count" => %{"type" => "integer"},
            "scenarios" => %{
              "type" => "array",
              "items" => %{
                "type" => "object",
                "properties" => %{
                  "description" => %{"type" => "string"},
                  "modification_type" => %{"type" => "string"},
                  "predicted_improvement" => %{"type" => "number"},
                  "confidence" => %{"type" => "number"},
                  "specific_changes" => %{
                    "type" => "array",
                    "items" => %{"type" => "string"}
                  }
                }
              }
            }
          },
          "description" => "Counterfactual scenario analysis"
        },
        "audience_resonance" => %{
          "type" => "object",
          "properties" => %{
            "primary_archetype" => %{"type" => "string"},
            "archetype_scores" => %{
              "type" => "object",
              "additionalProperties" => %{"type" => "number"}
            },
            "resonance_factors" => %{
              "type" => "array",
              "items" => %{"type" => "string"}
            },
            "cultural_signals" => %{
              "type" => "array",
              "items" => %{"type" => "string"}
            },
            "generational_alignment" => %{
              "type" => "object",
              "additionalProperties" => %{"type" => "number"}
            }
          },
          "description" => "Audience resonance modeling"
        },
        "epistemic_split" => %{
          "type" => "object",
          "properties" => %{
            "content_confidence" => %{
              "type" => "number",
              "minimum" => 0,
              "maximum" => 1
            },
            "model_confidence" => %{
              "type" => "number",
              "minimum" => 0,
              "maximum" => 1
            },
            "total_confidence" => %{
              "type" => "number",
              "minimum" => 0,
              "maximum" => 1
            },
            "uncertainty_sources" => %{
              "type" => "array",
              "items" => %{"type" => "string"}
            },
            "confidence_factors" => %{
              "type" => "object",
              "additionalProperties" => %{"type" => "number"}
            }
          },
          "description" => "Epistemic confidence split analysis"
        }
      }
    }
  end

  @doc """
  Returns the complete API contract specification.
  """
  def contract_specification do
    %{
      "version" => @api_version,
      "frozen_date" => @contract_frozen_date,
      "contract_status" => "FROZEN",
      "backwards_compatibility" => true,
      "deterministic_guarantee" => true,
      "performance_targets" => %{
        "lite_mode" => "< 2 seconds",
        "core_mode" => "< 10 seconds",
        "pro_mode" => "< 30 seconds"
      },
      "schemas" => %{
        "input" => input_schema(),
        "result" => result_schema()
      },
      "endpoints" => %{
        "analyze" => %{
          "method" => "POST",
          "path" => "/api/v1/analyze",
          "input_schema" => "CoreAnalysisInput",
          "output_schema" => "CoreAnalysisResult"
        }
      },
      "deprecation_policy" => "6 months notice required",
      "migration_guide_url" => "https://sparkline.app/docs/api/migration"
    }
  end

  @doc """
  Validates input data against the CORE schema.
  Returns {:ok, validated_data} or {:error, errors}.
  """
  def validate_input(data) do
    changeset = %CoreAnalysisInput{} |> CoreAnalysisInput.changeset(data)

    if changeset.valid? do
      {:ok, Ecto.Changeset.apply_changes(changeset)}
    else
      errors =
        Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
          Enum.reduce(opts, msg, fn {key, value}, acc ->
            String.replace(acc, "%{#{key}}", to_string(value))
          end)
        end)

      {:error, errors}
    end
  end

  @doc """
  Ensures the result structure conforms to the contract.
  """
  def validate_result(result) do
    # This would use ExJsonSchema in production
    # For now, we ensure the structure is correct
    required_fields = [:api_version, :analysis_mode, :deterministic_seed, :confidence_score]

    missing_fields = required_fields -- Map.keys(result)

    if Enum.empty?(missing_fields) do
      {:ok, Map.put(result, :api_version, @api_version)}
    else
      {:error, "Missing required fields: #{inspect(missing_fields)}"}
    end
  end

  @doc """
  Returns the OpenAPI 3.0 specification for the CORE API.
  """
  def openapi_spec do
    %{
      "openapi" => "3.0.0",
      "info" => %{
        "title" => "SPARKLINE CORE Analysis API",
        "version" => @api_version,
        "description" => "FROZEN API for SPARKLINE CORE engine - deterministic content analysis"
      },
      "servers" => [
        %{"url" => "https://api.sparkline.app", "description" => "Production"},
        %{"url" => "http://localhost:4000", "description" => "Development"}
      ],
      "paths" => %{
        "/api/v1/analyze" => %{
          "post" => %{
            "summary" => "Analyze content with CORE engine",
            "operationId" => "analyzeCORE",
            "tags" => ["Analysis"],
            "requestBody" => %{
              "required" => true,
              "content" => %{
                "application/json" => %{
                  "schema" => %{"$ref" => "#/components/schemas/CoreAnalysisInput"}
                }
              }
            },
            "responses" => %{
              "200" => %{
                "description" => "Analysis completed successfully",
                "content" => %{
                  "application/json" => %{
                    "schema" => %{"$ref" => "#/components/schemas/CoreAnalysisResult"}
                  }
                }
              },
              "400" => %{
                "description" => "Invalid input",
                "content" => %{
                  "application/json" => %{
                    "schema" => %{"$ref" => "#/components/schemas/Error"}
                  }
                }
              },
              "429" => %{
                "description" => "Rate limit exceeded"
              },
              "500" => %{
                "description" => "Internal server error"
              }
            }
          }
        }
      },
      "components" => %{
        "schemas" => %{
          "CoreAnalysisInput" => input_schema(),
          "CoreAnalysisResult" => result_schema(),
          "Error" => %{
            "type" => "object",
            "properties" => %{
              "error" => %{"type" => "string"},
              "details" => %{"type" => "object"}
            }
          }
        },
        "securitySchemes" => %{
          "ApiKey" => %{
            "type" => "apiKey",
            "in" => "header",
            "name" => "X-API-Key"
          }
        }
      },
      "security" => [%{"ApiKey" => []}]
    }
  end
end
