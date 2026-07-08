# Production Health Monitoring

Comprehensive production monitoring system for the Prismatic Platform, specifically designed to monitor deployed changes and detect performance regressions in real-time.

## Overview

The Production Health Monitoring system provides comprehensive observability for three critical areas of recent deployments:

1. **OSINT Investigations Health** - Database performance, query optimization, deleted_at column efficiency
2. **Academy P5.js Performance** - Visualization rendering times, JavaScript errors, data loading
3. **Overall Platform Metrics** - Application response times, database health, resource utilization

## Architecture

### Components

#### 1. Real-time Dashboard (`/monitoring/production-health`)

Interactive LiveView dashboard with:
- Real-time health monitoring with 5-second refresh
- Performance regression detection
- Database query optimization tracking
- JavaScript error monitoring for p5.js components
- Resource utilization alerts
- Automated recovery suggestions

#### 2. Mix Task (`mix monitor.production_health`)

Command-line monitoring tool with:
- Single health check or continuous monitoring
- Component-specific monitoring (OSINT, Academy, Platform)
- Configurable alert thresholds
- JSON output for CI/CD integration
- Comprehensive recommendations for optimization

#### 3. GitHub Actions Workflow

Automated monitoring pipeline that:
- Runs every 5 minutes during business hours
- Triggers on deployments to main branch
- Comments on PRs with health check results
- Creates issues for critical failures
- Sends Slack alerts for urgent issues

#### 4. Production Health Script

Standalone monitoring script:
- Can run outside of Mix environment
- Provides detailed performance analysis
- Supports multiple output formats
- Includes trend analysis

## Performance Thresholds (NO MERCY Doctrine)

The monitoring system enforces strict performance thresholds based on the NO MERCY doctrine:

| Metric | Threshold | Component |
|--------|-----------|-----------|
| Page Load Time | < 250ms | All pages |
| Server Render | < 100ms | Phoenix LiveView |
| LiveView Mount | < 150ms | LiveView components |
| Database Queries | < 50ms | PostgreSQL operations |
| P5.js Rendering | < 150ms | Academy visualizations |
| API Response | < 100ms | REST API endpoints |

## Usage

### Real-time Dashboard

Access the production health dashboard at:
```
https://your-domain/monitoring/production-health
```

Features:
- Live status indicators for all components
- Real-time metrics visualization
- Alert threshold configuration
- Manual health check triggers
- Performance trend analysis

### Command Line Monitoring

#### Basic Usage

```bash
# Run single health check
mix monitor.production_health --once

# Continuous monitoring
mix monitor.production_health

# Monitor specific component
mix monitor.production_health --component osint
mix monitor.production_health --component academy
mix monitor.production_health --component platform
```

#### Advanced Usage

```bash
# High sensitivity monitoring
mix monitor.production_health --threshold critical

# JSON output for automation
mix monitor.production_health --once --json > health_report.json

# Verbose output with detailed metrics
mix monitor.production_health --verbose

# Output to log file
mix monitor.production_health --output production_health.log
```

#### CI/CD Integration

```bash
# Quick health check in CI pipeline
mix monitor.production_health --once --threshold high
if [ $? -ne 0 ]; then
  echo "Health check failed - blocking deployment"
  exit 1
fi
```

### Standalone Script

```bash
# Run monitoring script without Mix environment
elixir scripts/monitor-production-health.exs

# Single check
elixir scripts/monitor-production-health.exs --once

# Component-specific monitoring
elixir scripts/monitor-production-health.exs --component platform
```

## Monitored Metrics

### OSINT Investigations Health

#### Database Performance
- **Query Time**: Average execution time for investigations table queries
- **Index Efficiency**: Deleted_at column index usage percentage
- **Connection Health**: Database connection pool utilization
- **Slow Queries**: Count of queries exceeding 50ms threshold

#### Page Performance
- **Load Time**: Time to load /hub/osint endpoint
- **LiveView Mount**: Time to mount investigation detail pages
- **Error Rate**: Percentage of failed requests to OSINT endpoints

#### Recommendations
- Check investigations table indexes
- Analyze slow query log
- Optimize deleted_at column queries
- Review query patterns for efficiency

### Academy P5.js Performance

#### Rendering Performance
- **Render Time**: Average P5.js visualization rendering time
- **Frame Rate**: Frames per second for complex animations
- **Component Performance**: Individual visualization component metrics
  - Signal Synthesis visualization
  - Network Analysis visualization
  - Data Flow visualization
  - Learning Progress visualization

#### Error Monitoring
- **JavaScript Errors**: Count of JS errors in browser console
- **P5.js Errors**: Errors specific to P5.js components
- **Data Loading Errors**: Failed data loading operations

#### Memory Usage
- **Browser Memory**: Memory usage for P5.js components
- **Memory Leaks**: Detection of memory leak patterns
- **Garbage Collection**: Browser GC performance impact

#### Recommendations
- Optimize particle system complexity
- Reduce draw() loop operations
- Implement frame rate limiting
- Check for memory leaks in P5.js components

### Platform Health

#### Response Times
- **Application Response**: Overall application response time
- **LiveView Mount**: Time to mount LiveView components
- **API Endpoints**: Response time for REST API calls
- **Static Assets**: Time to load CSS, JS, and images

#### Database Health
- **Connection Pool**: Active connections vs. available
- **Query Performance**: Average query execution time
- **Deadlocks**: Detection of database deadlocks
- **Index Usage**: Overall database index effectiveness

#### Resource Utilization
- **Memory Usage**: Platform memory consumption percentage
- **CPU Usage**: Processor utilization
- **Process Count**: Number of active BEAM processes
- **Disk I/O**: Database and file system I/O performance

#### Recommendations
- Profile slow endpoints
- Optimize database connections
- Review LiveView mount performance
- Check for memory leaks
- Monitor resource consumption trends

## Alert Levels

### Low Threshold
- Triggers warnings only on multiple component issues
- Suitable for development environments
- Allows minor performance degradation

### Medium Threshold (Default)
- Balanced alerting for production environments
- Triggers on single component warnings
- Escalates to critical on multiple issues

### High Threshold
- Strict monitoring for critical deployments
- Low tolerance for performance degradation
- Quick escalation to critical status

### Critical Threshold
- Zero tolerance monitoring
- Any performance issue triggers critical alert
- Immediate escalation and automated responses

## Integration with Existing Systems

### Telemetry Integration

The monitoring system integrates with:
- `PrismaticTelemetry.EnterpriseMonitoring`
- `PrismaticTelemetry.AlertManager`
- `PrismaticTelemetry.PerformancePredictor`
- Prometheus metrics export
- Phoenix LiveDashboard

### Database Integration

Monitors database performance through:
- PostgreSQL performance statistics
- Ecto query analysis
- Connection pool monitoring
- Index usage analysis

### Frontend Integration

Tracks frontend performance via:
- Browser performance API
- JavaScript error reporting
- P5.js performance metrics
- LiveView telemetry events

## Automated Responses

### Performance Regression Detection

The system automatically:
1. Compares current metrics against baselines
2. Detects statistical anomalies
3. Identifies performance regression patterns
4. Triggers alerts with specific recommendations

### Recovery Suggestions

When issues are detected, the system provides:
- Specific optimization recommendations
- Links to relevant documentation
- Commands to run for investigation
- Escalation procedures for critical issues

### GitHub Integration

The monitoring system automatically:
- Comments on PRs with health check results
- Creates issues for critical production problems
- Provides detailed performance analysis
- Links to monitoring dashboards

## Configuration

### Environment Variables

```bash
# Production monitoring configuration
export PRODUCTION_MONITORING_ENABLED=true
export MONITORING_REFRESH_INTERVAL=5000
export ALERT_THRESHOLD=medium
export MONITORING_OUTPUT_FILE=/var/log/production_health.log
```

### Application Configuration

```elixir
# config/prod.exs
config :prismatic_web, :production_monitoring,
  enabled: true,
  refresh_interval: 5_000,
  performance_thresholds: %{
    page_load: 250,
    server_render: 100,
    liveview_mount: 150,
    database_query: 50,
    p5_render: 150,
    api_response: 100
  },
  alert_thresholds: %{
    low: %{warning_count: 3, critical_count: 5},
    medium: %{warning_count: 2, critical_count: 3},
    high: %{warning_count: 1, critical_count: 2},
    critical: %{warning_count: 1, critical_count: 1}
  }
```

## Deployment

### GitHub Actions Setup

The monitoring workflow is automatically triggered:
- Every 5 minutes during business hours (Mon-Fri 8AM-6PM UTC)
- Every 15 minutes during off-hours and weekends
- On pushes to main branch affecting monitored components
- On pull requests to main branch

### Manual Deployment Monitoring

Before deploying:
```bash
# Pre-deployment health check
mix monitor.production_health --once --threshold high

# Post-deployment verification
sleep 60  # Allow deployment to stabilize
mix monitor.production_health --once --component all
```

### Rollback Triggers

Automatic rollback consideration if:
- Critical health status for > 2 minutes
- Multiple component failures
- Database performance degradation > 50%
- Error rate > 5%

## Troubleshooting

### Common Issues

#### High Database Query Times
```bash
# Check slow queries
psql -c "SELECT query, mean_time FROM pg_stat_statements ORDER BY mean_time DESC LIMIT 10;"

# Check index usage
psql -c "SELECT schemaname, tablename, attname, n_distinct, correlation FROM pg_stats WHERE tablename='investigations';"
```

#### P5.js Performance Issues
```javascript
// Check browser console for errors
console.log(performance.getEntries().filter(entry => entry.name.includes('p5')));

// Monitor memory usage
console.log(performance.memory);
```

#### Platform Response Time Issues
```bash
# Check Phoenix telemetry
grep "phoenix.router_dispatch.stop" /var/log/phoenix.log | tail -20

# Monitor LiveView performance
grep "phoenix.live_view" /var/log/phoenix.log | tail -20
```

### Performance Optimization

#### Database Optimization
```sql
-- Rebuild investigations table indexes
REINDEX TABLE investigations;

-- Update table statistics
ANALYZE investigations;

-- Check for bloat
SELECT schemaname, tablename, bloat_ratio
FROM pgstattuple_approx('investigations');
```

#### P5.js Optimization
```javascript
// Optimize draw loop
function draw() {
  // Limit frame rate if needed
  if (frameCount % 2 === 0) return;

  // Your drawing code here
}

// Clean up resources
function cleanup() {
  // Remove event listeners
  // Clear arrays
  // Reset variables
}
```

#### LiveView Optimization
```elixir
defmodule MyLive do
  use Phoenix.LiveView

  # Optimize mount performance
  def mount(_, _, socket) do
    socket = socket
    |> assign(:loading, true)
    |> assign(:data, nil)

    # Load data asynchronously
    if connected?(socket) do
      send(self(), :load_data)
    end

    {:ok, socket}
  end

  def handle_info(:load_data, socket) do
    data = load_expensive_data()
    {:noreply, assign(socket, data: data, loading: false)}
  end
end
```

## Metrics and Dashboards

### Key Performance Indicators (KPIs)

1. **Availability**: Uptime percentage across all components
2. **Performance**: Response time percentiles (P50, P95, P99)
3. **Error Rate**: Percentage of failed requests
4. **User Experience**: Page load times and interaction responsiveness

### Monitoring Dashboards

- **Production Health**: `/monitoring/production-health`
- **System Monitoring**: `/system/monitoring`
- **Telemetry Dashboard**: `/hub/telemetry/dashboard`
- **Database Performance**: `/database/performance`

### External Monitoring

Consider integrating with:
- **Grafana**: For advanced visualization
- **Prometheus**: For metrics collection
- **AlertManager**: For alert routing
- **PagerDuty**: For incident management

## Best Practices

### Monitoring Strategy

1. **Start with defaults**: Use medium threshold for initial deployment
2. **Adjust based on patterns**: Fine-tune thresholds based on actual usage
3. **Monitor trends**: Look for gradual degradation over time
4. **Test alerting**: Verify alert delivery and escalation

### Performance Optimization

1. **Fix critical issues first**: Address anything exceeding NO MERCY thresholds
2. **Optimize databases**: Focus on query performance and indexing
3. **Cache aggressively**: Use appropriate caching strategies
4. **Monitor continuously**: Don't wait for issues to become critical

### Incident Response

1. **Acknowledge quickly**: Respond to critical alerts within 5 minutes
2. **Investigate systematically**: Use monitoring data to guide investigation
3. **Communicate status**: Update stakeholders on progress
4. **Document solutions**: Record fixes for future reference

## Future Enhancements

### Planned Features

- **Predictive Alerting**: ML-based performance regression prediction
- **Automated Remediation**: Self-healing for common issues
- **Capacity Planning**: Growth trend analysis and recommendations
- **A/B Testing Integration**: Performance comparison across feature flags

### Roadmap

- **Q2 2026**: Enhanced P5.js monitoring with browser-side agents
- **Q3 2026**: Distributed tracing integration
- **Q4 2026**: Automated capacity scaling based on performance metrics

---

## Links

- [Production Health Dashboard](/monitoring/production-health)
- [System Monitoring](/system/monitoring)
- [Telemetry Documentation](README.md)
- [Performance Optimization Guide](../performance/optimization.md)
- [Incident Response Procedures](../../sites/promo/content/glossary/incident-response.md)

---

This monitoring system ensures the Prismatic Platform maintains peak performance and quickly identifies any regressions from deployed changes, supporting the NO MERCY doctrine of uncompromising quality standards.