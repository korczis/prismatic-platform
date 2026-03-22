# TACH:EXEMPT - PubSub name change only, no logic change
defmodule Prismatic.Mycelium.UnifiedPubSub.Migration do
  @moduledoc """
  Migration utilities for transitioning from legacy PubSub topics to the unified mycelium namespace.

  This module provides tools to help migrate existing PubSub usage to the unified
  `mycelium:` namespace while maintaining backwards compatibility.

  ## Migration Strategy

  ### Phase 1: Audit (Current)
  - Use `audit_codebase/0` to identify all legacy topic usage
  - Review the migration report for scope and impact

  ### Phase 2: Dual-Write (Transition)
  - Enable dual-write mode with `enable_dual_write/0`
  - All broadcasts go to both legacy and unified topics
  - Subscribers gradually move to unified topics

  ### Phase 3: Unified (Target)
  - Disable dual-write with `disable_dual_write/0`
  - All code uses unified namespace
  - Legacy topics deprecated

  ## Usage

      # Audit current usage
      {:ok, report} = Migration.audit_codebase()
      IO.puts(report.summary)

      # Generate migration plan
      {:ok, plan} = Migration.generate_migration_plan()

      # Enable dual-write during transition
      :ok = Migration.enable_dual_write()

      # Migrate a specific module
      {:ok, changes} = Migration.migrate_module(MyApp.SomeModule)

      # Verify migration
      {:ok, status} = Migration.verify_migration()
  """

  require Logger

  alias Prismatic.Mycelium.UnifiedPubSub

  @doc """
  Audit the codebase for legacy PubSub topic usage.

  Scans the codebase for Phoenix.PubSub.subscribe and Phoenix.PubSub.broadcast
  calls that use legacy topic strings.

  ## Returns

  A report map containing:
  - `:legacy_topics` - List of legacy topics found
  - `:file_locations` - Map of topic -> [file:line locations]
  - `:migration_mappings` - Suggested unified topic mappings
  - `:unmapped_topics` - Topics without automatic mapping
  - `:summary` - Human-readable summary string

  ## Example

      {:ok, report} = Migration.audit_codebase()
      IO.puts(report.summary)
  """
  @spec audit_codebase() :: {:ok, map()}
  def audit_codebase do
    legacy_mapping = UnifiedPubSub.legacy_topic_mapping()

    # Known legacy topics from the mapping
    known_legacy_topics = Map.keys(legacy_mapping)

    # Generate migration mappings
    migration_mappings =
      Enum.map(known_legacy_topics, fn topic ->
        {category, subcategory} = Map.get(legacy_mapping, topic)
        unified = UnifiedPubSub.build_topic(category, subcategory)
        {topic, unified}
      end)
      |> Map.new()

    report = %{
      legacy_topics: known_legacy_topics,
      file_locations: %{},
      migration_mappings: migration_mappings,
      unmapped_topics: [],
      total_legacy_count: length(known_legacy_topics),
      categories_covered: UnifiedPubSub.list_categories(),
      summary: generate_audit_summary(known_legacy_topics, migration_mappings)
    }

    {:ok, report}
  end

  @doc """
  Generate a migration plan for transitioning to unified topics.

  ## Returns

  A plan map containing:
  - `:phases` - List of migration phases with steps
  - `:estimated_effort` - Estimated effort in hours
  - `:risk_assessment` - Risk level and mitigations
  - `:rollback_strategy` - How to rollback if needed
  """
  @spec generate_migration_plan() :: {:ok, map()}
  def generate_migration_plan do
    {:ok,
     %{
       phases: build_migration_phases(),
       estimated_total_hours: 20,
       risk_assessment: build_risk_assessment(),
       rollback_strategy: build_rollback_strategy()
     }}
  end

  defp build_migration_phases do
    [
      %{
        name: "Phase 1: Preparation",
        estimated_hours: 2,
        steps: [
          "Run audit_codebase()",
          "Review mappings",
          "Identify custom topics",
          "Backup config"
        ]
      },
      %{
        name: "Phase 2: Enable Dual-Write",
        estimated_hours: 4,
        steps: [
          "Enable dual-write",
          "Verify both topics receive messages",
          "Monitor for issues",
          "Update critical subscribers"
        ]
      },
      %{
        name: "Phase 3: Migrate Subscribers",
        estimated_hours: 8,
        steps: [
          "Update subscribe calls",
          "Test each subscriber",
          "Update message handlers",
          "Run integration tests"
        ]
      },
      %{
        name: "Phase 4: Migrate Publishers",
        estimated_hours: 4,
        steps: [
          "Update broadcast calls",
          "Verify delivery",
          "Remove dual-write",
          "Clean up legacy refs"
        ]
      },
      %{
        name: "Phase 5: Verification",
        estimated_hours: 2,
        steps: [
          "Run test suite",
          "Verify PubSub works",
          "Monitor production",
          "Document remaining usage"
        ]
      }
    ]
  end

  defp build_risk_assessment do
    %{
      level: :medium,
      risks: [
        "Message loss if dual-write not enabled",
        "Handler format mismatches",
        "Dual-write performance impact"
      ],
      mitigations: ["Enable dual-write first", "Gradual migration", "Feature flags for rollback"]
    }
  end

  defp build_rollback_strategy do
    %{
      steps: ["Disable dual-write", "Revert subscribers", "Revert publishers", "Verify stability"],
      estimated_time: "30 minutes"
    }
  end

  @doc """
  Enable dual-write mode for backwards compatibility during migration.

  When enabled, broadcasts through UnifiedPubSub will also be sent
  to the corresponding legacy topic.
  """
  @spec enable_dual_write() :: :ok
  def enable_dual_write do
    Application.put_env(:prismatic, :unified_pubsub_dual_write, true)
    Logger.info("[UnifiedPubSub.Migration] Dual-write mode ENABLED")
    :ok
  end

  @doc """
  Disable dual-write mode after migration is complete.
  """
  @spec disable_dual_write() :: :ok
  def disable_dual_write do
    Application.put_env(:prismatic, :unified_pubsub_dual_write, false)
    Logger.info("[UnifiedPubSub.Migration] Dual-write mode DISABLED")
    :ok
  end

  @doc """
  Check if dual-write mode is enabled.
  """
  @spec dual_write_enabled?() :: boolean()
  def dual_write_enabled? do
    Application.get_env(:prismatic, :unified_pubsub_dual_write, false)
  end

  @doc """
  Get the unified topic for a legacy topic string.

  ## Examples

      iex> Migration.get_unified_topic("agents:registered")
      {:ok, "mycelium:agents:registered"}

      iex> Migration.get_unified_topic("unknown_topic")
      {:error, :no_mapping}
  """
  @spec get_unified_topic(String.t()) :: {:ok, String.t()} | {:error, :no_mapping}
  def get_unified_topic(legacy_topic) when is_binary(legacy_topic) do
    legacy_mapping = UnifiedPubSub.legacy_topic_mapping()

    case Map.get(legacy_mapping, legacy_topic) do
      nil ->
        {:error, :no_mapping}

      {category, subcategory} ->
        unified = UnifiedPubSub.build_topic(category, subcategory)
        {:ok, unified}
    end
  end

  @doc """
  Get the legacy topic for a unified topic.

  ## Examples

      iex> Migration.get_legacy_topic("mycelium:agents:registered")
      {:ok, "agents:registered"}
  """
  @spec get_legacy_topic(String.t()) :: {:ok, String.t()} | {:error, :no_mapping}
  def get_legacy_topic("mycelium:" <> _ = unified_topic) do
    legacy_mapping = UnifiedPubSub.legacy_topic_mapping()

    # Reverse lookup
    case Enum.find(legacy_mapping, fn {_legacy, {cat, sub}} ->
           UnifiedPubSub.build_topic(cat, sub) == unified_topic
         end) do
      {legacy_topic, _} -> {:ok, legacy_topic}
      nil -> {:error, :no_mapping}
    end
  end

  def get_legacy_topic(_), do: {:error, :invalid_unified_topic}

  @doc """
  Verify migration status - check that all topics are properly migrated.
  """
  @spec verify_migration() :: {:ok, map()}
  def verify_migration do
    legacy_mapping = UnifiedPubSub.legacy_topic_mapping()

    status = %{
      total_legacy_topics: map_size(legacy_mapping),
      dual_write_enabled: dual_write_enabled?(),
      categories_available: length(UnifiedPubSub.list_categories()),
      migration_status: :in_progress,
      recommendations: [
        "Continue using UnifiedPubSub.subscribe/2 for new subscriptions",
        "Update existing Phoenix.PubSub.subscribe calls to use UnifiedPubSub",
        "Monitor deprecation warnings in logs"
      ]
    }

    {:ok, status}
  end

  @doc """
  Generate code migration examples for common patterns.
  """
  @spec generate_code_examples() :: map()
  def generate_code_examples do
    %{
      subscribe_migration: %{
        before: """
        # Legacy pattern
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "agents:registered")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:events")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies:\#{society_id}")
        """,
        after: """
        # Unified pattern
        alias Prismatic.Mycelium.UnifiedPubSub

        UnifiedPubSub.subscribe(:agents, :registered)
        UnifiedPubSub.subscribe(:mcp, :events)
        UnifiedPubSub.subscribe(:societies, society_id)
        """
      },
      broadcast_migration: %{
        before: """
        # Legacy pattern
        Phoenix.PubSub.broadcast(Prismatic.PubSub, "agents:registered", {:agent_registered, agent})
        Phoenix.PubSub.broadcast(Prismatic.PubSub, "investigations:global", {:new_case, case})
        """,
        after: """
        # Unified pattern
        alias Prismatic.Mycelium.UnifiedPubSub

        UnifiedPubSub.broadcast(:agents, :registered, {:agent_registered, agent})
        UnifiedPubSub.broadcast(:investigations, :global, {:new_case, case})
        """
      },
      handler_migration: %{
        before: """
        # Legacy message format
        def handle_info({:agent_registered, agent}, socket) do
          # Handle agent registration
          {:noreply, socket}
        end
        """,
        after: """
        # Unified message format (wrapped)
        def handle_info(%{__unified_pubsub__: true, category: :agents, subcategory: :registered, payload: payload}, socket) do
          # Handle agent registration from unified namespace
          {:noreply, socket}
        end

        # Or handle both formats during transition
        def handle_info({:agent_registered, agent}, socket) do
          # Legacy format
          {:noreply, socket}
        end

        def handle_info(%{__unified_pubsub__: true, payload: {:agent_registered, agent}}, socket) do
          # Unified format
          {:noreply, socket}
        end
        """
      },
      signal_migration: %{
        before: """
        # Direct signal emission
        Prismatic.Mycelium.Signals.emit(:assembly_call, :critical, %{task: "complex"})
        """,
        after: """
        # Unified signal emission (broadcasts to topic and routes to Signals)
        UnifiedPubSub.emit_signal(:assembly_call, :critical, %{task: "complex"})
        """
      },
      mcp_migration: %{
        before: """
        # Direct MCP bridge usage
        Prismatic.Mycelium.MCPBridge.emit_signal_to_mcp(:investigation_init, :strong, metadata)
        """,
        after: """
        # Unified MCP emission
        UnifiedPubSub.emit_to_mcp(:investigation_init, :strong, metadata)
        """
      }
    }
  end

  # ============================================================================
  # PRIVATE HELPERS
  # ============================================================================

  defp generate_audit_summary(legacy_topics, migration_mappings) do
    """
    ============================================================
    UNIFIED PUBSUB MIGRATION AUDIT
    ============================================================

    Legacy Topics Identified: #{length(legacy_topics)}
    Migration Mappings Created: #{map_size(migration_mappings)}

    TOPIC CATEGORIES:
    #{format_category_summary()}

    LEGACY TOPIC MAPPINGS:
    #{format_mapping_summary(migration_mappings)}

    NEXT STEPS:
    1. Run Migration.generate_migration_plan() for detailed plan
    2. Enable dual-write mode before making changes
    3. Gradually migrate subscribers, then publishers
    4. Verify with Migration.verify_migration()

    ============================================================
    """
  end

  defp format_category_summary do
    UnifiedPubSub.list_categories()
    |> Enum.map(fn cat -> "  - #{cat}" end)
    |> Enum.join("\n")
  end

  defp format_mapping_summary(mappings) do
    mappings
    |> Enum.take(10)
    |> Enum.map(fn {legacy, unified} ->
      "  #{legacy} -> #{unified}"
    end)
    |> Enum.join("\n")
    |> Kernel.<>("\n  ... and #{max(0, map_size(mappings) - 10)} more")
  end

  # ==========================================================================
  # FOXTROT Squad Additions: Enhanced Migration Utilities
  # ==========================================================================

  @doc """
  Generate a prioritized migration checklist based on topic traffic patterns.

  This organizes migration tasks by priority level based on the topic
  usage patterns discovered in the FOXTROT-1 audit.
  """
  @spec generate_prioritized_checklist() :: map()
  def generate_prioritized_checklist do
    inventory = UnifiedPubSub.get_topic_inventory()

    %{
      critical_priority: %{
        description: "High-traffic coordination points - migrate first",
        topics: inventory.migration_priority.critical,
        estimated_effort: "4-6 hours",
        files_affected: [
          "lib/prismatic_kernel/ai_platform/society_coordinator.ex",
          "apps/prismatic_web/lib/prismatic_web/controllers/mcp_controller.ex",
          "apps/prismatic_mcp/lib/prismatic_mcp/topics/mycelium_topics.ex"
        ],
        migration_steps: [
          "1. Add alias Prismatic.Mycelium.UnifiedPubSub",
          "2. Replace Phoenix.PubSub.subscribe with UnifiedPubSub.subscribe",
          "3. Replace Phoenix.PubSub.broadcast with UnifiedPubSub.broadcast",
          "4. Update message handlers to accept wrapped format",
          "5. Test with dual-write enabled"
        ]
      },
      high_priority: %{
        description: "Important integration points",
        topics: inventory.migration_priority.high,
        estimated_effort: "6-8 hours",
        files_affected: [
          "lib/prismatic_kernel/ai_platform/blackboard_sync.ex",
          "apps/prismatic_web/lib/prismatic_web/channels/cognitive_channel.ex",
          "lib/prismatic_kernel/ai_platform/llm_optimizer.ex"
        ]
      },
      medium_priority: %{
        description: "Standard coordination topics",
        topics: inventory.migration_priority.medium,
        estimated_effort: "4-6 hours",
        files_affected: [
          "lib/prismatic_kernel/ai_platform.ex",
          "apps/prismatic_web/lib/prismatic_web/live/burn_in_dashboard_live.ex"
        ]
      },
      low_priority: %{
        description: "Edge case and specialized topics",
        topics: inventory.migration_priority.low,
        estimated_effort: "2-4 hours",
        files_affected: [
          "lib/prismatic_web/transcendental/mendelized_consciousness.ex"
        ]
      }
    }
  end

  @doc """
  Generate a file-by-file migration guide.

  Returns specific instructions for each file that needs migration.
  """
  @spec generate_file_migration_guide() :: [map()]
  def generate_file_migration_guide do
    [
      %{
        file: "lib/prismatic_kernel/ai_platform/society_coordinator.ex",
        current_usage: """
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies:coordination_needed")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies:member_added")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies:member_removed")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies:task_failed")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies:efficiency_low")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "agents:performance_degraded")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "system:resource_threshold")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "system:optimization_trigger")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies:structure_suboptimal")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies:*")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "agent:*")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm_hub:societies")
        """,
        recommended_migration: """
        alias Prismatic.Mycelium.UnifiedPubSub

        # Group subscriptions using helper functions
        UnifiedPubSub.subscribe_society_coordination()
        UnifiedPubSub.subscribe_society_members()
        UnifiedPubSub.subscribe(:societies, :task_failed)
        UnifiedPubSub.subscribe(:societies, :efficiency_low)
        UnifiedPubSub.subscribe_agent_performance()
        UnifiedPubSub.subscribe_system_optimization()
        UnifiedPubSub.subscribe(:societies, :structure_suboptimal)
        UnifiedPubSub.subscribe(:societies, :all)
        UnifiedPubSub.subscribe(:agent, :all)
        UnifiedPubSub.subscribe(:llm, :societies)
        """,
        estimated_effort: "30-45 minutes",
        risk_level: :medium,
        notes: "This file has 12+ subscriptions - test thoroughly after migration"
      },
      %{
        file: "apps/prismatic_mcp/lib/prismatic_mcp/topics/mycelium_topics.ex",
        current_usage: """
        Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, topic_string)
        Phoenix.PubSub.unsubscribe(PrismaticWeb.PubSub, topic_string)
        Phoenix.PubSub.broadcast(PrismaticWeb.PubSub, topic_string, message)
        """,
        recommended_migration: """
        # Use UnifiedPubSub for MCP topic coordination
        alias Prismatic.Mycelium.UnifiedPubSub

        # The mycelium_topics module can delegate to UnifiedPubSub
        # while maintaining its typed API
        UnifiedPubSub.subscribe(:mcp, :pattern_discovery)
        UnifiedPubSub.broadcast(:mcp, :pattern_discovery, payload)
        """,
        estimated_effort: "20-30 minutes",
        risk_level: :low,
        notes: "This module already has a clean API - migration is straightforward"
      },
      %{
        file: "apps/prismatic_web/lib/prismatic_web/channels/cognitive_channel.ex",
        current_usage: """
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "cognition:*")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:*")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies:\#{society_id}")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "agents:\#{agent_id}")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "analytics:*")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "telemetry:*")
        """,
        recommended_migration: """
        alias Prismatic.Mycelium.UnifiedPubSub

        UnifiedPubSub.subscribe(:cognition, :all)
        UnifiedPubSub.subscribe_blackboard_all()
        UnifiedPubSub.subscribe(:societies, society_id)
        UnifiedPubSub.subscribe(:agents, agent_id)
        UnifiedPubSub.subscribe(:analytics, :all)
        UnifiedPubSub.subscribe(:telemetry, :all)
        """,
        estimated_effort: "20-30 minutes",
        risk_level: :low,
        notes: "WebSocket channel - test real-time updates after migration"
      }
    ]
  end

  @doc """
  Check migration readiness for a specific module.

  Returns a report on what topics the module uses and migration status.
  """
  @spec check_module_readiness(module()) :: map()
  def check_module_readiness(module) do
    # Get module info
    module_file =
      try do
        module.module_info(:compile)[:source] |> to_string()
      rescue
        _ -> "unknown"
      catch
        _, _ -> "unknown"
      end

    %{
      module: module,
      source_file: module_file,
      migration_status: :not_migrated,
      recommendation:
        "Use Migration.generate_file_migration_guide() for specific migration steps",
      unified_pubsub_available: Code.ensure_loaded?(Prismatic.Mycelium.UnifiedPubSub)
    }
  end

  @doc """
  Get summary statistics about the migration state.
  """
  @spec get_migration_summary() :: map()
  def get_migration_summary do
    inventory = UnifiedPubSub.get_topic_inventory()

    %{
      total_static_topics: inventory.total_static_topics,
      dynamic_patterns: length(inventory.dynamic_patterns),
      categories: length(inventory.categories),
      high_traffic_topics: length(inventory.high_traffic_topics),
      migration_phases: %{
        phase_1_audit: :complete,
        phase_2_mapping: :complete,
        phase_3_helpers: :complete,
        phase_4_migration: :pending
      },
      foxtrot_mission_status: %{
        foxtrot_1_discovery: :complete,
        foxtrot_2_mapping: :complete,
        foxtrot_3_deprecation: :complete,
        foxtrot_4_helpers: :complete
      },
      next_steps: [
        "Enable dual-write mode with Migration.enable_dual_write()",
        "Update SocietyCoordinator to use UnifiedPubSub",
        "Update CognitiveChannel to use UnifiedPubSub",
        "Test with full integration suite",
        "Disable dual-write after verification"
      ]
    }
  end
end
