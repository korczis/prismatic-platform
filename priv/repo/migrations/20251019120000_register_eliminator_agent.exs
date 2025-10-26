defmodule Prismatic.Repo.Migrations.RegisterEliminatorAgent do
  @moduledoc """
  Migration to register the Eliminator agent in the agent registry.

  Creates database record for the knowledge auditor agent with full
  capabilities, configuration, and metadata.
  """

  use Ecto.Migration

  import Ecto.Query
  alias Prismatic.Repo

  def up do
    # Insert eliminator agent registration
    execute """
    INSERT INTO agent_registry (
      id,
      agent_key,
      name,
      type,
      status,
      version,
      capabilities,
      configuration,
      metadata,
      hierarchy_level,
      specialization_domain,
      total_executions,
      successful_executions,
      failed_executions,
      inserted_at,
      updated_at
    ) VALUES (
      gen_random_uuid(),
      'eliminator',
      'Knowledge Auditor (Eliminator)',
      'domain_specialist',
      'active',
      '1.0.0',
      '#{Jason.encode!(%{
        "knowledge_audit" => %{
          "enabled" => true,
          "description" => "Systematic audit of knowledge sources for discrepancies",
          "complexity" => "high"
        },
        "conflict_detection" => %{
          "enabled" => true,
          "description" => "Detect contradictions and inconsistencies in knowledge",
          "types" => ["CONTRADICTION", "DUPLICATE_WITH_VARIANCE", "STALE_VERSION", "AMBIGUITY", "MISSING_PROCEDURE_STEP"]
        },
        "author_coordination" => %{
          "enabled" => true,
          "description" => "Coordinate with human authors for conflict resolution",
          "protocols" => ["ask-author", "decision-log", "approval-tracking"]
        },
        "report_generation" => %{
          "enabled" => true,
          "description" => "Generate comprehensive audit reports with signed attestation",
          "formats" => ["JSON", "structured-log", "diff-operations"]
        },
        "persistence_management" => %{
          "enabled" => true,
          "description" => "Manage persistent state and audit trail",
          "features" => ["state-versioning", "rollback-support", "integrity-verification"]
        }
      })}',
      '#{Jason.encode!(%{
        "execution" => %{
          "timeout_ms" => 600_000,
          "max_concurrent_executions" => 1,
          "retry_attempts" => 3,
          "backoff_strategy" => "exponential"
        },
        "policy_defaults" => %{
          "require_author_confirmation" => true,
          "severity_threshold" => "medium",
          "max_questions" => 20,
          "language" => "en"
        },
        "performance" => %{
          "telemetry_enabled" => true,
          "detailed_logging" => true,
          "progress_tracking" => true,
          "performance_profiling" => true
        },
        "integration" => %{
          "mcp_enabled" => true,
          "blackboard_integration" => true,
          "agent_coordination" => true,
          "registry_auto_registration" => true
        }
      })}',
      '#{Jason.encode!(%{
        "lifecycle" => %{
          "phases" => ["INGEST", "DETECT", "CLARIFY", "COMMIT"],
          "phase_descriptions" => %{
            "INGEST" => "Extract atomic claims from knowledge sources",
            "DETECT" => "Identify conflicts and discrepancies between claims",
            "CLARIFY" => "Engage author via ask-author protocol for resolution",
            "COMMIT" => "Apply approved changes and persist audit trail"
          }
        },
        "classification" => %{
          "authority_level" => "domain_specialist",
          "coordination_capability" => "high",
          "autonomous_operation" => "medium",
          "human_interaction_required" => true
        },
        "technical_specs" => %{
          "implementation_language" => "elixir",
          "otp_pattern" => "genserver",
          "behaviour_compliance" => ["PrismaticCore.Behaviour.Agent"],
          "supervision_strategy" => "one_for_one",
          "restart_strategy" => "permanent"
        },
        "usage_patterns" => %{
          "typical_execution_time_ms" => 5000,
          "memory_usage_estimate_mb" => 50,
          "cpu_intensity" => "medium",
          "io_requirements" => "high"
        }
      })}',
      3,
      'knowledge_management',
      0,
      0,
      0,
      NOW(),
      NOW()
    )
    """

    # Create indices for efficient querying
    execute """
    CREATE INDEX IF NOT EXISTS idx_agent_registry_eliminator_lookup
    ON agent_registry (agent_key, status)
    WHERE agent_key = 'eliminator'
    """

    execute """
    CREATE INDEX IF NOT EXISTS idx_agent_registry_domain_specialist
    ON agent_registry (type, specialization_domain, status)
    WHERE type = 'domain_specialist'
    """
  end

  def down do
    # Remove indices
    execute "DROP INDEX IF EXISTS idx_agent_registry_eliminator_lookup"
    execute "DROP INDEX IF EXISTS idx_agent_registry_domain_specialist"

    # Remove eliminator agent registration
    execute "DELETE FROM agent_registry WHERE agent_key = 'eliminator'"
  end
end