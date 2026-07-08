# Prismatic Storage - Development Commands
## 📑 Navigation

- **[← Project Root](../../README.md)** - Project documentation
- **[Architecture Guide](../../CLAUDE.md)** - System architecture
- **[Applications](../../apps/README.md)** - All applications
- **[Knowledge Base](../../.claude/knowledge/README.md)** - Knowledge repository
- **[Documentation](../../docs/README.md)** - Full documentation



This directory contains comprehensive development commands and CLI utilities specifically designed for the Prismatic Storage platform. These commands provide streamlined workflows for common development, testing, and operational tasks.

## 📦 Command Categories

### **Intelligence Operations Commands**
Advanced OSINT and investigation commands:

- **[`/investigate`](../../sites/promo/content/commands/investigate.md)** - 🔍 **Universal Investigation Command** - Central hub for investigating any subject with intelligent routing
- **[`/email-osint`](../../sites/promo/content/commands/email-osint.md)** - Email-to-profile intelligence construction
- **[`/ghost-recon`](../../sites/promo/content/commands/ghost-recon.md)** - Maximum stealth reconnaissance operations
- **[`/delta-force`](../../sites/promo/content/commands/delta-force.md)** - Precision intelligence operations
- **[`/osint-engines`](../../sites/promo/content/commands/osint-engines.md)** - Multi-engine intelligence operations

### **Development Commands**
Daily development workflow automation and utilities:

- **[`/commit`](../../sites/promo/content/commands/commit.md)** - Atomic commit coordination with comprehensive messages
- **[`/deploy`](../../sites/promo/content/commands/deploy.md)** - 🚀 **Intelligent Fly.io Deployment** - Automated deployment with smoke tests, log analysis, and self-healing fix workflow

### **Platform Integration Commands**
System integration and management:

- **[`/connect`](../../sites/promo/content/commands/connect.md)** - Live system connection and monitoring
- **[`/livebook`](livebook.md)** - Interactive development environment management

### **Strategic Commands**
Ultimate authority operations:

- **[`/archer-supreme`](../../sites/promo/content/agents/archer-supreme.md)** - Ultimate authority for impossible missions
- **[`/operation-order`](../../sites/promo/content/commands/operation-order.md)** - Detailed operation planning

### **Intelligent Agent Discovery Commands**
Advanced multi-agent coordination with dynamic team building:

- **[`/brainstorm`](brainstorm.json)** - 💡 **Interactive Brainstorming** - Intelligent agent discovery for creative problem-solving with user interaction loop
- **[`/code`](code.json)** - ⚡ **Hands-On Implementation** - Skill-based agent matching for coding tasks with testing and quality gates
- **[`/orchestrate`](orchestrate.json)** - 🎭 **Multi-Agent Orchestration** - Hierarchical coordination for complex cross-domain workflows
- **[`/svihadlo`](svihadlo.json)** - ⚡ **RAPID UI Implementation** - Ultra-fast visible feature implementation in 5-15 minutes with philosophy "If not in UI, doesn't exist"

### **Migration Commands**
Data migration and system consolidation utilities.

## 🚀 Available Commands

### Development Commands

#### **mix prismatic.dev.setup**
**Purpose**: Complete development environment setup

**Features**:
- Installs all dependencies
- Sets up database connections
- Configures local development settings
- Validates system requirements
- Creates necessary directories and files

**Usage**:
```bash
# Basic setup
mix prismatic.dev.setup

# Setup with specific adapters
mix prismatic.dev.setup --adapters ets,postgres

# Reset and clean setup
mix prismatic.dev.setup --clean
```

---

#### **mix prismatic.dev.start**
**Purpose**: Start complete development environment

**Features**:
- Starts Phoenix server with LiveView
- Initializes all configured adapters
- Sets up real-time monitoring
- Enables hot code reloading
- Starts telemetry collection

**Usage**:
```bash
# Start full development environment
mix prismatic.dev.start

# Start with specific port
mix prismatic.dev.start --port 4001

# Start in debug mode
mix prismatic.dev.start --debug
```

---

#### **mix prismatic.gen.adapter**
**Purpose**: Generate new storage adapter scaffolding

**Features**:
- Creates adapter implementation stubs
- Generates comprehensive test suites
- Includes documentation templates
- Adds telemetry integration
- Creates benchmark tests

**Usage**:
```bash
# Generate Redis adapter
mix prismatic.gen.adapter Redis --backend redis

# Generate with all features
mix prismatic.gen.adapter MyAdapter --features all

# Generate in umbrella app
mix prismatic.gen.adapter GraphDB --umbrella
```

---

#### **mix prismatic.gen.live_dashboard**
**Purpose**: Generate LiveView dashboard with Flowbite integration

**Features**:
- Creates LiveView modules with real-time functionality
- Generates Flowbite-compliant templates
- Includes Chart.js integration hooks
- Adds comprehensive component tests
- Creates responsive design patterns

**Usage**:
```bash
# Generate analytics dashboard
mix prismatic.gen.live_dashboard Analytics --charts line,bar,pie

# Generate system health dashboard
mix prismatic.gen.live_dashboard SystemHealth --metrics cpu,memory,disk

# Generate with custom features
mix prismatic.gen.live_dashboard CustomDash --features real_time,export
```

---

### Testing Commands

#### **mix prismatic.test**
**Purpose**: Comprehensive testing suite execution

**Features**:
- Runs all test categories (unit, integration, property-based)
- Provides detailed coverage reports
- Includes performance benchmarks
- Validates adapter contracts
- Generates test documentation

**Usage**:
```bash
# Run all tests
mix prismatic.test

# Run tests for specific adapter
mix prismatic.test --adapter ets

# Run with coverage
mix prismatic.test --coverage

# Run property-based tests only
mix prismatic.test --property-based
```

---

#### **mix prismatic.test.adapter**
**Purpose**: Adapter-specific testing and validation

**Features**:
- Behavior contract validation
- Property-based testing with StreamData
- Performance benchmarking
- Concurrent operation testing
- Error handling validation

**Usage**:
```bash
# Test ETS adapter
mix prismatic.test.adapter --name ets

# Test with property-based validation
mix prismatic.test.adapter --name postgres --property-based

# Benchmark adapter performance
mix prismatic.test.adapter --name ets --benchmark
```

---

#### **mix prismatic.test.integration**
**Purpose**: End-to-end integration testing

**Features**:
- Cross-adapter data consistency validation
- Real-time dashboard functionality testing
- API endpoint comprehensive testing
- WebSocket and real-time update validation
- Migration process testing

**Usage**:
```bash
# Run all integration tests
mix prismatic.test.integration

# Test specific scenarios
mix prismatic.test.integration --scenarios migration,real_time

# Test with load simulation
mix prismatic.test.integration --load 1000
```

---

#### **mix prismatic.precommit**
**Purpose**: Pre-commit validation and quality checks

**Features**:
- Code formatting with `mix format`
- Static analysis with Credo and Dialyzer
- Security scanning with Sobelow
- Test execution with coverage
- Documentation validation

**Usage**:
```bash
# Standard pre-commit checks
mix prismatic.precommit

# Quick validation (skip slow checks)
mix prismatic.precommit --quick

# Comprehensive analysis
mix prismatic.precommit --comprehensive
```

---

### Performance Commands

#### **mix prismatic.profile**
**Purpose**: Performance profiling and analysis

**Features**:
- Detailed performance profiling
- Memory usage analysis
- Bottleneck identification
- Concurrent operation analysis
- Performance regression detection

**Usage**:
```bash
# Profile storage operations
mix prismatic.profile --operation get --adapter ets

# Comprehensive system profiling
mix prismatic.profile --comprehensive

# Memory analysis
mix prismatic.profile --memory
```

---

#### **mix prismatic.benchmark**
**Purpose**: Performance benchmarking and comparison

**Features**:
- Adapter performance comparison
- Historical performance tracking
- Load testing with various patterns
- Resource utilization monitoring
- Performance report generation

**Usage**:
```bash
# Benchmark all adapters
mix prismatic.benchmark --adapters all

# Compare specific adapters
mix prismatic.benchmark --compare ets,postgres

# Load testing
mix prismatic.benchmark --load 10000
```

---

### Monitoring Commands

#### **mix prismatic.health**
**Purpose**: System health monitoring and reporting

**Features**:
- Adapter health status checking
- System resource monitoring
- Performance threshold validation
- Automated alerting
- Health trend analysis

**Usage**:
```bash
# Check system health
mix prismatic.health

# Continuous monitoring
mix prismatic.health --continuous

# Health with alerts
mix prismatic.health --alert-on critical
```

---

#### **mix prismatic.monitor**
**Purpose**: Real-time system monitoring

**Features**:
- Real-time performance metrics
- Resource usage tracking
- Dashboard performance monitoring
- Custom metric collection
- Alert management

**Usage**:
```bash
# Start monitoring dashboard
mix prismatic.monitor --dashboard

# Monitor specific metrics
mix prismatic.monitor --metrics cpu,memory,latency

# Export monitoring data
mix prismatic.monitor --export csv
```

---

### Migration Commands

#### **mix prismatic.migrate**
**Purpose**: Data migration between storage adapters

**Features**:
- Safe incremental data migration
- Data consistency validation
- Progress tracking and reporting
- Rollback capabilities
- Performance optimization

**Usage**:
```bash
# Migrate from ETS to PostgreSQL
mix prismatic.migrate --from ets --to postgres

# Batch migration with validation
mix prismatic.migrate --from ets --to postgres --batch-size 1000 --validate

# Dry run migration
mix prismatic.migrate --from ets --to postgres --dry-run
```

---

#### **mix prismatic.switch_adapter**
**Purpose**: Runtime adapter switching with zero downtime

**Features**:
- Hot-swapping between adapters
- Gradual traffic migration
- Automatic fallback on failure
- Configuration validation
- Performance monitoring during transition

**Usage**:
```bash
# Switch from ETS to PostgreSQL
mix prismatic.switch_adapter --current ets --target postgres

# Gradual switching strategy
mix prismatic.switch_adapter --current ets --target postgres --strategy gradual

# Switch with validation
mix prismatic.switch_adapter --current ets --target postgres --validate
```

---

### Analysis Commands

#### **mix prismatic.analyze.code**
**Purpose**: Advanced code analysis and quality assessment

**Features**:
- Code complexity analysis
- Technical debt assessment
- Design pattern validation
- Security vulnerability scanning
- Performance optimization suggestions

**Usage**:
```bash
# Comprehensive code analysis
mix prismatic.analyze.code

# Focus on specific modules
mix prismatic.analyze.code --modules PrismaticStorage.*

# Security-focused analysis
mix prismatic.analyze.code --security
```

---

#### **mix prismatic.analyze.telemetry**
**Purpose**: Telemetry data analysis and insights

**Features**:
- Usage pattern analysis
- Performance trend identification
- Anomaly detection
- Custom report generation
- Optimization recommendations

**Usage**:
```bash
# Analyze last week's telemetry
mix prismatic.analyze.telemetry --period last_week

# Generate performance report
mix prismatic.analyze.telemetry --report performance

# Real-time analysis
mix prismatic.analyze.telemetry --real-time
```

---

### Deployment Commands

#### **mix prismatic.deploy.prepare**
**Purpose**: Prepare application for production deployment

**Features**:
- Production configuration validation
- Asset compilation and optimization
- Database migration preparation
- Security configuration check
- Performance optimization

**Usage**:
```bash
# Prepare for production
mix prismatic.deploy.prepare --env production

# Prepare with specific adapters
mix prismatic.deploy.prepare --adapters postgres,redis

# Validate deployment readiness
mix prismatic.deploy.prepare --validate-only
```

---

#### **mix prismatic.deploy.release**
**Purpose**: Create and manage production releases

**Features**:
- Create optimized releases
- Version management
- Rollback capability
- Health check validation
- Deployment verification

**Usage**:
```bash
# Create production release
mix prismatic.deploy.release --version 1.0.0

# Create release with specific features
mix prismatic.deploy.release --features monitoring,analytics

# Create hotfix release
mix prismatic.deploy.release --hotfix --version 1.0.1
```

---

## 🔧 Command Configuration

### Global Configuration

```elixir
# config/config.exs
config :prismatic_storage, :commands,
  # Default adapter for operations
  default_adapter: :ets,
  
  # Testing configuration
  testing: [
    coverage_threshold: 90,
    property_test_iterations: 1000,
    integration_test_timeout: 30_000
  ],
  
  # Performance configuration
  performance: [
    benchmark_iterations: 10_000,
    profile_duration: 60_000,
    memory_limit: 1_000_000_000
  ],
  
  # Monitoring configuration
  monitoring: [
    health_check_interval: 30_000,
    metrics_retention: 7 * 24 * 60 * 60, # 7 days
    alert_thresholds: [
      cpu_usage: 80,
      memory_usage: 85,
      response_time: 1000
    ]
  ],
  
  # Migration configuration
  migration: [
    batch_size: 1000,
    validation_enabled: true,
    rollback_enabled: true,
    progress_reporting: true
  ]
```

### Environment-Specific Configuration

```elixir
# config/dev.exs
config :prismatic_storage, :commands,
  verbose_output: true,
  debug_mode: true,
  auto_reload: true,
  development_helpers: true

# config/test.exs
config :prismatic_storage, :commands,
  test_mode: true,
  fast_execution: true,
  parallel_testing: true,
  mock_external_services: true

# config/prod.exs
config :prismatic_storage, :commands,
  production_mode: true,
  strict_validation: true,
  comprehensive_logging: true,
  security_checks: true
```

## 📊 Command Performance

### Execution Time Targets

- **Quick Commands**: < 5 seconds (health, status)
- **Standard Commands**: < 30 seconds (tests, analysis)
- **Comprehensive Commands**: < 300 seconds (migration, benchmarks)
- **Long-running Commands**: Progress reporting (deployment, large migrations)

### Resource Usage Guidelines

- **Memory**: Commands should not exceed 2GB memory usage
- **CPU**: Respect system resources and allow configuration
- **Disk**: Clean up temporary files automatically
- **Network**: Minimize external dependencies

## 🔒 Security Considerations

### Input Validation
- All command inputs validated and sanitized
- File path validation to prevent directory traversal
- Configuration validation before execution
- Credential handling with secure storage

### Permissions
- Commands require appropriate system permissions
- Production commands require elevated privileges
- Development commands run with standard user permissions
- Audit logging for all command execution

## 🔄 Command Maintenance

### Regular Updates
- Commands updated with platform versions
- Performance improvements integrated regularly
- Security patches applied immediately
- User feedback incorporated into improvements

### Quality Assurance
- All commands thoroughly tested
- Integration testing with platform components
- Performance monitoring and optimization
- User experience testing and improvement

---

**These commands provide comprehensive support for all aspects of Prismatic Storage platform development, from initial setup through production deployment and ongoing maintenance.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
