+++
title = "Blue-Green Deployment"
weight = 53
[extra]
category = "architecture"
description = "Zero-downtime deployment strategy using two identical production environments"
related_terms = ["continuous-deployment", "canary-release", "feature-flag", "fly-io", "load-balancing"]
+++

## Definition and Overview

Blue-green deployment is a release strategy that maintains two identical production environments: "blue" (current live) and "green" (new version). Traffic is switched from blue to green atomically once the new version is validated, achieving zero-downtime deployments. If the green environment exhibits problems, traffic is instantly switched back to blue, providing an immediate rollback capability without redeployment.

The technique was popularized by Martin Fowler and Jez Humble in the context of continuous delivery, though its conceptual roots trace back to mainframe-era system cutover procedures. The key insight is that by maintaining two complete, independent environments, the deployment risk is decoupled from the deployment action itself. Validation happens before traffic switches, and rollback is a configuration change rather than a redeployment.

Blue-green deployment addresses the fundamental tension in software releases: the desire to ship quickly versus the need to ship safely. By separating the "deploy" action (installing new code) from the "release" action (routing user traffic), teams can deploy new versions at any time, validate them thoroughly, and release them to users only when confidence is established. This separation of concerns is a cornerstone of modern deployment practice.

## Technical Deep Dive

### Environment Architecture

A blue-green deployment requires two complete, identical production environments:

```
                     Load Balancer / Edge Router
                            |
              +-------------+-------------+
              |                           |
        Blue Environment            Green Environment
        (Current Live)              (New Version)
              |                           |
        +-----+-----+              +-----+-----+
        | App Server |              | App Server |
        | App Server |              | App Server |
        | Database   |              | Database   |
        +-----+-----+              +-----+-----+
```

### Deployment Phases

| Phase | Action | State |
|-------|--------|-------|
| 1. Idle | Both environments running, blue serves traffic | Blue: LIVE, Green: STANDBY |
| 2. Deploy | New version deployed to green environment | Blue: LIVE, Green: DEPLOYING |
| 3. Validate | Health checks, smoke tests, integration tests on green | Blue: LIVE, Green: VALIDATING |
| 4. Switch | Load balancer routes all traffic to green | Blue: STANDBY, Green: LIVE |
| 5. Monitor | Observe green under production traffic | Blue: STANDBY (rollback ready), Green: LIVE |
| 6. Retire | Blue updated or held for next deployment cycle | Blue: STANDBY, Green: LIVE |

### Database Considerations

The most challenging aspect of blue-green deployment is database management, as both environments typically share a database:

| Strategy | Description | Trade-off |
|----------|-------------|-----------|
| Shared Database | Both environments use the same database | Schema migrations must be backward-compatible |
| Separate Databases | Each environment has its own database | Requires data synchronization during switchover |
| Feature Flags | Database schema changes gated by flags | More complex application logic |
| Expand-Contract | Add new schema, migrate data, remove old schema | Requires multiple deployment cycles |

For shared databases, the expand-contract pattern is recommended:

1. **Expand**: Add new columns/tables without removing old ones
2. **Migrate**: Application code writes to both old and new schema
3. **Contract**: Remove old columns/tables after full cutover

### Traffic Switching Mechanisms

| Mechanism | Granularity | Switchover Time | Rollback Time |
|-----------|------------|-----------------|---------------|
| DNS Switch | Domain level | Minutes (TTL dependent) | Minutes |
| Load Balancer | Request level | Seconds | Seconds |
| Edge Router | Request level | Milliseconds | Milliseconds |
| Service Mesh | Request level | Milliseconds | Milliseconds |

### Comparison with Other Strategies

| Feature | Blue-Green | Canary | Rolling Update | Feature Flags |
|---------|-----------|--------|---------------|---------------|
| Rollback speed | Instant | Fast | Slow | Instant |
| Resource cost | 2x infrastructure | 1x + canary | 1x | 1x |
| Blast radius | All or nothing | Small percentage | Gradual | Per-feature |
| Database handling | Complex | Complex | Simple | N/A |
| Validation window | Pre-switch | During rollout | During rollout | Continuous |

## Architecture and Implementation

### Load Balancer Configuration

A typical NGINX configuration for blue-green switching:

```nginx
upstream blue {
    server blue-app-1:4000;
    server blue-app-2:4000;
}

upstream green {
    server green-app-1:4000;
    server green-app-2:4000;
}

# Switch between environments by changing this include
# include /etc/nginx/active-blue.conf;
include /etc/nginx/active-green.conf;
```

### Health Check Protocol

Before switching traffic, the green environment must pass comprehensive health checks:

```elixir
defmodule DeploymentHealthCheck do
  @checks [
    :http_endpoint,
    :database_connectivity,
    :cache_connectivity,
    :external_api_connectivity,
    :application_boot_complete,
    :metrics_reporting
  ]

  @spec validate_environment(String.t()) :: :pass | {:fail, [atom()]}
  def validate_environment(env_url) do
    results = Enum.map(@checks, fn check ->
      {check, run_check(check, env_url)}
    end)

    failures = Enum.filter(results, fn {_, result} -> result != :ok end)

    case failures do
      [] -> :pass
      failed -> {:fail, Enum.map(failed, &elem(&1, 0))}
    end
  end
end
```

### Automated Switchover Script

```bash
#!/bin/bash
# blue-green-switch.sh

CURRENT=$(curl -s http://lb/active-environment)
TARGET=$(if [ "$CURRENT" = "blue" ]; then echo "green"; else echo "blue"; fi)

echo "Switching from $CURRENT to $TARGET"

# Phase 1: Validate target environment
if ! curl -sf "http://${TARGET}-app:4000/health" > /dev/null; then
  echo "ERROR: Target environment $TARGET is not healthy"
  exit 1
fi

# Phase 2: Switch traffic
curl -X POST "http://lb/api/switch" -d "target=$TARGET"

# Phase 3: Verify switchover
sleep 5
NEW_ACTIVE=$(curl -s http://lb/active-environment)
if [ "$NEW_ACTIVE" = "$TARGET" ]; then
  echo "Successfully switched to $TARGET"
else
  echo "ERROR: Switch verification failed"
  exit 1
fi
```

## Usage in Prismatic Platform

The Prismatic Platform leverages Fly.io's deployment infrastructure for blue-green style releases. Fly.io provides built-in support for zero-downtime deployments through its machine management system.

### Fly.io Deployment Model

```toml
# fly.toml
[deploy]
  strategy = "bluegreen"
  wait_timeout = "5m"

[checks]
  [checks.health]
    type = "http"
    port = 4000
    path = "/health"
    interval = "10s"
    timeout = "2s"
    grace_period = "30s"
```

### Deployment Pipeline

The platform's GitLab CI/CD pipeline implements blue-green deployment:

```
Commit -> CI Pipeline -> Build Docker Image -> Deploy to Staging -> Validate
                                                                      |
                                                               Pass? --+-- Yes -> Deploy to Prod (Green)
                                                                       |          -> Health Check
                                                                       |          -> Switch Traffic
                                                                       |          -> Monitor
                                                                       +-- No  -> Block + Alert
```

### BEAM-Specific Considerations

The BEAM VM provides additional deployment capabilities that complement blue-green deployment:

| BEAM Feature | Benefit |
|-------------|---------|
| Hot Code Reload | Enables in-place code updates for minor changes without environment switching |
| Graceful Drain | Connected WebSocket/LiveView clients are gracefully migrated |
| Distribution | Nodes can join and leave clusters without downtime |
| Application Restart | Individual OTP applications can restart without affecting others |

```elixir
# BEAM-aware health check for blue-green validation
defmodule PrismaticWeb.HealthController do
  use PrismaticWeb, :controller

  def index(conn, _params) do
    checks = %{
      database: check_repo(),
      applications: check_applications(),
      memory: check_memory(),
      schedulers: check_schedulers(),
      connected_nodes: Node.list() |> length()
    }

    status = if Enum.all?(Map.values(checks), &healthy?/1), do: 200, else: 503
    json(conn, %{status: status_text(status), checks: checks})
  end

  defp check_repo do
    case Ecto.Adapters.SQL.query(Prismatic.Repo, "SELECT 1") do
      {:ok, _} -> :healthy
      _ -> :unhealthy
    end
  end

  defp check_applications do
    required = [:prismatic, :prismatic_web, :prismatic_storage_core]
    running = Application.started_applications() |> Enum.map(&elem(&1, 0))
    if Enum.all?(required, &(&1 in running)), do: :healthy, else: :unhealthy
  end
end
```

## Best Practices

1. **Automate everything** -- Manual switchovers introduce human error. Script the entire deploy-validate-switch cycle.

2. **Make migrations backward-compatible** -- Since both environments share a database, schema changes must work with both the old and new application versions.

3. **Monitor after switching** -- The green environment may pass health checks but fail under real traffic patterns. Monitor error rates, latency, and resource usage for at least 15 minutes after switching.

4. **Keep environments truly identical** -- Infrastructure drift between blue and green causes "works in staging, fails in production" scenarios. Use infrastructure-as-code to enforce parity.

5. **Practice rollbacks** -- Regularly test the rollback procedure. A rollback you have never practiced is a rollback that will fail when you need it.

6. **Set a retirement policy** -- Define how long the standby environment is kept before being updated for the next deployment cycle.

## Common Pitfalls

- **Database migration conflicts**: Running destructive migrations (DROP COLUMN) before both environments have been updated. Always use expand-contract.

- **Session stickiness**: Users with active sessions on blue lose their sessions when switched to green. Use external session stores (Redis) shared between environments.

- **DNS TTL delays**: If switching via DNS, cached DNS records delay the switchover for up to the TTL duration. Use edge routers or load balancers for instant switching.

- **Cost**: Maintaining two full production environments doubles infrastructure costs. Optimize by scaling down the standby environment when not actively deploying.

- **Forgotten standby**: The standby environment can fall behind on OS patches, certificate renewals, and dependency updates. Include it in your maintenance schedule.

## Related Concepts

- [Continuous Deployment](@/glossary/continuous-deployment.md) -- Automated pipeline triggering blue-green deployments
- [Canary Release](@/glossary/canary-release.md) -- Gradual traffic migration alternative to atomic switching
- [Feature Flag](@/glossary/feature-flag.md) -- Runtime control complementing deployment strategies
- [Load Balancing](@/glossary/load-balancing.md) -- Traffic routing enabling environment switching
- [Disaster Recovery](@/glossary/disaster-recovery.md) -- Broader resilience strategy that blue-green supports

## Further Reading

- [Fly.io Deployment Documentation](https://fly.io/docs/reference/deploy/) -- Platform deployment reference
- [Architecture](@/architecture/_index.md) -- Deployment architecture
- [Technologies](@/technologies/_index.md) -- Fly.io deployment infrastructure
- [Apps](@/apps/_index.md) -- Applications deployed via blue-green strategy

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)