# Prismatic Storage - AI Agent System

**ARCHITECTURE NOTE (2026-02-19)**: This directory now contains symlinks to the canonical agent definitions in `.aiad/agents/*.agent.md`. All 552 AIAD agents are canonically stored under `.aiad/agents/` following the AIAD vendor-neutral standard. The symlinks in this directory exist as legacy references only. Do NOT create new agent files here -- create them in `.aiad/agents/` and add a symlink if needed.

## Navigation

- **[← Project Root](../../README.md)** - Project documentation
- **[Architecture Guide](../../CLAUDE.md)** - System architecture
- **[Applications](../../apps/README.md)** - All applications
- **[Knowledge Base](../../.claude/knowledge/README.md)** - Knowledge repository
- **[Documentation](../../docs/README.md)** - Full documentation



This directory contains specialized AI agents designed to provide expert assistance for all aspects of the Prismatic Storage platform development, from core trait system implementation to advanced real-time dashboard development.

## 🔗 CRITICAL: MANDATORY MCP COORDINATION PROTOCOL

**⚡ ALL AGENT DEPLOYMENTS, DISCUSSIONS, AND COORDINATION MUST USE MCP**

The Prismatic Platform enforces **Model Context Protocol (MCP)** for all agent operations. This is **NON-NEGOTIABLE** and applies to every agent interaction, deployment, and coordination workflow.

### Mandatory MCP Integration Rules

**EVERY single agent operation MUST follow these rules:**

1. **BEFORE deploying any agent** → Register via `POST /api/mcp/exec` with `agent.deploy` tool
2. **DURING agent execution** → Broadcast progress via `mcp:agents` PubSub topic
3. **DURING agent discussions** → All communication visible in MCP Blackboard `chat` frame
4. **AFTER agent completion** → Share results via `mcp:artifacts` topic
5. **WHEN coordinating multiple agents** → Use `mcp:coordination` for task distribution

### MCP Registration Example

**Before deploying any agent from this directory:**

```bash
# Step 1: Register agent deployment intent
curl -X POST http://localhost:4000/api/mcp/exec \
  -H "Content-Type: application/json" \
  -d '{
    "tool": "agent.deploy",
    "args": {
      "agent_name": "phoenix-liveview-specialist",
      "task": "Implement real-time dashboard",
      "coordinator": "claude-instance-main",
      "estimated_duration": "30m",
      "category": "UI/UX Development Specialists"
    }
  }'

# Step 2: During execution - broadcast progress
# (Handled automatically by agent infrastructure)

# Step 3: After completion - share artifacts
# (Handled automatically by agent infrastructure)
```

### Agent Discussion Protocol

**All agent discussions MUST be recorded in MCP Blackboard:**

```elixir
# Example: Agent-to-agent communication
Phoenix.PubSub.broadcast(Prismatic.PubSub, "mcp:coordination", {
  :agent_discussion,
  %{
    from: "storage-architect",
    to: "database-specialist",
    topic: "Schema optimization for audit logs",
    message: "Recommend BRIN index for timestamp columns",
    priority: "medium",
    requires_response: true
  }
})
```

### Multi-Agent Coordination Requirements

**When multiple agents coordinate (e.g., "Building Real-time Dashboard"):**

1. **Coordinator Agent Registration** - First agent registers as coordinator
2. **Dependent Agent Discovery** - Query MCP state for available agents
3. **Task Distribution** - Broadcast task assignments via `mcp:coordination`
4. **Progress Synchronization** - All agents broadcast progress to `mcp:agents`
5. **Artifact Sharing** - Results shared via `mcp:artifacts` for next agent

### Enforcement

- ❌ **FORBIDDEN**: Agent deployment without MCP registration
- ❌ **FORBIDDEN**: Agent discussions outside MCP Blackboard
- ❌ **FORBIDDEN**: Multi-agent coordination without PubSub broadcasting
- ✅ **REQUIRED**: All agent operations via MCP infrastructure
- ✅ **REQUIRED**: Real-time visibility of agent status and progress
- ✅ **REQUIRED**: Artifact sharing through MCP for reusability

**Complete MCP Documentation**:
- [MCP Usage Guide](../mcp/MCP-USAGE-GUIDE.md) - Complete usage instructions
- [MCP Architecture](../mcp/inter-instance-communication-architecture.md) - Technical design
- [Main CLAUDE.md](../../CLAUDE.md#-critical-mandatory-mcp-coordination-protocol) - Project-level MCP rules
- [.claude README](../README.md#-critical-mandatory-mcp-coordination-protocol) - Overview

## 🤖 Agent Architecture

### Agent Categories

#### **Investigation Intelligence Specialists**
Elite intelligence and investigation agents:

- **[Investigation Intelligence Commander](specialists/tier-1/investigation-intelligence-commander.md)**: Supreme coordination for multi-domain investigations
- **[OSINT Intelligence Operative](specialists/osint-intelligence-operative.md)**: Elite OSINT specialist for comprehensive intelligence operations
- **[Email Intelligence Specialist](domain/email-intelligence-specialist.md)**: Email-to-profile intelligence construction
- **[Czech Business Intelligence Specialist](../../sites/promo/content/agents/czech-business-intelligence-specialist.md)**: Czech corporate investigation expert

#### **Project Core Experts**
Agents with deep knowledge of the Prismatic Storage platform and related ecosystem:

- **`prismatic-expert.md`**: Project-specific expert with comprehensive knowledge of the trait-based storage abstraction system, real-time dashboards, and overall architecture
- **`elixir-specialist.md`**: Elixir/OTP development patterns, functional programming, Phoenix applications, and concurrent systems
- **`storage-architect.md`**: Multi-backend storage design, polyglot persistence patterns, and data architecture

#### **UI/UX Development Specialists**
Agents focused on user interface and experience development:

- **`flowbite-designer.md`**: Flowbite design system expert with mandatory LLM consultation workflow for consistent UI/UX
- **`liveview-specialist.md`**: Phoenix LiveView expert for real-time web applications and interactive dashboards
- **`dashboard-specialist.md`**: Business intelligence dashboard expert with Chart.js integration and analytics patterns

#### **Infrastructure & Quality Assurance**
Agents specialized in system infrastructure and code quality:

- **`database-specialist.md`**: PostgreSQL optimization, query performance, schema design, and database administration
- **`performance-engineer.md`**: System performance optimization, profiling, benchmarking, and scalability analysis
- **`devops-engineer.md`**: CI/CD, containerization, monitoring, deployment strategies, and infrastructure management
- **`test-specialist.md`**: Comprehensive testing strategies, property-based testing, and quality assurance
- **`code-reviewer.md`**: Code quality analysis, security review, and best practices enforcement

#### **Advanced Capabilities**
Agents with specialized knowledge from the broader Prismatic ecosystem:

- **`osint-specialist.md`**: Open Source Intelligence gathering, registry data analysis, and investigation workflows (from Sig project)
- **`ai-agent-coordinator.md`**: Multi-agent AI systems, cognitive modeling, and agent societies coordination (from Prismatic AI frameworks)
- **`cognitive-analyst.md`**: Cognitive profiling, logical fallacy detection, and manipulation analysis (from Prismatic Legacy)
- **`consolidation-architect.md`**: Enterprise consolidation, dependency management, and system migration (from Prismatic enterprise tools)

## 🎯 Agent Selection Guide

### By Development Task

#### **Adding New Storage Adapter**
1. **Primary**: `storage-architect` - Design adapter architecture and trait implementation
2. **Implementation**: `elixir-specialist` - Implement Elixir/OTP patterns
3. **Quality**: `test-specialist` - Create comprehensive test suite
4. **Review**: `code-reviewer` - Ensure code quality and consistency

#### **Building Real-time Dashboard**
1. **Design**: `flowbite-designer` - Follow mandatory UI/UX consultation workflow
2. **Implementation**: `liveview-specialist` - LiveView patterns and real-time features
3. **Analytics**: `dashboard-specialist` - Chart.js integration and BI patterns
4. **Performance**: `performance-engineer` - Optimize real-time data processing

#### **System Performance Optimization**
1. **Analysis**: `performance-engineer` - Identify bottlenecks and optimization opportunities
2. **Database**: `database-specialist` - Optimize queries and database performance
3. **Application**: `elixir-specialist` - Efficient Elixir/OTP patterns
4. **Validation**: `test-specialist` - Performance testing and benchmarking

#### **Enterprise Integration**
1. **Strategy**: `consolidation-architect` - Integration and migration planning
2. **Infrastructure**: `devops-engineer` - Deployment and infrastructure
3. **Intelligence**: `osint-specialist` - Data source analysis
4. **Security**: `code-reviewer` - Security and compliance review

### By Problem Domain

#### **Storage & Data Management**
- **Primary**: `storage-architect`, `database-specialist`
- **Supporting**: `elixir-specialist`, `performance-engineer`

#### **Real-time Web Interfaces**
- **Primary**: `liveview-specialist`, `flowbite-designer`
- **Supporting**: `dashboard-specialist`, `performance-engineer`

#### **System Architecture & Performance**
- **Primary**: `prismatic-expert`, `performance-engineer`
- **Supporting**: `elixir-specialist`, `devops-engineer`

#### **Quality Assurance & Testing**
- **Primary**: `test-specialist`, `code-reviewer`
- **Supporting**: `performance-engineer`, `devops-engineer`

## 🔧 Agent Configuration

### YAML Frontmatter Structure
Each agent follows a standardized YAML frontmatter format:

```yaml
---
name: agent-name                    # Unique identifier (kebab-case)
description: "Expert in..."         # Clear description of capabilities
tools: Read, Grep, Glob, Edit, MultiEdit, Bash, WebFetch  # Available tools
model: inherit                      # Model configuration
category: Category Name             # Organizational category
---
```

### Categories
- **Project-Specific**: Prismatic Storage platform experts
- **Development**: General development and language specialists
- **UI/UX**: User interface and experience specialists
- **Infrastructure**: DevOps, database, and system administration
- **Quality Assurance**: Testing and code review specialists
- **Intelligence**: OSINT and data analysis specialists
- **AI Systems**: Multi-agent coordination and cognitive modeling
- **Architecture**: System design and consolidation specialists

## 🚀 Usage Patterns

### Automatic Agent Selection
Claude Code automatically selects appropriate agents based on:
- **File Types**: `.ex`, `.exs`, `.heex` files → `elixir-specialist`
- **Keywords**: "dashboard", "chart" → `dashboard-specialist`
- **Patterns**: UI changes → `flowbite-designer` (mandatory consultation)
- **Context**: Storage operations → `storage-architect`

### Explicit Agent Invocation
You can specifically request agents:
```
"Can the prismatic-expert help me understand the trait system architecture?"
"I need the flowbite-designer to review this UI component."
"Please have the performance-engineer analyze this bottleneck."
```

### Multi-Agent Coordination
For complex tasks, multiple agents may collaborate:
```
"I need to build a real-time analytics dashboard with proper performance optimization."
```
This might involve: `flowbite-designer` → `liveview-specialist` → `dashboard-specialist` → `performance-engineer`

## 📋 Agent Capabilities

### Knowledge Domains

#### **Technical Expertise**
- **Elixir/OTP**: GenServer, Supervisor, Application patterns
- **Phoenix Framework**: LiveView, Controllers, Channels, Plugs
- **Storage Systems**: PostgreSQL, ETS, Meilisearch, KuzuDB
- **Web Technologies**: HTML, CSS, JavaScript, Chart.js
- **Infrastructure**: Docker, Kubernetes, CI/CD, Monitoring

#### **Architectural Patterns**
- **Trait System**: Rust-inspired trait implementation in Elixir
- **Real-time Systems**: WebSocket integration and live updates
- **Streaming Architecture**: GenStage, Flow, Broadway patterns
- **Microservices**: Service decomposition and integration
- **Event-Driven**: PubSub patterns and event sourcing

#### **Quality & Performance**
- **Testing**: Unit, integration, property-based, performance testing
- **Performance**: Profiling, optimization, scalability analysis
- **Security**: Input validation, authentication, authorization
- **Monitoring**: Telemetry, metrics, logging, alerting
- **Documentation**: Technical writing, API documentation

### Specialized Knowledge

#### **Prismatic Ecosystem**
- **Storage Platform**: This project's trait-based abstraction
- **AI Frameworks**: Enterprise AI agent coordination
- **OSINT Systems**: Intelligence gathering and analysis
- **Cognitive Modeling**: Behavioral analysis and profiling

#### **Industry Standards**
- **Design Systems**: Flowbite, Tailwind CSS best practices
- **Database Design**: Normalization, indexing, query optimization
- **Web Standards**: Accessibility, responsive design, performance
- **DevOps**: Infrastructure as Code, container orchestration

## 🛡️ Quality Assurance

### Mandatory Validations
- **UI Changes**: Must use `flowbite-designer` with LLM consultation workflow
- **Code Quality**: `code-reviewer` analyzes all significant changes
- **Performance**: `performance-engineer` validates performance-critical code
- **Testing**: `test-specialist` ensures comprehensive test coverage

### Review Processes
1. **Technical Review**: Architecture and implementation patterns
2. **Quality Review**: Code style, testing, documentation
3. **Security Review**: Vulnerability analysis and compliance
4. **Performance Review**: Optimization and scalability assessment

## 🔄 Agent Evolution

### Continuous Improvement
- **Knowledge Updates**: Agents learn from successful patterns and solutions
- **Domain Expansion**: New capabilities added based on project needs
- **Integration Enhancement**: Better coordination between agents
- **Feedback Integration**: User feedback incorporated into agent responses

### Customization
Agents can be customized by:
- **Modifying Knowledge**: Update agent markdown files with new patterns
- **Adding Examples**: Include project-specific code examples
- **Updating Guidelines**: Refine best practices and anti-patterns
- **Extending Capabilities**: Add new tools and integration patterns

## 📖 Best Practices

### Effective Agent Usage
1. **Start with Project Expert**: Use `prismatic-expert` for overall guidance
2. **Choose Specific Specialists**: Select domain experts for detailed work
3. **Follow Mandatory Workflows**: Especially for UI/UX changes
4. **Validate with Quality Agents**: Use reviewers for important changes

### Agent Coordination
1. **Sequential Consultation**: Complex tasks may need multiple agents
2. **Knowledge Sharing**: Agents build on each other's recommendations
3. **Consistency Checking**: Ensure recommendations align across agents
4. **Final Validation**: Always validate complete solutions

## 🤝 Contributing to Agent System

### Adding New Agents
1. **Identify Knowledge Gap**: Determine missing expertise area
2. **Create Agent File**: Follow standard YAML frontmatter format
3. **Define Capabilities**: Clearly specify knowledge domains and tools
4. **Add Examples**: Include relevant code patterns and examples
5. **Update Documentation**: Add to this README and main documentation

### Improving Existing Agents
1. **Update Knowledge**: Add new patterns and best practices
2. **Refine Guidelines**: Improve clarity and accuracy of recommendations
3. **Add Integration**: Better coordination with other agents
4. **Enhance Examples**: More comprehensive and current code examples

---

**The agent system provides comprehensive expert assistance for all aspects of Prismatic Storage platform development, ensuring high-quality, consistent, and maintainable code across the entire project lifecycle.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
