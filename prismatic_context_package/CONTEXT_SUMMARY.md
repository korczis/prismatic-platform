# Prismatic Platform - Context Summary for ChatGPT

## Quick Overview

**Prismatic Platform** is an enterprise-grade, trait-based storage abstraction layer for Elixir/Phoenix applications with comprehensive OSINT (Open Source Intelligence) capabilities and business intelligence features.

## Key Architecture Principles

1. **Rust-Inspired Traits System**: Compile-time verified storage abstractions
2. **Multi-Backend Storage**: ETS, PostgreSQL, Meilisearch, KuzuDB, Redis support
3. **Phoenix LiveView**: Real-time web interface with Flowbite UI design system
4. **Enterprise Intelligence**: OSINT, financial analytics, business intelligence
5. **Agent Coordination**: Specialized AI agents for different domains

## Technology Stack

- **Backend**: Elixir 1.15+, Phoenix Framework, OTP
- **Frontend**: Phoenix LiveView, Flowbite + TailwindCSS, Chart.js
- **Storage**: Multi-backend trait system (ETS, PostgreSQL, Meilisearch, KuzuDB)
- **Features**: OSINT intelligence, financial analytics, enterprise consolidation

## Project Structure

```
prismatic/                          # Root umbrella project
├── apps/
│   ├── prismatic_storage_core/      # Core traits, protocols, behaviors
│   ├── prismatic/                   # Main API and coordination layer
│   ├── prismatic_web/               # Phoenix web interface
│   ├── prismatic_storage_ets/       # In-memory ETS adapter
│   └── prismatic_storage_*/         # Other storage adapters
├── tmp/self/                        # Analysis and context tracking
└── CLAUDE.md                       # Main documentation
```

## Key Features Implemented

### ✅ Storage Abstraction System
- Rust-inspired trait system for Elixir
- Multi-backend storage (ETS, PostgreSQL, Meilisearch, KuzuDB)
- Compile-time verification and type safety
- Streaming processing with GenStage/Flow

### ✅ OSINT Intelligence Platform
- **Persistent reports system** with full CRUD operations
- **Email investigation** with comprehensive analysis
- **Czech Legal OSINT** with justice.cz integration
- **Domain/IP analysis** with threat intelligence
- **Social media intelligence** gathering

### ✅ Enterprise Intelligence
- **Financial analytics** with real-time dashboards
- **Revenue forecasting** and performance tracking
- **Risk assessment** and market intelligence
- **Business consolidation** tools

### ✅ Web Interface
- **Phoenix LiveView** real-time interface
- **Flowbite design system** with professional UI
- **Chart.js integration** for data visualization
- **Responsive design** mobile-first approach
- **Dark mode support** and accessibility

## Current Status (Latest Updates)

### Recently Completed
1. **Company-specific UI removal** - Made system completely generic
2. **Persistent OSINT reports** - Enterprise-grade with versioning/audit
3. **Compilation fixes** - All critical errors resolved
4. **Enterprise financial dashboards** - Professional BI interface

### Architecture Highlights

#### Storage Trait System
```elixir
# Unified API across all backends
PrismaticStorage.put(:cache, "key", data)
PrismaticStorage.put(:database, "key", data)
PrismaticStorage.put(:search_index, "key", data)
```

#### Phoenix LiveView Integration
- Real-time updates via PubSub
- Chart.js hooks for data visualization
- Flowbite components for consistent UI
- Mobile-responsive design

#### OSINT Capabilities
- **Reports**: Persistent, searchable, exportable
- **Analysis**: Email, domain, IP, social media
- **Intelligence**: Threat detection, risk assessment
- **Integration**: Multi-source data correlation

## Development Patterns

### Agent Coordination
- Specialized agents for different domains
- `@agent-archer-coordinator` for system integration
- `@agent-ui-flowbite-specialist` for UI/UX
- `@agent-storage-architecture-expert` for data layer

### Code Quality
- Comprehensive documentation with CLAUDE.md files
- Property-based testing with ExUnit
- Contract testing for storage adapters
- Telemetry integration for monitoring

### Enterprise Features
- Security classifications (unclassified → secret)
- Audit trails and version control
- Export capabilities with redaction
- Role-based access control

## Files in This Package

### Core Documentation
- `CLAUDE.md` - Main project overview
- `prismatic_storage_core_CLAUDE.md` - Storage traits system
- `prismatic_CLAUDE.md` - Main API layer
- `prismatic_web_CLAUDE.md` - Web interface
- `prismatic_storage_ets_CLAUDE.md` - ETS adapter

### Configuration & Code
- `mix.exs` - Project dependencies and configuration
- `router.ex` - Complete routing structure
- `config/*.exs` - Environment configurations

### Analysis & Context
- `self/` - Comprehensive analysis and context tracking
- `claude_*_README.md` - Claude Code configuration docs

## Key Design Decisions

1. **Trait-Based Architecture**: Inspired by Rust for compile-time safety
2. **Multi-Backend Strategy**: Use optimal storage for each use case
3. **LiveView-First**: Real-time updates without complex JS frameworks
4. **Flowbite Design System**: Professional, accessible, responsive UI
5. **Enterprise Security**: Classifications, audit trails, access control

## Performance Characteristics

- **Zero runtime overhead** for trait dispatch
- **Concurrent operations** across multiple backends
- **Streaming processing** for large datasets
- **Real-time updates** via Phoenix PubSub
- **Efficient caching** with ETS adapter

## Use Cases

### OSINT Operations
- Threat intelligence gathering
- Digital forensics and investigation
- Corporate due diligence
- Security assessments

### Enterprise Analytics
- Financial performance monitoring
- Business intelligence dashboards
- Risk assessment and management
- Market analysis and positioning

### Storage Abstraction
- Multi-backend data management
- Seamless migration between storage systems
- Performance optimization per use case
- Vendor-agnostic architecture

## Future Roadmap

- **Multi-region replication** for distributed deployments
- **AI/ML integration** for advanced analytics
- **Advanced export formats** (PDF, Excel, etc.)
- **API gateway** for external integrations
- **Mobile app** for field operations

---

This context package provides comprehensive documentation for understanding the Prismatic Platform's architecture, capabilities, and current implementation status.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
