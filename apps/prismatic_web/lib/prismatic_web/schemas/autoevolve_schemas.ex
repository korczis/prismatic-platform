defmodule PrismaticWeb.Schemas.AutoevolveSchemas do
  @moduledoc """
  OpenAPI schemas for the AutoEvolve API.

  Provides complete schema definitions for autonomous self-evolving development
  with genetic algorithms, Mendelian patterns, and mycelial network propagation.
  """

  alias OpenApiSpex.Schema

  require OpenApiSpex

  # ===========================================================================
  # Status Schemas
  # ===========================================================================

  defmodule StatusResponse do
    @moduledoc """
    AutoEvolve system status response.
    """

    OpenApiSpex.schema(%{
      title: "AutoevolveStatusResponse",
      description: "Current status of the AutoEvolve system",
      type: :object,
      properties: %{
        status: %Schema{
          type: :string,
          enum: ["active", "inactive", "evolving", "paused"],
          description: "Current system status"
        },
        generation: %Schema{
          type: :integer,
          minimum: 1,
          description: "Current evolutionary generation"
        },
        last_evolution: %Schema{
          type: :string,
          format: :"date-time",
          description: "Timestamp of last evolution cycle"
        },
        improvements: %Schema{
          type: :integer,
          minimum: 0,
          description: "Total improvements in current generation"
        },
        quality_score: %Schema{
          type: :integer,
          minimum: 0,
          maximum: 100,
          description: "Current platform quality score"
        },
        mycelial_coverage: %Schema{
          type: :number,
          format: :float,
          minimum: 0,
          maximum: 1,
          description: "Percentage of agents with mycelial DNA"
        },
        genetic_diversity: %Schema{
          type: :number,
          format: :float,
          minimum: 0,
          maximum: 1,
          description: "Genetic diversity index"
        },
        active_patterns: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Currently active evolution patterns"
        }
      },
      required: [:status, :generation, :quality_score],
      example: %{
        "status" => "active",
        "generation" => 4,
        "last_evolution" => "2025-12-26T10:00:00Z",
        "improvements" => 15,
        "quality_score" => 100,
        "mycelial_coverage" => 0.978,
        "genetic_diversity" => 0.85,
        "active_patterns" => ["cascade", "mendelize", "mycelialize"]
      }
    })
  end

  # ===========================================================================
  # Request Schemas
  # ===========================================================================

  defmodule EvolveRequest do
    @moduledoc """
    Request to trigger an evolution cycle.
    """

    OpenApiSpex.schema(%{
      title: "EvolveRequest",
      description: "Request to trigger an evolution cycle",
      type: :object,
      properties: %{
        target: %Schema{
          type: :string,
          description: "Target for evolution (e.g., 'quality_gates', 'agents', 'all')"
        },
        strategy: %Schema{
          type: :string,
          enum: ["genetic", "cascade", "mendel", "mycelial", "mega"],
          description: "Evolution strategy to use"
        },
        options: %Schema{
          type: :object,
          properties: %{
            max_generations: %Schema{type: :integer, minimum: 1, maximum: 100},
            mutation_rate: %Schema{type: :number, format: :float, minimum: 0, maximum: 1},
            fitness_threshold: %Schema{type: :number, format: :float, minimum: 0, maximum: 1},
            dry_run: %Schema{type: :boolean, description: "Simulate without applying changes"}
          }
        }
      },
      example: %{
        "target" => "quality_gates",
        "strategy" => "genetic",
        "options" => %{
          "max_generations" => 10,
          "mutation_rate" => 0.1,
          "fitness_threshold" => 0.95,
          "dry_run" => false
        }
      }
    })
  end

  defmodule AnalyzeRequest do
    @moduledoc """
    Request to analyze evolution opportunities.
    """

    OpenApiSpex.schema(%{
      title: "AnalyzeRequest",
      description: "Request to analyze codebase for evolution opportunities",
      type: :object,
      properties: %{
        scope: %Schema{
          type: :string,
          enum: ["full", "agents", "schemas", "controllers", "tests"],
          description: "Scope of analysis"
        },
        depth: %Schema{
          type: :string,
          enum: ["shallow", "deep", "comprehensive"],
          description: "Analysis depth"
        }
      },
      example: %{
        "scope" => "agents",
        "depth" => "comprehensive"
      }
    })
  end

  # ===========================================================================
  # Response Schemas
  # ===========================================================================

  defmodule EvolveResponse do
    @moduledoc """
    Response from an evolution cycle.
    """

    OpenApiSpex.schema(%{
      title: "EvolveResponse",
      description: "Result of an evolution cycle",
      type: :object,
      properties: %{
        session_id: %Schema{type: :string, description: "Evolution session ID"},
        status: %Schema{
          type: :string,
          enum: ["completed", "running", "failed"],
          description: "Evolution status"
        },
        generation: %Schema{type: :integer, description: "Generation number"},
        improvements: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              type: %Schema{type: :string},
              target: %Schema{type: :string},
              description: %Schema{type: :string},
              fitness_delta: %Schema{type: :number, format: :float}
            }
          }
        },
        metrics: %Schema{
          type: :object,
          properties: %{
            fitness_before: %Schema{type: :number, format: :float},
            fitness_after: %Schema{type: :number, format: :float},
            mutations_applied: %Schema{type: :integer},
            duration_ms: %Schema{type: :integer}
          }
        },
        timestamp: %Schema{type: :string, format: :"date-time"}
      },
      required: [:session_id, :status],
      example: %{
        "session_id" => "evo-20251226-001",
        "status" => "completed",
        "generation" => 5,
        "improvements" => [
          %{
            "type" => "quality_gate",
            "target" => "dialyzer",
            "description" => "Resolved type mismatch in controller",
            "fitness_delta" => 0.02
          }
        ],
        "metrics" => %{
          "fitness_before" => 0.98,
          "fitness_after" => 1.0,
          "mutations_applied" => 3,
          "duration_ms" => 15_000
        },
        "timestamp" => "2025-12-26T10:30:00Z"
      }
    })
  end

  defmodule AnalyzeResponse do
    @moduledoc """
    Response from analysis.
    """

    OpenApiSpex.schema(%{
      title: "AnalyzeResponse",
      description: "Result of evolution opportunity analysis",
      type: :object,
      properties: %{
        opportunities: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              id: %Schema{type: :string},
              type: %Schema{type: :string},
              priority: %Schema{type: :string, enum: ["low", "medium", "high", "critical"]},
              description: %Schema{type: :string},
              estimated_fitness_gain: %Schema{type: :number, format: :float},
              affected_files: %Schema{type: :array, items: %Schema{type: :string}}
            }
          }
        },
        summary: %Schema{
          type: :object,
          properties: %{
            total_opportunities: %Schema{type: :integer},
            high_priority_count: %Schema{type: :integer},
            estimated_total_gain: %Schema{type: :number, format: :float}
          }
        }
      }
    })
  end

  defmodule AgentsResponse do
    @moduledoc """
    Response listing evolved agents.
    """

    OpenApiSpex.schema(%{
      title: "EvolvedAgentsResponse",
      description: "List of agents with evolutionary metadata",
      type: :object,
      properties: %{
        agents: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              id: %Schema{type: :string},
              name: %Schema{type: :string},
              generation: %Schema{type: :integer},
              fitness: %Schema{type: :number, format: :float},
              dna_signature: %Schema{type: :string},
              mycelial_status: %Schema{type: :string, enum: ["connected", "propagating", "isolated"]}
            }
          }
        },
        total: %Schema{type: :integer}
      }
    })
  end

  defmodule TrinityResponse do
    @moduledoc """
    Trinity Bridge validation status.
    """

    OpenApiSpex.schema(%{
      title: "TrinityResponse",
      description: "Trinity Bridge validation status",
      type: :object,
      properties: %{
        status: %Schema{type: :string, enum: ["valid", "invalid", "pending"]},
        layers: %Schema{
          type: :object,
          properties: %{
            structural: %Schema{type: :string, enum: ["pass", "fail", "pending"]},
            logical: %Schema{type: :string, enum: ["pass", "fail", "pending"]},
            formal: %Schema{type: :string, enum: ["pass", "fail", "pending"]}
          }
        },
        last_validation: %Schema{type: :string, format: :"date-time"}
      }
    })
  end
end
