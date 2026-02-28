# Clustering Guide

Complete guide to setting up and managing Prismatic MCP Cluster for distributed AI coordination.

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│                 Prismatic MCP Cluster                       │
│                                                             │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐        │
│  │   Node 1    │  │   Node 2    │  │   Node 3    │        │
│  │             │  │             │  │             │        │
│  │  ┌───────┐  │  │  ┌───────┐  │  │  ┌───────┐  │        │
│  │  │ MCP   │  │  │  │ MCP   │  │  │  │ MCP   │  │        │
│  │  │Server │◄─┼──┼──┤Server │◄─┼──┼──┤Server │  │        │
│  │  └───────┘  │  │  └───────┘  │  │  └───────┘  │        │
│  │             │  │             │  │             │        │
│  │  ┌───────┐  │  │  ┌───────┐  │  │  ┌───────┐  │        │
│  │  │Horde  │  │  │  │Horde  │  │  │  │Horde  │  │        │
│  │  │DynSup │◄─┼──┼──┤DynSup │◄─┼──┼──┤DynSup │  │        │
│  │  └───────┘  │  │  └───────┘  │  │  └───────┘  │        │
│  │             │  │             │  │             │        │
│  │  ┌───────┐  │  │  ┌───────┐  │  │  ┌───────┐  │        │
│  │  │Horde  │  │  │  │Horde  │  │  │  │Horde  │  │        │
│  │  │Reg    │◄─┼──┼──┤Reg    │◄─┼──┼──┤Reg    │  │        │
│  │  └───────┘  │  │  └───────┘  │  │  └───────┘  │        │
│  └─────────────┘  └─────────────┘  └─────────────┘        │
│                                                             │
│  ┌─────────────────────────────────────────────────────────┐  │
│  │              libcluster Service Discovery               │  │
│  │  DNS • Kubernetes • EPMD • Gossip • Custom             │  │
│  └─────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────┘
```

## Core Technologies

### libcluster - Service Discovery
Automatic node discovery and cluster formation across various environments.

### Horde - Distributed Process Management
- **Horde.Registry**: Distributed process registry across cluster nodes
- **Horde.DynamicSupervisor**: Distributed process supervision with automatic placement

### :pg - Process Groups
Cluster-wide process grouping for efficient message broadcasting.

## Clustering Strategies

### 1. Local Development (EPMD)

**Configuration**:
```bash
export PRISMATIC_MCP_CLUSTER_STRATEGY=epmd
export PRISMATIC_MCP_CLUSTER_EPMD_HOSTS="node1@localhost,node2@localhost,node3@localhost"
```

**Usage**:
```bash
# Terminal 1 - Node 1
export PRISMATIC_MCP_CLUSTER_NODE_NAME="node1@localhost"
export PRISMATIC_MCP_CLUSTER_HTTP_PORT=3001
./bin/prismatic_mcp_cluster start

# Terminal 2 - Node 2
export PRISMATIC_MCP_CLUSTER_NODE_NAME="node2@localhost"
export PRISMATIC_MCP_CLUSTER_HTTP_PORT=3002
./bin/prismatic_mcp_cluster start

# Terminal 3 - Node 3
export PRISMATIC_MCP_CLUSTER_NODE_NAME="node3@localhost"
export PRISMATIC_MCP_CLUSTER_HTTP_PORT=3003
./bin/prismatic_mcp_cluster start
```

**Characteristics**:
- ✅ Simple local development setup
- ✅ No external dependencies
- ❌ Not suitable for production
- ❌ Single machine only

### 2. DNS-Based Discovery

**Configuration**:
```bash
export PRISMATIC_MCP_CLUSTER_STRATEGY=dns
export PRISMATIC_MCP_CLUSTER_DNS_QUERY="_prismatic-mcp._tcp.example.com"
export PRISMATIC_MCP_CLUSTER_DNS_INTERVAL=5000
```

**DNS Setup**:
```
; SRV Records for service discovery
_prismatic-mcp._tcp.example.com. 300 IN SRV 10 5 3000 mcp1.example.com.
_prismatic-mcp._tcp.example.com. 300 IN SRV 10 5 3000 mcp2.example.com.
_prismatic-mcp._tcp.example.com. 300 IN SRV 10 5 3000 mcp3.example.com.

; A Records for each node
mcp1.example.com. 300 IN A 10.0.1.10
mcp2.example.com. 300 IN A 10.0.1.11
mcp3.example.com. 300 IN A 10.0.1.12
```

**Characteristics**:
- ✅ Production-ready
- ✅ Automatic node discovery
- ✅ Works across networks
- ⚠️ Requires DNS infrastructure

### 3. Kubernetes Discovery

**Configuration**:
```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: prismatic-mcp-config
data:
  PRISMATIC_MCP_CLUSTER_STRATEGY: "kubernetes"
  PRISMATIC_MCP_CLUSTER_K8S_SELECTOR: "app=prismatic-mcp-cluster"
  PRISMATIC_MCP_CLUSTER_K8S_NAMESPACE: "production"
---
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: prismatic-mcp-cluster
spec:
  serviceName: prismatic-mcp-cluster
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
        envFrom:
        - configMapRef:
            name: prismatic-mcp-config
        env:
        - name: PRISMATIC_MCP_CLUSTER_NODE_NAME
          valueFrom:
            fieldRef:
              fieldPath: metadata.name
        - name: PRISMATIC_MCP_CLUSTER_HTTP_PORT
          value: "3000"
```

**Characteristics**:
- ✅ Cloud-native
- ✅ Automatic scaling
- ✅ Health monitoring
- ⚠️ Kubernetes complexity

### 4. Docker Swarm Discovery

**Configuration**:
```yaml
version: '3.8'
services:
  prismatic-mcp:
    image: prismatic-mcp-cluster:latest
    deploy:
      replicas: 3
      placement:
        max_replicas_per_node: 1
    environment:
      - PRISMATIC_MCP_CLUSTER_STRATEGY=docker
      - PRISMATIC_MCP_CLUSTER_DOCKER_SERVICE=prismatic-mcp
    networks:
      - mcp-cluster
    ports:
      - "3000-3002:3000"

networks:
  mcp-cluster:
    driver: overlay
    attachable: true
```

**Characteristics**:
- ✅ Docker-native
- ✅ Simple orchestration
- ✅ Overlay networking
- ⚠️ Limited compared to Kubernetes

## Cluster Operations

### Node Management

**Add Node to Cluster**:
```bash
# Configure new node
export PRISMATIC_MCP_CLUSTER_STRATEGY=dns
export PRISMATIC_MCP_CLUSTER_DNS_QUERY="_prismatic-mcp._tcp.example.com"
export PRISMATIC_MCP_CLUSTER_NODE_NAME="mcp4@mcp4.example.com"

# Start node - it will automatically join cluster
./bin/prismatic_mcp_cluster start
```

**Remove Node from Cluster**:
```bash
# Graceful shutdown
./bin/prismatic_mcp_cluster stop

# Force removal (if node is unresponsive)
# On any remaining node:
curl -X DELETE http://mcp1.example.com:3000/api/v1/cluster/nodes/mcp4@mcp4.example.com
```

**Check Cluster Status**:
```bash
# Via API
curl http://localhost:3000/api/v1/cluster/topology

# Via remote shell
./bin/prismatic_mcp_cluster remote

# In shell:
PrismaticMcpCluster.Cluster.topology()
```

### Session Management

**List Active Sessions**:
```bash
curl http://localhost:3000/api/v1/sessions
```

**Session Failover**:
When a node fails, sessions are automatically migrated to healthy nodes.

```elixir
# Sessions are distributed using Horde
# Automatic failover happens within 5-10 seconds
# No manual intervention required
```

### Load Balancing

**Round-Robin Strategy**:
```bash
# Default load balancing across healthy nodes
curl -X POST http://localhost:3000/api/v1/mcp \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"tools/list","id":1}'
```

**Capability-Based Routing**:
```bash
# Route to nodes with specific capabilities
curl -X POST http://localhost:3000/api/v1/mcp \
  -H "X-Required-Capability: text-generation" \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"tools/call","params":{"name":"generate_text"},"id":1}'
```

## Monitoring and Observability

### Cluster Health Monitoring

**Health Check Script**:
```bash
#!/bin/bash
# cluster-health.sh - Monitor entire cluster health

NODES=("mcp1.example.com:3000" "mcp2.example.com:3000" "mcp3.example.com:3000")

echo "Cluster Health Report - $(date)"
echo "================================="

for node in "${NODES[@]}"; do
    echo -n "Node $node: "

    response=$(curl -s -w "%{http_code}" "http://$node/health")
    http_code="${response: -3}"

    if [ "$http_code" = "200" ]; then
        echo "✅ Healthy"
    else
        echo "❌ Unhealthy (HTTP $http_code)"
    fi
done

echo ""
echo "Cluster Topology:"
curl -s "http://${NODES[0]}/api/v1/cluster/topology" | jq '.cluster'
```

**Prometheus Metrics**:
```yaml
# prometheus.yml
global:
  scrape_interval: 15s

scrape_configs:
  - job_name: 'prismatic-mcp-cluster'
    static_configs:
      - targets:
        - 'mcp1.example.com:3000'
        - 'mcp2.example.com:3000'
        - 'mcp3.example.com:3000'
    metrics_path: /metrics
    scrape_interval: 15s

  - job_name: 'prismatic-mcp-cluster-detailed'
    static_configs:
      - targets:
        - 'mcp1.example.com:3000'
        - 'mcp2.example.com:3000'
        - 'mcp3.example.com:3000'
    metrics_path: /api/v1/cluster/stats
    scrape_interval: 60s
```

### Log Aggregation

**Centralized Logging with Filebeat**:
```yaml
# filebeat.yml
filebeat.inputs:
- type: log
  enabled: true
  paths:
    - /var/log/prismatic-mcp-cluster/*.log
  fields:
    service: prismatic-mcp-cluster
    environment: production
  multiline.pattern: '^\d{4}-\d{2}-\d{2}'
  multiline.negate: true
  multiline.match: after

output.elasticsearch:
  hosts: ["elasticsearch:9200"]
  index: "prismatic-mcp-cluster-%{+yyyy.MM.dd}"
```

## Performance Optimization

### Memory Distribution

**Configure Horde for Large Clusters**:
```elixir
# config/config.exs
config :horde,
  registry: [
    name: PrismaticMcpCluster.Registry,
    keys: :unique,
    members: :auto,
    # Reduce sync frequency for large clusters
    sync_interval: 10_000,
    # Increase delta compression
    delta_crdt_options: [ship_interval: 5_000]
  ]
```

**Memory Scaling Guidelines**:
- 3 nodes: 512MB per node
- 10 nodes: 1GB per node
- 50+ nodes: 2GB+ per node

### Network Optimization

**Erlang Distribution Tuning**:
```bash
# Increase buffer sizes for high-throughput clusters
export ERL_EPMD_PORT=4369
export ERL_DIST_PORT_RANGE_MIN=9100
export ERL_DIST_PORT_RANGE_MAX=9200

# Optimize for low latency
export ERL_FLAGS="+K true +A 64 +P 1048576"
```

### Process Distribution

**Optimize Horde Placement**:
```elixir
# Use uniform distribution for balanced load
config :horde,
  supervisor: [
    distribution_strategy: Horde.UniformQuorumDistribution,
    # Increase members tracking for better distribution
    members: :auto,
    sync_interval: 5_000
  ]
```

## Security Considerations

### Network Security

**Inter-Node Communication**:
```bash
# Use secure cookies
export PRISMATIC_MCP_CLUSTER_COOKIE="$(openssl rand -hex 32)"

# Restrict node communication to private networks
export ERL_INET_DIST_INTERFACE="10.0.1.10"  # Bind to specific interface
```

**TLS Encryption**:
```bash
# Enable TLS for Erlang distribution
export ERL_DIST_TLS=true
export ERL_DIST_TLS_CERTFILE="/etc/ssl/certs/mcp-cluster.crt"
export ERL_DIST_TLS_KEYFILE="/etc/ssl/private/mcp-cluster.key"
```

### Access Control

**API Authentication**:
```bash
# Require API tokens for cluster operations
export PRISMATIC_MCP_CLUSTER_API_TOKEN="your-secure-cluster-token"

# Separate tokens for different access levels
export PRISMATIC_MCP_CLUSTER_ADMIN_TOKEN="***REMOVED***"
export PRISMATIC_MCP_CLUSTER_CLIENT_TOKEN="client-token"
```

## Troubleshooting

### Common Clustering Issues

**1. Split Brain Detection**:
```bash
# Check if cluster is partitioned
curl http://mcp1.example.com:3000/api/v1/cluster/topology
curl http://mcp2.example.com:3000/api/v1/cluster/topology

# Compare node lists - should be identical
```

**2. Node Communication Issues**:
```bash
# Test connectivity
telnet mcp2.example.com 4369  # EPMD port
telnet mcp2.example.com 9100  # Distribution port

# Check firewall rules
iptables -L | grep 4369
iptables -L | grep 9100:9200
```

**3. Horde Synchronization Problems**:
```bash
# Check Horde status
curl http://localhost:3000/api/v1/cluster/stats | jq '.horde'

# Restart Horde if needed (via remote shell)
./bin/prismatic_mcp_cluster remote
Supervisor.restart_child(PrismaticMcpCluster.Supervisor, Horde.Registry)
```

### Performance Debugging

**High Memory Usage**:
```bash
# Check process counts per node
./bin/prismatic_mcp_cluster remote
:erlang.system_info(:process_count)

# Check large processes
Process.list() |> Enum.map(&{&1, :erlang.process_info(&1, :memory)}) |> Enum.sort_by(&elem(&1, 1), :desc) |> Enum.take(10)
```

**Network Latency Issues**:
```bash
# Measure inter-node latency
./bin/prismatic_mcp_cluster remote
:rpc.call(:'node2@mcp2.example.com', :erlang, :timestamp, [])

# Check distribution statistics
:net_kernel.get_net_ticktime()
```

## Best Practices

### Cluster Sizing

**Small Teams (2-5 developers)**:
- 3 nodes minimum
- 1GB RAM per node
- Same datacenter/region

**Medium Teams (5-20 developers)**:
- 5-7 nodes
- 2GB RAM per node
- Multiple availability zones

**Large Teams (20+ developers)**:
- 10+ nodes
- 4GB+ RAM per node
- Geographic distribution

### Deployment Patterns

**Blue-Green Deployment**:
1. Deploy new cluster (green)
2. Test with subset of traffic
3. Switch load balancer
4. Decommission old cluster

**Rolling Updates**:
1. Update one node at a time
2. Wait for cluster stabilization
3. Verify health before next node
4. Complete cluster upgrade

### Backup Strategy

**Cluster State Backup**:
```bash
# Backup cluster configuration
kubectl get configmap prismatic-mcp-config -o yaml > backup/cluster-config.yaml

# Backup persistent volumes (if any)
kubectl get pv prismatic-mcp-data -o yaml > backup/persistent-volumes.yaml
```

### Monitoring Alerts

**Critical Alerts**:
- Cluster size < minimum required
- Node down for > 5 minutes
- High memory usage (> 80%)
- High message queue lengths

**Warning Alerts**:
- Uneven load distribution
- Network latency > 100ms
- GC pressure high
- Session count approaching limits

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
