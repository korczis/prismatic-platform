# Prometheus & Grafana Monitoring Setup

This guide will help you set up Prometheus and Grafana to monitor your Prismatic Platform.

## Quick Start with Docker Compose

### 1. Start Monitoring Stack

```bash
# Start Prometheus and Grafana
docker-compose -f docker-compose.monitoring.yml up -d

# Check status
docker-compose -f docker-compose.monitoring.yml ps
```

### 2. Start Prismatic Platform

```bash
# In another terminal, start the Phoenix server
mix phx.server

# Or with IEx
iex -S mix phx.server
```

### 3. Access Dashboards

- **Prometheus**: http://localhost:9090
  - Default credentials: No authentication required
  - Metrics endpoint: http://localhost:4000/metrics

- **Grafana**: http://localhost:3001
  - Default credentials: admin / admin
  - You'll be prompted to change the password on first login

## Manual Setup (Without Docker)

### Install Prometheus

**macOS (Homebrew)**:
```bash
brew install prometheus
prometheus --config.file=prometheus.yml
```

**Linux**:
```bash
# Download from https://prometheus.io/download/
tar xvfz prometheus-*.tar.gz
cd prometheus-*
./prometheus --config.file=prometheus.yml
```

**Windows**:
```powershell
# Download from https://prometheus.io/download/
# Extract and run
.\prometheus.exe --config.file=prometheus.yml
```

### Install Grafana

**macOS (Homebrew)**:
```bash
brew install grafana
brew services start grafana
```

**Linux**:
```bash
# Ubuntu/Debian
sudo apt-get install -y grafana
sudo systemctl start grafana-server

# RedHat/CentOS
sudo yum install grafana
sudo systemctl start grafana
```

**Windows**:
```powershell
# Download from https://grafana.com/grafana/download
# Run the installer
```

## Grafana Configuration

### 1. Add Prometheus Data Source

1. Navigate to **Grafana** → **Configuration** → **Data Sources**
2. Click **"Add data source"**
3. Select **"Prometheus"**
4. Configure:
   - **Name**: Prismatic Storage
   - **URL**: http://localhost:9090 (or http://prometheus:9090 if using Docker)
   - **Access**: Server (default)
5. Click **"Save & Test"**

### 2. Import Dashboard (Coming in Phase 6)

Pre-built Grafana dashboards will be available in Phase 6. For now, you can create custom dashboards.

## Exploring Metrics

### Available Metrics

Visit http://localhost:9090/targets to see scrape targets.
Visit http://localhost:4000/metrics to see raw metrics.

**VM Metrics**:
```
prismatic_storage_vm_memory_total
prismatic_storage_vm_memory_processes
prismatic_storage_vm_process_count
prismatic_storage_vm_uptime
```

**Adapter Metrics** (with labels):
```
prismatic_storage_adapters_adapter_healthy{adapter="ets_cache"}
prismatic_storage_adapters_adapter_response_time{adapter="postgres_db"}
prismatic_storage_adapters_adapter_operations{adapter="meilisearch"}
```

**Operations Metrics**:
```
prismatic_storage_operations_operations_total
prismatic_storage_operations_operations_success
prismatic_storage_operations_operations_failed
```

### Example Prometheus Queries

**Memory Usage**:
```promql
prismatic_storage_vm_memory_total
```

**Process Count**:
```promql
prismatic_storage_vm_process_count
```

**Adapter Health** (1=healthy, 0=unhealthy):
```promql
prismatic_storage_adapters_adapter_healthy
```

**Operation Rate** (operations per second):
```promql
rate(prismatic_storage_operations_operations_total[5m])
```

**Adapter Response Time**:
```promql
prismatic_storage_adapters_adapter_response_time{adapter="ets_cache"}
```

**95th Percentile Latency**:
```promql
prismatic_storage_adapters_adapter_p95_latency
```

## Creating Custom Grafana Dashboards

### Example Dashboard Panel

1. Click **"Create"** → **"Dashboard"** → **"Add new panel"**
2. Enter a query:
   ```promql
   prismatic_storage_vm_memory_total
   ```
3. Configure visualization (Graph, Gauge, Stat, etc.)
4. Set panel title: "VM Memory Usage"
5. Click **"Apply"**

### Example Multi-Adapter Panel

```promql
prismatic_storage_adapters_adapter_healthy
```

This will show health status for all adapters with labels.

## Alerting (Phase 6)

Alert rules will be added in Phase 6. Example structure:

```yaml
# alerts.yml
groups:
  - name: prismatic_storage_alerts
    rules:
      - alert: HighMemoryUsage
        expr: prismatic_storage_vm_memory_total > 1e9
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "High memory usage detected"
          description: "Memory usage is above 1GB for 5 minutes"

      - alert: AdapterUnhealthy
        expr: prismatic_storage_adapters_adapter_healthy == 0
        for: 2m
        labels:
          severity: critical
        annotations:
          summary: "Adapter {{ $labels.adapter }} is unhealthy"
          description: "Adapter has been unhealthy for 2 minutes"
```

## Troubleshooting

### Prometheus Cannot Reach Metrics Endpoint

**Problem**: Prometheus shows target as "DOWN"

**Solution**:
1. Check if Phoenix server is running: `curl http://localhost:4000/metrics`
2. If using Docker, ensure Prometheus can reach host:
   ```yaml
   # In docker-compose.monitoring.yml
   extra_hosts:
     - "host.docker.internal:host-gateway"
   # Update prometheus.yml target to: host.docker.internal:4000
   ```

### Grafana Cannot Connect to Prometheus

**Problem**: Data source test fails

**Solution**:
1. If using Docker Compose, use `http://prometheus:9090` as URL
2. If running locally, use `http://localhost:9090`
3. Check Prometheus is running: `curl http://localhost:9090/-/healthy`

### No Metrics Showing Up

**Problem**: Queries return no data

**Solution**:
1. Check metrics endpoint: `curl http://localhost:4000/metrics`
2. Wait 15 seconds for first scrape
3. Check Prometheus targets: http://localhost:9090/targets
4. Verify metric name is correct (case-sensitive)

## Stopping the Monitoring Stack

```bash
# Stop containers (keeps data)
docker-compose -f docker-compose.monitoring.yml stop

# Stop and remove containers (keeps data in volumes)
docker-compose -f docker-compose.monitoring.yml down

# Stop and remove everything including data
docker-compose -f docker-compose.monitoring.yml down -v
```

## Next Steps

1. **Phase 6**: Pre-built Grafana dashboards
2. **Phase 6**: Alert rules and thresholds
3. **Phase 6**: Multi-instance monitoring
4. **Phase 6**: Long-term metric retention strategies

## Resources

- **Prometheus Documentation**: https://prometheus.io/docs/
- **Grafana Documentation**: https://grafana.com/docs/
- **PromQL Tutorial**: https://prometheus.io/docs/prometheus/latest/querying/basics/
- **Grafana Dashboard Gallery**: https://grafana.com/grafana/dashboards/

---

**Phase 5 Complete**: Basic monitoring infrastructure is now operational.
**Next**: Phase 6 will add pre-built dashboards and alert rules.
