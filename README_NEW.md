# 🔮 Prismatic Platform

## Overview

The **Prismatic Platform** is a unified, trait-based storage abstraction layer for Elixir/Phoenix applications that provides a consistent API across multiple storage backends while maintaining compile-time safety and performance optimization capabilities. Built with Rust-inspired trait systems and designed for enterprise-scale operations.

## 🏗️ Architecture

The platform implements a multi-layered architecture with trait-based abstractions inspired by Rust's type system:

```
┌─────────────────────────────────────────────────────────────┐
│                    Application Layer                        │
│     Phoenix LiveView • REST APIs • Real-time Dashboards     │
├─────────────────────────────────────────────────────────────┤
│                    Coordination Layer                       │
│    Business Logic • Workflows • Agent Orchestration        │
├─────────────────────────────────────────────────────────────┤
│                 Storage Abstraction Layer                   │
│     Traits • Protocols • Compile-time Safety               │
├─────────────────────────────────────────────────────────────┤
│                   Storage Adapters                         │
│  ETS • PostgreSQL • Meilisearch • KuzuDB • Redis           │
├─────────────────────────────────────────────────────────────┤
│                Infrastructure Layer                         │
│   Docker • Kubernetes • Monitoring • Deployment            │
└─────────────────────────────────────────────────────────────┘
```

## 🎯 Key Features

### Storage Abstraction
- **Unified API**: Same interface across all storage backends
- **Compile-time Safety**: Missing implementations caught at compile time
- **Hot Swapping**: Switch storage backends without application changes
- **Multi-backend**: Use optimal storage for each use case simultaneously

### OSINT Intelligence Network
- **1000+ European Sources**: Comprehensive OSINT data collection
- **Real-time Monitoring**: 24/7 intelligence gathering and analysis
- **Agent Ecosystem**: Specialized intelligence agents for different domains
- **Automated Workflows**: Multi-source investigation and analysis

### Enterprise Features
- **Real-time Dashboards**: Phoenix LiveView with Chart.js integration
- **Advanced Analytics**: Business intelligence and performance metrics
- **Multi-tenancy**: Secure isolation and resource management
- **High Availability**: Distributed architecture with failover

## 🚀 Quick Start

### Prerequisites
- **Elixir** 1.15+
- **Erlang/OTP** 26+
- **Node.js** 18+ (for assets)
- **PostgreSQL** 14+ (optional)
- **Docker** & **Docker Compose** (optional)

### Installation

```bash
# Clone the repository
git clone https://github.com/korczis/prismatic-platform.git
cd prismatic-platform

# Install dependencies
mix deps.get

# Set up database (if using PostgreSQL)
mix ecto.setup

# Install and build assets
cd apps/prismatic_web/assets && npm install && cd ../../../
mix assets.setup

# Start the development server
mix phx.server
```

Visit [http://localhost:4000](http://localhost:4000) to access the web interface.

### Docker Setup

```bash
# Development environment
docker-compose -f docker-compose.dev.yml up

# Production environment
docker-compose up -d
```

## 📁 Project Structure

```
prismatic-platform/
├── apps/                          # Umbrella applications
│   ├── prismatic/                 # Main API and coordination
│   ├── prismatic_storage_core/    # Core traits and protocols
│   ├── prismatic_storage_*/       # Storage adapter implementations
│   ├── prismatic_web/             # Phoenix web interface
│   └── prismatic_crawler/         # OSINT data collection
├── .claude/                       # AI agent configurations
│   ├── agents/                    # Specialized AI agents
│   ├── workflows/                 # Automated workflows
│   ├── knowledge/                 # Intelligence knowledge base
│   └── osint_providers/           # OSINT source configurations
├── config/                        # Application configuration
├── deploy/                        # Deployment configurations
├── docker/                        # Docker configurations
├── livebooks/                     # Jupyter-style notebooks
├── scripts/                       # Automation scripts
└── test/                          # Test suites
```

## 🔧 Configuration

### Environment Variables

```bash
# Database
DATABASE_URL=ecto://username:password@localhost/prismatic_dev

# Phoenix
SECRET_KEY_BASE=***REMOVED***-base
PHX_HOST=localhost
PORT=4000

# Storage Backends
REDIS_URL=redis://localhost:6379
MEILISEARCH_URL=http://localhost:7700

# OSINT Configuration
OSINT_ENABLED=true
AGENT_REGISTRY_ENABLED=true
```

### Storage Backend Configuration

```elixir
# config/config.exs
config :prismatic_storage,
  adapters: [
    cache: PrismaticStorage.ETS,
    database: PrismaticStorage.Ecto,
    search: PrismaticStorage.Meilisearch,
    graph: PrismaticStorage.KuzuDB
  ]
```

## 📊 Usage Examples

### Basic Storage Operations

```elixir
# Store data across multiple backends
PrismaticStorage.put(:cache, "user:123", user_data)
PrismaticStorage.put(:database, "user:123", user_data)
PrismaticStorage.put(:search, "user:123", searchable_data)

# Retrieve data
{:ok, user} = PrismaticStorage.get(:cache, "user:123")

# Query data
results = PrismaticStorage.query(:search, "john doe")
```

### OSINT Intelligence Collection

```elixir
# Deploy OSINT investigation
investigation = OSINTCoordinator.start_investigation(
  target: "example-company",
  scope: [:financial, :legal, :media],
  priority: :high
)

# Monitor progress
OSINTCoordinator.get_progress(investigation.id)
```

### Agent Coordination

```elixir
# Deploy specialized agents
{:ok, agent} = AgentRegistry.deploy_agent(
  :insurance_fraud_detective,
  config: %{region: "EU", intensity: :high}
)

# Execute investigation
results = Agent.investigate(agent, claim_data)
```

## 🧪 Testing

```bash
# Run all tests
mix test

# Run specific app tests
mix test apps/prismatic_storage_core

# Run with coverage
mix test --cover

# Run performance tests
mix test --only performance
```

## 📈 Monitoring & Analytics

### Health Checks

```bash
# Application health
curl http://localhost:4000/health

# Storage adapter health
curl http://localhost:4000/api/health/storage

# Agent registry health
curl http://localhost:4000/api/agents/health
```

### Metrics & Dashboards

- **System Health**: CPU, Memory, Storage utilization
- **Performance Analytics**: Operations/second, latency distribution
- **Agent Analytics**: Investigation success rates, processing times
- **Business Intelligence**: Revenue metrics, customer insights

Access dashboards at:
- Main Dashboard: [http://localhost:4000/dashboard](http://localhost:4000/dashboard)
- System Health: [http://localhost:4000/system](http://localhost:4000/system)
- Agent Registry: [http://localhost:4000/agents](http://localhost:4000/agents)

## 🚢 Deployment

### Docker Deployment

```bash
# Build production image
docker build -f Dockerfile.prod -t prismatic-platform .

# Deploy with Docker Compose
docker-compose -f docker-compose.yml up -d
```

### Kubernetes Deployment

```bash
# Apply Kubernetes manifests
kubectl apply -f deploy/k8s/

# Check deployment status
kubectl get pods -n prismatic-platform
```

### Fly.io Deployment

```bash
# Deploy to Fly.io
fly deploy

# Check application status
fly status
```

## 🤝 Contributing

We welcome contributions! Please see our [Contributing Guide](CONTRIBUTING.md) for details.

### Development Setup

1. Fork the repository
2. Create a feature branch: `git checkout -b feature/amazing-feature`
3. Commit changes: `git commit -m 'Add amazing feature'`
4. Push to branch: `git push origin feature/amazing-feature`
5. Open a Pull Request

### Code Standards

- Follow Elixir formatting: `mix format`
- Run static analysis: `mix credo`
- Ensure test coverage: `mix test --cover`
- Update documentation: `mix docs`

## 📚 Documentation

### API Documentation

- **[Storage Core](apps/prismatic_storage_core/README.md)** - Core traits and protocols
- **[Web Interface](apps/prismatic_web/README.md)** - Phoenix LiveView dashboards
- **[OSINT System](OSINT_README.md)** - Intelligence collection system

### Guides

- **[Deployment Guide](DEPLOYMENT.md)** - Production deployment instructions
- **[Performance Guide](PERFORMANCE_ANALYTICS.md)** - Optimization strategies
- **[Agent Development](AGENTS.md)** - Creating custom agents

### Examples

- **[Livebooks](livebooks/)** - Interactive examples and tutorials
- **[Scripts](scripts/)** - Automation and utility scripts

## 🛡️ Security

### Data Protection

- **GDPR Compliance**: Built-in European data protection
- **Encryption**: End-to-end encryption for sensitive data
- **Access Control**: Role-based permissions and audit trails
- **Privacy**: Data minimization and right-to-be-forgotten

### Security Reporting

Please report security vulnerabilities to: security@prismatic-platform.com

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🆘 Support

### Community Support

- **GitHub Issues**: [Bug reports and feature requests](https://github.com/korczis/prismatic-platform/issues)
- **Discussions**: [Community discussions](https://github.com/korczis/prismatic-platform/discussions)

### Commercial Support

For enterprise support and consulting:
- Email: support@prismatic-platform.com
- Website: [https://prismatic-platform.com](https://prismatic-platform.com)

## 🏆 Acknowledgments

- **Elixir Community**: For the amazing ecosystem and tools
- **Phoenix Framework**: For the robust web framework
- **OSINT Community**: For intelligence methodologies and best practices
- **Contributors**: All the amazing people who contribute to this project

## 📊 Project Status

- **Version**: 1.0.0
- **Status**: Production Ready
- **Build**: ![Build Status](https://github.com/korczis/prismatic-platform/workflows/CI/badge.svg)
- **Coverage**: ![Coverage](https://codecov.io/gh/korczis/prismatic-platform/branch/main/graph/badge.svg)
- **License**: ![License](https://img.shields.io/badge/license-MIT-blue.svg)

---

**Built with ❤️ by the Prismatic Platform Team**