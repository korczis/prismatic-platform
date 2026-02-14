+++
title = "Prismatic Tidewave"
weight = 69
[extra]
icon = "rocket-launch"
color = "cyan"
description = "AI-powered development acceleration with automatic API and test generation"
category = "DevOps"
files = "85"
status = "Development"
+++

## Overview

Prismatic Tidewave integrates the Tidewave library for AI-accelerated development workflows within the Prismatic Platform. By combining large language model capabilities with deep knowledge of the platform's architecture, Tidewave automates the most time-consuming aspects of application development: [REST API](@/glossary/rest-api.md) scaffolding, test suite generation, and iterative code review. Rather than generating generic boilerplate, Tidewave produces code that already conforms to the platform's [NO MERCY NO DOUBTS](@/glossary/no-mercy-no-doubts.md) quality standards, including proper `{:ok, _}` / `{:error, _}` return patterns, [supervision tree](@/glossary/supervision-tree.md) integration, and [typespec](@/glossary/typespec.md) annotations.

The module operates as an [OTP](@/glossary/otp.md) application with a pool of AI worker processes, each capable of analyzing [Elixir](@/glossary/elixir.md) AST, inspecting module documentation via `Code.fetch_docs/1`, and reading `@spec` annotations to understand function contracts. This introspection-first approach means Tidewave generates endpoints and tests that accurately reflect actual module behavior rather than relying on naming conventions alone.

Tidewave is particularly valuable when onboarding new [umbrella application](@/glossary/umbrella-application.md)s into the platform. A single command can produce a complete REST API layer with [OpenAPI](@/glossary/openapi.md) documentation, a property-based test suite, and integration test scaffolding -- reducing what typically takes days to under an hour.

## Architecture

Tidewave follows a pipeline architecture with three stages. The **Analyzer** stage introspects target modules using Elixir's reflection capabilities to build a semantic model of available functions, their arities, specs, and documentation. The **Generator** stage transforms this model into code artifacts using configurable templates and AI-assisted expansion. The **Validator** stage compiles generated code, runs [Credo](@/glossary/credo.md) checks, and executes the generated tests to ensure correctness before writing files to disk.

All three stages are supervised under a `DynamicSupervisor`, allowing concurrent generation across multiple target modules with automatic restart on failure.

## Key Features

### API Generation
- Automatic REST endpoint scaffolding from [Ecto](@/glossary/ecto.md) schemas and facade modules
- OpenAPI 3.0 specification generation with accurate type mappings
- Request validation and response serialization derived from `@spec` annotations
- [Phoenix](@/glossary/phoenix.md) router integration with proper scope and pipeline configuration

### Test Automation
- Property-based test generation using StreamData for exhaustive input coverage
- Integration test scaffolding with database sandbox and Phoenix endpoint setup
- Edge case identification through boundary value analysis of type specs
- Coverage gap detection by comparing generated tests against module function lists

### Development Workflow
- AI-assisted code review with platform-specific rule awareness
- Refactoring suggestions that preserve OTP supervision tree integrity
- Documentation generation from module source and `@moduledoc` attributes
- Architecture recommendations based on existing umbrella app patterns

## Usage

```elixir
# Generate API endpoints from a facade module
{:ok, endpoints} = PrismaticTidewave.generate_api(PrismaticPerimeter, router: PrismaticApiWeb.Router)

# Generate a full test suite for a module
{:ok, tests} = PrismaticTidewave.generate_tests(PrismaticDeduction.InferenceEngine,
  types: [:unit, :property, :integration])

# AI-assisted code review with platform standards
{:ok, review} = PrismaticTidewave.review("apps/prismatic_agents/lib/prismatic_agents/registry.ex",
  checks: [:otp_patterns, :naming, :typespecs, :error_handling])

# Batch generation for a new umbrella app
{:ok, artifacts} = PrismaticTidewave.scaffold(:prismatic_new_app,
  facades: [NewApp.Facade],
  generate: [:api, :tests, :docs])
```

## Integration Points

Tidewave connects with [Prismatic Credo](@/apps/prismatic-credo.md) to validate generated code against platform quality rules before writing output. It uses [Prismatic API](@/apps/prismatic-api.md) module introspection capabilities to understand existing endpoint patterns and avoid duplication. Generated tests integrate with the platform's existing test infrastructure including `PrismaticStorage.AdapterContractTest` for storage-layer modules.

## Related Components

- [Prismatic Credo](@/apps/prismatic-credo.md) -- Quality checks applied to generated code
- [Prismatic Labs](@/apps/prismatic-labs.md) -- Experimental generation templates tested before promotion
- [Prismatic API](@/apps/prismatic-api.md) -- Target for generated REST endpoints
- [Prismatic Claude](@/apps/prismatic-claude.md) -- LLM integration for code generation
