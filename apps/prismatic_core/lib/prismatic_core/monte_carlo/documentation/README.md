# monte_carlo/documentation/ - Auto-Documentation Generation

Automated documentation system for Monte Carlo simulations, generating mathematical notation, performance charts, and interactive tutorials.

## Modules

| Module | Purpose |
|--------|---------|
| `behaviour.ex` | Documentation generator behaviour contract |
| `generator.ex` | Main documentation generation engine |
| `math_notation.ex` | LaTeX/MathJax mathematical notation rendering for distribution formulas |
| `performance_charts.ex` | Benchmark result visualization and chart generation |
| `tutorial_system.ex` | Interactive tutorial generation for Monte Carlo concepts |

## Capabilities

- **Math Notation**: Generates LaTeX formulas for PDFs, CDFs, and moment expressions
- **Performance Charts**: Visualizes benchmark results (throughput, memory, convergence)
- **Tutorials**: Step-by-step guides for distribution usage, simulation design, risk analysis
- **Auto-generation**: Documentation stays synchronized with code changes
