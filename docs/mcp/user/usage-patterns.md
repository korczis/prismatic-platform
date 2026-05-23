# MCP Usage Patterns - Common Workflows & Best Practices

**Version**: 2.0.0  
**Last Updated**: 2026-05-23  
**Coverage**: Complete workflow patterns for all tool categories  

---

## Overview

This guide demonstrates practical usage patterns for the complete Prismatic Platform MCP tool surface, showing how to combine Foundation 17 tools, Legacy Gateway tools, and Claude Infrastructure tools for real-world scenarios.

**Workflow Categories**:
- 🏗️ **Development Workflows** - Code, test, and quality assurance
- 🕵️ **Investigation Workflows** - OSINT, due diligence, and analysis
- 🤝 **Coordination Workflows** - Multi-instance collaboration
- 🔄 **Platform Management** - Monitoring, maintenance, and evolution
- 🧠 **Knowledge Workflows** - Discovery, research, and documentation

---

## Development Workflows

### Complete Development Cycle

**Scenario**: Implement new authentication feature with tests and documentation.

```bash
# === PHASE 1: Platform Health & Setup ===

# 1. Verify platform health
mcp call runtime.health '{"verbose": true}'

# 2. Check relevant apps
mcp call app.list '{"filter": "auth"}'

# 3. Store session objective
mcp call blackboard.write '{
  "frame": "development_session",
  "key": "objective",
  "value": "Implement JWT authentication with refresh tokens",
  "ttl_seconds": 14400
}'

# === PHASE 2: Discovery & Planning ===

# 4. Find relevant agents
mcp call claude.agents.discover '{
  "task_description": "Implement secure JWT authentication system with refresh tokens, rate limiting, and proper error handling",
  "domain_hint": "development",
  "max_agents": 5,
  "required_capabilities": ["security_best_practices", "elixir_development"]
}'

# 5. Search for existing authentication patterns
mcp call search.grep '{
  "pattern": "def authenticate|JWT|Guardian",
  "paths": ["lib/"],
  "max_matches": 20
}'

# 6. Check for related commands
mcp call claude.commands.list '{
  "search": "authentication",
  "category": "development"
}'

# === PHASE 3: Implementation Coordination ===

# 7. Create coordination session for parallel work
mcp call coordination_create_session '{
  "session_name": "auth_implementation",
  "pattern": "leader_workers", 
  "participants": ["claude_instance_1", "claude_instance_2"],
  "coordination_strategy": "task_based"
}'

# 8. Store implementation plan
mcp call blackboard.write '{
  "frame": "auth_implementation",
  "key": "task_division",
  "value": {
    "claude_instance_1": "Core JWT implementation and Guardian setup",
    "claude_instance_2": "Test suite and integration tests"
  }
}'

# === PHASE 4: Development & Testing ===

# 9. Read existing authentication code
mcp call file.read '{"path": "lib/prismatic_web/controllers/auth_controller.ex"}'

# 10. Implement core authentication
mcp call file.write '{
  "path": "lib/prismatic_web/auth/jwt_manager.ex",
  "content": "defmodule PrismaticWeb.Auth.JwtManager do\n  @moduledoc \"\"\"\n  JWT token management with refresh capabilities\n  \"\"\"\n\n  # Implementation here...\nend",
  "create_backup": true
}'

# 11. Run compilation check
mcp call compile.check '{"warnings_as_errors": true}'

# 12. Run quality analysis
mcp call credo.check '{"strict": true}'

# 13. Execute tests
mcp call test.run '{
  "path": "test/prismatic_web/auth/",
  "name": "jwt"
}'

# === PHASE 5: Documentation & Completion ===

# 14. Store completion status
mcp call blackboard.write '{
  "frame": "auth_implementation", 
  "key": "status",
  "value": {
    "phase": "completed",
    "tests_passing": true,
    "documentation": "complete",
    "ready_for_review": true
  }
}'

# 15. Assert implementation knowledge
mcp call epistemic_assert '{
  "subject": "prismatic_web_authentication",
  "predicate": "implements",
  "object": {
    "jwt_management": true,
    "refresh_tokens": true,
    "rate_limiting": true,
    "guardian_integration": true
  },
  "confidence": 0.95,
  "evidence": ["test_suite_passing", "code_review_completed"]
}'
```

### Quality Assurance Pipeline

**Scenario**: Comprehensive quality check before deployment.

```bash
# 1. Platform health baseline
mcp call runtime.health '{"verbose": true}'

# 2. Compile all apps with warnings as errors
mcp call compile.check '{"warnings_as_errors": true, "force": true}'

# 3. Comprehensive static analysis
mcp call credo.check '{"strict": true}'

# 4. Run full test suite with coverage
mcp call test.run '{"path": "test/", "seed": 42}'

# 5. Search for TODO/FIXME items
mcp call search.grep '{
  "pattern": "TODO|FIXME|XXX|HACK",
  "paths": ["lib/", "test/"],
  "case_sensitive": false,
  "context_lines": 2
}'

# 6. Store quality metrics
mcp call blackboard.write '{
  "frame": "quality_assessment",
  "key": "metrics",
  "value": {
    "compilation": "clean",
    "credo_issues": 0,
    "test_coverage": 87.5,
    "todos_remaining": 3,
    "assessed_at": "2026-05-23T15:30:00Z"
  }
}'
```

---

## Investigation Workflows

### Complete M&A Due Diligence

**Scenario**: Comprehensive due diligence for Czech company acquisition.

```bash
# === PHASE 1: Investigation Setup ===

# 1. Initialize investigation frame
mcp call blackboard.write '{
  "frame": "ma_investigation_target",
  "key": "metadata",
  "value": {
    "target": "Target Company s.r.o.",
    "ico": "12345678",
    "investigation_type": "ma_due_diligence",
    "initiated_by": "ma_analyst_1",
    "deadline": "2026-05-30"
  }
}'

# 2. Discover specialized agents
mcp call claude.agents.discover '{
  "task_description": "Comprehensive M&A due diligence for Czech company including financial analysis, legal compliance, ownership structure, and risk assessment",
  "domain_hint": "osint",
  "max_agents": 8,
  "required_capabilities": ["czech_registry_access", "financial_analysis", "due_diligence_reporting"],
  "preferred_authority": "high"
}'

# 3. Find relevant investigation commands
mcp call claude.commands.list '{
  "category": "intelligence",
  "search": "czech"
}'

# === PHASE 2: Data Collection Coordination ===

# 4. Create coordination session for parallel investigation
mcp call coordination_create_session '{
  "session_name": "ma_dd_parallel_investigation",
  "pattern": "leader_workers",
  "participants": [
    "czech_business_intelligence_specialist",
    "financial_intelligence_expert", 
    "legal_compliance_analyst",
    "ma_due_diligence_specialist"
  ]
}'

# 5. Assert base company information
mcp call epistemic_assert '{
  "subject": "Target_Company_s.r.o.",
  "predicate": "has_ico",
  "object": "12345678",
  "confidence": 1.0,
  "evidence": [{"type": "user_provided", "source": "client_brief"}]
}'

# === PHASE 3: Multi-Domain Investigation ===

# 6. Store ARES registry findings
mcp call blackboard.write '{
  "frame": "ma_investigation_target",
  "key": "ares_data",
  "value": {
    "legal_name": "Target Company s.r.o.",
    "registration_date": "2018-03-15",
    "registered_capital": "CZK 200,000",
    "legal_form": "společnost s ručením omezeným",
    "status": "active",
    "court": "Krajský soud v Brně"
  },
  "metadata": {
    "source": "czech_business_intelligence_specialist",
    "confidence": 0.98,
    "extracted_at": "2026-05-23T15:30:00Z"
  }
}'

# 7. Store financial analysis
mcp call blackboard.write '{
  "frame": "ma_investigation_target",
  "key": "financial_profile",
  "value": {
    "revenue_2023": "CZK 45.2M",
    "revenue_2022": "CZK 38.7M",
    "growth_rate": 16.8,
    "ebitda_2023": "CZK 8.9M",
    "debt_to_equity": 0.34,
    "current_ratio": 2.1,
    "profitability": "strong"
  },
  "metadata": {
    "source": "financial_intelligence_expert",
    "confidence": 0.92,
    "data_quality": "verified"
  }
}'

# 8. Store ownership analysis
mcp call blackboard.write '{
  "frame": "ma_investigation_target", 
  "key": "ownership_structure",
  "value": {
    "shareholders": [
      {"name": "Founder A", "percentage": 60.0, "type": "individual"},
      {"name": "Investment Fund B", "percentage": 30.0, "type": "entity"},
      {"name": "Employee Pool", "percentage": 10.0, "type": "collective"}
    ],
    "beneficial_owners": [
      {"name": "Ultimate Beneficial Owner", "percentage": 45.0}
    ],
    "governance": "standard_sro_structure"
  }
}'

# === PHASE 4: Risk Assessment & Synthesis ===

# 9. Query all investigation findings
mcp call blackboard_query '{
  "frame": "ma_investigation_target",
  "filter": {"metadata.confidence": {"$gte": 0.8}},
  "sort_by": "metadata.extracted_at",
  "sort_order": "desc"
}'

# 10. Assert key relationships
mcp call epistemic_assert '{
  "subject": "Target_Company_s.r.o.", 
  "predicate": "majority_owned_by",
  "object": "Founder_A",
  "confidence": 0.95,
  "evidence": ["ownership_analysis", "registry_verification"]
}'

# 11. Store risk assessment
mcp call blackboard.write '{
  "frame": "ma_investigation_target",
  "key": "risk_assessment",
  "value": {
    "overall_risk": "low_to_medium",
    "financial_risk": "low",
    "legal_risk": "low", 
    "operational_risk": "medium",
    "market_risk": "medium",
    "key_risks": [
      "Dependency on key founder",
      "Market competition increasing",
      "Regulatory changes in sector"
    ],
    "risk_mitigation": "Standard acquisition protections recommended"
  }
}'

# === PHASE 5: Final Synthesis & Reporting ===

# 12. Get comprehensive frame statistics
mcp call blackboard_frame_stats '{
  "frame": "ma_investigation_target",
  "include_size_breakdown": true
}'

# 13. Export investigation data
mcp call blackboard_export '{
  "frame": "ma_investigation_target",
  "format": "comprehensive_json"
}'
```

### OSINT Target Analysis

**Scenario**: Comprehensive OSINT analysis for threat assessment.

```bash
# 1. Initialize OSINT investigation
mcp call blackboard.write '{
  "frame": "osint_target_analysis",
  "key": "target_profile", 
  "value": {
    "primary_identifier": "suspicious.domain.com",
    "investigation_type": "threat_assessment",
    "priority": "high",
    "analyst": "osint_specialist_1"
  }
}'

# 2. Discover OSINT agents
mcp call claude.agents.discover '{
  "task_description": "Comprehensive OSINT analysis of suspicious domain including infrastructure analysis, reputation assessment, and threat correlation",
  "domain_hint": "osint",
  "required_capabilities": ["domain_analysis", "threat_intelligence", "infrastructure_mapping"]
}'

# 3. Store domain analysis findings
mcp call blackboard.write '{
  "frame": "osint_target_analysis",
  "key": "domain_intelligence", 
  "value": {
    "whois_data": {
      "registrar": "Suspicious Registrar LLC",
      "creation_date": "2026-05-01",
      "registrant_country": "unknown"
    },
    "dns_analysis": {
      "nameservers": ["ns1.suspicious.net", "ns2.suspicious.net"],
      "mx_records": ["mail.suspicious.domain.com"],
      "suspicious_patterns": true
    },
    "ssl_certificate": {
      "issuer": "Let's Encrypt",
      "validity": "valid",
      "san_entries": ["*.suspicious.domain.com"]
    }
  }
}'

# 4. Assert threat indicators
mcp call epistemic_assert '{
  "subject": "suspicious.domain.com",
  "predicate": "exhibits_threat_indicators",
  "object": {
    "recently_registered": true,
    "privacy_protection": true,
    "suspicious_nameservers": true,
    "threat_score": 0.75
  },
  "confidence": 0.88,
  "evidence": ["whois_analysis", "dns_investigation", "reputation_check"]
}'
```

---

## Coordination Workflows

### Multi-Instance Parallel Development

**Scenario**: Coordinated feature development across multiple Claude instances.

```bash
# === INSTANCE 1 (Coordinator) ===

# 1. Create coordination session
mcp call coordination_create_session '{
  "session_name": "parallel_feature_development",
  "pattern": "leader_workers",
  "participants": ["claude_coord", "claude_impl", "claude_test", "claude_docs"],
  "coordination_strategy": "milestone_based",
  "timeout_minutes": 240
}'

# 2. Store project requirements
mcp call blackboard.write '{
  "frame": "parallel_development",
  "key": "requirements",
  "value": {
    "feature": "real_time_notifications",
    "components": ["websocket_handler", "notification_queue", "ui_components", "tests"],
    "deadline": "2026-05-25",
    "quality_gates": ["compile_clean", "tests_passing", "credo_compliant"]
  }
}'

# 3. Assign tasks to instances
mcp call coordination_assign_task '{
  "session_id": "parallel_feature_development",
  "instance_id": "claude_impl",
  "task": {
    "name": "websocket_implementation",
    "description": "Implement WebSocket handler and real-time message broadcasting",
    "files": ["lib/prismatic_web/channels/notification_channel.ex"],
    "estimated_duration": "90 minutes"
  }
}'

# === INSTANCE 2 (Implementation) ===

# 4. Report task start
mcp call coordination_report_progress '{
  "session_id": "parallel_feature_development", 
  "task_id": "websocket_implementation",
  "progress": 0,
  "status": "started",
  "message": "Beginning WebSocket channel implementation"
}'

# 5. Implement feature
mcp call file.write '{
  "path": "lib/prismatic_web/channels/notification_channel.ex",
  "content": "defmodule PrismaticWeb.NotificationChannel do\n  use Phoenix.Channel\n  # Implementation...\nend"
}'

# 6. Report completion
mcp call coordination_report_progress '{
  "session_id": "parallel_feature_development",
  "task_id": "websocket_implementation", 
  "progress": 100,
  "status": "completed",
  "message": "WebSocket implementation complete, ready for integration"
}'

# === ALL INSTANCES ===

# 7. Synchronize at milestone
mcp call coordination_barrier_sync '{
  "session_id": "parallel_feature_development",
  "checkpoint": "implementation_complete"
}'
```

### Knowledge Sharing Workflow

**Scenario**: Share investigation findings across multiple Claude instances.

```bash
# === INSTANCE A: Primary Investigator ===

# 1. Store primary findings
mcp call blackboard.write '{
  "frame": "shared_investigation",
  "key": "primary_findings",
  "value": {
    "target": "Investigation Subject",
    "confidence_level": 0.87,
    "key_facts": [
      "Fact 1: Verified through source A",
      "Fact 2: Corroborated by sources B and C"
    ],
    "requires_validation": ["Claim needing verification"],
    "investigator": "claude_instance_a"
  }
}'

# 2. Request specialized analysis
mcp call blackboard.write '{
  "frame": "shared_investigation",
  "key": "analysis_requests",
  "value": {
    "financial_analysis": {
      "requested_by": "claude_instance_a",
      "assigned_to": "claude_instance_b",
      "priority": "high",
      "data_provided": "financial_documents_frame"
    }
  }
}'

# === INSTANCE B: Financial Specialist ===

# 3. Read assignment
mcp call blackboard.read '{
  "frame": "shared_investigation",
  "key": "analysis_requests"
}'

# 4. Complete financial analysis
mcp call blackboard.write '{
  "frame": "shared_investigation",
  "key": "financial_analysis_results",
  "value": {
    "analyst": "claude_instance_b",
    "analysis": {
      "revenue_trend": "increasing_15_percent_yoy",
      "debt_levels": "conservative",
      "cash_flow": "positive_strong",
      "risk_factors": ["market_dependency", "key_person_risk"]
    },
    "confidence": 0.92,
    "completed_at": "2026-05-23T15:30:00Z"
  }
}'

# === INSTANCE A: Synthesis ===

# 5. Query all findings
mcp call blackboard_query '{
  "frame": "shared_investigation",
  "filter": {"value.confidence": {"$gte": 0.8}},
  "sort_by": "value.completed_at"
}'

# 6. Assert synthesized knowledge
mcp call epistemic_assert '{
  "subject": "Investigation_Subject",
  "predicate": "financial_status", 
  "object": "strong_healthy_growth",
  "confidence": 0.91,
  "evidence": ["primary_investigation", "specialized_financial_analysis"]
}'
```

---

## Platform Management Workflows

### Health Monitoring & Maintenance

**Scenario**: Comprehensive platform health assessment and maintenance.

```bash
# 1. Comprehensive health check
mcp call runtime.health '{"verbose": true}'

# 2. Check all umbrella apps
mcp call app.list '{"include_metadata": true}'

# 3. Store health baseline
mcp call blackboard.write '{
  "frame": "platform_health",
  "key": "health_baseline",
  "value": {
    "memory_usage_mb": 156,
    "process_count": 1247,
    "schedulers_online": 8,
    "apps_loaded": 92,
    "checked_at": "2026-05-23T15:30:00Z"
  }
}'

# 4. Trigger SEADF health scan
mcp call seadf_scan '{
  "scope": "health_optimization",
  "include_predictions": true
}'

# 5. Check for system improvements
mcp call seadf_status '{
  "include_metrics": true,
  "include_predictions": true
}'

# 6. Store optimization opportunities
mcp call blackboard.write '{
  "frame": "platform_health",
  "key": "optimization_opportunities",
  "value": {
    "memory_optimization": "available",
    "process_pool_tuning": "recommended", 
    "cache_optimization": "beneficial",
    "estimated_improvement": "15-25%"
  }
}'
```

### System Evolution Monitoring

**Scenario**: Monitor and coordinate system evolution cycles.

```bash
# 1. Get evolution status
mcp call seadf_status '{
  "include_metrics": true,
  "time_window_hours": 168
}'

# 2. Store evolution metrics
mcp call blackboard.write '{
  "frame": "system_evolution",
  "key": "weekly_metrics",
  "value": {
    "cycles_completed": 7,
    "improvements_implemented": 23,
    "issues_resolved": 45,
    "success_rate": 0.94,
    "average_cycle_time": "8.2 hours"
  }
}'

# 3. Trigger controlled evolution
mcp call seadf_evolve '{
  "scope": "targeted",
  "focus_areas": ["performance", "code_quality"],
  "max_duration_hours": 6,
  "dry_run": false
}'

# 4. Monitor evolution progress
# (This would be done periodically)
mcp call seadf_status '{
  "include_predictions": true
}'
```

---

## Knowledge Workflows

### Research & Documentation

**Scenario**: Research platform patterns and create documentation.

```bash
# 1. Search for authentication patterns
mcp call search.grep '{
  "pattern": "defmodule.*Auth|def authenticate",
  "paths": ["lib/"],
  "context_lines": 3
}'

# 2. Find related commands
mcp call claude.commands.list '{
  "search": "authentication",
  "limit": 10
}'

# 3. Get command specifications
mcp call claude.commands.get '{
  "command": "/implement-auth"
}'

# 4. Find relevant agents
mcp call claude.agents.list '{
  "capabilities": ["authentication", "security"],
  "limit": 5
}'

# 5. Store research findings
mcp call blackboard.write '{
  "frame": "documentation_research",
  "key": "auth_patterns_analysis",
  "value": {
    "existing_implementations": 3,
    "command_coverage": "comprehensive", 
    "agent_support": "strong",
    "documentation_gaps": ["refresh token patterns", "rate limiting examples"]
  }
}'

# 6. Assert documentation needs
mcp call epistemic_assert '{
  "subject": "authentication_documentation",
  "predicate": "requires_update",
  "object": {
    "areas": ["refresh_tokens", "rate_limiting"],
    "priority": "medium",
    "estimated_effort": "2-4 hours"
  },
  "confidence": 0.85
}'
```

---

## Advanced Patterns

### Intelligent Agent Orchestration

**Scenario**: Let the platform intelligently route and coordinate complex tasks.

```bash
# 1. Define complex mission
mcp call blackboard.write '{
  "frame": "complex_mission",
  "key": "mission_parameters",
  "value": {
    "objective": "Complete security audit with vulnerability assessment and remediation plan",
    "scope": "entire_platform",
    "urgency": "high",
    "quality_requirements": "supreme"
  }
}'

# 2. Discover optimal agent combination
mcp call claude.agents.discover '{
  "task_description": "Comprehensive security audit covering application security, infrastructure security, compliance assessment, and remediation planning for Elixir/Phoenix platform",
  "max_agents": 10,
  "urgency_level": "high",
  "preferred_authority": "supreme"
}'

# 3. Route mission to supreme coordinator
mcp call agent.route '{
  "task": "Execute comprehensive security audit with supreme quality standards",
  "requirements": ["security_expertise", "audit_methodology", "compliance_knowledge"]
}'

# 4. Monitor mission execution through blackboard
mcp call blackboard_query '{
  "frame": "complex_mission",
  "filter": {"value.status": {"$ne": "completed"}},
  "sort_by": "created_at"
}'
```

### Cross-Domain Knowledge Synthesis

**Scenario**: Synthesize knowledge across multiple investigation domains.

```bash
# 1. Query financial findings
mcp call blackboard_query '{
  "frame": "ma_investigation",
  "filter": {"key": {"$regex": "financial.*"}},
  "sort_by": "metadata.confidence",
  "sort_order": "desc"
}'

# 2. Query legal findings  
mcp call blackboard_query '{
  "frame": "ma_investigation",
  "filter": {"key": {"$regex": "legal.*"}},
  "sort_by": "metadata.confidence", 
  "sort_order": "desc"
}'

# 3. Apply cross-domain reasoning
mcp call epistemic_reason '{
  "rules": [
    {
      "name": "acquisition_viability",
      "if": "(?target financial_status strong) AND (?target legal_status clean) AND (?target market_position favorable)",
      "then": "(?target acquisition_recommendation positive)",
      "confidence_multiplier": 0.9
    }
  ],
  "namespace": "ma_investigation",
  "max_depth": 3
}'

# 4. Query synthesized conclusions
mcp call epistemic_query '{
  "query": "(?target acquisition_recommendation ?status)",
  "namespace": "ma_investigation",
  "include_reasoning": true
}'
```

---

## Error Handling Patterns

### Graceful Degradation

```bash
# 1. Attempt primary operation
# If this fails, continue with fallback

# 2. Primary: Get agent recommendation
mcp call claude.agents.discover '{
  "task_description": "Complex analysis task"
}' || {
  echo "Agent discovery failed, using fallback"
  
  # 3. Fallback: Manual agent selection
  mcp call claude.agents.list '{
    "domain": "analytics",
    "authority_level": "high",
    "limit": 5
  }'
}

# 4. Store error context for debugging
mcp call blackboard.write '{
  "frame": "error_context",
  "key": "discovery_failure",
  "value": {
    "attempted_operation": "agent.discover",
    "fallback_used": "agent.list", 
    "impact": "minor_degradation",
    "timestamp": "2026-05-23T15:30:00Z"
  }
}'
```

### Recovery Patterns

```bash
# 1. Check platform health before operations
HEALTH_OK=$(mcp call runtime.health '{}' | jq -r '.status')

if [ "$HEALTH_OK" != "healthy" ]; then
  echo "Platform unhealthy, attempting recovery"
  
  # 2. Try SEADF healing
  mcp call seadf_heal '{
    "scope": "critical_systems",
    "max_duration_minutes": 10
  }'
  
  # 3. Recheck health
  mcp call runtime.health '{}'
fi

# 4. Proceed with operations only if healthy
if [ "$HEALTH_OK" = "healthy" ]; then
  # Normal workflow continues...
  mcp call compile.check '{}'
fi
```

---

## Performance Optimization Patterns

### Parallel Execution

```bash
# Execute multiple independent operations in parallel
(
  mcp call runtime.health '{"verbose": true}' > health.json &
  mcp call app.list '{}' > apps.json &
  mcp call claude.agents.list '{"limit": 50}' > agents.json &
  wait
)

# Combine results
echo "Health check, app list, and agent discovery completed in parallel"
```

### Intelligent Caching

```bash
# 1. Check if results are cached in blackboard
CACHED=$(mcp call blackboard.read '{
  "frame": "cache",
  "key": "expensive_analysis_results"
}' 2>/dev/null)

if [ -z "$CACHED" ]; then
  echo "Cache miss, performing expensive analysis"
  
  # 2. Perform expensive operation
  RESULT=$(mcp call epistemic_reason '{
    "rules": [...],
    "max_depth": 5
  }')
  
  # 3. Cache result for 1 hour
  mcp call blackboard.write '{
    "frame": "cache",
    "key": "expensive_analysis_results",
    "value": '"$RESULT"',
    "ttl_seconds": 3600
  }'
else
  echo "Cache hit, using cached results"
  RESULT="$CACHED"
fi
```

---

## Best Practices Summary

### Development Workflows
1. **Always check platform health first** - Use `runtime.health` before intensive operations
2. **Use compilation checks early** - Run `compile.check` before tests 
3. **Leverage parallel coordination** - Use coordination sessions for multi-instance work
4. **Store session context** - Use blackboard for persistent state across operations

### Investigation Workflows  
1. **Initialize investigation frames** - Set up structured data storage early
2. **Use agent discovery** - Let the platform route to optimal specialists
3. **Apply systematic reasoning** - Use epistemic tools for logical analysis
4. **Maintain evidence trails** - Store all findings with confidence and sources

### Coordination Workflows
1. **Plan task division** - Use coordination sessions for parallel work
2. **Use barrier synchronization** - Coordinate milestones across instances
3. **Share context efficiently** - Use blackboard for cross-instance communication
4. **Monitor progress actively** - Track coordination status and progress

### Platform Management
1. **Monitor continuously** - Regular health checks and SEADF status
2. **Plan evolution cycles** - Schedule SEADF evolution during low traffic
3. **Use targeted operations** - Scope operations appropriately for efficiency
4. **Maintain audit trails** - Store all operations for compliance and debugging

---

*Complete MCP Usage Patterns Guide | Version 2.0.0*
*Practical workflows for all tool categories | Best practices | Error handling*