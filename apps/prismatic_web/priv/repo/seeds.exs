# Script for populating the database with sample operations data for testing
# Run with: mix run priv/repo/seeds.exs

import Ecto.Query

alias PrismaticWeb.Accounts.User
alias PrismaticWeb.Ops.Operation
alias PrismaticWeb.Repo

# Ensure we have a test user (Tomas Korcak)
user =
  Repo.get_by(User, email: "test@example.com") ||
    Repo.insert!(%User{
      id: Ecto.UUID.generate(),
      email: "test@example.com",
      inserted_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    })

IO.puts("✅ Test user created/found: #{user.email}")

# Ensure we have a guest user for unauthenticated sessions
guest_user =
  Repo.get_by(User, email: "guest@prismatic.local") ||
    Repo.insert!(%User{
      id: "00000000-0000-0000-0000-000000000001",  # Stable UUID for guest
      email: "guest@prismatic.local",
      hashed_password: nil,  # No password - cannot login directly
      password_reset_required: false,
      confirmed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> NaiveDateTime.truncate(:second),
      inserted_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    })

IO.puts("✅ Guest user created/found: #{guest_user.email} (ID: #{guest_user.id})")

# Sample Operations for Testing (10 operations across categories)
sample_operations = [
  # Navigation Operations
  %{
    name: "Quick Launch Pad - Production Test",
    description: "Real-time operation launcher with intelligent search and favorites",
    taxonomy: :white,
    classification_level: :public,
    operation_type: "quick_launch_pad",
    status: :pending,
    priority: :medium,
    created_by: user.id,
    tags: ["navigation", "launcher", "real_time"],
    metadata: %{
      test_data: true,
      real_functionality: true,
      backend_connected: true
    }
  },

  # Dashboard Operations
  %{
    name: "System Health Monitor - Live Test",
    description: "Real-time infrastructure monitoring with Chart.js integration",
    taxonomy: :white,
    classification_level: :internal,
    operation_type: "system_health_monitor",
    status: :in_progress,
    priority: :high,
    created_by: user.id,
    tags: ["dashboard", "monitoring", "charts", "real_time"],
    metadata: %{
      chart_type: "line",
      update_interval: 2000,
      metrics: ["cpu", "memory", "ops_per_second"]
    }
  },

  # White Ops
  %{
    name: "Open Source Intelligence Monitor",
    description: "Ethical public information aggregation and analysis",
    taxonomy: :white,
    classification_level: :public,
    operation_type: "open_source_monitor",
    status: :completed,
    priority: :medium,
    created_by: user.id,
    tags: ["osint", "public", "ethical"],
    metadata: %{
      sources: ["news_feeds", "academic_papers", "government_records"],
      compliance_verified: true
    }
  },

  # Gray Ops
  %{
    name: "Digital Footprint Analysis - Defensive",
    description: "Organization exposure assessment for defensive purposes",
    taxonomy: :gray,
    classification_level: :confidential,
    operation_type: "digital_footprint_analyzer",
    status: :pending,
    priority: :high,
    created_by: user.id,
    tags: ["reconnaissance", "defensive", "assessment"],
    metadata: %{
      scope: "internal_only",
      legal_approval: "pending"
    }
  },

  # Tactical Ops
  %{
    name: "Incident Commander - Emergency Response",
    description: "Active emergency response coordination system",
    taxonomy: :tactical,
    classification_level: :internal,
    operation_type: "incident_commander",
    status: :on_hold,
    priority: :critical,
    created_by: user.id,
    tags: ["emergency", "response", "coordination"],
    metadata: %{
      response_time_sla: "5_minutes",
      escalation_matrix: "defined"
    }
  },

  # Black Ops - Authorized Defensive Operations
  %{
    name: "Authorized Red-Team Campaign Q4 2025",
    description: "Legal adversary emulation with full audit trails and Supreme Coordinator oversight",
    taxonomy: :black,
    classification_level: :top_secret,
    operation_type: "authorized_red_team_campaign",
    status: :pending,
    priority: :critical,
    created_by: user.id,
    approval_required: true,
    multi_signature_required: true,
    legal_review_required: true,
    tags: ["red_team", "authorized", "defensive", "audit_trail"],
    metadata: %{
      legal_authorization: "pending",
      required_approvers: ["security_lead", "legal_counsel", "supreme_coordinator"],
      audit_requirements: "full_worm_retention",
      scope: "isolated_test_environment",
      compliance_level: "maximum"
    }
  },
  %{
    name: "Classified Incident Handling Protocol",
    description: "Secure evidence chain-of-custody for lawful requests with legal oversight",
    taxonomy: :black,
    classification_level: :top_secret,
    operation_type: "classified_incident_handling",
    status: :pending,
    priority: :emergency,
    created_by: user.id,
    approval_required: true,
    multi_signature_required: true,
    legal_review_required: true,
    tags: ["incident", "evidence", "chain_of_custody", "legal"],
    metadata: %{
      evidence_types: ["memory_dump", "log_archive", "configuration"],
      retention_period: "7_years",
      access_restrictions: "dual_approval_required",
      vault_encryption: "aes_256_gcm"
    }
  },
  %{
    name: "Lawful Assistance Coordinator",
    description: "Court/LE request compliance with proper authorization workflow",
    taxonomy: :black,
    classification_level: :secret,
    operation_type: "lawful_assistance_coordinator",
    status: :pending,
    priority: :high,
    created_by: user.id,
    approval_required: true,
    multi_signature_required: false,
    legal_review_required: true,
    tags: ["legal", "court_orders", "compliance"],
    metadata: %{
      jurisdiction_validation: "required",
      data_minimization: "enforced",
      delivery_method: "secure_channel"
    }
  },

  # Strategic Ops
  %{
    name: "Strategic Planning Framework 2025-2027",
    description: "Multi-year operational planning and resource allocation",
    taxonomy: :strategic,
    classification_level: :confidential,
    operation_type: "strategic_planner",
    status: :in_progress,
    priority: :medium,
    created_by: user.id,
    tags: ["planning", "strategic", "long_term"],
    metadata: %{
      planning_horizon: "3_years",
      resource_domains: ["technical", "human", "financial"]
    }
  },

  # Cognitive Ops
  %{
    name: "AI Model Orchestrator - Multi-Model Ensemble",
    description: "Coordinated AI model execution with bias detection",
    taxonomy: :cognitive,
    classification_level: :internal,
    operation_type: "ai_model_orchestrator",
    status: :completed,
    priority: :medium,
    created_by: user.id,
    tags: ["ai", "models", "orchestration", "bias_detection"],
    metadata: %{
      models: ["claude", "gpt4", "local_llm"],
      bias_checks: "enabled",
      ethical_ai_compliance: true
    }
  }
]

# Insert sample operations
Enum.each(sample_operations, fn attrs ->
  changeset = Operation.create_changeset(attrs)

  case Repo.insert(changeset) do
    {:ok, operation} ->
      IO.puts("✅ Created operation: #{operation.name} (#{operation.operation_type})")

    {:error, changeset} ->
      IO.puts("❌ Failed to create operation: #{attrs.name}")
      IO.inspect(changeset.errors)
  end
end)

IO.puts("\n🎯 Database seeded with #{length(sample_operations)} sample operations")
IO.puts("🔗 Test at: https://prismatic-prod.fly.dev/ops")
IO.puts("🔒 Black Ops at: https://prismatic-prod.fly.dev/ops/black")
IO.puts("👤 Test user: test@example.com")
