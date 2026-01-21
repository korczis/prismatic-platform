# Prismatic Self-Healing Kernel

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

The Prismatic Self-Healing Kernel is an autonomous system health monitoring and maintenance component for the Prismatic Platform. It continuously monitors system health, detects issues, and can automatically apply fixes based on configured operational modes.

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Overview

The kernel provides comprehensive diagnostic capabilities across all aspects of the Prismatic platform:

- **Build Health**: Compilation status and build system integrity
- **Test Health**: Test suite execution and coverage analysis
- **Dependency Health**: Package security and update status
- **Performance Health**: System resource utilization and performance metrics
- **Code Quality**: Static analysis and code quality metrics
- **Security Health**: Security vulnerability scanning and compliance

## Architecture

```
PrismaticKernel/
├── Core/                    # NEW: Core kernel components
│   ├── Kernel              # Main orchestration GenServer
│   ├── DecisionEngine      # Analyzes diagnostics and makes fix decisions
│   ├── ModeManager         # Manages operational modes (AUTO, ASSIST, DRIVE)
│   └── SafetyController    # Validates operations and handles rollbacks
├── Health/
│   ├── Monitor             # Core health monitoring GenServer
│   └── Diagnostics         # Individual diagnostic check implementations
├── Implementation/          # NEW: Fix implementation layer
│   ├── FixGenerator        # Generates automated fixes
│   └── CodeModifier        # Applies code changes safely
├── Verification/            # NEW: Verification pipeline
│   ├── ChangeValidator     # Validates proposed changes
│   ├── TestValidator       # Runs tests to verify fixes
│   └── BuildValidator      # Ensures builds still work
├── ADR/                     # NEW: Architecture Decision Records
│   └── Manager             # Manages ADR creation and tracking
├── Operations/
│   └── Manager             # Kernel operation orchestration and state management
├── Schemas/
│   ├── KernelOperation     # Database schema for operations
│   ├── DiagnosticResult    # Database schema for diagnostic results
│   └── RollbackPoint       # Database schema for rollback points
└── Mix.Tasks/               # Enhanced Mix tasks
    ├── Kernel.Diagnose     # CLI diagnostic runner
    ├── Kernel.Status       # System status reporter
    ├── Kernel.Heal         # NEW: Run automated healing
    ├── Kernel.Mode         # NEW: Manage operational modes
    ├── Kernel.Rollback     # NEW: Rollback operations
    └── Kernel.Adr          # NEW: Manage ADRs
```

## Operational Modes

The kernel supports three operational modes:

### AUTO Mode
- Automatically detects and fixes issues without human intervention
- Suitable for well-tested environments with high confidence in automated fixes
- All operations are logged and can be rolled back if needed

### ASSIST Mode (Default)
- Detects issues and generates fix proposals
- Requires human approval before applying changes
- Provides detailed analysis and recommendations
- Ideal for production environments requiring oversight

### DRIVE Mode
- User-guided operation with multiple fix options
- Presents analysis and lets users choose from available solutions
- Maximum control and transparency
- Best for development and debugging scenarios

## Configuration

Configure the kernel in your application config:

```elixir
config :prismatic_kernel,
  # Operational mode: :auto, :assist, or :drive
  mode: :assist,
  
  # Health check interval in milliseconds
  health_check_interval: 60_000,
  
  # Enable automatic operation triggering
  auto_trigger_operations: false,
  
  # Enable rollback functionality
  rollback_enabled: true

# Configure the Health Monitor
config :prismatic_kernel, PrismaticKernel.Health.Monitor,
  # Enabled diagnostic checks
  enabled_checks: [:build, :test, :dependencies, :performance, :quality],
  
  # Auto-trigger operations on critical issues
  auto_trigger_operations: false
```

## Usage

### Programmatic API

```elixir
# Run a comprehensive health check
{:ok, result} = PrismaticKernel.Health.Monitor.run_health_check()

# Get current system status
{:ok, status} = PrismaticKernel.Health.Monitor.get_status()

# Start healing operation
{:ok, operation_id} = PrismaticKernel.Core.Kernel.heal()

# Get kernel state
{state, context} = PrismaticKernel.Core.Kernel.get_state()

# Manage operational modes
current_mode = PrismaticKernel.Core.ModeManager.get_current_mode()
:ok = PrismaticKernel.Core.ModeManager.set_mode(:auto, reason: "maintenance")

# Safety operations
{:ok, rollback_id} = PrismaticKernel.Core.SafetyController.create_rollback_point(pid, operation_id)
:ok = PrismaticKernel.Core.SafetyController.initiate_rollback(pid, operation_id, rollback_id)

# ADR management
:ok = PrismaticKernel.ADR.Manager.create_adr(operation_id, context, result)
{:ok, adr} = PrismaticKernel.ADR.Manager.get_adr("ADR-0001")
```

### Mix Tasks

#### Healing Operations

```bash
# Run automated healing
mix kernel.heal

# Run in specific mode
mix kernel.heal --mode auto

# Simulate healing (dry run)
mix kernel.heal --dry-run

# Force healing even if system is healthy
mix kernel.heal --force
```

#### Mode Management

```bash
# Show current mode
mix kernel.mode

# Change to AUTO mode
mix kernel.mode auto

# List all available modes
mix kernel.mode --list

# Show mode change history
mix kernel.mode --history
```

#### Rollback Operations

```bash
# Rollback last operation
mix kernel.rollback

# Rollback specific operation
mix kernel.rollback heal_1696550400000_a1b2c3d4

# List available rollback points
mix kernel.rollback --list

# Simulate rollback
mix kernel.rollback --dry-run OPERATION_ID
```

#### ADR Management

```bash
# List all ADRs
mix kernel.adr

# Show specific ADR
mix kernel.adr show ADR-0001

# Show recent ADRs
mix kernel.adr --recent

# Filter by status
mix kernel.adr --status accepted
```

#### Diagnostic Runner

```bash
# Run all diagnostic checks
mix kernel.diagnose

# Run specific checks
mix kernel.diagnose --checks build,test,dependencies

# Output results as JSON
mix kernel.diagnose --format json

# Save results to database
mix kernel.diagnose --save
```

#### System Status

```bash
# Show current kernel status
mix kernel.status

# Show status as JSON
mix kernel.status --format json

# Show recent operation history
mix kernel.status --history 20
```

## Health Checks

### Build Health
- Compiles all umbrella apps
- Checks for compilation errors and warnings
- Validates build system configuration
- **Score**: 100% if clean build, 0% if compilation fails

### Test Health
- Runs the complete test suite
- Analyzes test coverage and failure rates
- Identifies flaky or consistently failing tests
- **Score**: Based on pass rate and coverage metrics

### Dependency Health
- Scans for outdated packages
- Checks for known security vulnerabilities
- Validates dependency compatibility
- **Score**: Decreases with outdated packages and vulnerabilities

### Performance Health
- Monitors memory usage and process counts
- Tracks system resource utilization
- Identifies performance bottlenecks
- **Score**: Based on resource usage thresholds

### Code Quality Health
- Runs Credo for code quality analysis
- Checks for code smells and anti-patterns
- Validates coding standards compliance
- **Score**: Based on Credo analysis results

### Security Health
- Runs Sobelow security analysis
- Scans for common security vulnerabilities
- Validates security best practices
- **Score**: Decreases with security findings

## Real-time Updates

The kernel broadcasts health status updates via Phoenix PubSub:

```elixir
# Subscribe to health updates
Phoenix.PubSub.subscribe(PrismaticKernel.PubSub, "kernel:health")

# Subscribe to operation updates
Phoenix.PubSub.subscribe(PrismaticKernel.PubSub, "kernel:operations")

# Handle updates in your LiveView or GenServer
def handle_info({:health_update, result}, socket) do
  # Update UI with new health status
  {:noreply, assign(socket, health_status: result)}
end
```

## Telemetry Events

The kernel emits comprehensive telemetry events:

```elixir
# Health check events
[:prismatic_kernel, :health_check, :start]
[:prismatic_kernel, :health_check, :stop]
[:prismatic_kernel, :health_check, :exception]

# Operation events
[:prismatic_kernel, :operation, :start]
[:prismatic_kernel, :operation, :stop]
[:prismatic_kernel, :operation, :exception]

# Diagnostic events
[:prismatic_kernel, :diagnostic, :completed]
[:prismatic_kernel, :fix, :applied]
[:prismatic_kernel, :rollback, :executed]
```

## Database Schema

The kernel uses three main database tables:

### kernel_operations
Tracks all kernel operations including diagnostics, fixes, and rollbacks.

### diagnostic_results
Stores detailed results from individual diagnostic checks.

### rollback_points
Maintains system snapshots for safe rollback functionality.

## Integration with Prismatic Platform

The kernel integrates seamlessly with existing Prismatic components:

- **Agent System**: Leverages specialized agents for complex diagnostics
- **Storage Adapters**: Uses existing storage infrastructure for persistence
- **Telemetry System**: Integrates with platform-wide monitoring
- **PubSub**: Provides real-time updates to web interface
- **Mix Tasks**: Extends existing task ecosystem

## Development

### Running Tests

```bash
# Run kernel-specific tests
cd apps/prismatic_kernel
mix test

# Run with coverage
mix test --cover
```

### Adding New Diagnostics

1. Add the diagnostic function to `PrismaticKernel.Health.Diagnostics`
2. Update the `run_single_diagnostic/1` function in the Monitor
3. Add the new check type to the default enabled checks
4. Write comprehensive tests for the new diagnostic

### Extending Operations

1. Create new operation modules in `PrismaticKernel.Operations`
2. Update the Operations Manager to handle new operation types
3. Add appropriate database schema changes if needed
4. Implement telemetry events for monitoring

## Security Considerations

- All operations are logged with full audit trails
- Rollback points are created before any destructive changes
- Authentication and authorization integrate with existing RBAC system
- Sensitive data is encrypted in database storage
- All external commands are executed with restricted permissions

## Performance

- Health checks run asynchronously to avoid blocking
- Diagnostic results are cached to reduce system load
- Database queries are optimized with appropriate indexes
- Telemetry events are lightweight and non-blocking
- Resource usage is monitored and bounded

## Troubleshooting

### Common Issues

**Health Monitor not starting**
- Check that all dependencies are available
- Verify database connectivity
- Ensure PubSub is properly configured

**Diagnostic checks failing**
- Verify Mix tasks are available (`mix compile`, `mix test`, etc.)
- Check file system permissions
- Ensure all required tools are installed (Credo, Sobelow, etc.)

**Operations not triggering**
- Check operational mode configuration
- Verify auto-trigger settings
- Review health check thresholds

### Debug Mode

Enable debug logging for detailed troubleshooting:

```elixir
config :logger, level: :debug

# Or set environment variable
export LOG_LEVEL=debug
```

## Contributing

1. Follow existing code patterns and conventions
2. Add comprehensive tests for new functionality
3. Update documentation for any API changes
4. Ensure all diagnostics have proper error handling
5. Add telemetry events for monitoring new features

## AIAD Integration

This application is the **autonomous health management core** for the AIAD ecosystem, providing self-healing capabilities across the entire platform.

### Related Agents

| Agent | Purpose | Authority |
|-------|---------|-----------|
| **autoheal-coordinator** | Autonomous healing orchestration | Strategic |
| **quality-floor-guardian** | Quality score protection | Domain Expertise |
| **diagnostic-specialist** | Health diagnostics | Tactical |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/autoheal` | Autonomous platform healing |
| `/autoevolve` | Genetic algorithm evolution |
| `/mega-evolve` | Combined heal + evolve cycle |
| `/health` | System health monitoring |

### Doctrine Compliance

This application enforces **NO MERCY, NO DOUBTS** doctrine:
- Autonomous healing operates without human intervention when configured
- All fixes are validated before application
- Rollback points created for every operation
- Zero tolerance for unverified changes

---

## License

This component is part of the Prismatic Platform and follows the same licensing terms.