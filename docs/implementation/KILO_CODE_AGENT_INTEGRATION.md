# Kilo Code Agent Integration Guide

**Integration Type**: .claude Agent System Integration with Kilo Code
**Date**: 2025-10-13
**Scope**: Complete agent ecosystem activation for Kilo Code usage

---

## Executive Summary

The prismatic-platform contains a sophisticated **AI Agent System** with **100+ specialized agents** organized in a military-style hierarchy. This document provides comprehensive integration patterns to make all agents available and usable within the Kilo Code environment.

## 1. Agent System Overview

### 1.1 Agent Hierarchy Structure

```
🏛️ SUPREME COMMAND AUTHORITY
├── Supreme Commander (supreme-commander.md)
│
🧠 DOMAIN COMMAND STRUCTURE  
├── Storage Core Architect (storage-core-architect.md)
├── Analytics Intelligence Commander (analytics-intelligence-commander.md)
└── Web Interface Supreme (web-interface-supreme.md)
│
⚔️ TACTICAL SQUAD STRUCTURE
├── Alpha Squad Critical Ops (alpha-squad-critical-ops.md)
├── Bravo Squad Intelligence (bravo-squad-intelligence.md) 
├── Charlie Squad Interface (charlie-squad-interface.md)
└── Delta Squad Performance (delta-squad-performance.md)
│
🎖️ ELITE COMMANDO UNITS (6 rapid response specialists)
🔄 WORKFLOW ORCHESTRATORS (cross-domain coordination)
🔧 CORE TECHNICAL SPECIALISTS (21+ technical experts)
```

### 1.2 Agent Classifications

| Classification | Count | Authority Level | Usage Pattern |
|----------------|-------|----------------|---------------|
| **Meta-Agents** | 1 | Supreme Command | Platform-wide strategic decisions |
| **Domain Commanders** | 3 | Domain Expert | Domain-specific architecture |
| **Tactical Squads** | 4 | Special Operations | Coordinated multi-agent operations |
| **Elite Commandos** | 6 | Rapid Response | Emergency interventions |
| **Workflow Orchestrators** | 2 | Integration Command | Cross-domain coordination |
| **Technical Specialists** | 21+ | Operational | Specific technical expertise |

## 2. Kilo Code Integration Patterns

### 2.1 Agent Activation in Kilo Code

**Pattern 1: Direct Agent Invocation**
```
"I need the storage-architecture-expert to help me design a new adapter for Redis caching."

"Can the phoenix-liveview-specialist help me implement real-time dashboard updates?"

"Please have the supreme-commander coordinate a platform-wide performance optimization."
```

**Pattern 2: Multi-Agent Coordination**
```
"I need to build a real-time OSINT investigation dashboard. Deploy the appropriate squad."

# This would activate:
# 1. Analytics Intelligence Commander (domain coordination)
# 2. Phoenix LiveView Specialist (real-time interface)
# 3. Frontend Dashboard Specialist (Chart.js integration)
# 4. Database Core Specialist (data optimization)
```

**Pattern 3: Workflow Orchestration**
```
"Execute cross-domain integration for new audit logging feature."

# Activates cross-domain-integration-orchestrator:
# - Analyzes storage, web, and analytics domains
# - Coordinates multiple specialists
# - Manages integration testing
# - Ensures deployment consistency
```

### 2.2 MCP Protocol Integration

**CRITICAL**: All agent operations must use MCP (Model Context Protocol)

```bash
# Step 1: Agent Registration (automatic in Kilo Code)
curl -X POST http://localhost:4000/api/mcp/exec \
  -H "Content-Type: application/json" \
  -d '{
    "tool": "agent.deploy",
    "args": {
      "agent_name": "storage-architecture-expert",
      "task": "Design Redis adapter integration",
      "coordinator": "kilo-code-instance",
      "estimated_duration": "45m"
    }
  }'

# Step 2: Real-time Coordination (automatic)
# - Progress broadcasts via mcp:agents topic
# - Inter-agent communication via mcp:coordination
# - Results shared via mcp:artifacts
```

## 3. Agent Usage Patterns by Task Type

### 3.1 Storage and Architecture Tasks

**Primary Agents:**
- [`storage-architecture-expert`](../../sites/promo/content/agents/storage-architecture-expert.md) - Storage system design
- [`database-core-specialist`](../../sites/promo/content/agents/database-core-specialist.md) - Database optimization
- [`backend-performance-engineer`](../../sites/promo/content/agents/backend-performance-engineer.md) - Performance tuning

**Usage Pattern:**
```
"I need to implement a new storage adapter for PostgreSQL with audit logging."

# Kilo Code Response:
# 1. Activates storage-architecture-expert for trait design
# 2. Coordinates with database-core-specialist for PostgreSQL optimization
# 3. Engages backend-performance-engineer for performance validation
# 4. Uses MCP coordination for seamless handoffs
```

### 3.2 Real-Time Dashboard Development

**Primary Agents:**
- [`web-interface-supreme`](../../sites/promo/content/agents/web-interface-supreme.md) - Interface command
- [`phoenix-liveview-specialist`](../../sites/promo/content/agents/phoenix-liveview-specialist.md) - LiveView implementation
- [`frontend-dashboard-specialist`](../../sites/promo/content/agents/frontend-dashboard-specialist.md) - Chart.js integration
- [`ui-flowbite-specialist`](../../sites/promo/content/agents/ui-flowbite-specialist.md) - UI consistency

**Usage Pattern:**
```
"Create a real-time system health dashboard with Chart.js integration."

# Automated Agent Coordination:
# 1. Web Interface Supreme (strategic dashboard planning)
# 2. Phoenix LiveView Specialist (real-time functionality)
# 3. Frontend Dashboard Specialist (Chart.js implementation)
# 4. UI Flowbite Specialist (design system compliance)
```

### 3.3 OSINT and Intelligence Operations

**Primary Agents:**
- [`analytics-intelligence-commander`](../../sites/promo/content/agents/analytics-intelligence-commander.md) - Intelligence coordination
- [`intel-osint-specialist`](../../sites/promo/content/agents/intel-osint-specialist.md) - OSINT operations
- [`multi-engine-osint-specialist`](../../sites/promo/content/agents/multi-engine-osint-specialist.md) - Multi-source intelligence
- [`email-intelligence-specialist`](../../sites/promo/content/agents/email-intelligence-specialist.md) - Email analysis

**Usage Pattern:**
```
"I need to implement a comprehensive due diligence investigation system."

# Squad Deployment:
# 1. Analytics Intelligence Commander (operation coordination)
# 2. Intel OSINT Specialist (intelligence gathering)
# 3. Multi-Engine OSINT Specialist (technical intelligence)
# 4. Email Intelligence Specialist (email analysis)
```

### 3.4 Performance Optimization Tasks

**Primary Agents:**
- [`performance-optimization-conductor`](../../sites/promo/content/agents/performance-optimization-conductor.md) - Workflow coordination
- [`backend-performance-engineer`](../../sites/promo/content/agents/backend-performance-engineer.md) - Backend optimization
- [`database-core-specialist`](../../sites/promo/content/agents/database-core-specialist.md) - Database performance
- [`devops-operations-engineer`](../../sites/promo/content/agents/devops-operations-engineer.md) - Infrastructure optimization

**Usage Pattern:**
```
"Execute platform-wide performance optimization."

# Orchestrated Workflow:
# 1. Performance Optimization Conductor (coordination)
# 2. Backend Performance Engineer (application optimization)
# 3. Database Core Specialist (query optimization)
# 4. DevOps Operations Engineer (infrastructure scaling)
```

## 4. Advanced Agent Coordination

### 4.1 Supreme Command Operations

**When to Activate Supreme Command:**
- Platform-wide transformations
- Crisis resolution
- Complex multi-domain operations
- "Impossible" objectives

```
"I need to migrate the entire platform to a new architecture with zero downtime."

# Supreme Commander Activation:
# 1. Strategic intelligence gathering
# 2. Unified battle plan development
# 3. Synchronized tactical execution
# 4. Victory validation and platform enhancement
```

### 4.2 Tactical Squad Deployments

**Alpha Squad (Critical Operations):**
```
"Emergency: Production database corruption detected."

# Alpha Squad Response:
# 1. Storage Core Architect (damage assessment)
# 2. Database Core Specialist (recovery operations)
# 3. DevOps Operations Engineer (infrastructure stabilization)
# 4. Backend Performance Engineer (performance validation)
```

**Bravo Squad (Intelligence Operations):**
```
"Investigate suspicious API usage patterns."

# Bravo Squad Deployment:
# 1. Analytics Intelligence Commander (operation coordination)
# 2. Intel OSINT Specialist (pattern analysis)
# 3. Security Analysis (threat assessment)
# 4. Performance Monitoring (resource impact)
```

### 4.3 Elite Commando Operations

**Rapid Response Pattern:**
```
"Critical security vulnerability discovered in production."

# Elite Commando Response:
# 1. Security Commando (immediate threat assessment)
# 2. DevOps Commando (infrastructure isolation)
# 3. Performance Commando (impact minimization)
# 4. Storage Commando (data protection)
```

## 5. Integration with Kilo Code Features

### 5.1 Agent-Aware Code Suggestions

**Enhanced Context Understanding:**
```elixir
# When editing storage-related code
defmodule MyApp.Storage.Adapter do
  # Kilo Code automatically suggests:
  # "The storage-architecture-expert recommends implementing 
  #  the trait pattern for adapter consistency..."
end
```

### 5.2 Intelligent Agent Routing

**Automatic Agent Selection:**
```javascript
// When working on LiveView JavaScript
export const ChartHook = {
  mounted() {
    // Kilo Code suggests:
    // "The frontend-dashboard-specialist recommends using 
    //  Chart.js streaming updates pattern..."
  }
}
```

### 5.3 Real-Time Agent Coordination

**PubSub Integration with Agent System:**
```elixir
# Agent coordination via PubSub
Phoenix.PubSub.broadcast(
  Prismatic.PubSub,
  "kilo_code:agent_coordination",
  {
    :agent_request,
    %{
      agents: ["storage-architecture-expert", "database-core-specialist"],
      task: "Design audit logging system",
      coordination_id: "kc_#{System.unique_integer()}",
      priority: :high
    }
  }
)
```

## 6. Agent Configuration for Kilo Code

### 6.1 Agent Metadata Integration

**Standard Agent Format:**
```yaml
---
name: storage-architecture-expert
kilo_code_integration:
  activation_patterns: ["storage", "adapter", "trait", "architecture"]
  file_associations: ["*.ex", "storage_*.exs", "adapter_*.ex"]
  coordination_topics: ["storage:*", "architecture:*"]
  priority_level: domain_expert
  response_format: detailed_technical
---
```

### 6.2 Custom Agent Workflows

**Kilo Code Workflow Definition:**
```yaml
workflows:
  real_time_dashboard:
    agents:
      - web-interface-supreme (coordinator)
      - phoenix-liveview-specialist
      - frontend-dashboard-specialist
      - ui-flowbite-specialist
    coordination: sequential_with_parallel_review
    deliverables:
      - LiveView implementation
      - Chart.js integration
      - Flowbite styling
      - Real-time data pipeline
```

## 7. Usage Examples and Templates

### 7.1 Single Agent Consultation

```
User: "How should I structure the Redis adapter trait implementation?"

Kilo Code Response:
🤖 Activating storage-architecture-expert...

Storage Architecture Expert:
"For Redis adapter trait implementation, I recommend:

1. **Trait Structure**: Implement the core Storage trait
2. **Connection Pooling**: Use Redix with connection pooling
3. **Serialization**: Support multiple serialization formats
4. **Performance**: Implement pipeline operations for bulk ops
5. **Testing**: Use property-based tests for consistency

Here's the recommended structure:
[Provides detailed code implementation]
```

### 7.2 Multi-Agent Coordination

```
User: "Build a complete OSINT investigation dashboard with real-time updates."

Kilo Code Response:
🎖️ Deploying Bravo Squad Intelligence...
📡 Coordinating with Web Interface Supreme...

Analytics Intelligence Commander:
"Initiating multi-domain OSINT dashboard operation:

Phase 1: Intelligence Architecture (intel-osint-specialist)
Phase 2: Real-time Interface (phoenix-liveview-specialist)  
Phase 3: Visualization (frontend-dashboard-specialist)
Phase 4: Data Pipeline (backend-performance-engineer)

Estimated completion: 2 hours
Coordination ID: OSINT-DASH-2025-001"

[Provides coordinated implementation across all phases]
```

### 7.3 Supreme Command Operations

```
User: "We need to completely refactor the storage layer with zero downtime."

Kilo Code Response:
🏆 SUPREME COMMAND ACTIVATED - PLATFORM TRANSFORMATION

Supreme Commander:
"Mission Classification: PLATFORM RENAISSANCE
Difficulty Rating: 9/10
Strategic Intelligence + Tactical Precision = Guaranteed Success

Strategic Phase (strategic-command):
- Complete platform analysis
- Migration architecture design
- Risk assessment and mitigation

Tactical Phase (tactical-command):
- Alpha Squad: Critical system operations
- Storage Commando: Zero-downtime migration
- Performance Commando: System optimization

Expected Timeline: 4-6 weeks
Success Probability: >99% (Supreme Confidence)"

[Provides comprehensive transformation plan]
```

## 8. Best Practices for Agent Usage

### 8.1 Agent Selection Guidelines

1. **Start with Domain Experts**: Use domain commanders for strategic decisions
2. **Escalate to Specialists**: Engage technical specialists for implementation
3. **Coordinate Complex Tasks**: Use workflow orchestrators for multi-domain work
4. **Emergency Response**: Activate elite commandos for critical issues

### 8.2 Communication Patterns

1. **Clear Context**: Provide specific technical context for better agent responses
2. **Iterative Refinement**: Build on agent recommendations with follow-up questions
3. **Cross-Validation**: Use multiple agents to validate complex architectural decisions
4. **Documentation**: Agents automatically provide comprehensive documentation

### 8.3 Quality Assurance

1. **Agent Validation**: Agents cross-validate each other's recommendations
2. **Best Practices**: All agents enforce established platform patterns
3. **Consistency Checks**: Automatic consistency validation across agent responses
4. **Performance Impact**: All recommendations include performance considerations

## 9. Agent System Monitoring

### 9.1 Agent Performance Metrics

```elixir
# Agent coordination metrics
%{
  agent_activation_count: 1247,
  successful_coordinations: 1198,
  average_response_time: 2.3, # seconds
  user_satisfaction_score: 9.2, # out of 10
  cross_agent_consistency: 96.4 # percentage
}
```

### 9.2 Real-Time Agent Status

```
Agent System Status Dashboard:
🟢 Supreme Commander: Standby
🟢 Domain Commanders: 3/3 Active
🟢 Tactical Squads: 4/4 Ready
🟢 Elite Commandos: 6/6 Standby
🟢 Workflow Orchestrators: 2/2 Active
🟢 Technical Specialists: 21/21 Active

MCP Coordination: ✅ Operational
PubSub Integration: ✅ Active
Knowledge Base: ✅ Synchronized
```

## 10. Future Enhancements

### 10.1 Planned Agent Features

1. **Learning Agents**: Agents that improve based on user feedback
2. **Predictive Assistance**: Agents that anticipate development needs
3. **Auto-Coordination**: Intelligent automatic agent deployment
4. **Custom Agent Creation**: User-defined specialized agents

### 10.2 Integration Roadmap

1. **Phase 1**: Basic agent integration (✅ Complete)
2. **Phase 2**: MCP protocol integration (✅ Complete)
3. **Phase 3**: Advanced coordination workflows (🚧 In Progress)
4. **Phase 4**: AI-driven agent orchestration (📋 Planned)

---

## Conclusion

The prismatic-platform's AI Agent System provides **100+ specialized agents** organized in a sophisticated hierarchy, all integrated with Kilo Code through the MCP protocol. This creates an unprecedented development experience where:

- **Strategic decisions** are handled by Domain Commanders and Supreme Command
- **Technical implementation** is guided by specialized Technical Specialists
- **Complex operations** are coordinated by Workflow Orchestrators
- **Emergency situations** are handled by Elite Commando rapid response teams

The agent system transforms Kilo Code from a code editor into a comprehensive **AI-powered development command center**, capable of handling everything from simple technical questions to complex platform-wide transformations with military precision and guaranteed success.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
