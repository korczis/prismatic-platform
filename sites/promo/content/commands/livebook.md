+++
title = "/livebook"
weight = 890
[extra]
category = "Operations"
description = "Livebook integration for interactive Elixir notebooks"
syntax = "/livebook [options]"
authority = "L2+"
agent = "elixir-core-specialist"
status = "Production"
usage = "low"
+++

## Overview

**/livebook** is a production command in the **Operations** category of the Prismatic Platform that manages the integration between the platform and [Livebook](https://livebook.dev), the interactive notebook environment for [Elixir](@/glossary/elixir.md). Livebook provides a web-based interface for writing and executing Elixir code in an interactive, cell-by-cell fashion with rich output rendering, Mermaid diagram support, and real-time collaboration. The `/livebook` command handles Livebook server lifecycle management, notebook generation from platform data, and bidirectional synchronization between Livebook notebooks and platform components.

This command operates under the **L2+** authority level and is executed by the `elixir-core-specialist` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard. Livebook integration is particularly valuable for exploratory data analysis, interactive debugging, documentation with executable examples, and training materials that combine explanation with live code.

In the context of the Prismatic Platform's nearly 100 umbrella applications, Livebook serves as an interactive exploration tool that allows developers to experiment with modules, test hypotheses about system behavior, and visualize data flows without the overhead of writing full test suites or Mix tasks. The `/livebook` command streamlines this workflow by managing server instances, generating contextual notebooks, and ensuring that Livebook sessions have access to the platform's compiled modules.

## Architecture

The Livebook integration operates through a managed server process that connects to the platform's BEAM runtime.

### Server Architecture

```
/livebook command -> Server Manager -> Livebook Instance
                          |                  |
                          v                  v
                    Process Monitor     Web Interface (port 8080)
                    Health Checker      Notebook Storage
                    Config Manager      Runtime Attachment
                          |                  |
                          v                  v
                    Platform BEAM        File System
                    (attached node)      (.livemd files)
```

### Runtime Attachment

Livebook can operate in two modes within the platform.

| Mode | Configuration | Use Case |
|------|-------------|----------|
| **Attached** | Connects to running platform node | Full access to all compiled modules and running processes |
| **Standalone** | Independent BEAM instance | Isolated experimentation without affecting running system |

### Notebook Types

| Type | Purpose | Generated Content |
|------|---------|-------------------|
| **Explorer** | Codebase exploration | Module documentation, function examples |
| **Debugger** | Interactive debugging | Process inspection, state examination |
| **Analyzer** | Data analysis | Query execution, result visualization |
| **Documentation** | Living docs | Executable examples with explanations |
| **Training** | Onboarding material | Step-by-step tutorials with exercises |

## Usage

```bash
# Start Livebook server attached to platform runtime
/livebook start

# Start in standalone mode
/livebook start --mode=standalone

# Start on custom port
/livebook start --port=8090

# Stop the running Livebook server
/livebook stop

# Check Livebook server status
/livebook status

# Generate an explorer notebook for a specific module
/livebook generate --type=explorer --module=PrismaticPerimeter

# Generate a debugging notebook
/livebook generate --type=debugger --target=prismatic_web

# Generate a data analysis notebook
/livebook generate --type=analyzer --query="from p in PrismaticStorage.Schema.Asset"

# Open a specific notebook
/livebook open path/to/notebook.livemd

# List available notebooks
/livebook list

# Import a notebook from URL
/livebook import https://example.com/notebook.livemd
```

## Options

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `action` | string | status | Action: start, stop, status, generate, open, list, import |
| `--mode` | string | attached | Server mode: attached, standalone |
| `--port` | integer | 8080 | HTTP port for Livebook web interface |
| `--type` | string | explorer | Notebook type: explorer, debugger, analyzer, documentation, training |
| `--module` | string | none | Target module for notebook generation |
| `--target` | string | none | Target application for debugging notebooks |
| `--query` | string | none | Ecto query for analysis notebooks |
| `--output` | string | auto | Output path for generated notebooks |
| `--password` | string | auto-generated | Access password for Livebook web interface |
| `--auto-open` | flag | true | Automatically open browser after start |
| `--verbose` | flag | false | Show detailed server output |

## Execution Flow

1. **Server Management**: When starting, the command checks for existing Livebook instances, configures the runtime mode (attached or standalone), sets up authentication, and launches the server process under supervision.

2. **Runtime Configuration**: In attached mode, the Livebook instance is configured to connect to the running platform's BEAM node. This provides full access to all compiled modules, running GenServers, ETS tables, and the supervision tree.

3. **Notebook Generation**: When generating notebooks, the command introspects the target module or application to extract function signatures, documentation, type specifications, and example data. This information is used to populate notebook cells with executable examples.

4. **Cell Generation**: Each notebook cell is crafted to be self-contained and executable. Setup cells handle dependencies and configuration. Exploration cells demonstrate module functions with realistic data. Visualization cells use VegaLite for charts and Kino for interactive widgets.

5. **Output Writing**: Generated notebooks are written as `.livemd` files to the configured output directory. The file format is standard Livebook markdown, compatible with any Livebook instance.

6. **Browser Launch**: If `--auto-open` is enabled, the default browser is opened to the Livebook web interface after the server is ready.

## Integration Points

| Component | Relationship | Details |
|-----------|-------------|---------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `elixir-core-specialist` | Server management and notebook generation |
| [Elixir Runtime](@/glossary/elixir.md) | BEAM attachment | Direct access to compiled modules |
| [OTP Supervision](@/glossary/otp.md) | Process management | Livebook runs under supervision |
| [Quality Gates](@/glossary/quality-gates.md) | Documentation quality | Notebooks validated for completeness |
| [Telemetry](@/glossary/telemetry.md) | Usage [metrics](@/glossary/metrics.md) | Server uptime and notebook activity |
| [/code](@/commands/code.md) | Development workflow | Interactive prototyping before formal implementation |
| [/test](@/commands/test.md) | Test exploration | Interactive test development and debugging |
| [/analyze](@/commands/analyze.md) | Data analysis | Interactive analysis workflows |

## Best Practices

**Use attached mode for production debugging.** When investigating issues in a running system, attached mode gives you direct access to all processes, ETS tables, and module functions without restarting anything.

**Use standalone mode for experimentation.** When trying new ideas or testing destructive operations, standalone mode prevents accidental impact on the running platform.

**Generate notebooks for documentation.** Livebook notebooks with executable examples serve as living documentation that verifies itself every time it runs. Generate documentation notebooks for all public-facing modules.

**Save useful notebooks to the repository.** When a Livebook session produces valuable analysis or debugging procedures, save the notebook as a `.livemd` file in the repository so others can reuse it.

**Set strong passwords.** Livebook exposes a web interface that provides full code execution capability. Always use strong passwords, especially in environments accessible from the network.

**Clean up idle instances.** Livebook instances consume memory and compute resources. Stop instances that are not actively in use, especially in resource-constrained environments.

## Error Handling

| Error | Cause | Resolution |
|-------|-------|------------|
| `port_in_use` | Configured port already occupied | Use `--port` to specify an alternative port |
| `node_not_found` | Cannot connect to platform BEAM node | Ensure the platform is running (`iex -S mix`) |
| `livebook_not_installed` | Livebook escript not available | Install with `mix escript.install hex livebook` |
| `module_not_found` | Target module for generation does not exist | Verify module name and ensure it is compiled |
| `authentication_failed` | Incorrect Livebook password | Use the password displayed at server start |
| `notebook_parse_error` | `.livemd` file has invalid format | Validate notebook structure with Livebook's parser |

## Advanced Usage

### Platform-Aware Notebooks

Generate notebooks that are pre-configured with platform context.

```bash
# Generate a notebook exploring the Perimeter EASM system
/livebook generate --type=explorer --module=PrismaticPerimeter \
  --include="PrismaticPerimeter.SecurityRating,PrismaticPerimeter.AssetDiscovery"

# Generate an analysis notebook with database access
/livebook generate --type=analyzer \
  --query="PrismaticStorage.Ecto.Repo.all(PrismaticPerimeter.Schema.Asset)" \
  --output=perimeter-analysis.livemd
```

### Debugging Running Processes

Create debugging notebooks for specific processes.

```bash
# Generate process inspector
/livebook generate --type=debugger --target=PrismaticAgents.Supervisor

# Generate ETS table explorer
/livebook generate --type=debugger --ets-tables="aiad_registry,quality_state"
```

### Training Notebook Suites

Generate complete training courses from platform modules.

```bash
# Generate onboarding training suite
/livebook generate --type=training --modules="PrismaticStorage,PrismaticWeb,PrismaticAgents" \
  --output-dir=training/onboarding/
```

### Notebook CI Integration

Run notebooks as part of CI to ensure documentation examples remain valid.

```bash
# Validate all notebooks in CI
/livebook validate --all --format=json --output=notebook-validation.json
```

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations. Generated notebooks contain working, tested code examples. Non-functional examples are not permitted.
- **NO DOUBTS**: Full investigation before action, evidence-based results. Notebooks provide interactive verification of claims through executable code cells.

## Related Commands

- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/test](@/commands/test.md) - Comprehensive test generation and verification
- [/analyze](@/commands/analyze.md) - System architecture analysis with dependency mapping
- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory [regression tests](@/capabilities/regression-tests.md)
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
