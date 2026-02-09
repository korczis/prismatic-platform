+++
title = "Clean Run"
weight = 5
[extra]
description = "Zero runtime warnings, zero info/debug logs, --warnings-as-errors compilation"
category = "doctrine"
related_terms = ["nm-nd", "zero-warning-policy", "quality-gates", "credo", "no-mercy"]
+++

## Definition

A Clean Run is a mandatory compilation and runtime standard requiring zero warnings, zero extraneous info/debug log output, and successful compilation with the `--warnings-as-errors` flag. No runtime warnings, no informational log noise, and no compiler warnings are permitted in any code that enters the platform.

## Context

Within the Prismatic Platform, Clean Run is enforced at multiple levels: the compiler via `mix compile --warnings-as-errors --force`, static analysis via Credo strict mode, and pre-commit hooks that block commits with any warning output. This standard ensures that genuine warnings are never buried under noise, maintaining signal clarity across 90 applications and over 6,600 Elixir source files.

## See Also

- [Zero Warning Policy](/glossary/zero-warning-policy/) - The formal policy definition
- [Quality Gates](/glossary/quality-gates/) - Automated enforcement including Clean Run
- [Credo](/glossary/credo/) - Static analysis tool enforcing code quality
- [NM/ND Doctrine](/glossary/nm-nd/) - Governing framework mandating Clean Run
