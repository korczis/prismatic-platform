# Hawkeye Supervision Tree Documentation

## Overview

The Hawkeye application implements a robust supervision tree with automatic restart capabilities for all enrichment services. The IPInfo enrichment server is now a first-class citizen of the application, ensuring high availability and fault tolerance.

## Supervision Structure

```
PrismaticHawkeye.Supervisor (strategy: :one_for_one)
├── PrismaticHawkeye.Repo (supervisor)
├── PrismaticHawkeye.Registry (supervisor)
└── PrismaticHawkeye.Enrichment.IPInfoServer (worker)
```

## Components

### 1. Process Registry

**Module**: `Registry`
**Name**: `PrismaticHawkeye.Registry`
**Purpose**: Named process registration for easy discovery

The Registry allows components to find running processes by name rather than PID, enabling robust service discovery.

### 2. IPInfo Enrichment Server

**Module**: `PrismaticHawkeye.Enrichment.IPInfoServer`
**Registration**: `:ipinfo_server`
**Restart Strategy**: `:permanent` (always restart on crash)

#### Features:
- **Automatic Restart**: Supervised with `:one_for_one` strategy
- **Health Monitoring**: Built-in health check endpoint
- **Request Tracking**: Metrics for requests, errors, and uptime
- **Graceful Shutdown**: Traps EXIT signals for clean termination
- **Cache Management**: ETS-based caching with 24-hour TTL

#### API:
```elixir
# Get company information
{:ok, company} = IPInfoServer.get_company("example.com")

# Get IP intelligence
{:ok, ip_data} = IPInfoServer.get_ip_info("8.8.8.8")

# Health check
:ok = IPInfoServer.health_check()

# Get statistics
stats = IPInfoServer.get_stats()
```

### 3. IPInfo Client

**Module**: `PrismaticHawkeye.Enrichment.IPInfoClient`
**Cache Table**: `:hawkeye_ipinfo_cache`
**Cache TTL**: 24 hours

The client handles the actual enrichment logic with built-in caching to minimize API calls.

## Supervision Behavior

### Startup Sequence
1. Application starts
2. Registry initializes
3. IPInfo server starts and registers
4. Cache table is initialized
5. Server is ready to handle requests

### Crash Recovery
When the IPInfo server crashes:
1. Supervisor detects the crash
2. New process is started immediately
3. Process registers with same name
4. Cache table is reinitialized
5. Service resumes with fresh state

### Monitoring

Use the included Mix task to monitor the supervision tree:

```bash
# Show supervision tree status
mix hawkeye.supervision

# Show detailed status with functionality test
mix hawkeye.supervision --verbose

# Test crash recovery
mix hawkeye.supervision --test-crash

# Start continuous monitoring
mix hawkeye.supervision --monitor
```

### Health Checks

The monitoring module provides comprehensive health checking:

```elixir
# Check all services
PrismaticHawkeye.Enrichment.Monitor.check_all()

# Get detailed status
PrismaticHawkeye.Enrichment.Monitor.get_status()

# Print formatted report
PrismaticHawkeye.Enrichment.Monitor.print_status()
```

## Configuration

### Environment Variables
- `IPINFO_TOKEN`: API token for production use (optional, uses mock data if not set)

### Supervision Strategy
- **Strategy**: `:one_for_one` - Only restart the crashed child
- **Max Restarts**: 3 (default)
- **Max Seconds**: 5 (default)

## Testing

The supervision tree is thoroughly tested:

```bash
# Run all tests
cd apps/prismatic_hawkeye && mix test

# Specific test file
mix test test/prismatic_hawkeye/enrichment/ipinfo_server_test.exs
```

Test coverage includes:
- ✅ Server startup with application
- ✅ Registry registration
- ✅ Crash recovery
- ✅ Graceful shutdown
- ✅ Request tracking
- ✅ Health checks
- ✅ Statistics reporting

## Production Readiness

The IPInfo enrichment server is production-ready with:
- **Fault Tolerance**: Automatic restart on failure
- **Observability**: Comprehensive metrics and health checks
- **Performance**: ETS caching for optimal response times
- **Scalability**: Ready for pooling if needed in future
- **Logging**: Detailed logging at all lifecycle stages

## Future Enhancements

While the current implementation is production-ready, potential future enhancements include:
- Connection pooling for high-volume scenarios
- Rate limiting with token bucket algorithm
- Circuit breaker for external API failures
- Distributed caching across nodes
- Metrics export to monitoring systems

## Verification

To verify the supervision tree is working correctly:

1. **Check Process is Running**:
```elixir
[{pid, _}] = Registry.lookup(PrismaticHawkeye.Registry, :ipinfo_server)
Process.alive?(pid) # Should return true
```

2. **Verify in Observer**:
```elixir
:observer.start()
# Navigate to Applications -> prismatic_hawkeye
# You should see IPInfoServer in the supervision tree
```

3. **Test Crash Recovery**:
```bash
mix hawkeye.supervision --test-crash
```

## Mission Complete

✅ IPInfo GenServer is wired into supervision tree
✅ Process starts automatically with application
✅ Automatic restart on crash verified
✅ Process registered and discoverable via Registry
✅ Health monitoring integrated
✅ Comprehensive logging implemented
✅ No orphan processes after restart

The enrichment service is now a robust, production-ready component of the Hawkeye application.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
