# Apps Registry Seeds
#
# This file seeds the apps_registry table with initial mini-applications
# that demonstrate the platform's integrated capabilities.

import Ecto.Query

alias PrismaticWeb.Repo
alias PrismaticWeb.Schemas.AppRegistry

# Clear existing seed data (development only)
if Mix.env() == :dev do
  Repo.delete_all(AppRegistry)
end

# 1. Ops Runner - Quick playbook execution interface
%AppRegistry{}
|> AppRegistry.create_changeset(%{
  slug: "ops-runner",
  name: "Ops Runner",
  summary: "Quick playbook execution interface for operational tasks",
  description: "Execute operational playbooks with real-time monitoring and comprehensive audit trails.",
  version: "1.0.0",
  status: "active",
  route: "/ops",
  icon: "hero-play-circle",
  tags: ["operations", "playbooks", "automation", "monitoring"],
  capabilities: ["ops", "monitoring"],
  classification_level: "internal",
  metadata: %{
    supported_taxonomies: ["white", "gray", "tactical", "strategic", "psychological", "cognitive", "black"],
    execution_modes: ["manual", "automated", "scheduled"],
    audit_level: "comprehensive"
  },
  config: %{
    max_concurrent_executions: 10,
    default_timeout_minutes: 30,
    enable_real_time_monitoring: true
  },
  is_featured: true,
  requires_auth: true
})
|> Repo.insert!()

# 2. Intel Brief - Report generation with metrics
%AppRegistry{}
|> AppRegistry.create_changeset(%{
  slug: "intel-brief",
  name: "Intel Brief",
  summary: "Intelligence report generation with comprehensive metrics and analysis",
  description: "Generate detailed intelligence briefs with automated analysis and metrics collection.",
  version: "1.0.0",
  status: "active",
  route: "/osint/brief",
  icon: "hero-document-text",
  tags: ["intelligence", "reports", "analysis", "osint"],
  capabilities: ["osint", "analytics", "intelligence"],
  classification_level: "confidential",
  metadata: %{
    report_formats: ["pdf", "html", "json", "markdown"],
    data_sources: ["osint", "agents", "blackboard"],
    analysis_types: ["threat", "opportunity", "risk", "trend"]
  },
  config: %{
    max_report_size_mb: 50,
    enable_auto_classification: true,
    default_retention_days: 90
  },
  is_featured: true,
  requires_auth: true
})
|> Repo.insert!()

# 3. Lean Playground - Redirects to /labs/lean
%AppRegistry{}
|> AppRegistry.create_changeset(%{
  slug: "lean-playground",
  name: "Lean Playground",
  summary: "Interactive Lean4 formal verification environment",
  description: "Sandbox environment for Lean4 formal verification and theorem proving.",
  version: "1.0.0",
  status: "active",
  route: "/labs/lean",
  icon: "hero-academic-cap",
  tags: ["lean4", "verification", "theorem-proving", "formal-methods"],
  capabilities: ["lean", "analytics"],
  classification_level: "internal",
  metadata: %{
    supported_lean_version: "4.0",
    execution_modes: ["interactive", "batch", "verification"],
    theorem_libraries: ["mathlib", "std", "custom"]
  },
  config: %{
    max_execution_time_seconds: 300,
    memory_limit_mb: 512,
    enable_theorem_caching: true
  },
  is_featured: true,
  is_beta: true,
  requires_auth: true
})
|> Repo.insert!()

# 4. Smalltalk Workspace - Redirects to /labs/smalltalk
%AppRegistry{}
|> AppRegistry.create_changeset(%{
  slug: "smalltalk-workspace",
  name: "Smalltalk Workspace",
  summary: "Cognitive modeling environment with Smalltalk integration",
  description: "Interactive Smalltalk environment for cognitive modeling and advanced reasoning.",
  version: "1.0.0",
  status: "active",
  route: "/labs/smalltalk",
  icon: "hero-cpu-chip",
  tags: ["smalltalk", "cognitive-modeling", "interactive", "repl"],
  capabilities: ["smalltalk", "analytics"],
  classification_level: "internal",
  metadata: %{
    smalltalk_dialect: "Pharo",
    cognitive_frameworks: ["object-oriented", "interactive", "reflective"],
    model_types: ["behavioral", "structural", "temporal"]
  },
  config: %{
    max_workspace_size_mb: 256,
    enable_model_persistence: true,
    auto_save_interval_minutes: 5
  },
  is_featured: true,
  is_beta: true,
  requires_auth: true
})
|> Repo.insert!()

# 5. OSINT Dashboard - Intelligence gathering interface
%AppRegistry{}
|> AppRegistry.create_changeset(%{
  slug: "osint-dashboard",
  name: "OSINT Dashboard",
  summary: "Comprehensive open source intelligence gathering interface",
  description: "Unified dashboard for OSINT operations with multi-source data collection.",
  version: "1.0.0",
  status: "active",
  route: "/osint",
  icon: "hero-magnifying-glass",
  tags: ["osint", "intelligence", "investigation", "dashboard"],
  capabilities: ["osint", "analytics", "intelligence", "monitoring"],
  classification_level: "confidential",
  metadata: %{
    data_sources: ["social", "web", "dns", "certificates", "whois"],
    investigation_types: ["person", "company", "domain", "email"],
    export_formats: ["json", "csv", "pdf", "xml"]
  },
  config: %{
    max_concurrent_investigations: 5,
    data_retention_days: 180,
    enable_real_time_feeds: true
  },
  is_featured: true,
  requires_auth: true
})
|> Repo.insert!()

# 6. Agent Coordinator - Society management interface
%AppRegistry{}
|> AppRegistry.create_changeset(%{
  slug: "agent-coordinator",
  name: "Agent Coordinator",
  summary: "Multi-agent society management and coordination interface",
  description: "Manage and coordinate agent societies with real-time monitoring.",
  version: "1.0.0",
  status: "active",
  route: "/agents",
  icon: "hero-users",
  tags: ["agents", "societies", "coordination", "management"],
  capabilities: ["coordination", "monitoring", "analytics"],
  classification_level: "internal",
  metadata: %{
    society_types: ["investigation", "analysis", "coordination", "validation"],
    agent_capabilities: ["reasoning", "analysis", "coordination", "validation"],
    coordination_patterns: ["hierarchical", "peer-to-peer", "consensus"]
  },
  config: %{
    max_society_size: 20,
    default_coordination_timeout_minutes: 15,
    enable_performance_tracking: true
  },
  is_featured: true,
  requires_auth: true
})
|> Repo.insert!()

IO.puts("✅ Seeded #{Repo.aggregate(AppRegistry, :count, :id)} applications in registry")

# Display seeded applications
apps = Repo.all(from(a in AppRegistry, order_by: a.name))

IO.puts("\n📱 Seeded Applications:")

Enum.each(apps, fn app ->
  capabilities_str = Enum.join(app.capabilities, ", ")
  IO.puts("  • #{app.name} (#{app.slug}) - #{capabilities_str} - #{app.route}")
end)

IO.puts("\n🎯 Featured Applications:")
featured_apps = Repo.all(from(a in AppRegistry, where: a.is_featured == true, order_by: a.name))

Enum.each(featured_apps, fn app ->
  IO.puts("  ⭐ #{app.name} - #{app.summary}")
end)

IO.puts("\n🧪 Beta Applications:")
beta_apps = Repo.all(from(a in AppRegistry, where: a.is_beta == true, order_by: a.name))

Enum.each(beta_apps, fn app ->
  IO.puts("  🚧 #{app.name} - #{app.summary}")
end)
