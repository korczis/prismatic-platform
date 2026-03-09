# Performance Optimization

Advanced skill for platform performance optimization, system tuning, resource optimization, and performance monitoring across the entire Prismatic Platform ecosystem.

## Core Knowledge

Performance optimization covers all aspects of platform efficiency:
- **System Performance**: CPU, memory, disk I/O, and network optimization
- **Application Performance**: Elixir/OTP, Phoenix LiveView, and database optimization
- **Infrastructure Performance**: Deployment, scaling, and resource allocation optimization
- **Code Performance**: Algorithm optimization, data structure efficiency, and profiling
- **User Experience Performance**: Response times, rendering speed, and perceived performance

## Performance Monitoring and Profiling

### System-Wide Performance Monitoring
```bash
# Comprehensive system performance monitoring
mix performance.monitor --system-wide --cpu --memory --disk --network --real-time

# Application performance profiling
mix performance.profile --application --hot-spots --memory-usage --call-traces

# Database performance monitoring
mix performance.db --query-analysis --connection-pool --index-usage --slow-queries
```

### Performance Metrics Collection
```bash
# Key performance indicators tracking
mix performance.kpi --response-times --throughput --error-rates --resource-utilization

# Real-time performance dashboards
mix performance.dashboard --real-time --alerts --trends --capacity-planning

# Performance baseline establishment
mix performance.baseline --establish --benchmarks --regression-detection --trending
```

## Elixir/OTP Performance Optimization

### Process and Memory Optimization
```bash
# Process memory optimization
mix performance.processes --memory-optimization --garbage-collection --heap-sizing

# Supervision tree optimization
mix performance.supervision --tree-optimization --restart-strategies --fault-tolerance

# Message passing optimization
mix performance.messaging --queue-optimization --backpressure --flow-control
```

### Concurrency and Parallelism
```bash
# Concurrent processing optimization
mix performance.concurrency --task-parallelization --worker-pools --load-balancing

# Actor model optimization
mix performance.actors --genserver-optimization --state-management --message-handling

# Distributed system performance
mix performance.distributed --clustering --node-communication --data-locality
```

### Hot Code Upgrades and Live Performance
```bash
# Hot code upgrade performance impact
mix performance.hot-upgrades --deployment-impact --memory-fragmentation --performance-regression

# Live system performance tuning
mix performance.live-tuning --runtime-optimization --dynamic-scaling --load-adaptation
```

## Phoenix and LiveView Performance

### Web Performance Optimization
```bash
# Phoenix request performance optimization
mix performance.phoenix --request-handling --router-optimization --controller-efficiency

# LiveView performance optimization
mix performance.liveview --websocket-efficiency --state-synchronization --rendering-speed

# Asset optimization and delivery
mix performance.assets --compression --caching --cdn-integration --lazy-loading
```

### Database and Query Optimization
```bash
# Ecto query optimization
mix performance.ecto --query-optimization --n-plus-one-elimination --index-recommendations

# Database connection pool optimization
mix performance.db-pool --connection-management --pool-sizing --timeout-optimization

# Cache strategy optimization
mix performance.caching --strategy-selection --cache-invalidation --hit-ratio-optimization
```

## Database Performance Optimization

### PostgreSQL Performance Tuning
```bash
# PostgreSQL configuration optimization
mix performance.postgres --config-tuning --memory-allocation --checkpoint-optimization

# Query performance analysis
mix performance.postgres.queries --slow-query-analysis --execution-plans --index-optimization

# Database maintenance and optimization
mix performance.postgres.maintenance --vacuum --analyze --reindex --statistics-update
```

### KuzuDB Graph Database Optimization
```bash
# Graph database query optimization
mix performance.kuzu --graph-queries --traversal-optimization --memory-usage

# Graph schema optimization
mix performance.kuzu.schema --index-strategies --data-layout --query-patterns

# Graph data loading optimization
mix performance.kuzu.loading --batch-processing --parallel-loading --memory-efficiency
```

## Infrastructure Performance Optimization

### Container and Deployment Optimization
```bash
# Docker container optimization
mix performance.docker --image-optimization --layer-caching --resource-limits

# Kubernetes performance optimization
mix performance.k8s --pod-optimization --resource-requests --auto-scaling

# Deployment performance optimization
mix performance.deployment --rollout-speed --health-checks --traffic-management
```

### Cloud Infrastructure Optimization
```bash
# Fly.io deployment optimization
mix performance.fly --region-optimization --scaling-strategies --resource-allocation

# Network performance optimization
mix performance.network --latency-reduction --bandwidth-optimization --cdn-configuration

# Load balancing and traffic optimization
mix performance.load-balancing --algorithm-selection --health-monitoring --failover-speed
```

## Code-Level Performance Optimization

### Algorithm and Data Structure Optimization
```bash
# Algorithm complexity analysis
mix performance.algorithms --complexity-analysis --optimization-recommendations --benchmarking

# Data structure optimization
mix performance.data-structures --selection-optimization --memory-layout --access-patterns

# Critical path optimization
mix performance.critical-path --identification --bottleneck-removal --parallelization
```

### Memory Management Optimization
```bash
# Memory allocation optimization
mix performance.memory --allocation-patterns --garbage-collection --memory-leaks

# Memory pooling and reuse
mix performance.memory.pooling --object-pooling --buffer-reuse --allocation-strategies

# Memory profiling and analysis
mix performance.memory.profiling --heap-analysis --memory-maps --allocation-tracking
```

## Performance Testing and Benchmarking

### Load Testing and Stress Testing
```bash
# Load testing scenarios
mix performance.load-test --user-scenarios --traffic-patterns --resource-monitoring

# Stress testing and breaking point analysis
mix performance.stress-test --capacity-limits --failure-modes --recovery-time

# Endurance testing for stability
mix performance.endurance --long-running --memory-stability --performance-degradation
```

### Performance Benchmarking
```bash
# Microbenchmarking for optimization
mix performance.benchmark --micro --function-level --comparison --regression-detection

# End-to-end performance benchmarking
mix performance.benchmark.e2e --user-workflows --response-times --throughput-analysis

# Competitive benchmarking
mix performance.benchmark.competitive --industry-standards --performance-comparison
```

## Real-Time Performance Optimization

### LiveView and WebSocket Optimization
```bash
# WebSocket connection optimization
mix performance.websockets --connection-management --message-batching --compression

# Real-time event optimization
mix performance.realtime --event-processing --subscription-management --broadcast-efficiency

# LiveView state optimization
mix performance.liveview.state --state-minimization --delta-updates --memory-efficiency
```

### Pub/Sub Performance
```bash
# Phoenix PubSub optimization
mix performance.pubsub --topic-optimization --subscriber-management --message-delivery

# Distributed PubSub performance
mix performance.pubsub.distributed --cluster-communication --partition-strategies --load-distribution
```

## Performance Automation and CI/CD Integration

### Automated Performance Testing
```bash
# CI/CD performance testing integration
mix performance.ci --automated-testing --performance-gates --regression-prevention

# Performance regression detection
mix performance.regression --detection --alerting --automatic-rollback --investigation

# Performance budgets and thresholds
mix performance.budgets --threshold-setting --violation-alerting --improvement-tracking
```

### Performance Optimization Automation
```bash
# Automated optimization suggestions
mix performance.auto-optimize --analysis --recommendations --implementation --validation

# Self-tuning system parameters
mix performance.self-tuning --adaptive-configuration --machine-learning --optimization-loops

# Performance-based auto-scaling
mix performance.auto-scale --metrics-based --predictive --cost-optimization --resource-efficiency
```

## Platform-Specific Performance Optimizations

### OSINT System Performance
```bash
# OSINT tool performance optimization
mix performance.osint --tool-optimization --parallel-processing --rate-limiting

# Intelligence processing performance
mix performance.intelligence --data-processing --correlation-speed --analysis-optimization

# Search and indexing performance
mix performance.search --indexing-optimization --query-speed --relevance-scoring
```

### Agent Runtime Performance
```bash
# Agent execution performance
mix performance.agents --execution-optimization --coordination-efficiency --resource-usage

# Multi-agent system performance
mix performance.multi-agent --coordination-overhead --communication-optimization --load-distribution

# Agent learning and adaptation performance
mix performance.agent-learning --training-speed --inference-optimization --model-efficiency
```

## Performance Metrics and KPIs

### Core Performance Metrics
| Metric | Target | Current | Optimization Potential |
|--------|---------|---------|----------------------|
| **Response Time** | <100ms | <75ms | ✅ EXCELLENT |
| **Throughput** | >1000 rps | >1200 rps | ✅ EXCEEDS |
| **Memory Usage** | <512MB | <400MB | ✅ OPTIMIZED |
| **CPU Utilization** | <70% | <50% | ✅ EFFICIENT |
| **Database Query Time** | <10ms | <7ms | ✅ OPTIMAL |

### Advanced Performance Analytics
```bash
# Performance trend analysis
mix performance.analytics --trends --prediction --capacity-planning --optimization-roadmap

# Performance correlation analysis
mix performance.correlation --metrics --dependencies --root-cause --optimization-opportunities

# Performance ROI analysis
mix performance.roi --optimization-impact --cost-benefit --priority-ranking --investment-planning
```

## Performance Troubleshooting

### Performance Issue Diagnosis
```bash
# Performance bottleneck identification
mix performance.diagnose --bottlenecks --root-cause --impact-analysis --resolution-recommendations

# Performance anomaly detection
mix performance.anomaly --detection --classification --alerting --investigation-guidance

# Performance debugging tools
mix performance.debug --profiling-tools --tracing --metrics-collection --visualization
```

### Performance Recovery Procedures
```bash
# Performance incident response
mix performance.incident --response --mitigation --recovery --post-incident-analysis

# Performance rollback procedures
mix performance.rollback --configuration --code-changes --infrastructure --validation

# Performance emergency procedures
mix performance.emergency --immediate-response --resource-allocation --service-degradation
```

## Rules and Constraints

- **Performance budgets mandatory**: All features must meet performance budgets before deployment
- **Regression prevention**: Performance testing integrated into CI/CD pipeline
- **Monitoring required**: All systems must have comprehensive performance monitoring
- **Optimization documentation**: All performance optimizations must be documented
- **Benchmarking standards**: All optimizations must be validated through benchmarking

## Anti-Patterns to Avoid

- Premature optimization without proper profiling
- Optimizing non-critical paths while ignoring bottlenecks
- Performance testing only in production environments
- Ignoring memory leaks in long-running processes
- Missing performance monitoring and alerting

## Related Skills

- `advanced-quality-enforcement.md` - Performance quality gates
- `deployment-operations.md` - Performance optimization in deployments
- `platform-evolution-operations.md` - Performance during platform evolution
- `emergency-operations.md` - Performance incident response procedures