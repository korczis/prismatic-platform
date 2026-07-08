# MCP Production Deployment Guide

**Version**: 2.0.0 (Complete Taxonomy Support)
**Last Updated**: 2026-05-23
**Target Environment**: Production, Staging, Enterprise

Complete production deployment guide for the enhanced MCP server with full taxonomy support across 7 tool categories and 4 security levels.

---

## Table of Contents

1. [Production Architecture](#production-architecture)
2. [Security Configuration](#security-configuration)
3. [Performance Optimization](#performance-optimization)
4. [Monitoring & Observability](#monitoring--observability)
5. [High Availability](#high-availability)
6. [Disaster Recovery](#disaster-recovery)
7. [Maintenance Operations](#maintenance-operations)

---

## Production Architecture

### Deployment Topology

```mermaid
graph TB
    Claude[Claude Code Clients] -->|HTTPS/WSS| LB[Load Balancer]
    LB --> MCP1[MCP Server 1<br/>Categories: observe,search,verify,reason]
    LB --> MCP2[MCP Server 2<br/>Categories: memory,act,operate]
    
    MCP1 --> PG[(PostgreSQL<br/>Primary)]
    MCP2 --> PG
    MCP1 --> Redis[(Redis Cache)]
    MCP2 --> Redis
    
    MCP1 --> Mon[Monitoring<br/>Prometheus/Grafana]
    MCP2 --> Mon
    
    PG --> PGS[(PostgreSQL<br/>Standby)]
```

### Service Isolation Strategy

```yaml
# docker-compose.prod.yml
version: '3.8'
services:
  mcp-read-only:
    build:
      context: .
      dockerfile: Dockerfile.mcp
    command: mix mcp.serve --categories observe,search,verify,reason --security-level strict
    environment:
      - MIX_ENV=production
      - MCP_SECURITY_LEVEL=strict
      - MCP_POOL_SIZE=3
    networks: [mcp-network]
    
  mcp-admin:
    build:
      context: .
      dockerfile: Dockerfile.mcp  
    command: mix mcp.serve --categories memory,act,operate --security-level paranoid
    environment:
      - MIX_ENV=production
      - MCP_SECURITY_LEVEL=paranoid
      - MCP_ADMIN_MODE=true
    networks: [mcp-admin-network]
    
networks:
  mcp-network:
    driver: overlay
  mcp-admin-network:
    driver: overlay
    internal: true
```

---

## Security Configuration

### Multi-Tier Security Model

#### Tier 1: Network Security
```bash
# Firewall rules (iptables)
# Allow only specific Claude Code hosts
iptables -A INPUT -s 192.168.1.0/24 -p tcp --dport 3333 -j ACCEPT
iptables -A INPUT -p tcp --dport 3333 -j DROP

# Rate limiting at network level
iptables -A INPUT -p tcp --dport 3333 -m limit --limit 100/min -j ACCEPT
```

#### Tier 2: Application Security
```elixir
# config/prod.exs
config :prismatic_mcp,
  # Authentication & authorization
  auth_enabled: true,
  auth_providers: [
    bearer: %{
      tokens: System.get_env("MCP_AUTH_TOKENS") |> String.split(","),
      scopes: %{
        "read-token" => ["mcp:read"],
        "exec-token" => ["mcp:read", "mcp:exec"], 
        "***REMOVED***" => ["mcp:read", "mcp:exec", "mcp:admin"]
      }
    },
    client_cert: %{
      ca_cert_file: "priv/ssl/ca.crt",
      verify: :verify_peer
    }
  ],
  
  # Rate limiting
  rate_limiting: %{
    global_per_minute: 1000,
    per_client_per_minute: 100,
    per_tool_per_minute: 50,
    burst_allowance: 10
  },
  
  # Content security
  content_validation: %{
    max_request_size_mb: 10,
    max_response_size_mb: 50,
    sanitize_file_paths: true,
    validate_json_schema: true
  },
  
  # Audit logging
  audit_config: %{
    log_all_requests: true,
    log_tool_executions: true,
    log_file_operations: true,
    retention_days: 90,
    encrypt_logs: true
  }
```

#### Tier 3: Container Security
```dockerfile
# Dockerfile.mcp.prod
FROM elixir:1.16-alpine AS builder

# Security: non-root user
RUN adduser -D -s /bin/sh mcp_user

# Security: minimal system
RUN apk add --no-cache \
  build-base \
  git \
  && rm -rf /var/cache/apk/*

WORKDIR /app
COPY mix.exs mix.lock ./
RUN mix deps.get --only prod

COPY . .
RUN mix compile --env=prod

# Production image
FROM elixir:1.16-alpine

# Security: non-root execution
RUN adduser -D -s /bin/sh mcp_user
USER mcp_user

# Security: read-only root filesystem
COPY --from=builder --chown=mcp_user:mcp_user /app/_build/prod /app
WORKDIR /app

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=40s \
  CMD mix run -e "Prismatic.MCP.HealthCheck.check()" || exit 1

CMD ["mix", "mcp.serve", "--security-level", "strict"]
```

---

## Performance Optimization

### Database Optimization

```elixir
# config/prod.exs - Database performance
config :prismatic, Prismatic.Repo,
  # Connection pooling
  pool_size: String.to_integer(System.get_env("DB_POOL_SIZE") || "10"),
  queue_target: 5_000,
  queue_interval: 10_000,
  
  # Performance settings
  prepare: :named,
  parameters: [
    tcp_keepalives_idle: "600",
    tcp_keepalives_interval: "30", 
    tcp_keepalives_count: "3"
  ],
  
  # Connection limits for MCP
  after_connect: {__MODULE__, :configure_connection, []},
  timeout: 15_000,
  ownership_timeout: 10_000

# Custom connection configuration
def configure_connection(conn) do
  # Optimize for MCP workloads
  Postgrex.query!(conn, """
    SET statement_timeout = '30s';
    SET lock_timeout = '10s'; 
    SET idle_in_transaction_session_timeout = '1min';
    """, [])
end
```

### Memory & Process Optimization

```elixir
# config/prod.exs - Runtime optimization
config :prismatic_mcp,
  # Process pool configuration
  executor_pool_size: String.to_integer(System.get_env("MCP_POOL_SIZE") || "20"),
  executor_pool_overflow: 10,
  
  # Memory limits
  max_tool_memory_mb: 100,
  max_total_memory_mb: 1000,
  
  # Garbage collection
  gc_frequency_ms: 30_000,
  force_gc_after_tool: true,
  
  # Caching strategy
  tool_cache: %{
    enabled: true,
    max_entries: 10_000,
    ttl_seconds: 300,
    memory_limit_mb: 100
  },
  
  # Performance monitoring
  telemetry: %{
    enabled: true,
    metrics_interval_ms: 10_000,
    export_prometheus: true
  }
```

### Network & Transport Optimization

```bash
# Kernel network tuning
echo 'net.core.rmem_max = 16777216' >> /etc/sysctl.conf
echo 'net.core.wmem_max = 16777216' >> /etc/sysctl.conf
echo 'net.core.netdev_max_backlog = 5000' >> /etc/sysctl.conf
echo 'net.ipv4.tcp_keepalive_time = 300' >> /etc/sysctl.conf
sysctl -p

# Application-level optimization
export BEAM_POOL_SIZE=128
export ERL_MAX_PORTS=65536
export ERL_MAX_ETS_TABLES=32768
```

---

## Monitoring & Observability

### Comprehensive Monitoring Stack

#### Metrics Collection (Prometheus)
```elixir
# lib/prismatic_mcp/telemetry.ex
defmodule Prismatic.MCP.Telemetry do
  use GenServer
  
  @metrics [
    # Request metrics
    counter("mcp.requests.total", tags: [:method, :status, :tool_category]),
    histogram("mcp.request.duration", unit: :millisecond, tags: [:tool]),
    gauge("mcp.concurrent_requests", tags: [:server_id]),
    
    # Tool metrics  
    counter("mcp.tools.executions.total", tags: [:tool, :status, :category]),
    histogram("mcp.tools.duration", unit: :millisecond, tags: [:tool]),
    gauge("mcp.tools.active", tags: [:tool]),
    
    # Resource metrics
    gauge("mcp.memory.usage", unit: :byte, tags: [:type]),
    gauge("mcp.processes.count", tags: [:type]),
    counter("mcp.gc.collections.total"),
    
    # Error metrics
    counter("mcp.errors.total", tags: [:error_type, :tool]),
    gauge("mcp.circuit_breaker.state", tags: [:tool]),
    
    # Security metrics
    counter("mcp.auth.attempts.total", tags: [:result]),
    counter("mcp.rate_limits.exceeded.total", tags: [:client]),
    
    # Business metrics
    gauge("mcp.tool_registry.size", tags: [:category]),
    counter("mcp.cache.hits.total", tags: [:cache_type]),
    counter("mcp.cache.misses.total", tags: [:cache_type])
  ]
  
  def setup do
    :telemetry.attach_many(
      "mcp-prometheus-metrics",
      [
        [:mcp, :request, :start],
        [:mcp, :request, :stop],
        [:mcp, :tool, :start],
        [:mcp, :tool, :stop],
        [:mcp, :tool, :error],
        [:vm, :memory],
        [:vm, :system_counts]
      ],
      &handle_event/4,
      nil
    )
  end
end
```

#### Log Analysis (ELK Stack)
```yaml
# docker-compose.monitoring.yml
version: '3.8'
services:
  elasticsearch:
    image: docker.elastic.co/elasticsearch/elasticsearch:8.11.0
    environment:
      - discovery.type=single-node
      - xpack.security.enabled=false
    volumes: [es-data:/usr/share/elasticsearch/data]
    
  logstash:
    image: docker.elastic.co/logstash/logstash:8.11.0
    volumes: 
      - ./logstash.conf:/usr/share/logstash/pipeline/logstash.conf
      - /var/log/mcp:/var/log/mcp:ro
      
  kibana:
    image: docker.elastic.co/kibana/kibana:8.11.0
    environment:
      - ELASTICSEARCH_HOSTS=http://elasticsearch:9200
    ports: ["5601:5601"]
```

```ruby
# logstash.conf - MCP log parsing
input {
  file {
    path => "/var/log/mcp/*.log"
    type => "mcp"
    codec => "json"
  }
}

filter {
  if [type] == "mcp" {
    if [level] == "error" {
      mutate { add_tag => ["alert"] }
    }
    
    if [audit_class] == "critical" {
      mutate { add_tag => ["security"] }
    }
    
    # Parse tool execution metrics
    if [tool] {
      grok {
        match => { "tool" => "(?<tool_category>[a-z]+)\.(?<tool_name>[a-z_]+)" }
      }
    }
  }
}

output {
  elasticsearch {
    hosts => ["elasticsearch:9200"]
    index => "mcp-logs-%{+YYYY.MM.dd}"
  }
}
```

#### Alerting Rules (Prometheus AlertManager)
```yaml
# alerts/mcp.yml
groups:
- name: mcp.alerts
  rules:
  # High error rate
  - alert: MCPHighErrorRate
    expr: rate(mcp_errors_total[5m]) > 0.1
    for: 2m
    annotations:
      summary: "MCP server error rate is high"
      description: "Error rate is {{ $value | humanizePercentage }}"
      
  # Tool execution timeouts
  - alert: MCPToolTimeouts
    expr: increase(mcp_tools_duration_bucket{le="30000"}[5m]) / increase(mcp_tools_executions_total[5m]) < 0.95
    for: 3m
    annotations:
      summary: "MCP tools experiencing timeouts"
      
  # Memory usage
  - alert: MCPHighMemoryUsage
    expr: mcp_memory_usage > 800 * 1024 * 1024
    for: 5m
    annotations:
      summary: "MCP server memory usage is high: {{ $value | humanize1024 }}B"
      
  # Security violations
  - alert: MCPSecurityViolation
    expr: increase(mcp_auth_attempts_total{result="failed"}[5m]) > 10
    for: 1m
    labels: {severity: critical}
    annotations:
      summary: "Multiple MCP authentication failures detected"
```

---

## High Availability

### Multi-Node Deployment

#### Load Balancer Configuration (HAProxy)
```
# /etc/haproxy/haproxy.cfg
global
    daemon
    user haproxy
    group haproxy
    
defaults
    mode http
    timeout client 30s
    timeout server 30s
    timeout connect 5s
    
frontend mcp_frontend
    bind *:3333
    mode http
    
    # Health check endpoint
    acl health_check path_beg /health
    use_backend mcp_health if health_check
    
    # Route read-only tools to read-only servers
    acl read_only_tools path_reg ^/tools/(observe|search|verify|reason)
    use_backend mcp_readonly if read_only_tools
    
    # Route dangerous tools to admin servers  
    acl admin_tools path_reg ^/tools/(act|operate)
    use_backend mcp_admin if admin_tools
    
    default_backend mcp_readonly
    
backend mcp_readonly
    balance roundrobin
    option httpchk GET /health
    server mcp1 10.0.1.10:3333 check inter 10s
    server mcp2 10.0.1.11:3333 check inter 10s
    server mcp3 10.0.1.12:3333 check inter 10s
    
backend mcp_admin
    balance roundrobin
    option httpchk GET /health
    server mcpadmin1 10.0.1.20:3333 check inter 10s backup
    server mcpadmin2 10.0.1.21:3333 check inter 10s
    
backend mcp_health
    server health 127.0.0.1:3334 check
```

#### Kubernetes Deployment
```yaml
# k8s/mcp-deployment.yml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: mcp-readonly
  labels: {app: mcp, tier: readonly}
spec:
  replicas: 3
  strategy:
    type: RollingUpdate
    rollingUpdate: {maxSurge: 1, maxUnavailable: 0}
  selector:
    matchLabels: {app: mcp, tier: readonly}
  template:
    metadata:
      labels: {app: mcp, tier: readonly}
    spec:
      containers:
      - name: mcp
        image: prismatic/mcp:2.0.0
        args: ["--categories", "observe,search,verify,reason", "--security-level", "strict"]
        env:
        - name: MIX_ENV
          value: "production"
        - name: POD_IP
          valueFrom: {fieldRef: {fieldPath: status.podIP}}
        resources:
          requests: {cpu: 100m, memory: 256Mi}
          limits: {cpu: 500m, memory: 512Mi}
        livenessProbe:
          httpGet: {path: /health, port: 3333}
          initialDelaySeconds: 30
        readinessProbe:
          httpGet: {path: /ready, port: 3333}
          initialDelaySeconds: 5
        ports:
        - containerPort: 3333
          name: http
---
apiVersion: v1
kind: Service
metadata:
  name: mcp-readonly-service
spec:
  selector: {app: mcp, tier: readonly}
  ports: [{port: 3333, targetPort: 3333, name: http}]
  type: ClusterIP
```

### Database High Availability

#### PostgreSQL Streaming Replication
```bash
# Primary server configuration
# postgresql.conf
wal_level = replica
max_wal_senders = 3
wal_keep_size = 256MB
synchronous_commit = on
synchronous_standby_names = 'standby1'

# pg_hba.conf  
host replication replicator 10.0.1.0/24 md5
host all mcp_user 10.0.1.0/24 md5

# Standby server setup
pg_basebackup -h primary.db.local -D /var/lib/postgresql/data -U replicator -P -W
echo "standby_mode = 'on'" >> /var/lib/postgresql/data/postgresql.auto.conf
echo "primary_conninfo = 'host=primary.db.local port=5432 user=replicator'" >> /var/lib/postgresql/data/postgresql.auto.conf
```

#### Automatic Failover (Patroni)
```yaml
# /etc/patroni/config.yml
scope: mcp-cluster
namespace: /mcp/
name: mcp-db-1

restapi:
  listen: 0.0.0.0:8008
  connect_address: 10.0.1.10:8008

etcd3:
  hosts: [10.0.1.100:2379, 10.0.1.101:2379, 10.0.1.102:2379]

bootstrap:
  dcs:
    postgresql:
      parameters:
        max_connections: 100
        shared_buffers: 256MB
        effective_cache_size: 1GB
        wal_buffers: 16MB
        checkpoint_completion_target: 0.9
        
postgresql:
  listen: 0.0.0.0:5432
  connect_address: 10.0.1.10:5432
  data_dir: /var/lib/postgresql/data
  authentication:
    replication: {username: replicator, password: secret}
    superuser: {username: postgres, password: secret}
```

---

## Disaster Recovery

### Backup Strategy

#### Automated Database Backups
```bash
#!/bin/bash
# scripts/backup-mcp.sh

set -euo pipefail

BACKUP_DIR="/backup/mcp"
DATE=$(date +%Y%m%d_%H%M%S)
RETENTION_DAYS=30

# Database backup
pg_dump -h ${DB_HOST} -U ${DB_USER} -d ${DB_NAME} \
  --format=custom --compress=9 \
  --file="${BACKUP_DIR}/db_backup_${DATE}.dump"

# Configuration backup
tar -czf "${BACKUP_DIR}/config_backup_${DATE}.tar.gz" \
  /etc/prismatic_mcp/ \
  /opt/prismatic-platform/config/

# Tool registry backup
mix mcp.backup_registry \
  --output="${BACKUP_DIR}/registry_backup_${DATE}.json"

# Encrypt backups
gpg --batch --yes --recipient backup@company.com \
  --encrypt "${BACKUP_DIR}/*_${DATE}.*"

# Upload to S3
aws s3 sync ${BACKUP_DIR}/ s3://mcp-backups/$(date +%Y/%m/%d)/ \
  --exclude "*" --include "*.gpg"

# Cleanup old backups
find ${BACKUP_DIR} -type f -mtime +${RETENTION_DAYS} -delete

echo "Backup completed: ${DATE}"
```

#### Restore Procedures
```bash
#!/bin/bash
# scripts/restore-mcp.sh

RESTORE_DATE=$1
BACKUP_DIR="/backup/mcp"

if [ -z "$RESTORE_DATE" ]; then
  echo "Usage: $0 YYYYMMDD_HHMMSS"
  exit 1
fi

# Download from S3
aws s3 sync s3://mcp-backups/ ${BACKUP_DIR}/ \
  --include "*${RESTORE_DATE}*"

# Decrypt backups
gpg --batch --yes --decrypt-files ${BACKUP_DIR}/*${RESTORE_DATE}*.gpg

# Stop MCP services
systemctl stop mcp-readonly mcp-admin

# Restore database
pg_restore -h ${DB_HOST} -U ${DB_USER} -d ${DB_NAME} \
  --clean --if-exists --verbose \
  "${BACKUP_DIR}/db_backup_${RESTORE_DATE}.dump"

# Restore configuration
tar -xzf "${BACKUP_DIR}/config_backup_${RESTORE_DATE}.tar.gz" -C /

# Restore tool registry
mix mcp.restore_registry \
  --input="${BACKUP_DIR}/registry_backup_${RESTORE_DATE}.json"

# Start services
systemctl start mcp-readonly mcp-admin

echo "Restore completed: ${RESTORE_DATE}"
```

### Disaster Recovery Testing

```bash
#!/bin/bash
# scripts/dr-test.sh

# Monthly DR test - fully automated
echo "=== MCP Disaster Recovery Test ==="

# 1. Create test backup
./scripts/backup-mcp.sh

# 2. Simulate failure
systemctl stop mcp-readonly mcp-admin postgresql

# 3. Restore from backup
LATEST_BACKUP=$(ls -t /backup/mcp/db_backup_*.dump | head -1)
RESTORE_DATE=$(basename $LATEST_BACKUP | grep -o '[0-9]\{8\}_[0-9]\{6\}')

./scripts/restore-mcp.sh $RESTORE_DATE

# 4. Validate functionality
timeout 60 bash -c 'until curl -f http://localhost:3333/health; do sleep 2; done'

# 5. Run smoke tests
mix test --only disaster_recovery

echo "✅ DR test completed successfully"
```

---

## Maintenance Operations

### Rolling Updates

```bash
#!/bin/bash
# scripts/rolling-update.sh

NEW_VERSION=$1
HEALTH_CHECK_URL="http://localhost:3333/health"

echo "Starting rolling update to version: $NEW_VERSION"

# Update read-only servers first
for server in mcp1 mcp2 mcp3; do
  echo "Updating $server..."
  
  # 1. Drain connections
  ssh $server "systemctl reload haproxy"  # Remove from pool
  sleep 30  # Allow connections to drain
  
  # 2. Update server
  ssh $server "docker pull prismatic/mcp:$NEW_VERSION"
  ssh $server "docker-compose up -d --no-deps mcp"
  
  # 3. Health check
  timeout 120 bash -c "until curl -f http://$server:3333/health; do sleep 5; done"
  
  # 4. Add back to pool
  ssh $server "systemctl reload haproxy"
  
  echo "✅ $server updated successfully"
done

# Update admin servers
for server in mcpadmin1 mcpadmin2; do
  echo "Updating admin server $server..."
  
  # Ensure one admin server is always running
  if [ "$server" = "mcpadmin2" ]; then
    # Wait for mcpadmin1 to be healthy
    timeout 60 bash -c "until curl -f http://mcpadmin1:3333/health; do sleep 5; done"
  fi
  
  ssh $server "docker-compose up -d --no-deps mcp"
  timeout 120 bash -c "until curl -f http://$server:3333/health; do sleep 5; done"
  
  echo "✅ Admin server $server updated"
done

echo "🎉 Rolling update completed"
```

### Health Monitoring Dashboard

```python
# scripts/health-dashboard.py
#!/usr/bin/env python3

import requests
import time
import json
from datetime import datetime

class MCPHealthMonitor:
    def __init__(self, servers):
        self.servers = servers
        
    def check_server_health(self, server):
        try:
            response = requests.get(f"http://{server}/health", timeout=5)
            if response.status_code == 200:
                data = response.json()
                return {
                    'status': 'healthy',
                    'response_time': response.elapsed.total_seconds(),
                    'memory_mb': data.get('memory_mb', 0),
                    'process_count': data.get('process_count', 0),
                    'uptime_seconds': data.get('uptime_seconds', 0)
                }
        except Exception as e:
            return {'status': 'unhealthy', 'error': str(e)}
    
    def generate_report(self):
        report = {
            'timestamp': datetime.utcnow().isoformat(),
            'servers': {}
        }
        
        for server in self.servers:
            report['servers'][server] = self.check_server_health(server)
        
        return report
    
    def run_monitoring(self, interval=60):
        while True:
            report = self.generate_report()
            
            # Check for alerts
            unhealthy_servers = [
                server for server, health in report['servers'].items()
                if health['status'] != 'healthy'
            ]
            
            if unhealthy_servers:
                self.send_alert(unhealthy_servers)
            
            # Log to file
            with open('/var/log/mcp/health-report.jsonl', 'a') as f:
                f.write(json.dumps(report) + '\n')
            
            time.sleep(interval)
    
    def send_alert(self, servers):
        # Integration with alerting system
        payload = {
            'alert': 'MCP Server Health',
            'severity': 'critical',
            'servers': servers,
            'timestamp': datetime.utcnow().isoformat()
        }
        
        # Send to Slack/PagerDuty/etc
        print(f"ALERT: Unhealthy servers detected: {servers}")

if __name__ == "__main__":
    servers = ['mcp1:3333', 'mcp2:3333', 'mcp3:3333', 'mcpadmin1:3333']
    monitor = MCPHealthMonitor(servers)
    monitor.run_monitoring()
```

### Capacity Planning

```bash
#!/bin/bash
# scripts/capacity-planning.sh

# Collect metrics for capacity planning
REPORT_DATE=$(date +%Y-%m-%d)
REPORT_FILE="/var/log/mcp/capacity-report-$REPORT_DATE.json"

echo "Generating capacity planning report..."

# Get current usage metrics
CPU_USAGE=$(top -bn1 | grep "Cpu(s)" | awk '{print $2}' | cut -d'%' -f1)
MEMORY_USAGE=$(free | grep Mem | awk '{printf "%.2f", ($3/$2) * 100.0}')
DISK_USAGE=$(df -h / | awk 'NR==2{print $5}' | cut -d'%' -f1)

# Get MCP-specific metrics
MCP_REQUESTS_PER_MINUTE=$(journalctl -u mcp-readonly --since "1 hour ago" | grep "request_completed" | wc -l)
MCP_REQUESTS_PER_MINUTE=$((MCP_REQUESTS_PER_MINUTE / 60))

MCP_AVG_RESPONSE_TIME=$(journalctl -u mcp-readonly --since "1 hour ago" | grep "duration_ms" | \
  awk '{sum+=$NF; count++} END {if(count>0) printf "%.2f", sum/count; else print 0}')

# Database metrics
DB_CONNECTIONS=$(psql -h ${DB_HOST} -U ${DB_USER} -c "SELECT count(*) FROM pg_stat_activity;" -t | tr -d ' ')
DB_SIZE_MB=$(psql -h ${DB_HOST} -U ${DB_USER} -c "SELECT pg_size_pretty(pg_database_size('${DB_NAME}'));" -t | tr -d ' ')

# Generate JSON report
cat > $REPORT_FILE << EOF
{
  "date": "$REPORT_DATE",
  "infrastructure": {
    "cpu_usage_percent": $CPU_USAGE,
    "memory_usage_percent": $MEMORY_USAGE,
    "disk_usage_percent": $DISK_USAGE
  },
  "mcp_performance": {
    "requests_per_minute": $MCP_REQUESTS_PER_MINUTE,
    "avg_response_time_ms": $MCP_AVG_RESPONSE_TIME,
    "active_tools": $(mix mcp.tools --count),
    "concurrent_users": $(netstat -an | grep :3333 | grep ESTABLISHED | wc -l)
  },
  "database": {
    "active_connections": $DB_CONNECTIONS,
    "database_size": "$DB_SIZE_MB",
    "connection_pool_usage": $(echo "scale=2; $DB_CONNECTIONS / ${DB_POOL_SIZE:-10} * 100" | bc)
  },
  "recommendations": [
    $([ $CPU_USAGE -gt 80 ] && echo '"Consider adding CPU resources",' || echo '')
    $([ $MEMORY_USAGE -gt 80 ] && echo '"Consider adding memory",' || echo '')
    $([ $MCP_REQUESTS_PER_MINUTE -gt 100 ] && echo '"Consider horizontal scaling"' || echo '')
  ]
}
EOF

echo "Capacity report generated: $REPORT_FILE"

# Upload to monitoring system
curl -X POST \
  -H "Content-Type: application/json" \
  -d @$REPORT_FILE \
  "${MONITORING_ENDPOINT}/capacity-reports" || true
```

---

## Summary

This production deployment guide provides a comprehensive framework for deploying the enhanced MCP server with:

- **Multi-tier security** (network, application, container)
- **High availability** (load balancing, database replication, Kubernetes)
- **Performance optimization** (database tuning, memory management, caching)
- **Comprehensive monitoring** (metrics, logs, alerts)
- **Disaster recovery** (automated backups, restore procedures, DR testing)
- **Operational procedures** (rolling updates, health monitoring, capacity planning)

The configuration supports all 7 tool categories with appropriate security isolation and monitoring for production environments.

---

**Next Steps**:
1. Adapt configurations for your specific infrastructure
2. Set up monitoring and alerting 
3. Test disaster recovery procedures
4. Implement capacity planning automation
5. Configure CI/CD pipelines for automated deployments

For additional support, see the main [Claude Code MCP Integration Guide](../../apps/prismatic_mcp/CLAUDE_CODE_MCP.md) and [platform documentation](../../docs/).