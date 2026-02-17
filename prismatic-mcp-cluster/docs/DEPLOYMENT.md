# Deployment Guide

Complete deployment guide for Prismatic MCP Cluster across different environments and platforms.

## Quick Start

### Local Development (Brew)

```bash
# Install via Homebrew
brew tap korczis/prismatic
brew install prismatic-mcp-cluster

# Start service
brew services start prismatic-mcp-cluster

# Check status
curl http://localhost:3000/health
```

### Production (systemd)

```bash
# Download and run installer
curl -sSL https://github.com/korczis/prismatic-mcp-cluster/releases/latest/download/install.sh | sudo bash

# Configure environment
sudo nano /etc/default/prismatic-mcp-cluster

# Start service
sudo systemctl start prismatic-mcp-cluster
sudo systemctl enable prismatic-mcp-cluster
```

### Container (Docker)

```bash
# Single node
docker run -p 3000:3000 prismatic-mcp-cluster:latest

# Multi-node cluster
docker-compose --profile cluster up
```

## Deployment Options

### 1. Single Node Deployment

**Use Case**: Development, small teams, prototype deployments

**Configuration**:
```bash
export PRISMATIC_MCP_CLUSTER_STRATEGY=local
export PRISMATIC_MCP_CLUSTER_HTTP_PORT=3000
```

**Characteristics**:
- ✅ Simple setup and maintenance
- ✅ Low resource requirements
- ❌ No high availability
- ❌ Limited scalability

### 2. Multi-Node Cluster (DNS Discovery)

**Use Case**: Production deployments with service discovery

**Configuration**:
```bash
export PRISMATIC_MCP_CLUSTER_STRATEGY=dns
export PRISMATIC_MCP_CLUSTER_DNS_QUERY="_prismatic-mcp._tcp.local"
export PRISMATIC_MCP_CLUSTER_NODE_NAME="prismatic_mcp_cluster@$(hostname)"
```

**DNS Records Required**:
```
_prismatic-mcp._tcp.local. 300 IN SRV 10 5 3000 node1.local.
_prismatic-mcp._tcp.local. 300 IN SRV 10 5 3000 node2.local.
_prismatic-mcp._tcp.local. 300 IN SRV 10 5 3000 node3.local.
```

**Characteristics**:
- ✅ Automatic node discovery
- ✅ High availability
- ✅ Horizontal scaling
- ⚠️ Requires DNS configuration

### 3. Kubernetes Cluster

**Use Case**: Cloud-native deployments with Kubernetes orchestration

**Configuration**:
```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: prismatic-mcp-cluster
spec:
  replicas: 3
  selector:
    matchLabels:
      app: prismatic-mcp-cluster
  template:
    metadata:
      labels:
        app: prismatic-mcp-cluster
    spec:
      containers:
      - name: prismatic-mcp
        image: prismatic-mcp-cluster:latest
        ports:
        - containerPort: 3000
        env:
        - name: PRISMATIC_MCP_CLUSTER_STRATEGY
          value: "kubernetes"
        - name: PRISMATIC_MCP_CLUSTER_K8S_SELECTOR
          value: "app=prismatic-mcp-cluster"
```

**Characteristics**:
- ✅ Cloud-native orchestration
- ✅ Automatic scaling
- ✅ Health monitoring
- ✅ Rolling updates
- ⚠️ Kubernetes complexity

## Environment Configuration

### Core Settings

| Environment Variable | Default | Description |
|---------------------|---------|-------------|
| `PRISMATIC_MCP_CLUSTER_HTTP_PORT` | `3000` | HTTP server port |
| `PRISMATIC_MCP_CLUSTER_LOG_LEVEL` | `info` | Log level (debug, info, warn, error) |
| `PRISMATIC_MCP_CLUSTER_NODE_NAME` | `prismatic_mcp_cluster@localhost` | Erlang node name |
| `PRISMATIC_MCP_CLUSTER_COOKIE` | auto-generated | Cluster security cookie |

### Clustering Settings

| Environment Variable | Default | Description |
|---------------------|---------|-------------|
| `PRISMATIC_MCP_CLUSTER_STRATEGY` | `local` | Cluster discovery strategy |
| `PRISMATIC_MCP_CLUSTER_DNS_QUERY` | `_prismatic-mcp._tcp.local` | DNS query for node discovery |
| `PRISMATIC_MCP_CLUSTER_K8S_SELECTOR` | `app=prismatic-mcp-cluster` | Kubernetes pod selector |
| `PRISMATIC_MCP_CLUSTER_K8S_NAMESPACE` | `default` | Kubernetes namespace |

### Security Settings

| Environment Variable | Default | Description |
|---------------------|---------|-------------|
| `PRISMATIC_MCP_CLUSTER_SECRET_KEY_BASE` | auto-generated | Session encryption key |
| `PRISMATIC_MCP_CLUSTER_API_TOKEN` | none | API authentication token |

## Network Configuration

### Ports

| Port | Protocol | Purpose | Required |
|------|----------|---------|----------|
| 3000 | HTTP/WebSocket | MCP API endpoints | ✅ |
| 4369 | TCP | EPMD (Erlang Port Mapper) | Clustering only |
| 9100-9200 | TCP | Inter-node communication | Clustering only |

### Firewall Rules

**Single Node**:
```bash
# Allow HTTP traffic
ufw allow 3000/tcp
```

**Multi-Node Cluster**:
```bash
# Allow HTTP traffic
ufw allow 3000/tcp

# Allow Erlang distribution
ufw allow 4369/tcp
ufw allow 9100:9200/tcp

# Or allow from specific cluster nodes only
ufw allow from 10.0.1.0/24 to any port 4369
ufw allow from 10.0.1.0/24 to any port 9100:9200
```

## Health Monitoring

### Health Check Endpoints

```bash
# Basic health check
curl http://localhost:3000/health
# Response: {"status":"healthy","timestamp":"...","cluster":{"total_nodes":3}}

# Readiness check (for load balancers)
curl http://localhost:3000/ready
# Response: {"status":"ready"}

# Metrics (Prometheus format)
curl http://localhost:3000/metrics
```

### Monitoring Integration

**Prometheus Configuration**:
```yaml
- job_name: 'prismatic-mcp-cluster'
  static_configs:
    - targets: ['localhost:3000']
  metrics_path: /metrics
  scrape_interval: 15s
```

**Health Check Script**:
```bash
#!/bin/bash
# healthcheck.sh - Simple health monitoring

ENDPOINT="http://localhost:3000/health"
RESPONSE=$(curl -s -w "%{http_code}" "$ENDPOINT")
HTTP_CODE=${RESPONSE: -3}

if [ "$HTTP_CODE" = "200" ]; then
    echo "✅ Healthy"
    exit 0
else
    echo "❌ Unhealthy (HTTP $HTTP_CODE)"
    exit 1
fi
```

## Performance Tuning

### Erlang VM Tuning

```bash
# Increase process limit
export ERL_MAX_PROCESSES=1048576

# Increase ETS table limit
export ERL_MAX_ETS_TABLES=32768

# Async thread pool size
export ERL_ASYNC_THREADS=64

# Scheduler bind type
export ERL_SCHEDULERS_BIND_TYPE=spread
```

### System Limits

```bash
# /etc/security/limits.conf
prismatic-mcp soft nofile 65536
prismatic-mcp hard nofile 65536
prismatic-mcp soft nproc 32768
prismatic-mcp hard nproc 32768
```

### Memory Configuration

```bash
# Configure based on available memory
# For 4GB RAM system:
export ELIXIR_MEMORY_TOTAL=3000000000  # 3GB

# For production with 16GB RAM:
export ELIXIR_MEMORY_TOTAL=12000000000  # 12GB
```

## Security Hardening

### User and Permissions

```bash
# Create dedicated user
sudo useradd --system --shell /bin/false --home /opt/prismatic-mcp-cluster prismatic-mcp

# Set proper permissions
sudo chown -R prismatic-mcp:prismatic-mcp /opt/prismatic-mcp-cluster
sudo chmod 750 /opt/prismatic-mcp-cluster
sudo chmod 640 /etc/default/prismatic-mcp-cluster
```

### Network Security

```bash
# Bind to specific interface only
export PRISMATIC_MCP_CLUSTER_HTTP_IP=127.0.0.1  # localhost only
export PRISMATIC_MCP_CLUSTER_HTTP_IP=10.0.1.5   # specific IP

# Enable TLS (requires certificates)
export PRISMATIC_MCP_CLUSTER_TLS_ENABLED=true
export PRISMATIC_MCP_CLUSTER_TLS_CERT_PATH=/etc/ssl/prismatic-mcp.crt
export PRISMATIC_MCP_CLUSTER_TLS_KEY_PATH=/etc/ssl/private/prismatic-mcp.key
```

### Authentication

```bash
# API token authentication
export PRISMATIC_MCP_CLUSTER_API_TOKEN="your-secure-token-here"

# Client requests must include:
# Authorization: Bearer your-secure-token-here
```

## Backup and Recovery

### Data Backup

```bash
# Backup configuration
cp /etc/default/prismatic-mcp-cluster /backup/
cp -r /etc/prismatic-mcp-cluster /backup/

# Backup runtime state (if applicable)
cp -r /var/lib/prismatic-mcp-cluster /backup/

# Backup logs
cp -r /var/log/prismatic-mcp-cluster /backup/
```

### Disaster Recovery

```bash
# 1. Stop service
sudo systemctl stop prismatic-mcp-cluster

# 2. Restore configuration
cp -r /backup/etc/prismatic-mcp-cluster /etc/
cp /backup/prismatic-mcp-cluster /etc/default/

# 3. Restore data
cp -r /backup/var/lib/prismatic-mcp-cluster /var/lib/

# 4. Set permissions
sudo chown -R prismatic-mcp:prismatic-mcp /var/lib/prismatic-mcp-cluster

# 5. Start service
sudo systemctl start prismatic-mcp-cluster
```

## Troubleshooting

### Common Issues

**1. Port Already in Use**
```bash
# Find process using port 3000
sudo lsof -i :3000

# Kill process if needed
sudo kill -9 <PID>
```

**2. Clustering Issues**
```bash
# Check node connectivity
ping node2.example.com

# Check EPMD
epmd -names

# Test node communication
erl -name test@$(hostname) -setcookie your-cluster-cookie
# In Erlang shell:
# net_adm:ping('prismatic_mcp_cluster@node2').
```

**3. Memory Issues**
```bash
# Check memory usage
free -h
top -p $(pgrep -f prismatic_mcp_cluster)

# Check Erlang memory
# In remote shell:
# :erlang.memory().
```

**4. Log Analysis**
```bash
# View systemd logs
journalctl -u prismatic-mcp-cluster -f

# Check log files
tail -f /var/log/prismatic-mcp-cluster/*.log

# Filter for errors
grep -i error /var/log/prismatic-mcp-cluster/*.log
```

### Performance Debugging

```bash
# Enable debug logging
export PRISMATIC_MCP_CLUSTER_LOG_LEVEL=debug

# Profile memory usage
# Connect to running node and run:
# :observer.start().

# Check process counts
# :erlang.system_info(:process_count).

# Monitor message queues
# Process.list() |> Enum.map(&{&1, Process.info(&1, :message_queue_len)}) |> Enum.sort_by(&elem(&1, 1), :desc)
```

## Upgrade Procedures

### Rolling Upgrade (Zero Downtime)

```bash
# For 3-node cluster: upgrade one node at a time

# Node 1
sudo systemctl stop prismatic-mcp-cluster
# Download new version
sudo systemctl start prismatic-mcp-cluster
# Wait for node to join cluster

# Repeat for Node 2, then Node 3
```

### Blue-Green Deployment

```bash
# 1. Deploy new cluster (green)
# 2. Test new cluster
# 3. Switch load balancer to green cluster
# 4. Decommission old cluster (blue)
```

## Scaling Guidelines

### Horizontal Scaling

**3 Nodes (Minimum Production)**:
- High availability
- Handles node failures
- Load distribution

**5-7 Nodes (High Load)**:
- Better load distribution
- Improved fault tolerance
- Enhanced performance

**10+ Nodes (Enterprise)**:
- Maximum scalability
- Geographic distribution
- Complex load patterns

### Vertical Scaling

**CPU Scaling**:
- 1 core per 100 concurrent sessions
- Scheduler bindings for NUMA systems
- Async thread pool sizing

**Memory Scaling**:
- 100MB base + 10MB per concurrent session
- ETS table scaling
- Garbage collection tuning

### Performance Benchmarks

**Single Node**:
- 1,000 concurrent WebSocket sessions
- 10,000 HTTP requests/second
- Sub-10ms response times

**3-Node Cluster**:
- 3,000 concurrent sessions
- 25,000 HTTP requests/second
- Automatic failover < 5s

**10-Node Cluster**:
- 10,000+ concurrent sessions
- 100,000+ HTTP requests/second
- Geographic distribution support

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
