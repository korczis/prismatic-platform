# ADR-0009: Mix Task Architecture - Dot Notation and One Module Per File

## Metadata

- **Status**: Accepted
- **Date**: 2024-12-19
- **Tags**: architecture, tooling, mix-tasks, code-organization, developer-experience
- **Version**: 1.0.0
- **Impact Level**: High
- **Supersedes**: None
- **Related ADRs**: 
  - [ADR-0001](adr-0001-core-system-instructions.md) - Core System Instructions
  - [ADR-0002](adr-0002-project-instructions-and-workflow.md) - Project Instructions & Workflow

## Summary

All Mix tasks in the Sig project MUST use dot notation (e.g., `mix adr.validate` instead of `mix adr validate`) with a strict one-module-per-file architecture. This decision enforces consistency, modularity, discoverability, and maintainability across the entire tooling ecosystem.

## Context

The current Mix task architecture exhibits inconsistencies in command structure and module organization:

### Current Problems

1. **Inconsistent Command Structure**:
   - Some tasks use space notation: `mix adr validate`
   - Others use dot notation: `mix version.bump`
   - This creates confusion and poor developer experience

2. **Monolithic Task Modules**:
   - Single files handle multiple subcommands (e.g., `adr.ex` handling validate, create, list)
   - Violates single responsibility principle
   - Makes code harder to maintain and extend

3. **Poor Discoverability**:
   - Mix help doesn't clearly show hierarchical task structure
   - Related functionality scattered across large files

4. **Testing Complexity**:
   - Large modules with multiple responsibilities are harder to test
   - Difficult to mock individual subcommands

5. **Code Reuse Issues**:
   - Shared utilities often duplicated across task modules
   - No clear separation of concerns

### Requirements

- **Consistency**: All commands must follow identical patterns
- **Modularity**: Each subcommand must be independently maintainable
- **Discoverability**: Clear hierarchical structure for related tasks
- **Testability**: Each task module must be easily unit tested
- **Documentation**: Self-documenting structure through naming conventions
- **LLM Agent Compliance**: All future AI-generated code must follow these patterns

## Decision

We adopt a **strict dot notation architecture with one module per file** for all Mix tasks:

### Architecture Rules

1. **MANDATORY Dot Notation**: ALL tasks MUST use dot notation
   - ✅ `mix adr.validate` 
   - ❌ `mix adr validate`

2. **One Module Per File**: Each dot-separated subcommand gets its own file
   - ✅ `lib/mix/tasks/adr/validate.ex` → `Mix.Tasks.Adr.Validate`
   - ✅ `lib/mix/tasks/adr/create.ex` → `Mix.Tasks.Adr.Create`
   - ❌ Single `adr.ex` file handling multiple subcommands

3. **Hierarchical Directory Structure**:
   ```
   lib/mix/tasks/
   ├── adr/
   │   ├── validate.ex     # Mix.Tasks.Adr.Validate
   │   ├── create.ex       # Mix.Tasks.Adr.Create
   │   └── list.ex         # Mix.Tasks.Adr.List
   ├── docs/
   │   ├── validate.ex     # Mix.Tasks.Docs.Validate
   │   ├── sync.ex         # Mix.Tasks.Docs.Sync
   │   └── generate.ex     # Mix.Tasks.Docs.Generate
   ├── naming/
   │   ├── validate.ex     # Mix.Tasks.Naming.Validate
   │   ├── fix.ex          # Mix.Tasks.Naming.Fix
   │   └── report.ex       # Mix.Tasks.Naming.Report
   └── version/
       ├── current.ex      # Mix.Tasks.Version.Current
       ├── bump.ex         # Mix.Tasks.Version.Bump
       └── check.ex        # Mix.Tasks.Version.Check
   ```

4. **Module Naming Convention**:
   - File: `lib/mix/tasks/namespace/command.ex`
   - Module: `Mix.Tasks.Namespace.Command`
   - Task: `mix namespace.command`

5. **Shared Utilities Pattern**:
   - Common functionality in `lib/mix/tasks/namespace/base.ex`
   - Shared utilities as separate modules, not mixed into task modules

### Command Categories

All commands MUST be organized into these categories:

- `mix adr.*` - Architecture Decision Records
- `mix docs.*` - Documentation management
- `mix naming.*` - File naming validation
- `mix version.*` - Version management
- `mix changelog.*` - Changelog generation
- `mix deploy.*` - Deployment operations
- `mix env.*` - Environment management
- `mix git.*` - Git operations
- `mix gitlab.*` - GitLab integration
- `mix health.*` - Health checks
- `mix prompts.*` - Prompt management
- `mix dev.*` - Development utilities

### Implementation Standards

1. **Task Module Template**:
   ```elixir
   defmodule Mix.Tasks.Namespace.Command do
     @moduledoc """
     Brief description of the specific command.
     
     ## Usage
     
         mix namespace.command [options]
     
     ## Options
     
         --option    Description
     
     ## Examples
     
         mix namespace.command --option value
     """
     
     use Mix.Task
     
     @shortdoc "Brief command description"
     
     def run(args) do
       # Implementation
     end
   end
   ```

2. **Mix.exs Aliases**:
   ```elixir
   # Correct
   "namespace.command": ["cmd mix namespace.command"]
   
   # Incorrect - no space notation allowed
   "namespace": ["cmd mix namespace command"]
   ```

3. **Documentation Requirements**:
   - Every task MUST have comprehensive @moduledoc
   - Clear usage examples
   - Options documentation
   - Integration with help system

### Validation and Enforcement

1. **Pre-commit Validation**:
   - Task naming convention validation
   - Directory structure validation
   - Module naming validation

2. **CI/CD Enforcement**:
   - Automated checks for compliance
   - Build failures on violations

3. **Documentation Standards**:
   - All task documentation must use dot notation
   - Help text must be consistent
   - Examples must follow conventions

## Consequences

### Positive Consequences

1. **Consistency**: Uniform command structure across entire project
2. **Discoverability**: Clear hierarchical organization
3. **Maintainability**: Smaller, focused modules easier to maintain
4. **Testability**: Each task module can be independently tested
5. **Modularity**: Easy to add new commands without affecting existing ones
6. **Documentation**: Self-documenting structure through naming
7. **LLM Compliance**: Clear rules for AI-generated code
8. **Developer Experience**: Predictable command patterns

### Negative Consequences

1. **Migration Effort**: Existing tasks need refactoring
2. **File Proliferation**: More files in the codebase
3. **Learning Curve**: Developers need to learn new patterns
4. **Documentation Updates**: All existing documentation needs updates

### Migration Strategy

1. **Phase 1**: Create new dot notation tasks alongside existing ones
2. **Phase 2**: Update all documentation and aliases
3. **Phase 3**: Deprecate old task patterns
4. **Phase 4**: Remove legacy task implementations

## Implementation Checklist

### Code Changes
- [ ] Refactor all existing Mix tasks to dot notation + one-module-per-file
- [ ] Update mix.exs aliases to use dot notation exclusively
- [ ] Create shared utility modules where appropriate
- [ ] Add validation for task naming conventions

### Documentation Updates
- [ ] Update AGENTS.md with rigid dot notation requirements
- [ ] Update all README.md files to use dot notation in examples
- [ ] Update Justfile to use dot notation commands
- [ ] Update all ADRs referencing mix tasks
- [ ] Update prompts system to use dot notation

### Quality Assurance
- [ ] Add mix task naming validation to precommit pipeline
- [ ] Update CI/CD to enforce dot notation compliance
- [ ] Create tests for all refactored task modules
- [ ] Validate help system works with new structure

### Git and Hooks
- [ ] Update git hooks to use dot notation commands
- [ ] Update pre-commit scripts for new task structure
- [ ] Ensure all automation uses dot notation

## Validation Commands

All agents and developers MUST use these standardized commands:

```bash
# ADR Management (MANDATORY dot notation)
mix adr.validate --strict          # ADR validation
mix adr.create "Title"              # Create new ADR
mix adr.list                        # List all ADRs
mix adr.cross_ref                   # Cross-reference validation

# Documentation Management (MANDATORY dot notation)
mix docs.validate --strict          # Documentation validation
mix docs.sync --check               # README synchronization check
mix docs.generate                   # Generate documentation

# File Naming Enforcement (MANDATORY dot notation)
mix naming.validate                 # Validate file naming
mix naming.fix                      # Attempt automatic fixes
mix naming.report                   # Compliance report

# Version Management (MANDATORY dot notation)
mix version.current                 # Show current version
mix version.bump patch              # Bump version
mix version.check                   # Version consistency check

# Quality Assurance (MANDATORY dot notation)
mix precommit                       # Pre-commit validation (uses dot notation internally)
mix check.all                       # Comprehensive quality check
mix check.quick                     # Fast quality check

# Development Utilities (MANDATORY dot notation)
mix dev.setup                       # Development environment setup
mix env.check                       # Environment validation
mix health.check                    # Application health check
```

## Related Documentation

This ADR MUST be referenced in:

- [AGENTS.md](../../AGENTS.md) - Agent rules and guidelines
- [README.md](../../README.md) - Project overview with command examples
- [Project Instructions](../../PROJECT_INSTRUCTIONS.md) - Workflow guidelines
- [Development Tooling](../../lib/mix/TOOLING.md) - Comprehensive tooling documentation
- [Justfile](../../Justfile) - Unified task runner configuration

## Compliance Statement

**CRITICAL**: This ADR establishes MANDATORY standards that MUST be followed by all contributors, including LLM agents. Any deviation from dot notation or one-module-per-file architecture will result in build failures and blocked commits.

**Enforcement Level**: NON-NEGOTIABLE - integrated into precommit pipeline and CI/CD

**Agent Compliance**: All LLM-generated code MUST follow these patterns without exception

---

*This ADR ensures consistent, maintainable, and discoverable Mix task architecture across the entire Sig project ecosystem.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
