+++
title = "Zero Warning Policy"
weight = 57
[extra]
description = "All code must compile with --warnings-as-errors producing zero warnings"
category = "quality"
related_terms = ["clean-run", "quality-gates", "credo", "dialyzer"]
+++

## Definition

The Zero Warning Policy mandates that all Elixir code in the platform must compile successfully with the `--warnings-as-errors` flag, meaning any compiler warning is treated as a compilation failure. This includes unused variables, deprecated function calls, missing return values, and all other compiler diagnostics. No warnings are acceptable at any severity level.

## Context

Within the Prismatic Platform, the Zero Warning Policy is enforced via `mix compile --warnings-as-errors --force` in Quality Gates, pre-commit hooks, and CI pipelines. With 6,652 Elixir source files across 90 applications, maintaining zero warnings requires disciplined coding practices. The policy ensures that genuine warnings about potential bugs are never buried under a noise floor of acceptable warnings. Current status: 0 compilation warnings across the entire codebase.

## See Also

- [Clean Run](/glossary/clean-run/) - Broader runtime quality standard
- [Quality Gates](/glossary/quality-gates/) - Enforcement pipeline
- [Credo](/glossary/credo/) - Static analysis complementing compilation
- [Dialyzer](/glossary/dialyzer/) - Type analysis complementing compilation
