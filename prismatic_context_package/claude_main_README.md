# Prismatic Platform - Unified Storage & Intelligence - Claude Code Tooling

This directory contains comprehensive Claude Code tooling specifically designed for the Prismatic Platform - a unified, behaviour-based storage abstraction layer integrated with Crystal Clear Analytica's OSINT capabilities, multi-agentic intelligence systems, and advanced reputation monitoring for Elixir/Phoenix applications.

## 🎯 Overview

The Prismatic Platform combines sophisticated storage abstraction inspired by Rust's trait system with Crystal Clear Analytica's intelligence gathering capabilities. It enables seamless data operations across multiple storage backends (ETS, PostgreSQL, Meilisearch, KuzuDB) while providing comprehensive OSINT analysis, reputation monitoring, compliance checking, and multi-source intelligence fusion through a unified API using Elixir behaviours and protocols. The system features real-time Phoenix LiveView dashboards, advanced streaming data processing, and specialized intelligence operation workflows.

## 📁 Directory Structure

```
.claude/
├── README.md                    # This file - overview and usage guide
├── PRISMATIC.md                 # Comprehensive project development guide
├── AGENTS.md                    # Complete AI agent registry and guidelines
├── TOOLING_SUMMARY.md           # Complete tooling ecosystem summary
├── agents/                      # 🤖 Specialized AI agents (18 experts)
│   ├── README.md               # Agent system documentation
│   ├── px-core-expert.md       # Prismatic Storage platform expert
│   ├── elixir-core-specialist.md # Elixir/OTP development expert
│   ├── storage-architecture-expert.md # Storage systems architecture
│   ├── phoenix-liveview-specialist.md # Phoenix LiveView development
│   ├── ui-flowbite-specialist.md # Flowbite design system (mandatory)
│   ├── frontend-dashboard-specialist.md # BI dashboards & Chart.js
│   ├── database-core-specialist.md # PostgreSQL optimization
│   ├── backend-performance-engineer.md # Performance optimization
│   ├── devops-operations-engineer.md # Infrastructure & deployment
│   ├── qa-testing-specialist.md # Testing strategies & QA
│   ├── qa-review-specialist.md # Code quality & security
│   ├── intel-osint-specialist.md # OSINT & intelligence gathering
│   ├── ai-cognitive-specialist.md # Cognitive modeling & analysis
│   ├── ai-coordination-expert.md # Multi-agent coordination
│   ├── legacy-integration-specialist.md # Legacy system integration
│   ├── migration-orchestration-specialist.md # Data migration
│   ├── repository-analysis-expert.md # Multi-repository analysis
│   └── px-architecture-coordinator.md # Architecture coordination
├── knowledge/                   # 📚 Comprehensive knowledge base (50+ docs)
│   ├── README.md               # Knowledge base overview
│   ├── architecture/           # System architecture documentation
│   ├── patterns/               # Implementation patterns library
│   ├── evolution/              # System evolution history
│   ├── technology-stack/       # Technology documentation
│   ├── performance/            # Performance optimization guide
│   ├── deployment/             # Deployment strategies
│   ├── migration-guides/       # Migration documentation
│   ├── legacy-analysis/        # Legacy system analysis
│   └── reference/              # Quick reference materials
├── fragments/                   # 🧩 Reusable code patterns and examples
│   ├── README.md               # Fragment documentation
│   ├── behaviour-patterns.md    # Storage behavior implementations
│   ├── elixir-patterns.md      # Elixir/OTP patterns
│   ├── liveview-dashboard-patterns.md # LiveView dashboard patterns
│   ├── chart-patterns.md       # Chart.js integration patterns
│   ├── flowbite-components.md  # Flowbite UI components
│   ├── testing-patterns.md     # Testing strategies
│   └── trait-system-patterns.md # Trait system implementation
├── workflows/                   # 🔄 Development workflows
│   ├── README.md               # Workflow documentation
│   ├── storage-adapter-workflow.md # Adapter development flow
│   ├── cross-repository-feature-development-workflow.md
│   └── legacy-repository-consolidation-workflow.md
├── tools/                       # 🛠️ Development tools
│   ├── README.md               # Tools overview and documentation
│   └── adapter-generator.md    # Adapter scaffolding tool
├── commands/                    # 📦 CLI commands system
│   └── README.md               # Command system documentation
├── scripts/                     # 📜 Automation scripts
│   └── README.md               # Script documentation
├── orchestrators/               # 🎼 Multi-agent orchestration
├── integrations/                # 🔗 External integrations
├── templates/                   # 📋 Code templates
├── prompts/                     # 💬 Specialized prompts
└── settings/                    # ⚙️ Configuration
    └── README.md               # Settings documentation
```

## 🤖 Available Agents

### Core Project Agents
- **prismatic-expert**: Deep project knowledge, architecture decisions, behaviour system expertise
- **elixir-specialist**: Elixir/OTP patterns, functional programming, Phoenix development
- **storage-architect**: Multi-backend storage design, polyglot persistence, data modeling

### UI/UX Development
- **flowbite-designer**: Flowbite design system, mandatory LLM consultation workflow
- **liveview-specialist**: Real-time web applications, interactive dashboards, WebSocket integration
- **dashboard-specialist**: Business intelligence patterns, Chart.js integration, analytics

### Infrastructure & Quality
- **database-specialist**: PostgreSQL optimization, query performance, schema design
- **performance-engineer**: System optimization, profiling, scalability analysis
- **devops-engineer**: CI/CD, containerization, monitoring, deployment strategies
- **test-specialist**: Comprehensive testing, property-based testing, quality assurance
- **code-reviewer**: Code quality, security analysis, best practices enforcement

### Crystal Clear Analytica Intelligence Agents
- **osint-specialist**: Intelligence gathering, registry data analysis, investigation workflows
- **multi-engine-osint-specialist**: Multi-engine OSINT with Shodan, Censys, VirusTotal integration
- **google-hacking-specialist**: Advanced Google Dorking for sophisticated search engine OSINT
- **email-intelligence-specialist**: Email-to-profile intelligence construction and analysis
- **intelligence-fusion-coordinator**: Multi-source intelligence fusion and correlation analysis
- **crawler-development-specialist**: Web scraping development with AI-powered analysis
- **cognitive-analyst**: Cognitive profiling, manipulation detection, persuasion analysis
- **ai-agent-coordinator**: Multi-agent systems, cognitive modeling, agent societies
- **consolidation-architect**: Enterprise consolidation, dependency management, migration

### Specialized Intelligence Operations
- **navy-seal**: Deep-water OSINT operations in hostile digital environments
- **delta-force**: Precision OSINT operations with surgical accuracy
- **green-beret**: Unconventional OSINT warfare and irregular intelligence operations
- **ghost-recon**: Stealth OSINT reconnaissance with maximum operational security
- **falcon-strike**: Rapid multi-vector intelligence assault on high-value targets
- **siege-master**: Long-term intelligence siege with systematic target analysis

## 🚀 Quick Start

### Using Agents
Agents are automatically available when you type `/agents` in Claude Code. You can invoke them by:

1. **Natural Language**: "Can the prismatic-expert help me understand the trait system?"
2. **Direct Invocation**: Use the `/agents` command to see all available agents
3. **Automatic Selection**: Claude will automatically choose appropriate agents based on context

### Development Workflow
1. **Read Project Documentation**: Start with README.md, CLAUDE.md, AGENTS.md
2. **Choose Appropriate Agent**: Select based on your task type
3. **Follow Mandatory Patterns**: Especially UI/UX guidelines and precommit validation
4. **Use Code Fragments**: Leverage reusable patterns for common implementations

## 📋 Key Development Guidelines

### Mandatory Requirements
- **Precommit Validation**: Always run `mix precommit` before commits
- **Flowbite UI Compliance**: Follow mandatory LLM consultation workflow for UI changes
- **Documentation Sync**: Keep all documentation synchronized with code changes
- **Test Coverage**: Maintain 90%+ test coverage for all new code
- **Behaviour System Consistency**: Follow established behaviour patterns for storage adapters

### Architecture Principles
- **Trait-Based Abstraction**: Consistent interfaces across storage backends and intelligence sources
- **Multi-Source Intelligence**: Integration of OSINT, storage analytics, and reputation monitoring
- **Real-time First**: LiveView patterns for all interactive interfaces and intelligence dashboards
- **Streaming Architecture**: Proper backpressure handling with GenStage/Flow for data and intelligence processing
- **Health Monitoring**: Comprehensive telemetry and monitoring integration
- **Performance Optimization**: Efficient data processing, visualization, and intelligence analysis
- **Neutral Technology**: Ethical intelligence gathering within legal boundaries
- **Multi-Agentic Coordination**: Seamless coordination between specialized intelligence agents

### UI/UX Standards
- **Flowbite Design System**: Mandatory use of approved components and patterns
- **Chart.js Integration**: Real-time data visualization with proper performance
- **Responsive Design**: Mobile-first approach with consistent breakpoints
- **Accessibility**: WCAG compliance and screen reader support

## 🛠️ Common Tasks and Recommended Agents

### Adding New Storage Adapter
1. **storage-architect**: Design adapter architecture and trait implementation
2. **elixir-specialist**: Implement Elixir/OTP patterns and error handling
3. **test-specialist**: Create comprehensive test suite including property-based tests
4. **code-reviewer**: Review implementation for quality and consistency

### Building Real-time Dashboard
1. **flowbite-designer**: Design UI/UX following mandatory consultation workflow
2. **liveview-specialist**: Implement LiveView patterns and WebSocket integration
3. **dashboard-specialist**: Add Chart.js integration and BI analytics patterns
4. **performance-engineer**: Optimize real-time data processing and visualization

### System Performance Optimization
1. **performance-engineer**: Identify bottlenecks and optimization opportunities
2. **database-specialist**: Optimize queries and database performance
3. **elixir-specialist**: Implement efficient Elixir/OTP patterns
4. **test-specialist**: Add performance tests and benchmarking

### Crystal Clear Analytica Intelligence Operations
1. **intelligence-fusion-coordinator**: Multi-source intelligence correlation and analysis
2. **email-intelligence-specialist**: Comprehensive email-to-profile investigations
3. **google-hacking-specialist**: Advanced search engine OSINT operations
4. **crawler-development-specialist**: Custom intelligence collection systems

### Specialized Intelligence Missions
1. **navy-seal**: Complex multi-domain intelligence operations
2. **delta-force**: High-precision targeted investigations
3. **ghost-recon**: Stealth reconnaissance and monitoring
4. **siege-master**: Long-term systematic intelligence collection

### Enterprise Integration & Legacy Consolidation
1. **consolidation-architect**: Design integration and migration strategies
2. **devops-engineer**: Plan deployment and infrastructure requirements
3. **osint-specialist**: Analyze data sources and integration patterns
4. **code-reviewer**: Ensure security and compliance requirements

## 📖 Documentation and Resources

### Project Documentation
- **README.md**: Project overview and quick start guide
- **CLAUDE.md**: Project-specific instructions for Claude Code
- **AGENTS.md**: Complete behavioral guidelines (if available)
- **UI_DESIGN_GUIDELINES.md**: Mandatory UI/UX workflow requirements

### Technical References
- **Architecture Decision Records**: Located in `docs/adrs/` (if available)
- **API Documentation**: Generated with ExDoc
- **Component Library**: Flowbite documentation integration
- **Performance Benchmarks**: System performance baselines and targets

## 🔧 Configuration and Customization

### Project Preferences
The `settings/project-preferences.json` file contains Claude tooling configuration:
- Development environment preferences
- Code style and formatting rules
- UI/UX framework preferences
- Quality gate requirements
- Agent selection preferences

### Customizing Agents
Agents can be customized by modifying their `.md` files in the `agents/` directory. Each agent includes:
- Specialized knowledge and capabilities
- Integration patterns and examples
- Best practices and guidelines
- Common anti-patterns to avoid

## 🏗️ Integration with Prismatic & Intelligence Ecosystem

This Claude tooling is designed to work seamlessly with the broader Prismatic ecosystem and Crystal Clear Analytica capabilities:

- **prismatic**: Enterprise AI frameworks and consolidation tools
- **prismatic-legacy**: Cognitive modeling and analysis systems
- **sig**: OSINT platform with 250+ Czech registry integrations
- **Crystal Clear Analytica**: Digital reputation monitoring and compliance analysis
- **nabla-infinity**: Advanced computational and mathematical analysis
- **Multi-Engine OSINT**: Integration with Shodan, Censys, VirusTotal, specialized search engines
- **prismatic-platform**: This project - unified storage abstraction with integrated intelligence

The agents and tools are designed to leverage knowledge and patterns from all these related projects, providing comprehensive guidance for enterprise-grade development with advanced intelligence capabilities.

## 🤝 Contributing

When contributing to the Claude tooling:

1. **Maintain Consistency**: Follow existing patterns and documentation standards
2. **Update Documentation**: Keep all README files synchronized with changes
3. **Test Agent Knowledge**: Ensure agents provide accurate and helpful guidance
4. **Follow Project Guidelines**: Adhere to the same quality standards as the main project

## 📞 Getting Help

- **Agent Assistance**: Use `/agents` command to see all available specialized agents
- **Project Documentation**: Refer to main project documentation and ADRs
- **Code Examples**: Check `fragments/` directory for reusable patterns
- **Workflow Guidance**: Use prompts in `prompts/` directory for structured approaches

---

**Built with ❤️ for the Prismatic Platform with Crystal Clear Analytica Intelligence**

This Claude tooling ecosystem provides comprehensive support for developing, maintaining, and extending the unified Prismatic Platform with integrated storage abstraction, OSINT capabilities, reputation monitoring, and multi-agentic intelligence systems with expert AI assistance for every aspect of the development and intelligence lifecycle.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
