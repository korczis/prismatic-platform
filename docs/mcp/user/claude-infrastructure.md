# Claude Infrastructure Tools - Deep .claude Ecosystem Integration

**Version**: 2.0.0  
**Status**: Production Ready  
**Coverage**: Commands, Agents, Knowledge Base, and OSINT Sources  

---

## Overview

Claude Infrastructure tools provide deep integration with the `.claude` ecosystem, exposing the complete knowledge infrastructure built over years of AI-assisted development. These tools enable intelligent discovery, routing, and coordination across the vast Prismatic Platform knowledge base.

**Key Capabilities**:
- 📋 **Command Discovery** - Access to 47+ slash commands with intelligent search
- 🤖 **Agent Coordination** - AI-powered discovery and routing across 552+ agents
- 📚 **Knowledge Integration** - Deep access to 835+ documents and guides
- 🕵️ **OSINT Resources** - Query 27K+ intelligence sources and categories

**Architecture**: Built on intelligent parsing, semantic matching, and comprehensive caching for sub-second response times.

---

## Commands Infrastructure (2 tools)

Access and discovery tools for the complete slash command ecosystem.

### Available Tools

| Tool | Purpose | Cache TTL |
|------|---------|-----------|
| `claude.commands.list` | List commands with filtering and search | 5 minutes |
| `claude.commands.get` | Get detailed command specification | 5 minutes |

### claude.commands.list

List slash commands with multi-dimensional filtering and intelligent search.

**Parameters**:
```json
{
  "category": {
    "type": "string",
    "enum": ["intelligence", "development", "integration", "strategic", "agent-discovery", "infrastructure"],
    "description": "Filter by command category"
  },
  "search": {
    "type": "string", 
    "description": "Keyword search in names and descriptions"
  },
  "limit": {
    "type": "integer",
    "minimum": 1,
    "maximum": 100,
    "default": 20,
    "description": "Maximum number of results"
  },
  "sort_by": {
    "type": "string",
    "enum": ["name", "category", "usage_count", "last_updated"],
    "default": "name",
    "description": "Sort results by field"
  }
}
```

**Categories Overview**:
- **intelligence** - OSINT, investigation, and analysis commands
- **development** - Code generation, testing, and quality tools
- **integration** - API, deployment, and system integration
- **strategic** - High-level coordination and planning
- **agent-discovery** - Agent routing and coordination
- **infrastructure** - System management and monitoring

**Usage Examples**:
```bash
# List all OSINT commands
mcp call claude.commands.list '{
  "category": "intelligence",
  "limit": 20
}'

# Search for Czech-related commands
mcp call claude.commands.list '{
  "search": "czech",
  "limit": 10
}'

# Get development commands sorted by usage
mcp call claude.commands.list '{
  "category": "development", 
  "sort_by": "usage_count",
  "limit": 15
}'
```

**Response Example**:
```json
{
  "commands": [
    {
      "name": "/investigate",
      "category": "intelligence",
      "description": "Comprehensive multi-domain investigation command for any subject type",
      "features": [
        "multi-source intelligence gathering",
        "automated evidence collection",
        "risk assessment integration",
        "report generation"
      ],
      "usage_pattern": "/investigate \"target description\"",
      "last_updated": "2026-05-20",
      "estimated_complexity": "high",
      "average_execution_time": "15-45 minutes"
    },
    {
      "name": "/osint-investigate",
      "category": "intelligence", 
      "description": "OSINT operations with comprehensive source coordination",
      "features": [
        "123+ source adapters",
        "czech registry integration",
        "social media analysis",
        "automated correlation"
      ],
      "usage_pattern": "/osint-investigate \"target\" --depth=comprehensive",
      "last_updated": "2026-05-18",
      "estimated_complexity": "medium",
      "average_execution_time": "10-30 minutes"
    }
  ],
  "total": 2,
  "category_filter": "intelligence",
  "cache_status": "hit",
  "response_time_ms": 12
}
```

### claude.commands.get

Get detailed command specification with examples and parameters.

**Parameters**:
```json
{
  "command": {
    "type": "string",
    "description": "Command name (with or without leading slash)",
    "pattern": "^/?[a-zA-Z][a-zA-Z0-9_-]*$"
  }
}
```

**Usage Examples**:
```bash
# Get investigate command details
mcp call claude.commands.get '{"command": "/investigate"}'

# Get command without slash prefix
mcp call claude.commands.get '{"command": "orchestrate"}'
```

**Response Example**:
```json
{
  "command": "/investigate",
  "name": "Comprehensive Investigation",
  "category": "intelligence",
  "description": "Execute comprehensive multi-domain investigation for any subject type with automated evidence collection and risk assessment",
  "long_description": "The investigate command provides a unified interface for comprehensive investigations across multiple domains including corporate intelligence, person verification, cybersecurity analysis, and more. It automatically routes requests to specialized agents and coordinates evidence collection.",
  "parameters": [
    {
      "name": "target",
      "type": "string",
      "required": true,
      "description": "Investigation target (person, company, domain, etc.)"
    },
    {
      "name": "depth",
      "type": "string",
      "enum": ["basic", "standard", "comprehensive"],
      "default": "standard",
      "description": "Investigation depth level"
    },
    {
      "name": "focus",
      "type": "array",
      "items": {"enum": ["financial", "legal", "technical", "social"]},
      "description": "Focus areas for investigation"
    }
  ],
  "examples": [
    {
      "command": "/investigate \"Acme Corp s.r.o.\" --depth=comprehensive --focus=financial,legal",
      "description": "Comprehensive investigation of Czech company with financial and legal focus"
    },
    {
      "command": "/investigate john.doe@example.com --depth=basic",
      "description": "Basic investigation of email address and associated identity"
    }
  ],
  "features": [
    "Multi-source intelligence gathering",
    "Automated evidence correlation",
    "Risk scoring and assessment", 
    "Comprehensive reporting",
    "Real-time progress tracking"
  ],
  "output_formats": ["markdown", "json", "pdf"],
  "estimated_time": {
    "basic": "5-15 minutes",
    "standard": "15-30 minutes", 
    "comprehensive": "30-60 minutes"
  },
  "success_rate": 0.94,
  "last_updated": "2026-05-20",
  "version": "3.2.1",
  "raw_content": "# /investigate - Comprehensive Investigation Command\n\n## Overview\n..."
}
```

---

## Agent Infrastructure (3 tools)

Intelligent discovery and coordination across the 552+ agent ecosystem.

### Available Tools

| Tool | Purpose | Features |
|------|---------|----------|
| `claude.agents.list` | Browse agents with filtering | Multi-dimensional filtering |
| `claude.agents.get` | Get detailed agent specification | Complete metadata and capabilities |
| `claude.agents.discover` | AI-powered agent discovery | Semantic matching and scoring |

### claude.agents.list

Browse agents with comprehensive filtering and categorization.

**Parameters**:
```json
{
  "classification": {
    "type": "string",
    "enum": ["supreme", "strategic", "tactical", "specialist", "domain", "czech-intel"],
    "description": "Filter by agent classification"
  },
  "domain": {
    "type": "string", 
    "enum": ["osint", "llm", "storage", "web", "analytics", "security", "development", "infrastructure"],
    "description": "Filter by operational domain"
  },
  "authority_level": {
    "type": "string",
    "enum": ["supreme", "high", "medium", "standard"],
    "description": "Filter by authority level"
  },
  "status": {
    "type": "string",
    "enum": ["active", "idle", "standby", "maintenance"],
    "description": "Filter by current status"
  },
  "capabilities": {
    "type": "array",
    "items": {"type": "string"},
    "description": "Filter by required capabilities"
  },
  "limit": {
    "type": "integer",
    "minimum": 1,
    "maximum": 100, 
    "default": 20
  }
}
```

**Classifications Overview**:
- **supreme** - Highest authority agents with cross-domain coordination
- **strategic** - High-level planning and coordination agents
- **tactical** - Specialized execution agents for specific domains
- **specialist** - Deep expertise agents for narrow focus areas
- **domain** - General-purpose agents for broad domain coverage
- **czech-intel** - Specialized Czech Republic intelligence agents

**Usage Examples**:
```bash
# List supreme authority agents
mcp call claude.agents.list '{
  "classification": "supreme",
  "authority_level": "supreme"
}'

# Find OSINT specialists
mcp call claude.agents.list '{
  "domain": "osint",
  "classification": "specialist",
  "status": "active"
}'

# Search by capabilities
mcp call claude.agents.list '{
  "capabilities": ["czech_registry", "financial_analysis"],
  "limit": 10
}'
```

**Response Example**:
```json
{
  "agents": [
    {
      "id": "archer_supreme_intelligence_coordinator",
      "name": "ARCHER SUPREME Intelligence Coordinator",
      "classification": "supreme",
      "domain": "osint", 
      "authority_level": "supreme",
      "status": "active",
      "capabilities": [
        "impossible_mission_execution",
        "cross_domain_coordination", 
        "strategic_intelligence_synthesis",
        "crisis_resolution",
        "quality_enforcement"
      ],
      "specialization": "Ultimate authority for impossible intelligence missions",
      "last_active": "2026-05-23T15:30:00Z",
      "success_rate": 0.98,
      "average_response_time": "2-5 minutes"
    },
    {
      "id": "czech_business_intelligence_specialist",
      "name": "Czech Business Intelligence Specialist", 
      "classification": "specialist",
      "domain": "osint",
      "authority_level": "high",
      "status": "active",
      "capabilities": [
        "czech_business_registry_search",
        "ares_system_integration",
        "company_ownership_analysis",
        "financial_data_extraction",
        "regulatory_compliance_check"
      ],
      "specialization": "Czech Republic business and corporate intelligence",
      "last_active": "2026-05-23T15:25:00Z",
      "success_rate": 0.95,
      "average_response_time": "1-3 minutes"
    }
  ],
  "total": 2,
  "filters_applied": {
    "classification": "specialist",
    "domain": "osint"
  },
  "statistics": {
    "by_classification": {"supreme": 3, "specialist": 89, "tactical": 234},
    "by_domain": {"osint": 127, "development": 156, "security": 89},
    "active_agents": 487,
    "total_agents": 552
  }
}
```

### claude.agents.discover

AI-powered agent discovery with semantic matching and intelligent scoring.

**Parameters**:
```json
{
  "task_description": {
    "type": "string",
    "minLength": 10,
    "description": "Detailed description of the task or mission"
  },
  "domain_hint": {
    "type": "string",
    "enum": ["osint", "security", "development", "analytics", "web", "infrastructure", "llm"],
    "description": "Optional domain hint to improve matching"
  },
  "max_agents": {
    "type": "integer",
    "minimum": 1,
    "maximum": 20,
    "default": 5,
    "description": "Maximum number of agent recommendations"
  },
  "required_capabilities": {
    "type": "array",
    "items": {"type": "string"},
    "description": "Must-have capabilities"
  },
  "preferred_authority": {
    "type": "string", 
    "enum": ["supreme", "high", "medium", "standard"],
    "description": "Preferred authority level"
  },
  "urgency_level": {
    "type": "string",
    "enum": ["low", "medium", "high", "critical"],
    "default": "medium",
    "description": "Task urgency affecting agent selection"
  }
}
```

**Scoring Algorithm**:
- **Domain Relevance**: 30% - How well agent domain matches task
- **Capability Match**: 40% - Overlap between agent capabilities and task requirements  
- **Authority Level**: 10% - Agent authority and expertise level
- **Classification Fit**: 10% - Agent classification appropriateness for task
- **Semantic Similarity**: 10% - NLP-based task description matching

**Usage Examples**:
```bash
# Find agents for Czech business investigation
mcp call claude.agents.discover '{
  "task_description": "Investigate Czech company for potential M&A due diligence, including ownership structure, financial health, and regulatory compliance",
  "domain_hint": "osint",
  "max_agents": 5,
  "required_capabilities": ["czech_registry_access", "financial_analysis"],
  "preferred_authority": "high"
}'

# Emergency security analysis
mcp call claude.agents.discover '{
  "task_description": "Critical security breach analysis and immediate threat assessment for authentication system compromise",
  "domain_hint": "security",
  "max_agents": 3,
  "urgency_level": "critical",
  "preferred_authority": "supreme"
}'
```

**Response Example**:
```json
{
  "task_description": "Investigate Czech company for potential M&A due diligence",
  "agents": [
    {
      "agent_id": "czech_business_intelligence_specialist",
      "name": "Czech Business Intelligence Specialist",
      "match_score": 0.94,
      "domain": "osint",
      "authority_level": "high",
      "reasoning": "Perfect match for Czech business intelligence with specialized ARES registry access and M&A due diligence experience. High success rate for corporate investigations.",
      "capabilities_matched": [
        "czech_registry_access",
        "financial_analysis", 
        "ownership_structure_analysis",
        "regulatory_compliance_check",
        "due_diligence_reporting"
      ],
      "estimated_completion": "2-4 hours",
      "confidence": 0.92
    },
    {
      "agent_id": "ma_due_diligence_specialist",
      "name": "M&A Due Diligence Specialist",
      "match_score": 0.87,
      "domain": "analytics",
      "authority_level": "high", 
      "reasoning": "Strong M&A expertise with comprehensive due diligence methodology. May need coordination with Czech specialists for local registry access.",
      "capabilities_matched": [
        "financial_analysis",
        "due_diligence_reporting",
        "risk_assessment",
        "valuation_analysis"
      ],
      "estimated_completion": "3-6 hours",
      "confidence": 0.85
    },
    {
      "agent_id": "supreme_osint_coordinator",
      "name": "Supreme OSINT Coordinator",
      "match_score": 0.81,
      "domain": "osint",
      "authority_level": "supreme",
      "reasoning": "Supreme authority for complex investigations. Best for coordinating multiple specialist agents and ensuring comprehensive coverage.",
      "capabilities_matched": [
        "multi_source_coordination",
        "investigation_synthesis",
        "quality_assurance"
      ],
      "estimated_completion": "1-2 hours coordination + specialist execution",
      "confidence": 0.88
    }
  ],
  "discovery_strategy": "capability_semantic_hybrid",
  "total_agents_evaluated": 552,
  "processing_time_ms": 156,
  "recommendation_confidence": 0.89,
  "suggested_approach": "Primary: czech_business_intelligence_specialist, Coordinator: supreme_osint_coordinator, Validator: ma_due_diligence_specialist"
}
```

### claude.agents.get

Get comprehensive agent specification with detailed capabilities and coordination patterns.

**Parameters**:
```json
{
  "agent_id": {
    "type": "string",
    "description": "Unique agent identifier"
  }
}
```

**Usage Example**:
```bash
mcp call claude.agents.get '{
  "agent_id": "czech_business_intelligence_specialist"
}'
```

**Response Example**:
```json
{
  "agent_id": "czech_business_intelligence_specialist",
  "name": "Czech Business Intelligence Specialist", 
  "classification": "specialist",
  "domain": "osint",
  "authority_level": "high",
  "status": "active",
  "version": "2.1.3",
  "description": "Advanced specialist in Czech Republic business intelligence, corporate investigations, and regulatory compliance analysis",
  "long_description": "This agent combines deep knowledge of Czech business registries, legal frameworks, and investigation methodologies to provide comprehensive corporate intelligence. Specialized in ARES system integration, Sbírka listin analysis, and cross-reference validation.",
  "capabilities": {
    "primary": [
      "czech_business_registry_search",
      "ares_system_integration", 
      "company_ownership_analysis",
      "financial_data_extraction",
      "regulatory_compliance_check"
    ],
    "secondary": [
      "cross_border_entity_linking",
      "beneficial_ownership_mapping",
      "insolvency_proceedings_tracking",
      "court_records_analysis"
    ],
    "tools": [
      "ARES API integration",
      "Justice.cz scraping", 
      "Sbírka listin parsing",
      "OR.justice.cz automation",
      "Cross-validation algorithms"
    ]
  },
  "coordination_patterns": [
    {
      "pattern": "solo_investigation",
      "description": "Independent investigation with automated reporting",
      "typical_duration": "1-3 hours",
      "success_rate": 0.94
    },
    {
      "pattern": "coordinated_analysis", 
      "description": "Coordinate with financial and legal specialists",
      "typical_participants": ["financial_analyst", "legal_specialist"],
      "typical_duration": "2-4 hours",
      "success_rate": 0.97
    }
  ],
  "performance_metrics": {
    "success_rate": 0.95,
    "average_response_time_minutes": 45,
    "investigations_completed": 1247,
    "specialization_accuracy": 0.98,
    "user_satisfaction": 4.8
  },
  "usage_examples": [
    {
      "scenario": "Basic company lookup",
      "command": "/osint-investigate \"Example s.r.o.\" --agent=czech_business_intelligence_specialist",
      "expected_output": "Company profile with ownership, financials, legal status"
    },
    {
      "scenario": "M&A due diligence", 
      "command": "/investigate \"Target Company a.s.\" --depth=comprehensive --focus=financial,legal",
      "expected_output": "Comprehensive due diligence report with risk assessment"
    }
  ],
  "limitations": [
    "Limited to Czech Republic entities",
    "Requires active ARES system availability",
    "Some data may require manual validation"
  ],
  "last_updated": "2026-05-20",
  "created_by": "prismatic_platform_team",
  "raw_content": "# Czech Business Intelligence Specialist\n\n## Agent Profile\n..."
}
```

---

## Knowledge Base Integration (Future)

Access to the complete `.claude` knowledge infrastructure.

### Planned Tools

| Tool | Purpose | Coverage |
|------|---------|----------|
| `claude.knowledge.search` | Semantic and keyword search | 835+ documents |
| `claude.knowledge.index` | Browse knowledge structure | 21 domain folders |
| `claude.knowledge.summarize` | AI-powered summarization | Cross-document synthesis |
| `claude.knowledge.related` | Find related documents | Semantic linking |

### Knowledge Domains

- **Architecture & Design** - System architecture, patterns, decisions
- **Development Guides** - Best practices, coding standards, tools
- **Investigation Methods** - OSINT techniques, analysis frameworks  
- **Business Intelligence** - M&A processes, due diligence, analysis
- **Security Protocols** - Security standards, threat analysis, compliance
- **Agent Coordination** - Multi-agent patterns, coordination strategies
- **Platform Operations** - Deployment, monitoring, maintenance
- **Legal & Compliance** - Regulatory frameworks, compliance guides

---

## OSINT Sources Integration (Future)

Deep integration with the 27K+ OSINT source catalog.

### Planned Tools

| Tool | Purpose | Coverage |
|------|---------|----------|
| `claude.osint.sources` | Query available sources | 27,000+ sources |
| `claude.osint.categories` | Browse source categories | 150+ categories |
| `claude.osint.recommend` | Recommend sources for task | AI-powered matching |
| `claude.osint.execute` | Execute coordinated OSINT | Multi-source automation |

### Source Categories

- **Czech Sources** - Czech Republic specific databases and registries
- **EU Sources** - European Union wide databases and systems
- **Financial Sources** - Financial data, market intelligence, sanctions
- **Legal Sources** - Court records, legal databases, compliance
- **Social Sources** - Social media, professional networks, forums
- **Technical Sources** - Domain analysis, infrastructure, cybersecurity

---

## Performance & Caching

### Cache Strategy

| Tool Category | TTL | Cache Key Strategy |
|---------------|-----|-------------------|
| **Commands** | 5 minutes | content hash + filters |
| **Agents** | 5 minutes | agent registry timestamp |
| **Knowledge** | 15 minutes | file modification times |
| **OSINT** | 60 minutes | source catalog version |

### Performance Targets

- **Command List**: <10ms (cached), <100ms (cold)
- **Agent Discovery**: <50ms (semantic matching included)
- **Agent Detail**: <5ms (cached), <20ms (cold)
- **Knowledge Search**: <200ms (semantic search)
- **OSINT Query**: <100ms (source filtering)

### Memory Usage

- **Metadata Cache**: ~2MB (all commands + agents)
- **Search Indices**: ~5MB (semantic embeddings)
- **OSINT Catalog**: ~15MB (source metadata)
- **Total Footprint**: ~25MB per instance

---

## Integration Patterns

### Discovery-Execute Pattern
```bash
# 1. Discover relevant agents
mcp call claude.agents.discover '{
  "task_description": "Analyze security vulnerabilities in authentication system"
}'

# 2. Get detailed agent spec
mcp call claude.agents.get '{
  "agent_id": "security_audit_specialist"
}'

# 3. Execute via agent routing
mcp call agent.route '{
  "task": "Comprehensive security audit of JWT authentication",
  "agent_hint": "security_audit_specialist"
}'
```

### Command-Agent Coordination
```bash  
# 1. Find relevant commands
mcp call claude.commands.list '{
  "search": "investigation",
  "category": "intelligence"
}'

# 2. Get command details
mcp call claude.commands.get '{
  "command": "/investigate"
}'

# 3. Execute with discovered command pattern
# (via external execution or agent coordination)
```

### Knowledge-Driven Development
```bash
# 1. Search knowledge base
mcp call claude.knowledge.search '{
  "query": "authentication best practices",
  "domains": ["security", "development"]
}'

# 2. Find implementation agents
mcp call claude.agents.discover '{
  "task_description": "Implement secure authentication following platform standards"
}'

# 3. Coordinate implementation
# (combine knowledge + agents)
```

---

## Error Handling

### Common Error Types

```json
{
  "error": {
    "type": "agent_not_found",
    "code": "AGENT_ID_INVALID",
    "message": "Agent 'nonexistent_agent' not found in registry",
    "agent_id": "nonexistent_agent",
    "suggestions": ["czech_business_specialist", "business_intelligence_expert"]
  }
}
```

```json
{
  "error": {
    "type": "discovery_timeout", 
    "code": "SEMANTIC_MATCH_TIMEOUT",
    "message": "Agent discovery exceeded 10 second timeout",
    "task_description": "very complex multi-domain investigation...",
    "partial_results": 3
  }
}
```

### Recovery Strategies

1. **Agent Discovery** - Use broader search criteria or domain hints
2. **Command Lookup** - Check command name spelling and prefix
3. **Cache Issues** - Clear cache or wait for TTL expiry
4. **Timeout Handling** - Reduce scope or increase timeout limits

---

## Security & Access Control

### Authentication
- All tools require valid MCP session
- Agent access logged with user attribution
- Command execution tracked for audit

### Data Protection  
- No sensitive data in cache keys
- Agent metadata excludes internal details
- Knowledge content filtered for classification levels

### Rate Limiting
- Discovery operations: 20/minute per instance
- List operations: 100/minute per instance  
- Detail retrieval: 200/minute per instance

---

*Complete Claude Infrastructure Tools Reference | Version 2.0.0*
*Deep .claude Ecosystem Integration | 552+ Agents | 47+ Commands | AI-Powered Discovery*