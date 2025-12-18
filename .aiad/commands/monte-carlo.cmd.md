# Monte Carlo Simulation Command

```yaml
command-spec:
  id: monte-carlo
  version: "1.0.0"
  name: "/monte-carlo"
  description: "Execute Monte Carlo simulations for probabilistic analysis, risk assessment, and uncertainty quantification"

  aliases:
    - /mc
    - /simulate
    - /risk-sim

  parameters:
    - name: mode
      type: enum
      values: [simulate, risk, sensitivity, stream, analyze]
      default: simulate
      description: "Simulation mode"

    - name: distribution
      type: enum
      values: [uniform, normal, beta, exponential, poisson, bernoulli]
      default: normal
      description: "Probability distribution for sampling"

    - name: iterations
      type: integer
      default: 10000
      description: "Number of simulation iterations"

    - name: parallel
      type: boolean
      default: true
      description: "Enable parallel execution"

    - name: convergence
      type: float
      optional: true
      description: "Convergence threshold for early stopping"

    - name: output
      type: enum
      values: [summary, full, json, chart]
      default: summary
      description: "Output format"

  examples:
    - command: "/monte-carlo simulate --distribution normal --mean 100 --std 15"
      description: "Basic normal distribution simulation"
    - command: "/monte-carlo risk --var 0.95 --iterations 50000"
      description: "Calculate VaR and CVaR risk metrics"
    - command: "/monte-carlo sensitivity --param volatility --range 0.1:0.3:0.05"
      description: "Run sensitivity analysis on volatility parameter"
    - command: "/monte-carlo stream --topic dashboard --interval 100"
      description: "Start streaming simulation with PubSub updates"

  tags:
    - simulation
    - probability
    - risk
    - statistics
    - analysis
```

## Overview

The `/monte-carlo` command provides a unified interface for probabilistic simulations across the Prismatic platform. It leverages `PrismaticCore.MonteCarlo` for high-performance sampling and analysis.

## Modes

### 1. Simulate Mode (Default)

Run basic Monte Carlo simulations:

```
/monte-carlo simulate --distribution normal --mean 100 --std 15 --iterations 10000

Parameters:
  --distribution: uniform|normal|beta|exponential|poisson|bernoulli
  --iterations: Number of samples (default: 10000)
  --parallel: Enable parallel execution (default: true)
  --convergence: Early stopping threshold (optional)

Distribution-specific parameters:
  Uniform: --min, --max
  Normal: --mean, --std
  Beta: --alpha, --beta
  Exponential: --lambda
  Poisson: --lambda
  Bernoulli: --p
```

**Example Output:**
```
╔══════════════════════════════════════════════════════════════╗
║              MONTE CARLO SIMULATION RESULTS                   ║
╠══════════════════════════════════════════════════════════════╣
║ Distribution: Normal(μ=100, σ=15)                            ║
║ Iterations: 10,000                                            ║
║ Execution: Parallel (8 cores)                                 ║
║ Duration: 45ms                                                ║
╠══════════════════════════════════════════════════════════════╣
║ STATISTICS                                                    ║
║   Mean:     100.12                                            ║
║   Std Dev:  14.98                                             ║
║   Min:      48.23                                             ║
║   Max:      152.67                                            ║
║   Median:   100.05                                            ║
║   Skewness: 0.02                                              ║
║   Kurtosis: 2.98                                              ║
╠══════════════════════════════════════════════════════════════╣
║ PERCENTILES                                                   ║
║   5th:  75.35    25th: 89.92    75th: 110.15    95th: 124.68 ║
╚══════════════════════════════════════════════════════════════╝
```

### 2. Risk Mode

Calculate financial risk metrics:

```
/monte-carlo risk --var 0.95 --cvar 0.95 --iterations 50000

Parameters:
  --var: Value at Risk confidence level (default: 0.95)
  --cvar: CVaR/Expected Shortfall level (default: 0.95)
  --portfolio: Portfolio type (aggressive|balanced|conservative)
  --scenario: Custom scenario file path
```

**Example Output:**
```
╔══════════════════════════════════════════════════════════════╗
║                    RISK ANALYSIS REPORT                       ║
╠══════════════════════════════════════════════════════════════╣
║ Portfolio: Balanced                                           ║
║ Iterations: 50,000                                            ║
╠══════════════════════════════════════════════════════════════╣
║ VALUE AT RISK (VaR)                                           ║
║   95% VaR: -12.34%  (5% chance of worse loss)                ║
║   99% VaR: -18.56%  (1% chance of worse loss)                ║
╠══════════════════════════════════════════════════════════════╣
║ EXPECTED SHORTFALL (CVaR)                                     ║
║   95% CVaR: -15.67%  (avg loss in worst 5%)                  ║
║   99% CVaR: -21.23%  (avg loss in worst 1%)                  ║
╠══════════════════════════════════════════════════════════════╣
║ DISTRIBUTION OF RETURNS                                       ║
║   Mean Return: 7.2%                                           ║
║   Volatility: 14.8%                                           ║
║   Sharpe Ratio: 0.49                                          ║
╚══════════════════════════════════════════════════════════════╝
```

### 3. Sensitivity Mode

Analyze parameter impact:

```
/monte-carlo sensitivity --param volatility --range 0.1:0.3:0.05 --iterations 5000

Parameters:
  --param: Parameter to vary
  --range: Start:End:Step format
  --values: Explicit comma-separated values
  --metric: Output metric (mean|var|cvar|std)
```

**Example Output:**
```
╔══════════════════════════════════════════════════════════════╗
║              SENSITIVITY ANALYSIS: VOLATILITY                 ║
╠══════════════════════════════════════════════════════════════╣
║ Parameter Range: 0.10 → 0.30 (step: 0.05)                    ║
║ Iterations per point: 5,000                                   ║
╠══════════════════════════════════════════════════════════════╣
║ Volatility │  Mean   │  Std Dev │  VaR 95%  │  CVaR 95%     ║
╠────────────┼─────────┼──────────┼───────────┼───────────────╣
║    0.10    │  7.98%  │   9.95%  │   -8.45%  │   -11.23%     ║
║    0.15    │  8.02%  │  14.87%  │  -12.67%  │   -16.89%     ║
║    0.20    │  7.95%  │  19.78%  │  -16.89%  │   -22.45%     ║
║    0.25    │  8.01%  │  24.92%  │  -21.12%  │   -28.01%     ║
║    0.30    │  7.98%  │  29.85%  │  -25.34%  │   -33.56%     ║
╚══════════════════════════════════════════════════════════════╝

Key Insight: VaR increases ~4.2% per 0.05 volatility increase
```

### 4. Stream Mode

Real-time streaming simulation:

```
/monte-carlo stream --topic risk_dashboard --interval 100 --convergence 0.01

Parameters:
  --topic: Phoenix.PubSub topic for broadcasts
  --interval: Batch interval in milliseconds
  --batch-size: Samples per batch (default: 100)
  --max-iterations: Maximum iterations (default: unlimited)
  --convergence: Auto-stop threshold
```

**Example Output:**
```
╔══════════════════════════════════════════════════════════════╗
║              STREAMING SIMULATION STARTED                     ║
╠══════════════════════════════════════════════════════════════╣
║ Stream ID: mc-stream-a1b2c3d4e5f6                            ║
║ Topic: risk_dashboard                                         ║
║ Batch Size: 100 samples                                       ║
║ Interval: 100ms                                               ║
║ Convergence: 1.0%                                             ║
╠══════════════════════════════════════════════════════════════╣
║ Status: RUNNING                                               ║
║                                                               ║
║ Subscribe in LiveView:                                        ║
║   Phoenix.PubSub.subscribe(PrismaticCore.PubSub,             ║
║     "risk_dashboard")                                         ║
║                                                               ║
║ Control commands:                                             ║
║   /monte-carlo pause mc-stream-a1b2c3d4e5f6                  ║
║   /monte-carlo resume mc-stream-a1b2c3d4e5f6                 ║
║   /monte-carlo stop mc-stream-a1b2c3d4e5f6                   ║
╚══════════════════════════════════════════════════════════════╝
```

### 5. Analyze Mode

Analyze existing data with Monte Carlo statistics:

```
/monte-carlo analyze --file data/results.json --output report

Parameters:
  --file: Input data file (JSON, CSV)
  --column: Column to analyze (for CSV)
  --histogram-bins: Number of histogram bins
  --output: Output format (summary|report|json)
```

## Custom Simulations

Define custom simulation functions:

```
/monte-carlo simulate --custom <<EOF
fn _i, params ->
  market = MonteCarlo.sample(:normal, mean: params.return, std: params.vol)
  credit = MonteCarlo.sample(:beta, alpha: 2, beta: 8)
  params.value * (1 + market) - credit * 0.1 * params.value
end
EOF
--params '{"value": 1000000, "return": 0.08, "vol": 0.2}'
--iterations 10000
```

## Due Diligence Integration

Integrate with due diligence workflows:

```
/monte-carlo risk --scenario due-diligence --target "Company XYZ"

This will:
1. Load company financial data
2. Model revenue uncertainty
3. Model market risk factors
4. Model operational risks
5. Generate aggregate risk score distribution
6. Calculate confidence intervals
```

## Output Formats

### Summary (Default)
Compact statistical summary displayed in terminal.

### Full
Complete results including all samples and detailed statistics.

### JSON
Machine-readable JSON format for integration:
```json
{
  "iterations": 10000,
  "duration_ms": 45,
  "statistics": {
    "mean": 100.12,
    "std": 14.98,
    "min": 48.23,
    "max": 152.67,
    "median": 100.05,
    "percentiles": {
      "5": 75.35,
      "25": 89.92,
      "75": 110.15,
      "95": 124.68
    }
  }
}
```

### Chart
ASCII histogram visualization:
```
Distribution Histogram (20 bins)
────────────────────────────────────────────────────────────────
48-53   │▌ 15
53-58   │██ 45
58-63   │████ 89
63-68   │███████ 167
68-73   │████████████ 298
73-78   │██████████████████ 445
78-83   │████████████████████████ 612
83-88   │██████████████████████████████ 756
88-93   │████████████████████████████████████ 912
93-98   │█████████████████████████████████████████ 1024
98-103  │██████████████████████████████████████████ 1067
103-108 │█████████████████████████████████████████ 1034
108-113 │████████████████████████████████████ 923
113-118 │██████████████████████████████ 762
118-123 │████████████████████████ 598
123-128 │██████████████████ 456
128-133 │████████████ 312
133-138 │███████ 178
138-143 │████ 92
143-148 │██ 48
148-153 │▌ 17
────────────────────────────────────────────────────────────────
```

## Related Commands

- `/investigate` - Investigation workflows with uncertainty quantification
- `/risk-assessment` - Comprehensive risk analysis
- `/portfolio-sim` - Portfolio optimization simulations
- `/presales` - Due diligence risk scoring

## Related Agents

- `monte-carlo-simulation-specialist` - Core simulation capabilities
- `risk-assessment-commander` - Risk analysis coordination
- `financial-intelligence-commander` - Financial analysis

## Examples

### Basic Distribution Sampling
```
/monte-carlo simulate --distribution beta --alpha 2 --beta 5 --iterations 5000
```

### Portfolio Risk Analysis
```
/monte-carlo risk --portfolio aggressive --var 0.99 --iterations 100000
```

### Sensitivity for Due Diligence
```
/monte-carlo sensitivity --param discount_rate --range 0.08:0.15:0.01 \
  --scenario dcf_valuation --iterations 10000
```

### Real-time Dashboard Feed
```
/monte-carlo stream --topic "investigation:abc123:risk" --interval 200 \
  --max-iterations 50000 --convergence 0.005
```

## Version History

- **1.0.0** (2025-12-18): Initial release with full simulation capabilities
