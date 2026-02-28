# Comprehensive Warning Aggregation & Self-Healing System

**Version**: 1.0.0
**Status**: Production Ready
**Date**: 2025-12-08

## Overview

The Comprehensive Warning Aggregation & Self-Healing System implements intelligent warning capture, analysis, and automatic remediation for the Prismatic Platform. This system enables proactive issue resolution by automatically detecting warning patterns and triggering appropriate healing mechanisms.

## Architecture

### Core Components

```
┌─────────────────────────────────────────────────────────────┐
│                 Prismatic Application                       │
│  ┌───────────────────────────────────────────────────────┐  │
│  │              WarningSupervisor                        │  │
│  │                                                       │  │
│  │  ┌─────────────────┐  ┌──────────────────────────┐   │  │
│  │  │ WarningAggregator│  │   HealthIntegration      │   │  │
│  │  │                 │  │                          │   │  │
│  │  │ • Warning capture│  │ • Health trend analysis │   │  │
│  │  │ • Categorization │  │ • Component monitoring  │   │  │
│  │  │ • Threshold mgmt │  │ • Healing coordination  │   │  │
│  │  │ • Self-healing   │  │ • Status correlation    │   │  │
│  │  │   triggers       │  │                          │   │  │
│  │  └─────────────────┘  └──────────────────────────┘   │  │
│  │                                                       │  │
│  │  ┌─────────────────────────────────────────────────┐   │  │
│  │  │         WarningLoggerBackend                    │   │  │
│  │  │                                                 │   │  │
│  │  │ • Logger backend integration                    │   │  │
│  │  │ • Real-time warning interception               │   │  │
│  │  │ • Async warning routing                        │   │  │
│  │  └─────────────────────────────────────────────────┘   │  │
│  └───────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────┘

External Integration:
┌─────────────────┐    ┌─────────────────┐    ┌────────────────┐
│ Prismatic.Health│    │ Healing.        │    │ Mix Tasks      │
│                 │    │ CompileIngest   │    │                │
│ • Health checks │    │                 │    │ • healing.     │
│ • Component     │────│ • Compile       │    │   status       │
│   monitoring    │    │   self-healing  │    │ • healing.     │
│                 │    │                 │    │   trigger      │
└─────────────────┘    └─────────────────┘    └────────────────┘
```

### Data Flow

1. **Warning Capture**: Logger.warning calls across platform → WarningLoggerBackend
2. **Categorization**: WarningAggregator classifies warnings by type and context
3. **Threshold Analysis**: Real-time evaluation against configurable thresholds
4. **Healing Triggers**: Automatic activation of appropriate healing mechanisms
5. **Health Integration**: Coordination with health monitoring for comprehensive oversight
6. **Status Reporting**: Real-time status via CLI tools and programmatic APIs

## Components

### 1. WarningAggregator (GenServer)

**Location**: `lib/prismatic/healing/warning_aggregator.ex`

**Responsibilities**:
- Real-time warning capture and storage (5-minute retention window)
- Intelligent warning categorization (7 categories)
- Configurable threshold monitoring with automatic triggers
- Self-healing orchestration and execution
- Statistics collection and reporting

**Key Features**:
- **ETS Storage**: High-performance in-memory warning storage
- **Category Classification**: Automatic classification into compile, performance, critical, database, network, platform, general
- **Adaptive Thresholds**: Configurable warning thresholds per category with time windows
- **Healing Coordination**: Integrates with existing `Prismatic.Healing.CompileIngest`
- **Circuit Breaker**: Prevents healing spam with intelligent triggering logic

**Configuration**:
```elixir
@warning_retention_ms 300_000  # 5 minutes
@trigger_thresholds %{
  critical: %{count: 3, timeframe_ms: 60_000},    # 3 warnings in 1 min
  compile: %{count: 5, timeframe_ms: 120_000},    # 5 warnings in 2 min
  performance: %{count: 10, timeframe_ms: 180_000}, # 10 warnings in 3 min
  general: %{count: 20, timeframe_ms: 300_000}    # 20 warnings in 5 min
}
```

### 2. WarningLoggerBackend (Logger Backend)

**Location**: `lib/prismatic/healing/warning_logger_backend.ex`

**Responsibilities**:
- Non-intrusive Logger backend integration
- Real-time warning interception for `:warning` level and above
- Async warning forwarding to WarningAggregator
- Graceful error handling to prevent logger disruption

**Key Features**:
- **Zero Impact**: Works alongside existing Logger backends without interference
- **Async Processing**: Non-blocking warning capture using Task.start
- **Safety First**: Comprehensive error handling prevents logger crashes
- **Selective Processing**: Only processes warning-level and above messages

### 3. HealthIntegration (GenServer)

**Location**: `lib/prismatic/healing/health_integration.ex`

**Responsibilities**:
- Periodic health monitoring (30-second intervals)
- Health trend analysis and degradation detection
- Component status tracking and correlation
- Warning-health correlation analysis

**Key Features**:
- **Trend Analysis**: Tracks health trends (stable, degrading, critical, monitoring)
- **Degradation Detection**: Configurable threshold for consecutive degraded checks
- **Component Integration**: Seamless integration with `Prismatic.Health`
- **Correlation Analytics**: Statistical correlation between warnings and health status

**Configuration**:
```elixir
@health_check_interval 30_000  # 30 seconds
@health_degradation_threshold 3  # Consecutive degraded checks
```

### 4. WarningSupervisor (Supervisor)

**Location**: `lib/prismatic/healing/warning_supervisor.ex`

**Responsibilities**:
- OTP supervision of warning system components
- Logger backend registration and management
- System status monitoring and reporting
- Configuration management

**Key Features**:
- **Fault Tolerance**: `:one_for_one` supervision strategy
- **Auto-Recovery**: Automatic component restart on failure
- **Configuration**: Flexible enabling/disabling of components
- **Status API**: Comprehensive system status reporting

## Self-Healing Mechanisms

### Automatic Healing Triggers

The system implements intelligent healing triggers based on warning patterns:

#### 1. Compile Warnings
**Trigger**: 5 warnings in 2 minutes
**Actions**:
- Activate `Prismatic.Healing.CompileIngest`
- Clear compilation caches
- Restart compilation processes

#### 2. Performance Warnings
**Trigger**: 10 warnings in 3 minutes
**Actions**:
- Execute memory cleanup (`:erlang.garbage_collect()`)
- Process audit for high process counts
- Resource usage optimization

#### 3. Critical Warnings
**Trigger**: 3 warnings in 1 minute
**Actions**:
- Restart health check systems
- Clear system error states
- Critical component stabilization

#### 4. Database Warnings
**Trigger**: Category-specific threshold
**Actions**:
- Connection pool optimization
- Query performance analysis
- Database connectivity verification

#### 5. Health-Based Healing
**Trigger**: 3 consecutive degraded health checks
**Actions**:
- Component-specific healing based on degraded services
- System stabilization procedures
- Health status restoration

### Manual Healing Control

#### CLI Commands

```bash
# System status monitoring
mix healing.status                    # Basic status
mix healing.status --detailed         # Detailed breakdown
mix healing.status --watch           # Continuous monitoring
mix healing.status --json            # JSON output

# Manual healing triggers
mix healing.trigger compile "high error rate"
mix healing.trigger critical
mix healing.trigger --health-check
mix healing.trigger --enable-healing
mix healing.trigger --disable-healing
mix healing.trigger --list-categories
```

#### Programmatic API

```elixir
# Status and statistics
status = Prismatic.Healing.WarningSupervisor.status()
stats = Prismatic.Healing.WarningAggregator.get_stats()
trends = Prismatic.Healing.HealthIntegration.get_health_trends()

# Manual control
:ok = Prismatic.Healing.WarningAggregator.set_self_healing(true)
Prismatic.Healing.WarningAggregator.force_trigger_healing(:critical, "manual intervention")
Prismatic.Healing.HealthIntegration.trigger_health_check()

# Warning retrieval
warnings = Prismatic.Healing.WarningAggregator.get_warnings(limit: 50, category: :compile)
```

## Integration Points

### Existing Systems Integration

#### 1. Prismatic.Health Integration
- **Seamless Coordination**: Automatic integration with existing health check system
- **Status Correlation**: Real-time correlation between warnings and component health
- **Trend Analysis**: Long-term health trend monitoring and predictive analysis

#### 2. Prismatic.Healing.CompileIngest Integration
- **Native Support**: Direct integration with existing compile healing infrastructure
- **Enhanced Triggers**: Warning-based activation of compile healing processes
- **Context Passing**: Rich warning context provided to healing processes

#### 3. Logger Ecosystem Integration
- **Non-Intrusive**: Works alongside existing Logger backends without modification
- **Configurable**: Full control over backend registration and configuration
- **Safe Operation**: Comprehensive error handling prevents logger disruption

### Application Startup Integration

**Location**: `apps/prismatic/lib/prismatic/application.ex`

```elixir
# WARNING AGGREGATION SYSTEM: Comprehensive warning logging and self-healing activation
{Prismatic.Healing.WarningSupervisor, [
  self_healing_enabled: true,
  logger_backend_enabled: true,
  health_integration_enabled: true
]}
```

## Configuration

### Application Configuration

```elixir
# config/config.exs
config :prismatic, :warning_system,
  self_healing_enabled: true,
  logger_backend_enabled: true,
  health_integration_enabled: true,
  warning_retention_ms: 300_000,
  health_check_interval: 30_000,
  health_degradation_threshold: 3

# Threshold configuration
config :prismatic, :warning_thresholds,
  critical: %{count: 3, timeframe_ms: 60_000},
  compile: %{count: 5, timeframe_ms: 120_000},
  performance: %{count: 10, timeframe_ms: 180_000},
  general: %{count: 20, timeframe_ms: 300_000}
```

### Runtime Configuration

```elixir
# Enable/disable components at runtime
Prismatic.Healing.WarningAggregator.set_self_healing(true)
Prismatic.Healing.WarningSupervisor.register_logger_backend()
Prismatic.Healing.WarningSupervisor.unregister_logger_backend()
```

## Testing

### Integration Tests

**Location**: `test/prismatic/healing/warning_system_integration_test.exs`

**Coverage**:
- System startup and component initialization
- Warning capture and categorization
- Self-healing trigger mechanisms
- Health system integration
- CLI tool functionality
- Error handling and resilience
- Performance characteristics under load

**Test Categories**:
- **Unit Tests**: Individual component functionality
- **Integration Tests**: End-to-end warning flow
- **Performance Tests**: Load testing and response times
- **Resilience Tests**: Error handling and recovery

### Running Tests

```bash
# Run integration tests
mix test test/prismatic/healing/warning_system_integration_test.exs

# Run with detailed output
mix test test/prismatic/healing/warning_system_integration_test.exs --trace

# Run performance tests
mix test --only integration
```

## Monitoring and Observability

### Real-Time Status

```bash
# Comprehensive system status
mix healing.status --detailed

# Output:
# ============================================================
# WARNING AGGREGATION & SELF-HEALING STATUS
# ============================================================
# 📊 System Components:
#   Supervisor: 🟢 Running
#   Warning Aggregator: 🟢 Running
#   Health Integration: 🟢 Running
#   Logger Backend: 🟢 Registered
#
# ⚠️  Warning Statistics:
#   Total Warnings: 47
#   Self-Healing Enabled: ✅ Yes
#   Uptime: 2.3h
#
# 📋 Warning Breakdown by Category:
#   🔨 Compile: 12
#   ⚡ Performance: 8
#   🚨 Critical: 3
#   🗄️  Database: 5
#
# 🏥 Health Trends:
#   Current Trend: 🟢 Stable
#   Consecutive Degraded: 0
#   Warning Correlation: 15.2%
```

### Continuous Monitoring

```bash
# Watch mode with 5-second updates
mix healing.status --watch

# JSON output for external monitoring
mix healing.status --json | jq '.stats.total_warnings'
```

### Metrics and Analytics

**Warning Metrics**:
- Total warning count by category
- Warning velocity (warnings per minute)
- Healing trigger frequency
- Self-healing success rate

**Health Metrics**:
- Health trend distribution
- Degradation event frequency
- Component availability percentages
- Warning-health correlation coefficients

**Performance Metrics**:
- Warning processing latency
- Memory usage of warning storage
- Healing action execution times
- System recovery times

## Troubleshooting

### Common Issues

#### 1. Logger Backend Not Registered

**Symptoms**: Warnings not being captured, backend status shows "Not Registered"

**Solutions**:
```bash
# Manual registration
mix healing.trigger --enable-healing

# Or programmatically
Prismatic.Healing.WarningSupervisor.register_logger_backend()
```

#### 2. Self-Healing Not Triggering

**Symptoms**: Warnings accumulate but healing doesn't activate

**Diagnostic Steps**:
```bash
# Check self-healing status
mix healing.status

# Verify thresholds and warning counts
mix healing.status --detailed

# Manual trigger test
mix healing.trigger compile "manual test"
```

**Solutions**:
- Verify self-healing is enabled: `mix healing.trigger --enable-healing`
- Check warning categorization: Some warnings may not match expected categories
- Review threshold configuration: Thresholds may be set too high

#### 3. High Warning Volume

**Symptoms**: System generating excessive warnings, potential performance impact

**Solutions**:
```bash
# Check warning breakdown
mix healing.status --detailed

# Temporary disable self-healing if needed
mix healing.trigger --disable-healing

# Analyze warning patterns
mix healing.status --watch
```

#### 4. Health Integration Issues

**Symptoms**: Health trends show errors, integration not working

**Diagnostic Steps**:
```bash
# Force health check
mix healing.trigger --health-check

# Check component status
mix healing.status --detailed
```

### Debug Mode

Enable detailed logging for debugging:

```elixir
# In config/dev.exs
config :logger, level: :debug

# Start IEx with detailed logging
iex -S mix
```

### Performance Tuning

#### Memory Optimization
- Adjust warning retention period: Reduce `@warning_retention_ms` for memory-constrained environments
- Configure warning limits: Set maximum warning storage limits

#### Threshold Tuning
- **High-Volume Systems**: Increase threshold counts to reduce false triggers
- **Sensitive Systems**: Decrease thresholds for faster response to issues
- **Time Window Adjustment**: Modify timeframe windows based on system characteristics

## Best Practices

### Development

1. **Warning Logging**: Use appropriate log levels consistently
   ```elixir
   Logger.warning("Database connection slow", database: :postgres, latency_ms: 1500)
   ```

2. **Structured Metadata**: Include relevant context in warning metadata
   ```elixir
   Logger.warning("API request failed",
     endpoint: "/api/users",
     status_code: 500,
     retry_count: 3,
     client_ip: client_ip
   )
   ```

3. **Category Awareness**: Design warning messages to be properly categorized
   - Include keywords like "compile", "timeout", "database" for automatic classification

### Operations

1. **Regular Monitoring**: Use `mix healing.status --watch` for operational monitoring
2. **Threshold Adjustment**: Review and adjust thresholds based on system behavior
3. **Health Correlation**: Monitor warning-health correlation for early issue detection
4. **Proactive Healing**: Use manual triggers for proactive maintenance

### Production Deployment

1. **Gradual Rollout**:
   - Deploy with self-healing disabled initially
   - Monitor warning patterns
   - Enable self-healing after validation

2. **Monitoring Integration**:
   - Integrate JSON status output with external monitoring
   - Set up alerts for high warning volumes
   - Monitor healing success rates

3. **Performance Considerations**:
   - Monitor memory usage of warning storage
   - Tune retention periods based on usage patterns
   - Consider warning volume in capacity planning

## Future Enhancements

### Planned Features

1. **Machine Learning Integration**: Predictive healing based on warning patterns
2. **Advanced Analytics**: Statistical analysis of warning trends and healing effectiveness
3. **External Integration**: Webhook notifications for critical events
4. **Custom Healing Actions**: Plugin system for domain-specific healing logic
5. **Distributed Coordination**: Multi-node warning aggregation and healing coordination

### Extensibility Points

1. **Custom Categorizers**: Implement custom warning classification logic
2. **Healing Plugins**: Create custom healing actions for specific warning types
3. **External Backends**: Integrate with external monitoring and alerting systems
4. **Analytics Exporters**: Export warning and healing data to analytics platforms

## API Reference

### Prismatic.Healing.WarningAggregator

```elixir
@spec capture_warning(level :: Logger.level(), message :: any(), metadata :: map()) :: :ok
@spec get_warnings(opts :: keyword()) :: [map()]
@spec get_stats() :: map()
@spec force_trigger_healing(category :: atom(), reason :: String.t()) :: :ok
@spec set_self_healing(enabled :: boolean()) :: :ok
```

### Prismatic.Healing.HealthIntegration

```elixir
@spec trigger_health_check() :: :ok
@spec get_health_trends() :: map()
@spec update_component_status(component :: atom(), status :: atom(), metadata :: map()) :: :ok
@spec trigger_health_healing(reason :: String.t(), health_data :: map()) :: :ok
```

### Prismatic.Healing.WarningSupervisor

```elixir
@spec start_link(opts :: keyword()) :: GenServer.on_start()
@spec register_logger_backend() :: :ok | {:error, term()}
@spec unregister_logger_backend() :: :ok | {:error, term()}
@spec status() :: map()
```

## Conclusion

The Comprehensive Warning Aggregation & Self-Healing System provides a robust foundation for proactive issue resolution in the Prismatic Platform. By automatically capturing, analyzing, and responding to warning patterns, the system reduces manual operational overhead and improves overall system reliability.

The system's modular design, extensive configuration options, and comprehensive monitoring capabilities make it suitable for production environments while providing the flexibility needed for ongoing optimization and enhancement.

**Key Benefits**:
- **Proactive Issue Resolution**: Automatic healing reduces manual intervention
- **Comprehensive Monitoring**: Real-time visibility into system health and warning patterns
- **Flexible Configuration**: Adaptable to different operational requirements
- **Production Ready**: Thoroughly tested with comprehensive error handling
- **Integration Friendly**: Seamless integration with existing Prismatic infrastructure

For questions, issues, or enhancement requests, please refer to the project documentation or contact the development team.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
