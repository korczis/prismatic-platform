#!/usr/bin/env node
// Generate all command detail pages from the registry data
const fs = require('fs');
const path = require('path');

const outDir = path.join(__dirname, 'content', 'commands');

// All commands from command-registry-data.js (the generateCommandData function)
const commands = [
  // ===== UNIFIED ORCHESTRATION =====
  {name:"/orchestrate",category:"Orchestration",description:"Revolutionary AI-powered task orchestration with 10x development efficiency",authority:"Supreme Platform Intelligence",agent:"unified-orchestrator",status:"Production",usage:"high"},
  {name:"/auto",category:"Orchestration",description:"Intelligent autonomous evolution engine for zero-human-intervention improvements",authority:"COSMIC - ARCHER SUPREME",agent:"auto-intelligence-engine",status:"Production",usage:"high"},
  {name:"/auto-pro",category:"Orchestration",description:"Steroids edition with genetic optimization, swarm intelligence and quantum decisions",authority:"COSMIC+",agent:"archer-supreme",status:"Experimental",usage:"medium"},
  {name:"/auto-ultimate",category:"Orchestration",description:"Maximum intelligence fusion combining MENDEL, MYCELIALIZE and AXON/EXLA neural computing",authority:"COSMIC++",agent:"auto-ultimate-orchestrator",status:"Experimental",usage:"low"},

  // ===== DEVELOPMENT (DX) =====
  {name:"/code",category:"Development",description:"Core coding implementation and feature development",authority:"L2+",agent:"elixir-core-specialist",status:"Production",usage:"high"},
  {name:"/fix",category:"Development",description:"Bug fix implementation with mandatory regression tests",authority:"L2+",agent:"elixir-core-specialist",status:"Production",usage:"high"},
  {name:"/test",category:"Development",description:"Comprehensive test generation and verification",authority:"L2+",agent:"testing-specialist",status:"Production",usage:"high"},
  {name:"/refactor",category:"Development",description:"Safe refactoring with zero-regression guarantee",authority:"L3",agent:"refactoring-specialist",status:"Production",usage:"high"},
  {name:"/optimize",category:"Development",description:"Performance optimization with measurement validation",authority:"L3",agent:"performance-specialist",status:"Production",usage:"medium"},
  {name:"/doc",category:"Development",description:"Technical documentation and API reference generation",authority:"L2+",agent:"documentation-specialist",status:"Production",usage:"medium"},
  {name:"/brainstorm",category:"Development",description:"Technical brainstorming and solution design facilitation",authority:"L2+",agent:"brainstorm-facilitator",status:"Production",usage:"medium"},
  {name:"/explain",category:"Development",description:"Code explanation and architecture walkthrough",authority:"L2+",agent:"code-explainer",status:"Production",usage:"medium"},
  {name:"/quickstart",category:"Development",description:"Project quickstart scaffolding and boilerplate generation",authority:"L2+",agent:"quickstart-generator",status:"Production",usage:"low"},
  {name:"/validate",category:"Development",description:"Input validation and data integrity enforcement",authority:"L2+",agent:"validation-specialist",status:"Production",usage:"medium"},
  {name:"/route-test",category:"Development",description:"Route testing and HTTP endpoint verification",authority:"L2+",agent:"route-test-specialist",status:"Production",usage:"medium"},
  {name:"/ui-enhance",category:"Development",description:"UI/UX enhancement with TailwindCSS and Flowbite",authority:"L2+",agent:"ui-enhance-specialist",status:"Production",usage:"medium"},
  {name:"/perf-profile",category:"Development",description:"Application profiling and performance hotspot identification",authority:"L3",agent:"performance-specialist",status:"Production",usage:"medium"},
  {name:"/security-audit",category:"Development",description:"Comprehensive application security audit and vulnerability scan",authority:"L3",agent:"security-audit-specialist",status:"Production",usage:"medium"},
  {name:"/tech-debt",category:"Development",description:"Technical debt analysis and elimination planning",authority:"L2+",agent:"debt-hunter",status:"Production",usage:"medium"},
  {name:"/reconnaissance",category:"Development",description:"Codebase reconnaissance and structure analysis",authority:"L2+",agent:"elixir-core-specialist",status:"Production",usage:"low"},
  {name:"/jtac",category:"Development",description:"Joint terminal attack controller for precision code operations",authority:"L3",agent:"elixir-core-specialist",status:"Production",usage:"low"},
  {name:"/svihadlo",category:"Development",description:"Ultra-fast visible feature implementation in 5-15 minutes",authority:"L3",agent:"liveview-specialist",status:"Production",usage:"medium"},
  {name:"/chatgpt-pack",category:"Development",description:"Context packing for ChatGPT collaboration and knowledge transfer",authority:"L2+",agent:"chatgpt-bridge",status:"Production",usage:"low"},
  {name:"/chatgpt-consult",category:"Development",description:"Consult ChatGPT for alternative perspectives and solutions",authority:"L2+",agent:"chatgpt-bridge",status:"Production",usage:"low"},
  {name:"/chatgpt-sync",category:"Development",description:"Synchronize context and progress between Claude and ChatGPT",authority:"L2+",agent:"chatgpt-bridge",status:"Production",usage:"low"},
  {name:"/chatgpt-workflow",category:"Development",description:"Multi-step workflow coordination across AI assistants",authority:"L2+",agent:"chatgpt-bridge",status:"Production",usage:"low"},

  // ===== QUALITY =====
  {name:"/quality-gates",category:"Quality",description:"Enforce quality gate checkpoints with zero-warning compilation validation",authority:"BLOCKING",agent:"quality-gate-enforcer",status:"Production",usage:"high"},
  {name:"/quality-enforce",category:"Quality",description:"Mandatory progressive quality debt elimination with AIAD enforcement",authority:"P0 ABSOLUTE",agent:"quality-enforcement-commander",status:"Production",usage:"high"},
  {name:"/regression-check",category:"Quality",description:"Execute 25 custom Credo regression checks preventing 700+ violations",authority:"REGRESSION PREVENTION",agent:"regression-guard",status:"Production",usage:"high"},
  {name:"/benchmark",category:"Quality",description:"Comprehensive performance benchmarking with P95/P99 analysis",authority:"PERFORMANCE",agent:"performance-benchmarking-specialist",status:"Production",usage:"medium"},
  {name:"/cascade",category:"Quality",description:"Execute CASCADE pattern fix for systematic anti-pattern removal",authority:"L3",agent:"cascade-eliminator",status:"Production",usage:"medium"},
  {name:"/quality-unified",category:"Quality",description:"Unified quality command with quick, full, pre-commit and CI modes",authority:"L3",agent:"quality-unified-supreme",status:"Production",usage:"high"},
  {name:"/quality-hbfs",category:"Quality",description:"Hottest-bug-first search for quality assessment prioritization",authority:"L3",agent:"quality-unified-supreme",status:"Production",usage:"medium"},
  {name:"/hygiene",category:"Quality",description:"Ultra-fast dependency-free static analysis for code hygiene",authority:"L2+",agent:"quality-hygiene-specialist",status:"Production",usage:"medium"},
  {name:"/verify-patterns",category:"Quality",description:"Pattern matching audit for file, module or entire codebase",authority:"L3",agent:"pattern-matching-auditor",status:"Production",usage:"medium"},
  {name:"/check",category:"Quality",description:"Verification and integrity checking command",authority:"L2+",agent:"verification-integrity-commander",status:"Production",usage:"medium"},
  {name:"/fofr",category:"Quality",description:"Code quality analysis determining fit-or-fix-or-refactor status",authority:"L2+",agent:"code-quality-commander",status:"Production",usage:"medium"},
  {name:"/spec-coverage",category:"Quality",description:"Analyze @spec coverage for typespec completeness",authority:"L2+",agent:"quality-unified-supreme",status:"Production",usage:"medium"},
  {name:"/ir-lint",category:"Quality",description:"Static analysis and code quality enforcement for IR workflows",authority:"L2+",agent:"ir-linter",status:"Production",usage:"medium"},
  {name:"/ir-validate",category:"Quality",description:"Comprehensive validation of IR workflows with DAG analysis and type safety",authority:"L2+",agent:"ir-validator",status:"Production",usage:"medium"},

  // ===== EVOLUTION =====
  {name:"/evolve",category:"Evolution",description:"Living AIAD ecosystem evolution with 5-phase cycle and GitLab observability",authority:"SUPREME + SELF-RECURSIVE",agent:"evolution-orchestrator",status:"Production",usage:"high"},
  {name:"/mycelialize",category:"Evolution",description:"Biological-inspired pattern propagation at 500K patterns/sec with emergence detection",authority:"Strategic Operational",agent:"mycelial-network-coordinator",status:"Production",usage:"medium"},
  {name:"/mycelialize-formal",category:"Evolution",description:"Lean4 + Prolog formal verification for mathematically proven pattern propagation",authority:"COSMIC",agent:"mycelial-network-coordinator",status:"Experimental",usage:"low"},
  {name:"/mycelialize-living",category:"Evolution",description:"Living self-evolving intelligence with introspection, AST manipulation and agent swarms",authority:"COSMIC",agent:"mycelial-network-coordinator",status:"Experimental",usage:"low"},
  {name:"/darwinize",category:"Evolution",description:"Natural selection operation for evolutionary fitness optimization",authority:"L3",agent:"darwinian-evolution-coordinator",status:"Production",usage:"medium"},
  {name:"/mendelize",category:"Evolution",description:"Genetic algorithm operations with Mendelian inheritance patterns",authority:"L3",agent:"mendelian-genetics-coordinator",status:"Production",usage:"medium"},
  {name:"/genetic-evolve",category:"Evolution",description:"Genetic evolution targeting spec-coverage, test-coverage and documentation",authority:"L3",agent:"evolution-orchestrator",status:"Production",usage:"medium"},
  {name:"/mega-evolve",category:"Evolution",description:"Unified evolution orchestrator combining all evolution mechanisms in single cycle",authority:"SUPREME",agent:"evolution-orchestrator",status:"Production",usage:"medium"},
  {name:"/meta-evolve",category:"Evolution",description:"Evolve the evolution system itself with meta-recursive improvement and GitLab tracking",authority:"SUPREME",agent:"meta-evolution-orchestrator",status:"Production",usage:"low"},
  {name:"/evolve-mycelialize",category:"Evolution",description:"Unified evolution-propagation cycles integrating /evolve and /mycelialize capabilities",authority:"SUPREME",agent:"evolution-mycelial-fusion-commander",status:"Production",usage:"medium"},
  {name:"/evolve-enforced",category:"Evolution",description:"Evolution with mandatory QDP reduction ensuring quality debt decreases",authority:"P0 ABSOLUTE",agent:"evolution-orchestrator",status:"Production",usage:"medium"},
  {name:"/mycelialize-enforced",category:"Evolution",description:"Mycelial operations with mandatory QDP reduction enforcement",authority:"P0 ABSOLUTE",agent:"mycelial-network-coordinator",status:"Production",usage:"medium"},
  {name:"/evolve-patterns",category:"Evolution",description:"Pattern evolution through meta-evolution analysis",authority:"L3",agent:"evolution-orchestrator",status:"Production",usage:"low"},
  {name:"/evolve-quality-gates",category:"Evolution",description:"Quality gate evolution for warnings, tests and static analysis",authority:"L3",agent:"evolution-orchestrator",status:"Production",usage:"medium"},
  {name:"/swarm-evolve",category:"Evolution",description:"Multi-agent swarm coordination for intelligent autonomous platform evolution",authority:"COSMIC",agent:"evolution-orchestrator",status:"Experimental",usage:"low"},
  {name:"/neuroevolve",category:"Evolution",description:"Neuroevolution combining neural network architecture with evolutionary optimization",authority:"COSMIC",agent:"evolution-orchestrator",status:"Experimental",usage:"low"},
  {name:"/quality-evolve",category:"Evolution",description:"Quality-focused evolution targeting specific quality domains",authority:"L3",agent:"evolution-orchestrator",status:"Production",usage:"medium"},
  {name:"/aiad-auto-evolution",category:"Evolution",description:"Self-evolving command specification with meta-evolution capabilities",authority:"COSMIC",agent:"evolution-orchestrator",status:"Experimental",usage:"low"},

  // ===== INTELLIGENCE (OSINT) =====
  {name:"/investigate",category:"Intelligence",description:"Launch comprehensive OSINT investigation across 121+ sources",authority:"L3+",agent:"sig-osint-commander",status:"Production",usage:"high"},
  {name:"/email-osint",category:"Intelligence",description:"Email-based OSINT gathering with breach correlation and social profiling",authority:"L2+",agent:"email-intelligence-specialist",status:"Production",usage:"medium"},
  {name:"/google-hacking",category:"Intelligence",description:"Google dorking and advanced search intelligence extraction",authority:"L2+",agent:"google-hacking-specialist",status:"Production",usage:"medium"},
  {name:"/osint-engines",category:"Intelligence",description:"Multi-engine OSINT source coordination and parallel querying",authority:"L3",agent:"osint-engine-coordinator",status:"Production",usage:"medium"},
  {name:"/ghost-recon",category:"Intelligence",description:"Ghost reconnaissance for passive zero-footprint intelligence gathering",authority:"L3",agent:"ghost-recon-operator",status:"Production",usage:"medium"},
  {name:"/delta-force",category:"Intelligence",description:"Precision strike intelligence with targeted collection and analysis",authority:"L3",agent:"delta-force-operator",status:"Production",usage:"medium"},
  {name:"/navy-seal",category:"Intelligence",description:"Deep-dive investigation with multi-source intelligence fusion",authority:"L3",agent:"navy-seal-operator",status:"Production",usage:"medium"},
  {name:"/green-beret",category:"Intelligence",description:"Unconventional intelligence with adaptive investigation techniques",authority:"L3",agent:"green-beret-operator",status:"Production",usage:"low"},
  {name:"/falcon-strike",category:"Intelligence",description:"Rapid aerial-perspective intelligence sweep operations",authority:"L3",agent:"falcon-strike-operator",status:"Production",usage:"low"},
  {name:"/siege-master",category:"Intelligence",description:"Comprehensive intelligence siege with full-spectrum coverage",authority:"L3",agent:"siege-master-operator",status:"Production",usage:"low"},
  {name:"/web-crawler",category:"Intelligence",description:"Automated web crawling and structured data extraction",authority:"L2+",agent:"web-crawler-agent",status:"Production",usage:"medium"},
  {name:"/person-investigate",category:"Intelligence",description:"Czech Registry person investigation with ARCHER SUPREME protocols",authority:"L3",agent:"czech-registry-person-investigator",status:"Production",usage:"medium"},
  {name:"/matylda",category:"Intelligence",description:"Passive observation, deep analysis, risk forecasting and advisory handoff",authority:"L3",agent:"matylda-spotter",status:"Production",usage:"medium"},
  {name:"/intel-export",category:"Intelligence",description:"Generate comprehensive intelligence packages for external LLM analysis",authority:"L3",agent:"intelligence-export-coordinator",status:"Production",usage:"low"},
  {name:"/git-forensics",category:"Intelligence",description:"Cynical git history analysis distinguishing signal from noise and progress from activity",authority:"L2+",agent:"git-forensics-specialist",status:"Production",usage:"medium"},

  // ===== M&A OPERATIONS =====
  {name:"/ma-create",category:"M&A Operations",description:"Create new M&A deal with target profiling and initial assessment",authority:"L4",agent:"ma-deal-commander",status:"Production",usage:"low"},
  {name:"/ma-analyze",category:"M&A Operations",description:"Comprehensive M&A analysis including financial, legal and operational review",authority:"L3+",agent:"ma-financial-analyst",status:"Production",usage:"medium"},
  {name:"/ma-report",category:"M&A Operations",description:"Generate detailed M&A analysis report with visualizations",authority:"L2+",agent:"ma-report-generator",status:"Production",usage:"low"},
  {name:"/ma-dashboard",category:"M&A Operations",description:"M&A deal pipeline dashboard with real-time status tracking",authority:"L2+",agent:"ma-report-generator",status:"Production",usage:"low"},
  {name:"/ma-status",category:"M&A Operations",description:"M&A deal pipeline status overview and progress tracking",authority:"L2+",agent:"ma-status-tracker",status:"Production",usage:"low"},
  {name:"/ma-enforce",category:"M&A Operations",description:"M&A enforcement actions for deal compliance and deadline tracking",authority:"L3",agent:"ma-enforcement-commander",status:"Production",usage:"low"},

  // ===== ARCHITECTURE =====
  {name:"/analyze",category:"Architecture",description:"System architecture analysis with dependency mapping",authority:"L3",agent:"architecture-analyst",status:"Production",usage:"medium"},
  {name:"/architect",category:"Architecture",description:"Architecture design and recommendation generation",authority:"L3",agent:"architecture-analyst",status:"Production",usage:"medium"},
  {name:"/migrate",category:"Architecture",description:"Safe migration planning with rollback strategies",authority:"L3",agent:"migration-specialist",status:"Production",usage:"medium"},
  {name:"/integrate",category:"Architecture",description:"Cross-system integration design and implementation",authority:"L3",agent:"integration-specialist",status:"Production",usage:"medium"},
  {name:"/focus",category:"Architecture",description:"Strategic focus management and priority coordination",authority:"L3",agent:"focus-coordinator",status:"Production",usage:"low"},
  {name:"/review",category:"Architecture",description:"Code review and architectural review execution",authority:"L3",agent:"review-specialist",status:"Production",usage:"medium"},

  // ===== OPERATIONS =====
  {name:"/agents",category:"Operations",description:"List and manage agent ecosystem with status monitoring",authority:"L2+",agent:"supreme-coordinator",status:"Production",usage:"medium"},
  {name:"/commit",category:"Operations",description:"Smart commit with quality gates and conventional format",authority:"L2+",agent:"commit-coordinator",status:"Production",usage:"high"},
  {name:"/connect",category:"Operations",description:"MCP server connection management across 14+ servers",authority:"L2+",agent:"mcp-server-coordinator",status:"Production",usage:"medium"},
  {name:"/livebook",category:"Operations",description:"Livebook integration for interactive Elixir notebooks",authority:"L2+",agent:"elixir-core-specialist",status:"Production",usage:"low"},
  {name:"/operation-order",category:"Operations",description:"Military-grade operation order generation for complex tasks",authority:"L3",agent:"supreme-coordinator",status:"Production",usage:"low"},
  {name:"/health",category:"Operations",description:"System health check with component-level status reporting",authority:"L2+",agent:"health-check-agent",status:"Production",usage:"medium"},
  {name:"/deploy",category:"Operations",description:"Deployment to staging environment via GitLab CI/CD",authority:"L3",agent:"deploy-specialist",status:"Production",usage:"medium"},
  {name:"/deploy-production",category:"Operations",description:"Production deployment to Fly.io with safety checks",authority:"L4",agent:"fly-io-deployment-agent",status:"Production",usage:"low"},
  {name:"/deploy-meilisearch",category:"Operations",description:"Meilisearch instance deployment and configuration",authority:"L3",agent:"meilisearch-deployment-agent",status:"Production",usage:"low"},
  {name:"/deploy-unified",category:"Operations",description:"Safe validated traceable deployment for all environments",authority:"L3",agent:"deployment-coordinator",status:"Production",usage:"medium"},
  {name:"/issues",category:"Operations",description:"Intelligent issue tracking with automatic extraction and GitLab synchronization",authority:"L2+",agent:"issue-tracking-specialist",status:"Production",usage:"medium"},
  {name:"/plan",category:"Operations",description:"Strategic project planning with complete AIAD ecosystem integration",authority:"L2+",agent:"planner",status:"Production",usage:"medium"},
  {name:"/estimate",category:"Operations",description:"Task estimation with AI-powered complexity analysis",authority:"L2+",agent:"estimator",status:"Production",usage:"medium"},

  // ===== STACK MODE =====
  {name:"/stack",category:"Stack Mode",description:"Display complete conversation stack with all frames",authority:"Universal",agent:"stack-conversation-manager",status:"Production",usage:"medium"},
  {name:"/frame",category:"Stack Mode",description:"Inspect specific conversation frame by ID",authority:"Universal",agent:"stack-conversation-manager",status:"Production",usage:"medium"},
  {name:"/pop",category:"Stack Mode",description:"Remove last N frames from conversation stack (DESTRUCTIVE)",authority:"DESTRUCTIVE",agent:"stack-conversation-manager",status:"Production",usage:"low"},
  {name:"/fork",category:"Stack Mode",description:"Branch conversation from specific frame (DESTRUCTIVE)",authority:"DESTRUCTIVE",agent:"stack-conversation-manager",status:"Production",usage:"low"},
  {name:"/checkpoint",category:"Stack Mode",description:"Create named restore point in conversation",authority:"Persistent",agent:"stack-conversation-manager",status:"Production",usage:"medium"},
  {name:"/goto",category:"Stack Mode",description:"Restore conversation to named checkpoint",authority:"State Control",agent:"stack-conversation-manager",status:"Production",usage:"low"},
  {name:"/stack-config",category:"Stack Mode",description:"Advanced Stack Mode configuration and customization commands",authority:"L2+",agent:"stack-conversation-manager",status:"Production",usage:"low"},
  {name:"/stack-mode",category:"Stack Mode",description:"Stack-based conversation mode control for frame management and branching",authority:"L2+",agent:"stack-conversation-manager",status:"Production",usage:"low"},
  {name:"/stack-utils",category:"Stack Mode",description:"Advanced Stack Mode utility commands for maintenance and debugging",authority:"L2+",agent:"stack-conversation-manager",status:"Production",usage:"low"},

  // ===== CRISIS =====
  {name:"/emergency",category:"Crisis",description:"Emergency response and crisis management activation",authority:"SUPREME",agent:"emergency-responder",status:"Production",usage:"low"},
  {name:"/archer-supreme",category:"Crisis",description:"Supreme authority activation for platform-wide operations",authority:"SUPREME",agent:"archer-supreme",status:"Production",usage:"medium"},
  {name:"/dark-ops",category:"Crisis",description:"NABLA structural crisis detection and dark operations analysis",authority:"SUPREME",agent:"dark-ops-analyst",status:"Production",usage:"low"},

  // ===== DEFENSIVE SECURITY =====
  {name:"/manipulation-detect",category:"Defensive Security",description:"Detect manipulation attempts using epistemic analysis",authority:"L3",agent:"manipulation-detector",status:"Production",usage:"low"},
  {name:"/manipulation-protect",category:"Defensive Security",description:"Activate manipulation protection defenses",authority:"L3",agent:"manipulation-detector",status:"Production",usage:"low"},
  {name:"/manipulation-techniques",category:"Defensive Security",description:"View manipulation technique taxonomy and counter-measures",authority:"L2+",agent:"manipulation-detector",status:"Production",usage:"low"},
  {name:"/manipulation-dashboard",category:"Defensive Security",description:"Manipulation detection dashboard with threat indicators",authority:"L2+",agent:"manipulation-detector",status:"Production",usage:"low"},

  // ===== COLOR TEAMS =====
  {name:"/color-team",category:"Color Teams",description:"Color team status overview across all 6 teams",authority:"L3+",agent:"supreme-coordinator",status:"Production",usage:"medium"},
  {name:"/red-team",category:"Color Teams",description:"Red team adversarial simulation scenario execution",authority:"L3",agent:"red-commander",status:"Production",usage:"medium"},
  {name:"/blue-team",category:"Color Teams",description:"Blue team epistemic defense posture assessment",authority:"L3",agent:"blue-commander",status:"Production",usage:"medium"},
  {name:"/purple-team",category:"Color Teams",description:"Purple team Red-Blue synthesis and closure analysis",authority:"L3",agent:"purple-coordinator",status:"Production",usage:"medium"},
  {name:"/white-verify",category:"Color Teams",description:"White team constructive verification and formal proofs",authority:"L3",agent:"white-verifier-commander",status:"Production",usage:"low"},

  // ===== DOCUMENTATION & HYGIENE =====
  {name:"/chronic",category:"Documentation",description:"Chronic documentation scan and technical hygiene maintenance",authority:"L2+",agent:"chronic-scanner",status:"Production",usage:"medium"},
  {name:"/find-lowfruit",category:"Documentation",description:"Identify low-hanging fruit improvements across codebase",authority:"L2+",agent:"lowfruit-finder",status:"Production",usage:"medium"},
  {name:"/scan-mycelium",category:"Documentation",description:"Mycelial pattern scanning across documentation and code",authority:"L2+",agent:"mycelium-scanner",status:"Production",usage:"low"},
  {name:"/propagate-pattern",category:"Documentation",description:"Propagate successful patterns across the ecosystem",authority:"L2+",agent:"pattern-propagator",status:"Production",usage:"low"},
  {name:"/context-preserve",category:"Documentation",description:"Real-time session context preservation with forensic integrity",authority:"MANDATORY",agent:"context-preservation-specialist",status:"Production",usage:"high"},
  {name:"/nmnd-status",category:"Documentation",description:"NO MERCY NO DOUBTS doctrine compliance verification",authority:"L2+",agent:"nmnd-status-checker",status:"Production",usage:"low"},
  {name:"/compress",category:"Documentation",description:"Intelligent document compression with 4-level ratios and 80%+ information retention",authority:"L2+",agent:"compressor",status:"Production",usage:"medium"},
  {name:"/enforce-compression",category:"Documentation",description:"Mandatory enforcement of automatic context compression across all AI providers",authority:"MANDATORY",agent:"context-compression-enforcer",status:"Production",usage:"medium"},
  {name:"/adr",category:"Documentation",description:"Create and manage Architecture Decision Records for documenting significant decisions",authority:"L2+",agent:"architecture-decision-specialist",status:"Production",usage:"medium"},

  // ===== INFRASTRUCTURE =====
  {name:"/ollama",category:"Infrastructure",description:"Local AI Ollama model management, installation and optimization",authority:"L2+",agent:"ollama-coordinator",status:"Production",usage:"medium"},
  {name:"/gardener",category:"Infrastructure",description:"GARDEN legacy knowledge repository management across 116 repos",authority:"L2+",agent:"garden-cultivator",status:"Production",usage:"low"},
  {name:"/garden-explore",category:"Infrastructure",description:"Explore GARDEN repositories for patterns and knowledge",authority:"L2+",agent:"garden-cultivator",status:"Production",usage:"low"},
  {name:"/garden-extract",category:"Infrastructure",description:"Extract and integrate patterns from GARDEN repositories",authority:"L2+",agent:"garden-cultivator",status:"Production",usage:"low"},
  {name:"/garden-analyze",category:"Infrastructure",description:"Deep analysis of garden repositories with pattern detection and architecture assessment",authority:"L2+",agent:"garden-analyzer",status:"Production",usage:"low"},
  {name:"/garden-search",category:"Infrastructure",description:"Fast pattern search across all garden reference repositories",authority:"L2+",agent:"garden-explorer",status:"Production",usage:"low"},
  {name:"/garden-sync",category:"Infrastructure",description:"Synchronize garden submodules to latest commits from remote repositories",authority:"L2+",agent:"garden-explorer",status:"Production",usage:"low"},
  {name:"/mcp",category:"Infrastructure",description:"Complete Model Context Protocol operations and management",authority:"L2+",agent:"mcp-evolution-coordinator",status:"Production",usage:"medium"},
  {name:"/mcp-autoboot",category:"Infrastructure",description:"Start MCP infrastructure with full orchestration",authority:"L2+",agent:"mcp-evolution-coordinator",status:"Production",usage:"low"},
  {name:"/mcp-service",category:"Infrastructure",description:"Manage Prismatic MCP server as macOS service for persistent operation",authority:"L2+",agent:"mcp-service-controller",status:"Production",usage:"low"},
  {name:"/reload",category:"Infrastructure",description:"Hot-reload MCP servers, AIAD registry and platform configuration without restart",authority:"L2+",agent:"aiad-hot-reload-coordinator",status:"Production",usage:"medium"},
  {name:"/setup-shell",category:"Infrastructure",description:"Shell environment setup and configuration for development",authority:"L2+",agent:"shell-setup-specialist",status:"Production",usage:"low"},
  {name:"/scripts-discover",category:"Infrastructure",description:"AI-powered script discovery, parameter completion and intelligent execution",authority:"L2+",agent:"scripts-infrastructure-supreme",status:"Production",usage:"medium"},

  // ===== PERIMETER =====
  {name:"/perimeter",category:"Perimeter",description:"External attack surface management dashboard and overview",authority:"L2+",agent:"perimeter-scanner",status:"Production",usage:"medium"},
  {name:"/perimeter-assets",category:"Perimeter",description:"Asset inventory with domain, IP, certificate discovery",authority:"L2+",agent:"perimeter-scanner",status:"Production",usage:"medium"},
  {name:"/perimeter-compliance",category:"Perimeter",description:"NIS2 and ZKB compliance assessment with gap analysis",authority:"L2+",agent:"compliance-checker",status:"Production",usage:"medium"},
  {name:"/perimeter-easm",category:"Perimeter",description:"Advanced EASM dashboard with security ratings (A-F)",authority:"L3",agent:"perimeter-scanner",status:"Production",usage:"medium"},

  // ===== API =====
  {name:"/prismatic-api-status",category:"API",description:"Prismatic API auto-introspecting REST gateway status",authority:"L2+",agent:"elixir-core-specialist",status:"Production",usage:"medium"},
  {name:"/prismatic-api-endpoints",category:"API",description:"List all auto-discovered API endpoints from facade modules",authority:"L2+",agent:"elixir-core-specialist",status:"Production",usage:"medium"},
  {name:"/prismatic-api-rescan",category:"API",description:"Trigger endpoint re-scan of all Prismatic facade modules",authority:"L3",agent:"elixir-core-specialist",status:"Production",usage:"low"},
  {name:"/prismatic-api-spec",category:"API",description:"Generate and view OpenAPI 3.0 specification",authority:"L2+",agent:"elixir-core-specialist",status:"Production",usage:"low"},

  // ===== SESSION =====
  {name:"/debrief",category:"Session",description:"Comprehensive session debrief with platform state analysis and changelog detection",authority:"L2+",agent:"session-debrief-specialist",status:"Production",usage:"high"},
  {name:"/rebrief",category:"Session",description:"Retrospective analysis of development activity across multiple sessions",authority:"L2+",agent:"session-context-synthesizer",status:"Production",usage:"medium"},
  {name:"/session-compress",category:"Session",description:"Advanced session context compression with multi-session pattern detection",authority:"P0",agent:"session-compressor-specialist",status:"Production",usage:"medium"},
  {name:"/session-track",category:"Session",description:"Session tracking actions for GitLab integration and progress monitoring",authority:"MANDATORY",agent:"session-gitlab-enforcer",status:"Production",usage:"high"},

  // ===== GITLAB =====
  {name:"/gitlab-api",category:"GitLab",description:"GitLab API operations for project and repository management",authority:"L2+",agent:"gitlab-api-specialist",status:"Production",usage:"medium"},
  {name:"/gitlab-auto-sync",category:"GitLab",description:"Automatic GitLab integration for all AIAD workflows",authority:"L2+",agent:"gitlab-auto-sync-orchestrator",status:"Production",usage:"medium"},
  {name:"/gitlab-ci",category:"GitLab",description:"GitLab CI/CD pipeline management and configuration",authority:"L2+",agent:"gitlab-ci-specialist",status:"Production",usage:"medium"},
  {name:"/gitlab-enforce",category:"GitLab",description:"GitLab enforcement for compliance and workflow standards",authority:"L3",agent:"brutal-gitlab-enforcer",status:"Production",usage:"medium"},
  {name:"/gitlab-mr",category:"GitLab",description:"GitLab merge request creation and management",authority:"L2+",agent:"gitlab-mr-specialist",status:"Production",usage:"medium"},
  {name:"/gitlab-supreme-sync",category:"GitLab",description:"Comprehensive GitLab synchronization with commit forensics and strategic planning",authority:"SUPREME",agent:"gitlab-sync-orchestrator",status:"Production",usage:"low"},
  {name:"/gitlab-sync",category:"GitLab",description:"GitLab issue synchronization and tracking operations",authority:"L2+",agent:"gitlab-issue-sync-specialist",status:"Production",usage:"medium"},

  // ===== COMPLIANCE =====
  {name:"/cer-report",category:"Compliance",description:"Czech company compliance report generation from ICO identifier",authority:"L2+",agent:"cer-compliance-commander",status:"Production",usage:"medium"},
  {name:"/cer-screen",category:"Compliance",description:"Employee screening for compliance and background verification",authority:"L2+",agent:"cer-screening-specialist",status:"Production",usage:"medium"},
  {name:"/cer-vet",category:"Compliance",description:"Czech company vetting using 8-digit ICO identifier",authority:"L2+",agent:"cer-compliance-commander",status:"Production",usage:"medium"},

  // ===== LLM OPERATIONS =====
  {name:"/llm",category:"LLM Operations",description:"Primary LLM operation management and orchestration",authority:"L2+",agent:"llm-unified-orchestrator",status:"Production",usage:"medium"},
  {name:"/local-llm",category:"LLM Operations",description:"Execute LLM requests using local providers with zero API cost",authority:"L2+",agent:"local-llm-coordinator",status:"Production",usage:"medium"},
  {name:"/openrouter",category:"LLM Operations",description:"OpenRouter LLM provider operations and management",authority:"L2+",agent:"openrouter-llm-specialist",status:"Production",usage:"low"},
  {name:"/chatgpt-bridge",category:"LLM Operations",description:"ChatGPT bridge operations for cross-LLM coordination",authority:"L2+",agent:"chatgpt-bridge-commander",status:"Production",usage:"low"},
  {name:"/chatgpt-analyze",category:"LLM Operations",description:"Launch ChatGPT ANALYZE conversation for deep code analysis",authority:"L2+",agent:"chatgpt-analyze",status:"Production",usage:"low"},
  {name:"/chatgpt-convert",category:"LLM Operations",description:"Convert content between LLM-specific formats and prompts",authority:"L2+",agent:"chatgpt-prompt-engineer",status:"Production",usage:"low"},

  // ===== FORMAL VERIFICATION =====
  {name:"/lean",category:"Formal Verification",description:"Execute Lean 4 code or prove a theorem with the lean-specialist agent",authority:"L2+",agent:"lean-specialist",status:"Production",usage:"low"},
  {name:"/prolog",category:"Formal Verification",description:"Prolog-based logical reasoning and inference operations",authority:"L2+",agent:"prolog-reasoning-agent",status:"Production",usage:"low"},
  {name:"/formal-verify",category:"Formal Verification",description:"Formal verification of system properties and invariants",authority:"L3",agent:"formal-verification-specialist",status:"Production",usage:"low"},
  {name:"/monte-carlo",category:"Formal Verification",description:"Monte Carlo simulation for probabilistic analysis and risk assessment",authority:"L2+",agent:"monte-carlo-specialist",status:"Production",usage:"low"},
  {name:"/trinity",category:"Formal Verification",description:"Trinity system status and rigidity score verification",authority:"L2+",agent:"trinity-specialist",status:"Production",usage:"low"},
  {name:"/trinity-3nl-fusion",category:"Formal Verification",description:"Validate input through Trinity-3NL fusion pipeline",authority:"L3",agent:"trinity-specialist",status:"Production",usage:"low"},
  {name:"/nabla-status",category:"Formal Verification",description:"NABLA Infinity epistemic framework status and health",authority:"L2+",agent:"nabla-specialist",status:"Production",usage:"low"},
  {name:"/reasoning",category:"Formal Verification",description:"Multi-paradigm reasoning combining Bayesian, logical and abductive inference",authority:"L2+",agent:"reasoning-coordinator",status:"Production",usage:"medium"},

  // ===== DEVOPS & CI/CD =====
  {name:"/cicd-unified",category:"DevOps",description:"Unified CI/CD workflow actions for pipeline management",authority:"L2+",agent:"cicd-tooling-specialist",status:"Production",usage:"medium"},
  {name:"/guardrails",category:"DevOps",description:"CI/CD guardrails enforcement for deployment safety",authority:"L3",agent:"cicd-guardrails-enforcer",status:"Production",usage:"medium"},

  // ===== PVM (Prismatic Virtual Machine) =====
  {name:"/pvm-compile",category:"PVM",description:"Compile validated IR to optimized PVM bytecode",authority:"L2+",agent:"pvm-compiler",status:"Production",usage:"low"},
  {name:"/pvm-execute",category:"PVM",description:"Execute compiled PVM programs with fault tolerance and real-time monitoring",authority:"L2+",agent:"pvm-executor",status:"Production",usage:"low"},
  {name:"/pvm-trace",category:"PVM",description:"Real-time execution tracing and debugging for PVM programs",authority:"L2+",agent:"pvm-executor",status:"Production",usage:"low"},
  {name:"/ir-generate",category:"PVM",description:"Generate Information Retrieval workflows from natural language descriptions",authority:"L2+",agent:"ir-generator",status:"Production",usage:"low"},
  {name:"/ir-benchmark",category:"PVM",description:"Comprehensive performance benchmarking with Benchee integration for IR workflows",authority:"L2+",agent:"ir-pvm-profiler",status:"Production",usage:"low"},
  {name:"/ir-examples",category:"PVM",description:"Interactive examples, templates and learning resources for IR workflows",authority:"L2+",agent:"ir-generator",status:"Production",usage:"low"},

  // ===== PRESALES =====
  {name:"/presales",category:"Presales",description:"Presales intelligence for company analysis and opportunity identification",authority:"L2+",agent:"presales-intelligence-commander",status:"Production",usage:"low"},
  {name:"/presales-analyze",category:"Presales",description:"Text, file and URL analysis for presales opportunity assessment",authority:"L2+",agent:"opportunity-analyzer",status:"Production",usage:"low"},
  {name:"/presales-assess",category:"Presales",description:"Technical assessment of opportunities and cases",authority:"L2+",agent:"technical-assessor",status:"Production",usage:"low"},
  {name:"/presales-case",category:"Presales",description:"Presales case management for status tracking and updates",authority:"L2+",agent:"presales-coordinator",status:"Production",usage:"low"},
  {name:"/presales-price",category:"Presales",description:"Pricing strategy analysis for opportunities and cases",authority:"L2+",agent:"pricing-strategist",status:"Production",usage:"low"},
  {name:"/presales-propose",category:"Presales",description:"Proposal writing and generation for presales opportunities",authority:"L2+",agent:"proposal-writer",status:"Production",usage:"low"},
  {name:"/presales-research",category:"Presales",description:"Competitor research and market intelligence for presales",authority:"L2+",agent:"competitor-researcher",status:"Production",usage:"low"},

  // ===== MISCELLANEOUS =====
  {name:"/seadf",category:"Framework",description:"Self-Evolving Autonomous Development Framework control and monitoring",authority:"L2+",agent:"seadf-ecosystem-commander",status:"Production",usage:"medium"},
  {name:"/rc1-orchestrate",category:"Framework",description:"Complete RC1 delivery pipeline execution with ROC optimization",authority:"SUPREME",agent:"archer-supreme",status:"Production",usage:"low"},
  {name:"/leon",category:"Maintenance",description:"Scout, hit, clean, protect and status operations for codebase maintenance",authority:"L2+",agent:"leon-cleaner",status:"Production",usage:"medium"},
  {name:"/inject",category:"Framework",description:"AIAD injection coordination for pattern and agent deployment",authority:"L2+",agent:"aiad-injection-coordinator",status:"Production",usage:"low"},
  {name:"/ecosystem",category:"Framework",description:"Platform ecosystem overview and status monitoring",authority:"L2+",agent:"ecosystem-coordinator",status:"Production",usage:"low"},
  {name:"/pattern",category:"Framework",description:"AI pattern lookup and pattern library access",authority:"L2+",agent:"pattern-lookup-specialist",status:"Production",usage:"low"},
  {name:"/ramon-mode",category:"Framework",description:"Ramon mode guardian for specialized help and assistance",authority:"L2+",agent:"ramon-mode-guardian",status:"Production",usage:"low"},
  {name:"/pack-sources",category:"Framework",description:"Create optimized source archives for AI/LLM analysis with mycelial evolution options",authority:"L2+",agent:"source-archive-specialist",status:"Production",usage:"medium"},
  {name:"/pack",category:"Framework",description:"Unified source archive command for AI/LLM context sharing across providers",authority:"L2+",agent:"source-archive-specialist",status:"Production",usage:"medium"},
  {name:"/coordinate",category:"Framework",description:"Orchestrate complex multi-agent operations with sequential and parallel execution",authority:"L3",agent:"multi-agent-coordinator",status:"Production",usage:"medium"},
  {name:"/dx-brutalist-analysis",category:"Framework",description:"Developer experience brutalist analysis of git history and workflow patterns",authority:"L2+",agent:"dx-brutalist-analyst",status:"Production",usage:"low"},
  {name:"/3nl",category:"Framework",description:"Three-layer neural linguistic processing and coordination",authority:"L2+",agent:"3nl-coordinator",status:"Production",usage:"low"},
  {name:"/evidence-enforcement",category:"Framework",description:"Evidence-based enforcement for claims and assertions validation",authority:"L3",agent:"evidence-enforcement-specialist",status:"Production",usage:"low"},
  {name:"/git-trees",category:"Framework",description:"Git tree-based codebase exploration at ~100x speed improvement",authority:"L2+",agent:"git-trees-specialist",status:"Production",usage:"medium"},
  {name:"/registry-sync",category:"Framework",description:"AIAD registry synchronization and indexing",authority:"L2+",agent:"registry-sync-specialist",status:"Production",usage:"low"},
  {name:"/evo-stats",category:"Framework",description:"Evolution statistics and metrics reporting",authority:"L2+",agent:"evolution-orchestrator",status:"Production",usage:"low"},
  {name:"/nmnd",category:"Framework",description:"NO MERCY NO DOUBTS doctrine activation and enforcement",authority:"L2+",agent:"nmnd-specialist",status:"Production",usage:"low"},
  {name:"/archer-supreme-dx",category:"Framework",description:"ARCHER SUPREME Developer Experience for ultimate development workflow optimization",authority:"SUPREME",agent:"archer-supreme-dx-commander",status:"Production",usage:"medium"},
  {name:"/czech-autocrawler-supreme",category:"Intelligence",description:"3NL Czech Registry Autocrawler with AIAD integration for business intelligence",authority:"L3",agent:"czech-autocrawler",status:"Production",usage:"low"},
  {name:"/six-sigma-psycho",category:"Quality",description:"Six Sigma quality gate enforcement with PSYCHO MODE intensity",authority:"SUPREME",agent:"quality-unified-supreme",status:"Production",usage:"low"},
  {name:"/debug-investigation",category:"Development",description:"Comprehensive debugging investigation for systematic root cause identification",authority:"L2+",agent:"debug-investigation-specialist",status:"Production",usage:"medium"},
  {name:"/debug-types",category:"Development",description:"Troubleshoot Dialyzer type inference issues and detect conflicting typespecs",authority:"L2+",agent:"type-inference-debugger",status:"Production",usage:"medium"},
  {name:"/coverage-baseline-create",category:"Quality",description:"Create coverage baseline for regression tracking and enforcement",authority:"L2+",agent:"quality-unified-supreme",status:"Production",usage:"low"},
  {name:"/aiad-dashboard",category:"Operations",description:"AIAD dashboard for intelligence and domain monitoring",authority:"L2+",agent:"aiad-dashboard-commander",status:"Production",usage:"medium"},
];

// Build related commands map by category
const categoryCommands = {};
commands.forEach(cmd => {
  if (!categoryCommands[cmd.category]) categoryCommands[cmd.category] = [];
  categoryCommands[cmd.category].push(cmd);
});

// Cross-category relations
const crossRelations = {
  'Orchestration': ['Development', 'Evolution', 'Quality'],
  'Development': ['Quality', 'Operations', 'Architecture'],
  'Quality': ['Development', 'Evolution', 'DevOps'],
  'Evolution': ['Quality', 'Orchestration', 'Framework'],
  'Intelligence': ['Operations', 'Compliance', 'Perimeter'],
  'M&A Operations': ['Intelligence', 'Compliance', 'Presales'],
  'Architecture': ['Development', 'Quality', 'Framework'],
  'Operations': ['Development', 'DevOps', 'GitLab'],
  'Stack Mode': ['Operations', 'Session', 'Documentation'],
  'Crisis': ['Operations', 'Orchestration', 'Defensive Security'],
  'Defensive Security': ['Crisis', 'Color Teams', 'Intelligence'],
  'Color Teams': ['Defensive Security', 'Intelligence', 'Quality'],
  'Documentation': ['Development', 'Quality', 'Session'],
  'Infrastructure': ['Operations', 'DevOps', 'Framework'],
  'Perimeter': ['Intelligence', 'Compliance', 'Defensive Security'],
  'API': ['Operations', 'Architecture', 'Development'],
  'Session': ['Operations', 'Documentation', 'GitLab'],
  'GitLab': ['Operations', 'DevOps', 'Session'],
  'Compliance': ['Intelligence', 'Perimeter', 'M&A Operations'],
  'LLM Operations': ['Development', 'Infrastructure', 'Orchestration'],
  'Formal Verification': ['Quality', 'Architecture', 'Evolution'],
  'DevOps': ['Operations', 'GitLab', 'Infrastructure'],
  'PVM': ['Development', 'Quality', 'Framework'],
  'Presales': ['Intelligence', 'M&A Operations', 'Compliance'],
  'Framework': ['Architecture', 'Evolution', 'Operations'],
  'Maintenance': ['Quality', 'Development', 'Infrastructure'],
};

function slugify(name) {
  // Remove leading /, lowercase, replace spaces with hyphens, remove non-alphanumeric except hyphens
  return name
    .replace(/^\//, '')
    .toLowerCase()
    .replace(/\s+/g, '-')
    .replace(/[^a-z0-9-]/g, '')
    .replace(/-+/g, '-')
    .replace(/^-|-$/g, '');
}

function escapeToml(str) {
  // Escape backslashes first, then quotes, to avoid double-escaping
  return str.replace(/\\/g, '\\\\').replace(/"/g, '\\"');
}

// Pre-compute all valid slugs so related-command lookups see the full set
const allSlugs = new Set();
commands.forEach(cmd => {
  const s = slugify(cmd.name);
  if (s) allSlugs.add(s);
});

// Track generated slugs for dedup during file write
const generatedSlugs = new Set();

// Count unique commands for the template text
const uniqueCommandCount = allSlugs.size;

let weight = 10;
let fileCount = 0;

commands.forEach((cmd) => {
  const slug = slugify(cmd.name);
  if (!slug || generatedSlugs.has(slug)) return; // skip duplicates or empty slugs
  generatedSlugs.add(slug);

  const syntax = `${cmd.name} [options]`;
  const sameCat = (categoryCommands[cmd.category] || []).filter(c => slugify(c.name) !== slug && allSlugs.has(slugify(c.name)));
  const crossCats = crossRelations[cmd.category] || [];

  // Build related commands section
  let relatedLines = [];

  // Same category (up to 3)
  sameCat.slice(0, 3).forEach(rc => {
    const rcSlug = slugify(rc.name);
    relatedLines.push(`- [${rc.name}](@/commands/${rcSlug}.md) - ${rc.description}`);
  });

  // Cross-category (up to 3 more, from related categories)
  let crossCount = 0;
  for (const crossCat of crossCats) {
    if (crossCount >= 3) break;
    const crossCmds = (categoryCommands[crossCat] || []).filter(c => slugify(c.name) !== slug);
    for (const rc of crossCmds) {
      if (crossCount >= 3) break;
      const rcSlug = slugify(rc.name);
      if (!relatedLines.some(l => l.includes(rcSlug))) {
        relatedLines.push(`- [${rc.name}](@/commands/${rcSlug}.md) - ${rc.description}`);
        crossCount++;
      }
    }
  }

  // Truncate description for clean display
  const desc = cmd.description.length > 200 ? cmd.description.substring(0, 197) + '...' : cmd.description;

  const content = `+++
title = "${escapeToml(cmd.name)}"
weight = ${weight}
[extra]
category = "${escapeToml(cmd.category)}"
description = "${escapeToml(desc)}"
syntax = "${escapeToml(syntax)}"
authority = "${escapeToml(cmd.authority)}"
agent = "${escapeToml(cmd.agent)}"
status = "${escapeToml(cmd.status)}"
usage = "${escapeToml(cmd.usage)}"
+++

## Overview

**${cmd.name}** is a ${cmd.status.toLowerCase()} command in the **${cmd.category}** category of the Prismatic Platform. ${desc}

This command operates under the **${cmd.authority}** authority level and is executed by the \`${cmd.agent}\` agent. It is part of the platform's ${uniqueCommandCount}-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

\`\`\`bash
${cmd.name} [options]
\`\`\`

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | ${cmd.authority} |
| **Executing Agent** | \`${cmd.agent}\` |
| **Status** | ${cmd.status} |
| **Usage Frequency** | ${cmd.usage.charAt(0).toUpperCase() + cmd.usage.slice(1)} |
| **Category** | ${cmd.category} |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by \`${cmd.agent}\` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | ${cmd.category === 'Quality' || cmd.category === 'Evolution' ? 'Direct quality gate enforcement' : 'Pre/post execution quality validation'} |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

${relatedLines.length > 0 ? `## Related Commands

${relatedLines.join('\n')}` : ''}
`;

  const filePath = path.join(outDir, `${slug}.md`);
  fs.writeFileSync(filePath, content, 'utf8');
  weight += 10;
  fileCount++;
});

console.log(`Generated ${fileCount} command pages in ${outDir}`);
