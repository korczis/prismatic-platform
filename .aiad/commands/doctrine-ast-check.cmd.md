# AST Doctrine Check Command

`command-spec yaml id: "doctrine-ast-check.v1" name: "AST Doctrine Check" version: "1.0.0" category: "quality" description: | AST-based doctrine enforcement for ZERO/PERF/SEAL pillars with zero false positives. Uses Code.string_to_quoted + Macro.prewalk instead of regex for accurate pattern detection. usage: "/doctrine-ast-check [options]" subcommands: [] options: - name: "--changed" description: "Only check git-staged files" default: false - name: "--doctrine" short: "-d" description: "Comma-separated doctrines to check (zero,perf,seal)" default: "zero,perf,seal" - name: "--format" short: "-f" description: "Output format (text, json)" default: "text" examples: - command: "mix doctrine.ast_check" description: "Check all files against all doctrines" - command: "mix doctrine.ast_check --changed" description: "Check only git-staged files" - command: "mix doctrine.ast_check --doctrine zero,seal" description: "Check only ZERO and SEAL doctrines" - command: "mix doctrine.ast_check --format json" description: "Output violations as JSON" agents: primary: "ast-doctrine-enforcer.v1" pipelines: [] enforcement: doctrine: "no-mercy-no-doubts" version: "2.0.0" compliance: mandatory integration: elixir_module: "Mix.Tasks.Doctrine.AstCheck" mix_task: "mix doctrine.ast_check" pre_commit_hook: "hooks/doctrine-ast-check" metadata: author: "Prismatic Platform" created: "2026-03-25" tags: ["ast", "doctrine", "zero", "perf", "seal", "quality"] priority: "critical"`

## Overview

The `/doctrine-ast-check` command runs AST-based doctrine enforcement, replacing regex-based checks with zero false positives. It parses Elixir source files into AST and walks the tree to detect banned patterns.

## Usage

```bash
# Full check
mix doctrine.ast_check

# Pre-commit (staged files only)
mix doctrine.ast_check --changed

# Specific doctrines
mix doctrine.ast_check --doctrine zero,perf

# CI-friendly JSON output
mix doctrine.ast_check --format json
```

## Suppression Comments

Justified exceptions can be suppressed with inline comments on the line above:

```elixir
# ZERO:OK - atom from controlled config, not user input
atom = String.to_atom(config_key)

# PERF:EXEMPT - list always has < 10 items
if length(small_list) == 0, do: :empty

# SEAL:WAIVER - fragment uses compile-time constant, not user input
fragment("column = '#{@constant}'")
```
