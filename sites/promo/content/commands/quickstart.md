+++
title = "/quickstart"
weight = 130
[extra]
category = "Development"
description = "Project quickstart scaffolding and boilerplate generation"
syntax = "/quickstart [options]"
authority = "L2+"
agent = "quickstart-generator"
status = "Production"
usage = "low"
+++

## Overview

**/quickstart** is a production command in the **Development** category of the Prismatic Platform. It generates complete, production-ready scaffolding for new umbrella applications, modules, LiveView pages, API endpoints, and other common platform components. Every generated artifact complies with the platform's quality standards from the moment of creation: typespecs are present, tests are included, documentation is written, [Credo](@/glossary/credo.md) passes, and the code compiles with zero warnings. The command eliminates the gap between "new file created" and "file meets platform standards."

This command operates under the **L2+** authority level and is executed by the `quickstart-generator` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard. The L2+ authority level allows any developer to scaffold new components without elevated permissions, while the generated code automatically inherits platform-wide quality enforcement.

In a platform with 90+ umbrella applications and strict quality gates, manually creating new components requires knowledge of dozens of conventions: file locations, module naming, supervision tree integration, test structure, quality DNA initialization, and CLAUDE.md documentation. `/quickstart` encodes all of this institutional knowledge into templates that produce correct, complete scaffolding every time.

## Architecture

The quickstart system is template-driven with configurable generators for each component type.

### Generator Architecture

```
             /quickstart
                   |
          Component Classifier
                   |
          +--------+--------+
          |        |        |
       Template  Context   Validator
       Selector  Builder   Engine
          |        |        |
          +--------+--------+
                   |
           Template Renderer
                   |
          +--------+--------+
          |        |        |
       File      Config   Integration
       Writer    Updater   Linker
          |        |        |
          +--------+--------+
                   |
           Quality Validator
                   |
           Output Summary
```

### Supported Component Types

| Component | Generated Files | Description |
|-----------|----------------|-------------|
| **app** | mix.exs, application.ex, supervisor, CLAUDE.md, quality DNA | Complete umbrella application |
| **module** | .ex, _test.exs | Elixir module with typespecs and tests |
| **liveview** | live.ex, live.html.heex, _test.exs | Phoenix LiveView page |
| **controller** | controller.ex, view.ex, templates, _test.exs | Phoenix controller stack |
| **context** | context.ex, schema.ex, migration, _test.exs | Phoenix context with schema |
| **genserver** | genserver.ex, _test.exs | OTP GenServer with supervision |
| **agent** | .agent.md, .cmd.md | AIAD agent and command specification |
| **api-endpoint** | controller.ex, schema.ex, _test.exs | REST API endpoint with OpenApiSpex |
| **mix-task** | task.ex, _test.exs | Mix task with help text and tests |

## Usage

```bash
# Create a new umbrella application
/quickstart --type app --name prismatic_analytics

# Create a new Elixir module
/quickstart --type module --name PrismaticAnalytics.Aggregator

# Create a LiveView page
/quickstart --type liveview --name Analytics --path /analytics

# Create a GenServer
/quickstart --type genserver --name PrismaticAnalytics.Worker

# Create an API endpoint
/quickstart --type api-endpoint --name analytics --actions list,show,create

# Create an AIAD agent
/quickstart --type agent --name analytics-specialist

# Dry run (show what would be generated)
/quickstart --type app --name prismatic_test --dry-run

# Generate with verbose output
/quickstart --type module --name PrismaticTest.Foo --verbose
```

### Practical Examples

```bash
# Scaffold a complete analytics application
/quickstart --type app --name prismatic_analytics --description "Real-time analytics engine"

# Create a LiveView dashboard with sidebar navigation
/quickstart --type liveview --name AnalyticsDashboard --path /analytics --layout sidebar

# Create a context with schema and migration
/quickstart --type context --name Analytics --schema Metric --fields "name:string,value:float,timestamp:utc_datetime_usec"

# Create a Mix task for data export
/quickstart --type mix-task --name analytics.export --description "Export analytics data to CSV"
```

## Options

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `--type` | `enum` | required | Component type (see supported types above) |
| `--name` | `string` | required | Component name (module name or app name) |
| `--description` | `string` | auto | Description for documentation |
| `--path` | `string` | auto | Route path (for LiveView/controller) |
| `--layout` | `enum` | `default` | Layout template: `default`, `sidebar`, `dashboard` |
| `--actions` | `string` | `index,show` | Controller/API actions to generate |
| `--fields` | `string` | none | Schema fields (name:type format) |
| `--app` | `string` | auto | Target umbrella application |
| `--dry-run` | `flag` | false | Preview generated files without writing |
| `--verbose` | `flag` | false | Show detailed generation progress |
| `--no-tests` | `flag` | false | Skip test file generation |
| `--no-docs` | `flag` | false | Skip documentation generation |
| `--force` | `flag` | false | Overwrite existing files |
| `--template` | `string` | default | Custom template name |

## Execution Flow

### Phase 1: Input Validation

The command validates all inputs: component type is supported, name follows platform conventions (PascalCase for modules, snake_case for applications), path does not conflict with existing routes, and target location is correct.

### Phase 2: Context Building

A template context is assembled containing: module names, file paths, application configuration, test module names, documentation templates, and platform-specific metadata (quality DNA defaults, AIAD compliance markers).

### Phase 3: Template Rendering

Templates are rendered with the context. Each template produces one or more files. Templates include conditional sections based on options (e.g., sidebar layout includes navigation components).

### Phase 4: File Writing

Generated files are written to the filesystem. For umbrella applications, this includes creating directory structures, updating the umbrella mix.exs, and initializing git tracking. Existing files are never overwritten unless `--force` is specified.

### Phase 5: Integration Linking

The generated component is integrated into the platform:
- Umbrella applications are added to the workspace
- Routes are registered in the router
- Supervision trees are updated
- Quality DNA is initialized

### Phase 6: Quality Validation

The generated code is immediately validated through the quality gate pipeline. Every generated file must pass compilation, Credo, and typespec checks. If validation fails, the generation is rolled back and the template bug is reported.

## Integration Points

| Component | Integration Type | Description |
|-----------|-----------------|-------------|
| [/code](@/commands/code.md) | Downstream | Scaffolded code is then developed via /code |
| [/test](@/commands/test.md) | Downstream | Generated tests are run via /test |
| [/quality-gates](@/commands/quality-gates.md) | Validation | Generated code must pass quality gates |
| [Quality DNA](@/glossary/quality-dna.md) | Initialization | Quality DNA created for new applications |
| [AIAD Registry](@/glossary/aiad.md) | Registration | Generated agents registered in AIAD index |
| [Telemetry](@/glossary/telemetry.md) | Monitoring | Generation metrics tracked |

## Best Practices

### Use Templates Over Manual Creation

Always prefer `/quickstart` over manually creating files. The templates encode institutional knowledge that would take significant time to replicate manually, and they ensure consistency across the codebase.

### Customize After Generation

Generate the base scaffold first, then customize. Do not modify templates for one-off requirements. Instead, generate the closest matching component and adapt it.

### Application Naming

Follow the `prismatic_` prefix convention for new umbrella applications. This ensures consistent naming across the platform and correct module namespace resolution.

### Test-First Generation

Generated tests include basic structure and edge case placeholders. Fill in the test cases before implementing the actual logic (TDD approach).

## Error Handling

| Error Code | Description | Resolution |
|------------|-------------|------------|
| `TYPE_UNSUPPORTED` | Unknown component type | Check supported types in documentation |
| `NAME_INVALID` | Name does not follow platform conventions | Use PascalCase for modules, snake_case for apps |
| `PATH_CONFLICT` | Route path already exists | Choose a different path or use `--force` |
| `FILE_EXISTS` | Target file already exists | Use `--force` to overwrite or choose different name |
| `QUALITY_FAILURE` | Generated code failed quality gates | Report template bug; manual fix required |
| `DEPENDENCY_MISSING` | Required dependency not available | Install missing dependency first |

## Advanced Usage

### Custom Templates

Create project-specific templates in `.quickstart/templates/`:

```bash
/quickstart --type module --name Foo --template custom-service
```

### Batch Generation

Generate multiple related components at once:

```bash
/quickstart --type context --name Analytics --schema "Metric,Event,Dashboard" --fields-file ./schema.yaml
```

### Template Listing

View all available templates:

```bash
/quickstart --list-templates
```

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations. Generated code meets 100% quality standards from creation.
- **NO DOUBTS**: Full investigation before action, evidence-based results. Generated scaffolding is validated before delivery.

## Related Commands

- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/test](@/commands/test.md) - Comprehensive test generation and verification
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory [regression tests](@/capabilities/regression-tests.md)
- [/quality-gates](@/commands/quality-gates.md) - Enforce quality gate checkpoints with zero-warning compilation validation
- [/ui-enhance](@/commands/ui-enhance.md) - UI/UX enhancement with [TailwindCSS](@/glossary/tailwindcss.md) and [Flowbite](@/glossary/flowbite.md)
- [/quality-enforce](@/commands/quality-enforce.md) - Mandatory progressive [quality debt](@/glossary/quality-debt.md) elimination with AIAD enforcement
- [/regression-check](@/commands/regression-check.md) - Execute 25 custom [Credo](@/glossary/credo.md) regression checks preventing 700+ violations
