+++
title = "Prismatic Dark"
weight = 11
[extra]
icon = "moon"
color = "gray"
description = "Color team security simulation framework with sandboxed adversarial testing"
category = "Security"
files = "520"
status = "Production"
port = "N/A"
+++

## Overview

Prismatic Dark is the platform's security simulation framework, providing sandboxed environments for the 6 color team operations. It enables adversarial testing, epistemic attack simulation, and defensive posture assessment -- all within strictly isolated sandboxes using synthetic data only.

The framework enforces absolute isolation: no network access, no real data, no production state. Every operation executes in a controlled environment where security researchers can safely explore attack vectors, test defenses, and validate detection capabilities.

## Key Features

### Color Team Framework

Prismatic Dark provides the runtime infrastructure for all 6 color teams with 20 specialized [agents](/apps/prismatic-agents/).

| Team | Role | Agents | Focus |
|------|------|--------|-------|
| [Gray](/teams/gray/) | Boundary Exploration | 3 | Edge cases, specification gaps, affordance drift |
| [Red](/teams/red/) | Adversarial Simulation | 4 | Epistemic attacks, hypothesis generation |
| [Blue](/teams/blue/) | Epistemic Defense | 4 | Signal aggregation, drift detection |
| [Purple](/teams/purple/) | Synthesis & Closure | 4 | Red-Blue loop closure, regression monitoring |
| [White](/teams/white/) | Constructive Verification | 3 | Formal proofs, contract validation |
| [Black](/teams/black/) | Theoretical Threat Modeling | 2 | Abstract threat models (MAXIMUM isolation) |

### Sandbox Isolation

```elixir
# Execute a Red Team scenario in full sandbox isolation
{:ok, result} = PrismaticDark.Sandbox.execute(
  team: :red,
  scenario: "epistemic_truth_distortion",
  agent: "red-epistemic-attacker",
  config: %{
    network_access: false,
    real_data: false,
    max_duration: :timer.minutes(5),
    synthetic_dataset: :default
  }
)
# => %{
#   findings: [...],
#   attack_vectors: [...],
#   defense_recommendations: [...],
#   execution_time: 42_300,
#   safety_violations: 0
# }
```

### Adversarial Primitives

The Red Team operates with 5 epistemic attack primitives, all simulation-only:

```elixir
defmodule PrismaticDark.RedTeam.Primitives do
  @attack_primitives [
    :truth_distortion,        # Manipulate information accuracy
    :confidence_manipulation, # Alter belief confidence levels
    :signal_poisoning,        # Inject false signals
    :drift_induction,         # Sub-threshold behavioral drift
    :salience_hijacking       # Redirect attention to false priorities
  ]

  def execute_primitive(primitive, target, config) when primitive in @attack_primitives do
    Sandbox.ensure_isolated!()
    # All execution happens within PrismaticDark.Sandbox
    {:ok, simulate_attack(primitive, target, config)}
  end
end
```

### Defensive Assessment

```elixir
# Run Blue Team defensive posture assessment
{:ok, posture} = PrismaticDark.BlueTeam.assess_posture(
  target: :platform_epistemic_state,
  signals: [:behavioral, :configuration, :dependency, :performance]
)
# => %{
#   posture_level: :strong,
#   drift_detected: false,
#   signal_anomalies: 0,
#   recommendations: [...],
#   confidence: 0.94
# }

# Purple Team synthesis (close Red-Blue loop)
{:ok, synthesis} = PrismaticDark.PurpleTeam.synthesize(
  red_findings: red_results.findings,
  blue_posture: posture
)
```

## Architecture

```
PrismaticDark
├── Sandbox              # Isolation enforcement (MANDATORY)
│   ├── NetworkGuard     # Zero network access enforcement
│   ├── DataGuard        # Synthetic data only enforcement
│   └── TimeGuard        # Maximum duration enforcement
├── RedTeam              # Adversarial simulation
│   ├── Primitives       # 5 attack primitives
│   └── ScenarioEngine   # 329-entry taxonomy
├── BlueTeam             # Defensive assessment
│   ├── SignalAggregator # Cross-domain correlation
│   └── DriftDetector    # Behavioral drift detection
├── PurpleTeam           # Synthesis and closure
│   ├── LoopClosure      # Red-Blue loop management
│   └── RegressionGuard  # Deployment gate enforcement
├── WhiteTeam            # Constructive verification
│   └── FormalProver     # Lean4 integration
├── BlackTeam            # Threat modeling (MAXIMUM isolation)
│   └── AbstractionFilter # Output sanitization
└── GrayTeam             # Boundary exploration
    └── EdgeFinder       # Specification gap discovery
```

### Signal Flow

```
Gray (seeds) --> Red (attacks) --> Purple (synthesis) --> Blue (defense)
                     ^                    |       ^           |
                     |                    v       |           v
                Black (models)      White (proofs)    Platform
```

## Dependencies

| Application | Relationship |
|-------------|-------------|
| [Prismatic Agents](/apps/prismatic-agents/) | 20 color team agents |
| [Prismatic Safety](/apps/prismatic-safety/) | Ethics checks every 10-15 seconds |
| [Prismatic Telemetry](/apps/prismatic-telemetry/) | Audit logging for all operations |
| [Prismatic Storage](/apps/prismatic-storage/) | Synthetic dataset management |

## Safety Protocols

| Protocol | Enforcement |
|----------|-------------|
| **Sandbox Isolation** | All Red/Black operations in PrismaticDark.Sandbox only |
| **Synthetic Data Only** | No real data, no PII, no production state |
| **No Network Access** | Zero network connectivity for Red/Black |
| **Ethics Checks** | Automated validation every 10-15 seconds |
| **Escalation Guards** | Gray and Black guard agents prevent scope creep |
| **Audit Logging** | Immutable trail for every operation |
| **No Executable Output** | Black domain never produces exploit code |

## Related Agents

- **red-commander** - Red Team strategic commander
- **blue-commander** - Blue Team defensive commander
- **purple-coordinator** - Purple Team synthesis hub
- **gray-explorer-commander** - Gray Team boundary exploration
- **white-verifier-commander** - White Team formal verification
- **black-theorist-commander** - Black Team threat modeling (ISOLATED)

## Production Status

**Status**: Production Core
**Teams**: 6 active color teams with 20 agents
**Scenarios**: 329-entry attack taxonomy
**Safety**: Zero violations in production
**Isolation**: 100% sandbox compliance verified
