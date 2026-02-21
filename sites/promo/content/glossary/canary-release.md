+++
title = "Canary Release"
weight = 54
[extra]
category = "architecture"
description = "Gradual rollout strategy routing a small percentage of traffic to a new version first"
related_terms = ["blue-green-deployment", "feature-flag", "continuous-deployment", "load-balancing", "observability"]
+++

## Definition and Overview

A canary release is a deployment strategy where a new software version is gradually rolled out to a small percentage of users before being deployed to the entire infrastructure. Named after the canary-in-a-coal-mine practice, it allows teams to detect problems by monitoring error rates, latency, and user behavior on the canary population. If metrics remain healthy, traffic is progressively shifted to the new version; if issues appear, the canary is terminated with minimal user impact.

The term derives from the historical practice of coal miners carrying caged canaries into mine shafts. Canaries are more sensitive to toxic gases than humans, so a distressed canary served as an early warning system for dangerous conditions. In software deployment, the canary population serves the same purpose: a small group of users or requests that encounter the new version first, providing early warning of defects before the broader population is affected.

Canary releases represent a middle ground between the all-or-nothing approach of [blue-green deployment](@/glossary/blue-green-deployment.md) and the full commitment of a direct deployment. By exposing only a fraction of traffic to the new version, the blast radius of any defect is mathematically bounded. A canary serving 5% of traffic means that even a catastrophic bug affects at most 5% of users, and rollback is immediate.

## Technical Deep Dive

### Traffic Distribution Models

Canary releases support several traffic distribution strategies:

| Strategy | Description | Use Case |
|----------|-------------|----------|
| Percentage-Based | Fixed percentage of requests routed to canary | General-purpose, simplest to implement |
| User-Based | Specific user cohorts routed to canary | Beta testing, dogfooding |
| Geographic | Requests from specific regions routed to canary | Regional compliance, latency testing |
| Header-Based | Requests with specific headers routed to canary | Internal testing, QA validation |
| Cookie-Based | Users with canary cookies consistently routed | Session consistency requirements |
| Random | Random selection per request | Statistically representative sampling |

### Progressive Rollout Phases

A typical canary release follows a multi-phase progression:

```
Phase 1: 1% traffic  -> Monitor 15 min -> Pass? -> Phase 2
Phase 2: 5% traffic  -> Monitor 30 min -> Pass? -> Phase 3
Phase 3: 25% traffic -> Monitor 1 hour -> Pass? -> Phase 4
Phase 4: 50% traffic -> Monitor 2 hours -> Pass? -> Phase 5
Phase 5: 100% traffic -> Promotion complete
```

At each phase, automated monitoring evaluates key metrics against baseline thresholds. Any degradation triggers automatic rollback to the previous phase or complete termination of the canary.

### Key Metrics for Canary Evaluation

| Metric Category | Specific Metrics | Threshold Example |
|-----------------|-----------------|-------------------|
| Error Rate | HTTP 5xx, exception count, panic rate | < 0.1% above baseline |
| Latency | P50, P95, P99 response times | < 10% above baseline |
| Throughput | Requests per second, successful completions | > 95% of baseline |
| Resource Usage | CPU, memory, connection count | < 120% of baseline |
| Business Metrics | Conversion rate, session duration, bounce rate | < 5% below baseline |
| Custom | Domain-specific health indicators | Configurable per domain |

### Statistical Significance

Canary evaluation requires statistical rigor to avoid false positives and false negatives:

```elixir
defmodule CanaryAnalysis do
  @moduledoc """
  Statistical analysis for canary release health assessment.
  Uses chi-squared test for error rate comparison.
  """

  @spec compare_error_rates(map(), map()) :: {:pass | :fail, float()}
  def compare_error_rates(baseline, canary) do
    baseline_rate = baseline.errors / max(baseline.total, 1)
    canary_rate = canary.errors / max(canary.total, 1)

    # Chi-squared test for proportions
    z_score = (canary_rate - baseline_rate) /
      :math.sqrt(baseline_rate * (1 - baseline_rate) / canary.total)

    p_value = 1 - :math.erf(abs(z_score) / :math.sqrt(2))

    if p_value > 0.05 or canary_rate <= baseline_rate do
      {:pass, p_value}
    else
      {:fail, p_value}
    end
  end
end
```

### Comparison with Other Deployment Strategies

| Feature | Canary | Blue-Green | Rolling Update | Feature Flags |
|---------|--------|-----------|---------------|---------------|
| Blast radius | Controlled (1-100%) | All or nothing | Gradual | Per-feature |
| Infrastructure cost | 1x + canary instances | 2x | 1x | 1x |
| Rollback speed | Fast (kill canary) | Instant (switch) | Slow (reverse roll) | Instant (toggle) |
| Traffic control | Percentage-based | Binary switch | Instance-based | Code-level |
| Monitoring required | High (comparative analysis) | Moderate | Moderate | Low |
| Statistical confidence | Yes (A/B comparison) | No (sequential) | No (sequential) | Yes (A/B possible) |

## Architecture and Implementation

### Load Balancer Configuration for Canary

```elixir
# Weighted routing for canary traffic distribution
defmodule PrismaticWeb.CanaryRouter do
  @moduledoc """
  Routes incoming requests between stable and canary instances
  based on configurable traffic weight.
  """

  @canary_weight 0.05  # 5% of traffic to canary

  def route(conn) do
    if :rand.uniform() < @canary_weight do
      route_to_canary(conn)
    else
      route_to_stable(conn)
    end
  end

  defp route_to_canary(conn) do
    conn
    |> Plug.Conn.put_resp_header("x-served-by", "canary")
    |> Plug.Conn.put_resp_header("x-canary-version", canary_version())
  end

  defp route_to_stable(conn) do
    conn
    |> Plug.Conn.put_resp_header("x-served-by", "stable")
  end
end
```

### Automated Canary Analysis Engine

```elixir
defmodule PrismaticDeploy.CanaryAnalyzer do
  @moduledoc """
  Continuously monitors canary health and makes promotion/rollback decisions.
  """

  use GenServer

  @check_interval :timer.seconds(30)
  @promotion_phases [0.01, 0.05, 0.25, 0.50, 1.0]

  defstruct [:current_phase, :start_time, :metrics_baseline, :canary_metrics]

  @impl true
  def handle_info(:analyze, state) do
    canary_health = collect_canary_metrics()
    baseline_health = collect_baseline_metrics()

    case evaluate_health(canary_health, baseline_health) do
      :healthy ->
        if ready_for_promotion?(state) do
          promote_to_next_phase(state)
        else
          schedule_next_check()
          {:noreply, state}
        end

      :degraded ->
        Logger.warning("Canary degradation detected, holding at phase #{state.current_phase}")
        schedule_next_check()
        {:noreply, state}

      :unhealthy ->
        Logger.error("Canary failure detected, initiating rollback")
        rollback_canary()
        {:noreply, %{state | current_phase: 0}}
    end
  end

  defp evaluate_health(canary, baseline) do
    cond do
      canary.error_rate > baseline.error_rate * 1.1 -> :unhealthy
      canary.p99_latency > baseline.p99_latency * 1.2 -> :degraded
      canary.throughput < baseline.throughput * 0.9 -> :degraded
      true -> :healthy
    end
  end
end
```

### Fly.io Canary Configuration

```toml
# fly.toml canary configuration
[deploy]
  strategy = "canary"
  canary_steps = [5, 25, 50, 100]
  canary_interval = "5m"

[checks]
  [checks.canary_health]
    type = "http"
    port = 4000
    path = "/health"
    interval = "5s"
    timeout = "2s"
```

## Usage in Prismatic Platform

The Prismatic Platform supports canary releases through Fly.io's traffic weighting and the platform's comprehensive observability stack.

### Quality Floor Guardian Integration

The Quality Floor Guardian's threshold monitoring automatically detects degradation in canary instances:

```elixir
defmodule PrismaticSafety.CanaryGuardian do
  @moduledoc """
  Extends Quality Floor Guardian with canary-specific health monitoring.
  Compares canary instance quality scores against the stable baseline.
  """

  @quality_degradation_threshold 0.95

  def evaluate_canary(canary_scores, baseline_scores) do
    canary_avg = Enum.sum(canary_scores) / max(length(canary_scores), 1)
    baseline_avg = Enum.sum(baseline_scores) / max(length(baseline_scores), 1)

    ratio = canary_avg / max(baseline_avg, 1)

    cond do
      ratio >= 1.0 -> {:promote, "Canary quality equals or exceeds baseline"}
      ratio >= @quality_degradation_threshold -> {:hold, "Canary quality slightly below baseline"}
      true -> {:rollback, "Canary quality degradation: #{Float.round(ratio * 100, 1)}%"}
    end
  end
end
```

### Telemetry-Driven Canary Decisions

The platform's telemetry infrastructure provides the metrics needed for canary evaluation:

| Metric Source | What It Measures | Canary Relevance |
|--------------|-----------------|------------------|
| Phoenix Telemetry | Request latency, status codes | Primary health indicators |
| Ecto Telemetry | Query performance, pool utilization | Database impact detection |
| BEAM Telemetry | Scheduler utilization, memory | Resource consumption comparison |
| Custom Events | Business metrics, quality scores | Domain-specific health |

### LiveView Canary Considerations

Phoenix LiveView adds complexity to canary releases because WebSocket connections are long-lived:

```elixir
defmodule PrismaticWeb.CanaryLiveViewPlug do
  @moduledoc """
  Ensures LiveView WebSocket connections route to the same
  version (stable or canary) for the duration of the session.
  """

  def init(opts), do: opts

  def call(conn, _opts) do
    case get_session(conn, :canary_assignment) do
      nil ->
        assignment = if :rand.uniform() < canary_weight(), do: :canary, else: :stable
        put_session(conn, :canary_assignment, assignment)
      _existing ->
        conn
    end
  end
end
```

## Best Practices

1. **Start small** -- Begin with 1% of traffic, not 10%. Smaller initial populations provide early warning with minimal user impact.

2. **Monitor comparatively** -- Always compare canary metrics against baseline metrics from the stable version. Absolute thresholds miss relative degradation.

3. **Automate promotion decisions** -- Manual canary evaluation introduces delays and human error. Automate the promote/hold/rollback decision based on statistical analysis.

4. **Ensure session consistency** -- Users should not bounce between canary and stable versions during a session. Use sticky sessions or user-based routing.

5. **Include business metrics** -- Technical metrics (latency, errors) catch bugs, but business metrics (conversion, engagement) catch UX regressions that technical metrics miss.

6. **Set maximum canary duration** -- A canary that runs indefinitely at low traffic is not providing confidence. Set time limits for promotion decisions.

## Common Pitfalls

- **Insufficient traffic volume**: A canary serving 1% of a low-traffic application may not receive enough requests for statistical significance. Increase the percentage or extend the monitoring window.

- **Ignoring database compatibility**: A canary running new code against a shared database can cause schema conflicts. Ensure migrations are backward-compatible.

- **Session leakage**: Users switching between canary and stable mid-session encounter inconsistent behavior. Implement sticky routing by user ID or session token.

- **Alert fatigue**: Too-sensitive thresholds trigger false rollbacks. Calibrate thresholds against historical variance in your metrics.

- **Missing rollback automation**: A canary release without automated rollback requires human intervention to stop a bad release. Always automate the rollback path.

## Related Concepts

- [Blue-Green Deployment](@/glossary/blue-green-deployment.md) -- Atomic switching alternative to gradual canary rollout
- [Feature Flag](@/glossary/feature-flag.md) -- Runtime toggles enabling per-user canary targeting
- [Observability](@/glossary/observability.md) -- Monitoring capabilities required for canary health assessment
- [Continuous Deployment](@/glossary/continuous-deployment.md) -- Pipeline orchestrating canary release stages
- [Load Balancing](@/glossary/load-balancing.md) -- Traffic distribution mechanism enabling canary routing

## Further Reading

- [Accelerate by Nicole Forsgren](https://itrevolution.com/product/accelerate/) -- Research on deployment practices and organizational performance
- [Architecture](@/architecture/_index.md) -- Release strategy architecture
- [Technologies](@/technologies/_index.md) -- Deployment infrastructure
- [Apps](@/apps/_index.md) -- Applications deployed via canary strategy

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)