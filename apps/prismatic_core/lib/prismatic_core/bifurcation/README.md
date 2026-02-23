# bifurcation/ - Dynamical Systems Analysis

Mathematical framework for analyzing critical transitions (bifurcations) in complex systems -- detecting when systems shift qualitatively from one behavioral regime to another.

## Modules

| Module | Purpose |
|--------|---------|
| `bifurcation.ex` | Main facade: `analyze/2`, `detect_bifurcation/2`, `parameter_sweep/3` |
| `hopf.ex` | Hopf bifurcation detection -- transition from fixed point to limit cycle (oscillations) |
| `pitchfork.ex` | Pitchfork bifurcation -- symmetry-breaking transitions (one stable state splits into two) |
| `saddle_node.ex` | Saddle-node bifurcation -- creation/annihilation of equilibria (sudden jumps) |
| `stability.ex` | Lyapunov stability analysis, eigenvalue computation, basin of attraction estimation |
| `transcritical.ex` | Transcritical bifurcation -- exchange of stability between equilibria |

## Bifurcation Types

| Type | Physical Meaning | Signature |
|------|-----------------|-----------|
| **Hopf** | System starts oscillating | Complex eigenvalues cross imaginary axis |
| **Pitchfork** | Symmetry breaks, two new states emerge | Eigenvalue passes through zero with cubic nonlinearity |
| **Saddle-Node** | Equilibrium suddenly appears/disappears | Two eigenvalues collide and annihilate |
| **Transcritical** | Stable and unstable states swap | Eigenvalue passes through zero with exchange |

## Application to Prismatic Platform

- **AI Drift Detection**: Monitoring when AI system behavior undergoes qualitative regime change
- **Market Analysis**: Detecting phase transitions in economic indicators
- **Risk Assessment**: Identifying tipping points in risk profiles
- **Agent Ecosystem**: Detecting emergent collective behavior shifts

## Usage

```elixir
{:ok, result} = PrismaticCore.Bifurcation.detect_bifurcation(system_data, opts)
# => %{type: :hopf, parameter_value: 3.14, confidence: 0.92}
```
