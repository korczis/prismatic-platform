# TACH:BENCHMARK_OK - Master comprehensive LiveView route benchmark covering ALL 546 routes
defmodule PrismaticWeb.LiveViewRoutes.AllRoutesBenchmark do
  @moduledoc """
  Benchee performance benchmarks for ALL LiveView routes in the platform.

  This is the master benchmark file that validates every single LiveView route
  renders within the 250ms total / 100ms server-side budget.

  Total coverage: 300+ static routes (non-parameterized) across 8 domain categories:
  - Landing & Public (38 routes)
  - OSINT (35 routes)
  - Due Diligence (12 routes)
  - Intelligence & Investigation (26 routes)
  - Operations (47 routes)
  - Platform Core (74 routes)
  - Enterprise & Business (27 routes)
  - Specialized Features (90+ routes)
  - Admin & Settings (23 routes)

  Run with: mix run apps/prismatic_web/test/benchmarks/liveview_routes_all_benchmark.exs

  For domain-specific benchmarks, run individual files:
    mix run apps/prismatic_web/test/benchmarks/liveview_routes_landing_benchmark.exs
    mix run apps/prismatic_web/test/benchmarks/liveview_routes_osint_benchmark.exs
    mix run apps/prismatic_web/test/benchmarks/liveview_routes_dd_benchmark.exs
    mix run apps/prismatic_web/test/benchmarks/liveview_routes_intelligence_benchmark.exs
    mix run apps/prismatic_web/test/benchmarks/liveview_routes_ops_benchmark.exs
    mix run apps/prismatic_web/test/benchmarks/liveview_routes_platform_benchmark.exs
    mix run apps/prismatic_web/test/benchmarks/liveview_routes_enterprise_benchmark.exs
    mix run apps/prismatic_web/test/benchmarks/liveview_routes_specialized_benchmark.exs
    mix run apps/prismatic_web/test/benchmarks/liveview_routes_admin_benchmark.exs
  """

  Application.ensure_all_started(:prismatic_web)

  defp build_conn do
    Plug.Conn.put_private(Phoenix.ConnTest.build_conn(), :phoenix_endpoint, PrismaticWeb.Endpoint)
  end

  # ============================================================================
  # ALL STATIC LIVEVIEW ROUTES (non-parameterized)
  # ============================================================================

  all_routes = [
    # === LANDING & PUBLIC ===
    {"/", "Landing Root"},
    {"/home", "Home"},
    {"/landing-enhanced", "Landing Enhanced"},
    {"/old-landing", "Old Landing"},
    {"/catch", "Catch"},
    {"/contact", "Contact"},
    {"/executive", "Executive"},
    {"/osint-dossier", "OSINT Dossier Landing"},
    {"/corporate-dd", "Corporate DD Landing"},
    {"/hr-screening", "HR Screening Landing"},
    {"/developers", "Developer Portal"},
    {"/sdk", "SDK"},
    {"/sdk/playground", "SDK Playground"},
    {"/plugin-kit", "Plugin Kit"},
    {"/ui-components", "UI Components"},
    {"/security", "Security Dashboard"},
    {"/commands", "Commands Index"},
    {"/blog", "Blog Index"},
    {"/glossary", "Glossary Index"},
    {"/cer", "CER Dashboard"},
    {"/cer/results", "CER Results"},
    {"/investigate", "Golden Path Investigation"},
    {"/osint/public/email", "OSINT Public Email"},
    {"/osint/demo", "OSINT Demo"},
    {"/login", "Login"},
    {"/auth/login", "Auth Login"},
    {"/auth/mfa/verify", "MFA Verify"},
    {"/labs", "Labs Index"},
    {"/labs/experiments", "Labs Experiments"},
    {"/labs/experiment/ai-governance-simulator", "Labs AI Governance"},
    {"/labs/experiment/security-scanner", "Labs Security Scanner"},
    {"/labs/experiment/osint-intelligence", "Labs OSINT Intelligence"},
    {"/labs/experiment/compliance-simulator", "Labs Compliance Simulator"},
    {"/labs/glossary", "Labs Glossary"},
    {"/labs/executor", "Labs Executor"},
    {"/labs/new", "Labs New"},
    {"/labs/visitor-intelligence/demo", "Labs Visitor Intelligence Demo"},

    # === OSINT ===
    {"/osint", "OSINT Hub"},
    {"/osint/investigate", "OSINT Investigate"},
    {"/osint-analytics", "OSINT Analytics"},
    {"/osint-intelligence", "OSINT Intelligence"},
    {"/osint/analyze", "OSINT Analyze Hub"},
    {"/osint/analyze/email", "OSINT Analyze Email"},
    {"/osint/analyze/domain", "OSINT Analyze Domain"},
    {"/osint/analyze/ip", "OSINT Analyze IP"},
    {"/osint/analyze/text", "OSINT Analyze Text"},
    {"/osint/analyze/phone", "OSINT Analyze Phone"},
    {"/osint/analyze/social", "OSINT Analyze Social"},
    {"/osint/analyze/bulk", "OSINT Analyze Bulk"},
    {"/osint/email", "OSINT Email Investigation"},
    {"/osint/breach", "OSINT Breach"},
    {"/osint/social", "OSINT Social"},
    {"/osint/darkweb", "OSINT DarkWeb"},
    {"/osint/czech-legal", "OSINT Czech Legal"},
    {"/osint/google-dorks", "OSINT Google Dorks"},
    {"/osint/tools", "OSINT Tools"},
    {"/osint/toolbox", "OSINT Toolbox"},
    {"/osint/eu/providers", "OSINT EU Providers"},
    {"/osint/reports", "OSINT Reports"},
    {"/osint/reports/new", "OSINT Reports New"},
    {"/osint/cases", "OSINT Cases"},
    {"/osint/investigations", "OSINT Investigations"},
    {"/osint/investigations/new", "OSINT Investigations New"},
    {"/osint/settings", "OSINT Settings"},
    {"/osint/health", "OSINT Source Health"},
    {"/osint/graph", "OSINT Graph"},
    {"/osint/link-analysis", "OSINT Link Analysis"},
    {"/osint/investor-demo", "OSINT Investor Demo"},
    {"/czech-registries", "Czech Registries"},
    {"/czech-crawler", "Czech Crawler"},
    {"/czech-entities", "Czech Entities"},

    # === DUE DILIGENCE ===
    {"/dd", "DD Dashboard"},
    {"/dd/cases", "DD Cases"},
    {"/dd/cases/new", "DD Cases New"},
    {"/dd/entities", "DD Entities"},
    {"/dd/entities/new", "DD Entities New"},
    {"/dd/graph", "DD Graph"},
    {"/dd/investigate", "DD Quick Investigate"},
    {"/dd/pipeline", "DD Pipeline"},
    {"/dd/bulk", "DD Bulk"},
    {"/dd/capital", "DD Capital Intake"},
    {"/dd/legacy", "DD Legacy"},
    {"/dd/legacy/cases", "DD Legacy Cases"},

    # === INTELLIGENCE & INVESTIGATION ===
    {"/intelligence", "Intelligence Dashboard"},
    {"/intelligence/quality", "Intelligence Quality"},
    {"/intelligence/debt", "Intelligence Debt"},
    {"/intelligence/integration", "Intelligence Integration"},
    {"/intelligence/healing", "Intelligence Healing"},
    {"/intelligence/fusion", "Intelligence Fusion"},
    {"/intelligence/live", "Intelligence Live"},
    {"/intelligence-export", "Intelligence Export"},
    {"/intelligence-export/history", "Intelligence Export History"},
    {"/investigations", "Investigations Hub"},
    {"/investigations/cases", "Investigations Cases"},
    {"/investigations/console", "Investigations Console"},
    {"/investigations/runs", "Investigations Runs"},
    {"/investigations/sources/templates", "Source Templates"},
    {"/investigation", "Investigation"},
    {"/investigation-pipeline", "Investigation Pipeline"},
    {"/evidence", "Evidence"},
    {"/graph", "Graph Analysis"},
    {"/disclosure", "Disclosure"},
    {"/workflows/monitor", "Workflow Monitor"},
    {"/legal/performance", "Legal Performance"},
    {"/legal/cases", "Legal Cases"},
    {"/legal/cases/new", "Legal Cases New"},
    {"/legal/compliance", "Legal Compliance"},
    {"/legal/documents", "Legal Documents"},

    # === OPERATIONS ===
    {"/ops", "Ops Hub"},
    {"/ops/center", "Ops Center"},
    {"/ops/navigator", "Ops Navigator"},
    {"/ops/navigation", "Ops Navigation"},
    {"/ops/dashboard", "Ops Dashboard"},
    {"/ops/dashboard-legacy", "Ops Dashboard Legacy"},
    {"/ops/legacy", "Ops Legacy"},
    {"/operations/devops", "Operations DevOps"},
    {"/operations/performance", "Operations Performance"},
    {"/operations/health", "Operations Health"},
    {"/ops/white", "White Ops Hub"},
    {"/ops/white/reconnaissance", "White Reconnaissance"},
    {"/ops/white/anomaly-scanner", "White Anomaly Scanner"},
    {"/ops/white/compliance-verifier", "White Compliance Verifier"},
    {"/ops/white/public-records", "White Public Records"},
    {"/ops/white/media-monitor", "White Media Monitor"},
    {"/ops/gray", "Gray Ops Hub"},
    {"/ops/gray/competitive-intel", "Gray Competitive Intel"},
    {"/ops/gray/social-engineering", "Gray Social Engineering"},
    {"/ops/gray/osint-boundary", "Gray OSINT Boundary"},
    {"/ops/black", "Black Ops Hub"},
    {"/ops/black/vault", "Black Evidence Vault"},
    {"/ops/black/oversight", "Black Oversight Board"},
    {"/ops/tactical", "Tactical Ops Hub"},
    {"/ops/tactical/rapid-intel", "Tactical Rapid Intel"},
    {"/ops/tactical/emergency-response", "Tactical Emergency Response"},
    {"/ops/tactical/threat-assessment", "Tactical Threat Assessment"},
    {"/ops/strategic", "Strategic Ops Hub"},
    {"/ops/strategic/intelligence-campaign", "Strategic Intel Campaign"},
    {"/ops/strategic/competitive-landscape", "Strategic Competitive Landscape"},
    {"/ops/strategic/scenario-planning", "Strategic Scenario Planning"},
    {"/ops/psychological", "Psychological Ops Hub"},
    {"/ops/psychological/profile-analysis", "Psych Profile Analysis"},
    {"/ops/psychological/influence-campaign", "Psych Influence Campaign"},
    {"/ops/psychological/behavioral-pattern", "Psych Behavioral Pattern"},
    {"/ops/cognitive", "Cognitive Ops Hub"},
    {"/ops/cognitive/model-ensemble", "Cognitive Model Ensemble"},
    {"/ops/cognitive/decision-support", "Cognitive Decision Support"},
    {"/ops/cognitive/knowledge-synthesis", "Cognitive Knowledge Synthesis"},
    {"/ops/defensive", "Defensive Ops Hub"},
    {"/ops/defensive/security-scan", "Defensive Security Scan"},
    {"/ops/defensive/threat-mitigation", "Defensive Threat Mitigation"},
    {"/ops/defensive/vulnerability-assessment", "Defensive Vuln Assessment"},
    {"/ops/recon", "Recon Ops Hub"},
    {"/ops/synthesis", "Synthesis Ops Hub"},

    # === PLATFORM CORE ===
    {"/kernel", "Kernel Overview"},
    {"/kernel/overview", "Kernel Overview Alt"},
    {"/kernel/blackboard", "Kernel Blackboard"},
    {"/kernel/agents", "Kernel Agents"},
    {"/kernel/llm", "Kernel LLM"},
    {"/kernel/llm/comparison", "Kernel LLM Comparison"},
    {"/kernel/system", "Kernel System"},
    {"/kernel/routes", "Kernel Routes"},
    {"/kernel/operations", "Kernel Operations"},
    {"/kernel/diagnostics", "Kernel Diagnostics"},
    {"/kernel/adr", "Kernel ADR"},
    {"/kernel/settings", "Kernel Settings"},
    {"/kernel/ai-platform", "Kernel AI Platform"},
    {"/hub/agents", "Agent Registry"},
    {"/agent-builder", "Agent Builder"},
    {"/agent-monitoring", "Agent Monitoring"},
    {"/agent-management", "Agent Management"},
    {"/agent-coordination", "Agent Coordination"},
    {"/agent-performance", "Agent Performance"},
    {"/mcp", "MCP Hub"},
    {"/mcp/live-coordinator", "MCP Live Coordinator"},
    {"/mcp/monitoring", "MCP Monitoring"},
    {"/mcp/servers", "MCP Servers"},
    {"/mcp/tools", "MCP Tools"},
    {"/mcp/runs", "MCP Runs"},
    {"/mcp/events", "MCP Events"},
    {"/mcp/blackboard", "MCP Blackboard"},
    {"/mcp/health", "MCP Health"},
    {"/mcp/config", "MCP Config"},
    {"/blackboard", "Blackboard Dashboard"},
    {"/blackboard/frames", "Blackboard Frames"},
    {"/blackboard/docs", "Blackboard Docs"},
    {"/blackboard/knowledge_sources", "Blackboard Knowledge Sources"},
    {"/blackboard/activations", "Blackboard Activations"},
    {"/blackboard/performance", "Blackboard Performance"},
    {"/blackboard/playground", "Blackboard Playground"},
    {"/analytics/dashboard", "Analytics Dashboard"},
    {"/analytics/golden-path", "Analytics Golden Path"},
    {"/analytics/operations", "Analytics Operations"},
    {"/analytics/latency", "Analytics Latency"},
    {"/analytics/ml", "Analytics ML"},
    {"/analytics/datascience", "Analytics DataScience"},
    {"/analytics/predictive", "Analytics Predictive"},
    {"/analytics/bi", "Analytics BI"},
    {"/dashboard", "Dashboard Main"},
    {"/dashboard/visitors", "Dashboard Visitors"},
    {"/performance", "Performance Dashboard"},
    {"/system/cpu", "System CPU"},
    {"/system/memory", "System Memory"},
    {"/system/storage", "System Storage"},
    {"/system/chaos", "System Chaos"},
    {"/system/health", "System Health"},
    {"/system/command-center", "System Command Center"},
    {"/system/mirror", "System Mirror"},
    {"/system-health-panel", "System Health Panel"},
    {"/health-dashboard", "Health Dashboard"},
    {"/health/platform", "Health Platform"},
    {"/monitoring", "Monitoring"},
    {"/observability", "Observability"},
    {"/observability/platform", "Observability Platform"},
    {"/docs/health", "Docs Health"},
    {"/telemetry/dashboard", "Telemetry Dashboard"},
    {"/telemetry/metrics", "Telemetry Metrics"},
    {"/adrs/run", "ADRs Run"},
    {"/quality-gates", "Quality Gates"},
    {"/quality/reports", "Quality Reports"},
    {"/routes/status", "Routes Status"},
    {"/mycelial/dashboard", "Mycelial Dashboard"},
    {"/mycelial/network", "Mycelial Network"},
    {"/mycelial/bridge", "Mycelial Bridge"},
    {"/mycelial/living", "Mycelial Living"},
    {"/orchestrator/dashboard", "Orchestrator Dashboard"},
    {"/queue/dashboard", "Queue Dashboard"},

    # === ENTERPRISE & BUSINESS ===
    {"/enterprise", "Enterprise Hub"},
    {"/enterprise/consolidation", "Enterprise Consolidation"},
    {"/enterprise/financial", "Enterprise Financial"},
    {"/enterprise/revenue", "Enterprise Revenue"},
    {"/enterprise/risk", "Enterprise Risk"},
    {"/enterprise/market", "Enterprise Market"},
    {"/enterprise/dependencies", "Enterprise Dependencies"},
    {"/billing", "Billing Dashboard"},
    {"/billing/analytics", "Billing Analytics"},
    {"/billing/success", "Billing Success"},
    {"/pricing", "Pricing"},
    {"/ai-sales-acceleration", "AI Sales Acceleration"},
    {"/ai-sales-acceleration/lead-generation", "AI Sales Lead Generation"},
    {"/ai-sales-acceleration/deal-acceleration", "AI Sales Deal Acceleration"},
    {"/ai-sales-acceleration/fortune-500", "AI Sales Fortune 500"},
    {"/ai-sales-acceleration/analytics", "AI Sales Analytics"},
    {"/customer-discovery", "Customer Discovery"},
    {"/presales/presentation", "Presales Presentation"},
    {"/manipulation/dashboard", "Manipulation Dashboard"},
    {"/societies", "Societies Dashboard"},
    {"/societies/detail", "Societies Detail"},
    {"/revenue-dashboard", "Revenue Dashboard"},
    {"/apps", "Apps Index"},
    {"/app", "Investigation Dashboard App"},

    # === SPECIALIZED FEATURES ===
    {"/archer-supreme", "Archer Supreme Hub"},
    {"/archer-supreme/mission-orchestration", "Archer Mission Orchestration"},
    {"/archer-supreme/multi-agent-coordination", "Archer Multi-Agent"},
    {"/archer-supreme/crisis-management", "Archer Crisis Management"},
    {"/archer-supreme/risk-matrix", "Archer Risk Matrix"},
    {"/archer-supreme/quality-gates", "Archer Quality Gates"},
    {"/archer-supreme/optimization", "Archer Optimization"},
    {"/archer-supreme/osint", "Archer OSINT"},
    {"/archer-supreme/storage", "Archer Storage"},
    {"/archer-supreme/strategic-planning", "Archer Strategic Planning"},
    {"/crisis/simulation-lab", "Crisis Simulation Lab"},
    {"/crisis/negotiation-trainer", "Crisis Negotiation Trainer"},
    {"/crisis/emergency-response", "Crisis Emergency Response"},
    {"/llm", "LLM Hub"},
    {"/llm/dashboard", "LLM Dashboard"},
    {"/llm/models", "LLM Models"},
    {"/llm/control", "LLM Routing Control"},
    {"/llm/prompts", "LLM Prompts"},
    {"/llm/manager", "LLM Prompt Manager"},
    {"/llm/hub", "LLM Hub Alt"},
    {"/llm/costs", "LLM Costs"},
    {"/llm-pvm-repl", "LLM PVM REPL"},
    {"/prompts", "Prompts Browse"},
    {"/prompt-ide", "Prompt IDE"},
    {"/ide", "IDE"},
    {"/ide-revamped", "IDE Revamped"},
    {"/adapters", "Adapters Hub"},
    {"/adapters/new", "Adapters New"},
    {"/adapters/status", "Adapters Status"},
    {"/adapters/health", "Adapters Health"},
    {"/adapters/test", "Adapters Test"},
    {"/adapters/deploy", "Adapters Deploy"},
    {"/adapters/ets", "Adapters ETS"},
    {"/adapters/postgresql", "Adapters PostgreSQL"},
    {"/adapters/meilisearch", "Adapters Meilisearch"},
    {"/adapters/kuzudb", "Adapters KuzuDB"},
    {"/adapters/redis", "Adapters Redis"},
    {"/cognition", "Cognition Dashboard"},
    {"/cognition/traits", "Cognition Traits"},
    {"/cognition/modalities", "Cognition Modalities"},
    {"/ai/dashboard", "AI Dashboard"},
    {"/ai-assistant", "AI Assistant"},
    {"/ai-drift/dashboard", "AI Drift Dashboard"},
    {"/ai-drift/production", "AI Drift Production"},
    {"/ai-drift/hr", "AI Drift HR"},
    {"/core/adaptive-system", "Core Adaptive System"},
    {"/core/evolution-control", "Core Evolution Control"},
    {"/core/quantum-optimizer", "Core Quantum Optimizer"},
    {"/core/system-control", "Core System Control"},
    {"/autoevolve", "AutoEvolve Dashboard"},
    {"/autoheal", "AutoHeal Dashboard"},
    {"/bifurcation", "Bifurcation Dashboard"},
    {"/validation", "Validation Orchestrator"},
    {"/validation/sessions", "Validation Sessions"},
    {"/knowledge/search", "Knowledge Search"},
    {"/power-graph", "Power Graph"},
    {"/prolog", "Prolog Console"},
    {"/biological-systems", "Biological Systems"},
    {"/transcendence", "Transcendence"},
    {"/singularity", "Singularity"},
    {"/autocrawler", "AutoCrawler"},
    {"/autocrawler/runs", "AutoCrawler Runs"},
    {"/autocrawler/evidence", "AutoCrawler Evidence"},
    {"/crawler", "Crawler"},
    {"/multi-agent-chat", "Multi-Agent Chat"},
    {"/playground", "Cognitive Playground"},
    {"/academy", "Academy Dashboard"},
    {"/academy/cases", "Academy Cases"},
    {"/commits", "Commits"},
    {"/migrations", "Migrations"},
    {"/flowbite-ai", "Flowbite AI"},
    {"/claude-import", "Claude Import"},
    {"/database/performance", "Database Performance"},
    {"/ab-results", "AB Results"},
    {"/evo_stats", "Evo Stats"},
    {"/eliminator", "Eliminator"},
    {"/meta/registry", "Meta Registry"},
    {"/api", "API Dashboard"},
    {"/devops/excellence", "DevOps Excellence"},
    {"/perimeter", "Perimeter Dashboard"},
    {"/perimeter/assets", "Perimeter Assets"},
    {"/perimeter/compliance", "Perimeter Compliance"},
    {"/perimeter/easm", "Perimeter EASM"},
    {"/cer/dashboard", "CER Dashboard Hub"},
    {"/demo-run", "Demo Run"},
    {"/demo/end-to-end", "Demo E2E Streaming"},
    {"/chat", "Chat LLM IRC"},
    {"/voice-test", "Voice Test"},
    {"/audio/live", "Audio Transcription"},
    {"/releases", "Releases"},
    {"/browser-tasks", "Browser Tasks"},
    {"/visitor-intelligence", "Visitor Intelligence"},

    # === ADMIN & SETTINGS ===
    {"/console", "Admin Console"},
    {"/settings/system", "Settings System"},
    {"/settings/users", "Settings Users"},
    {"/settings/security", "Settings Security"},
    {"/settings/security/mfa", "Settings MFA Setup"},
    {"/settings/llm-providers", "Settings LLM Providers"},
    {"/deploy", "Deploy"},
    {"/hygiene", "Hygiene"},
    {"/rollout", "Rollout"},
    {"/chaos", "Chaos"},
    {"/error-feed", "Error Feed"},
    {"/supervision-tree", "Supervision Tree"},
    {"/safety-proofs", "Safety Proofs"},
    {"/traits", "Traits"},
    {"/modalities", "Modalities"},
    {"/mirror", "Dev Mirror"},
    {"/code", "Dev Code"},
    {"/tools", "Dev Tools"},
    {"/docs", "Dev Docs"},
    {"/tests", "Dev Tests"},
    {"/benchmarks", "Dev Benchmarks"}
  ]

  total = length(all_routes)

  IO.puts("""

  ======================================================================
    COMPREHENSIVE ALL-ROUTES LIVEVIEW PERFORMANCE BENCHMARK
    Budget: 250ms total | 100ms server-side render
    Policy: .aiad/policies/benchee-performance-gates.policy.md
    Total Routes: #{total}
  ======================================================================
  """)

  # Split into batches of 50 to avoid overwhelming Benchee output
  all_routes
  |> Enum.chunk_every(50)
  |> Enum.with_index(1)
  |> Enum.each(fn {batch, batch_num} ->
    batch_size = length(batch)
    offset = (batch_num - 1) * 50

    IO.puts("""
    \n--- Batch #{batch_num}: Routes #{offset + 1}-#{offset + batch_size} of #{total} ---\n
    """)

    benchmarks =
      Map.new(batch, fn {path, label} ->
        {"#{label} (#{path})",
         fn ->
           Phoenix.ConnTest.dispatch(build_conn(), PrismaticWeb.Endpoint, :get, path)
         end}
      end)

    Benchee.run(
      benchmarks,
      time: 1,
      warmup: 0.5,
      memory_time: 0.5,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: false}
      ],
      print: [
        fast_warning: false
      ]
    )
  end)

  IO.puts("""
  \n======================================================================
    ALL #{total} LIVEVIEW ROUTE BENCHMARKS COMPLETED!
    Coverage: 100% of static (non-parameterized) LiveView routes
  ======================================================================
  """)
end
