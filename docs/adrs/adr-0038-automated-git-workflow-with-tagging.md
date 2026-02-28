# ADR-0038: Automated Git Workflow with Semantic Tagging

**Status:** Accepted  
**Date:** 2025-01-11  
**Decision-makers:** Development Team  
**Technical Area:** Development Workflow & Automation  

## Context

The current development workflow requires manual execution of multiple steps for code quality assurance, committing, and deployment. This leads to:

1. **Process inconsistency** - Manual processes are prone to human error and shortcuts
2. **Quality gate bypassing** - Developers may skip precommit checks to save time
3. **Commit message inconsistency** - Variable quality in commit messages and missing conventional commit standards
4. **Deployment friction** - Multiple manual steps to go from development to production
5. **Version management overhead** - Manual tagging and release management is error-prone
6. **Documentation drift** - No automated synchronization between code changes and documentation

### Current Workflow Pain Points

```bash
# Current manual process (error-prone):
git add file1.ex file2.ex    # Manual file selection
git commit -m "fix stuff"    # Poor commit messages
mix precommit               # Often forgotten
git push                    # May push broken code
# Tagging and release notes are manual afterthoughts
```

### Desired Workflow Vision

```bash
# Automated workflow (reliable):
mix git.commit              # Atomic commits with validation
mix git.push.tag           # Push with semantic tagging
# UI integration for non-technical users
# Automated documentation updates
```

## Decision

Implement a comprehensive automated git workflow system integrated with Mix tasks and the Sig UI that provides:

### 1. Atomic Commit Automation (`mix git.commit`)

**Command:** `mix git.commit`

**Features:**
- Automatically detects changed files and groups them logically
- Runs `mix precommit` validation for each atomic commit
- Generates conventional commit messages using file analysis
- Creates detailed commit bodies with context and impact
- Prevents commits that fail validation
- Supports interactive mode for manual review/editing

**Implementation Strategy:**
```elixir
defmodule Mix.Tasks.Git.Commit do
  @shortdoc "Create atomic conventional commits with validation"
  
  def run(_args) do
    with {:ok, changed_files} <- detect_changed_files(),
         {:ok, commit_groups} <- group_files_by_logical_change(changed_files),
         {:ok, commits} <- generate_conventional_commits(commit_groups),
         :ok <- validate_and_commit_atomically(commits) do
      IO.puts("✅ All changes committed successfully")
    else
      {:error, reason} -> Mix.shell().error("❌ Commit failed: #{reason}")
    end
  end
end
```

### 2. Automated Push with Tagging (`mix git.push.tag`)

**Command:** `mix git.push.tag` 

**Features:**
- Semantic version calculation based on conventional commits
- Automatic tag generation following semver conventions
- Pre-push validation including full test suite
- Release notes generation from commit history
- Branch protection and merge conflict detection
- Integration with CI/CD pipelines

**Tagging Convention:**
```
v{major}.{minor}.{patch}-{environment}
Examples:
- v0.2.4-dev      (development release)
- v0.2.4-rc.1     (release candidate)  
- v0.2.4          (stable release)
- v0.2.4-hotfix.1 (hotfix release)
```

**Implementation Strategy:**
```elixir
defmodule Mix.Tasks.Git.Push.Tag do
  @shortdoc "Push with semantic tagging and validation"
  
  def run(args) do
    opts = parse_options(args)
    
    with :ok <- run_full_validation(),
         {:ok, next_version} <- calculate_next_version(opts),
         {:ok, release_notes} <- generate_release_notes(),
         :ok <- create_and_push_tag(next_version, release_notes),
         :ok <- trigger_deployment(next_version) do
      IO.puts("🚀 Successfully released #{next_version}")
    end
  end
end
```

### 3. Git Hooks Integration

**Pre-commit Hook:**
```bash
#!/bin/sh
# Installed automatically by mix git.install.hooks
mix precommit || exit 1
mix docs.validate || exit 1
mix test --warnings-as-errors || exit 1
```

**Pre-push Hook:**
```bash
#!/bin/sh
# Comprehensive validation before push
mix precommit || exit 1
mix test --cover || exit 1
mix credo --strict || exit 1
```

### 4. UI Integration

**Dashboard Integration Points:**

1. **System Dashboard** (`/dashboard`)
   - Git status widget showing uncommitted changes
   - One-click commit button triggering `mix git.commit`
   - Push/tag status and release history

2. **Development Tools Section**
   - Interactive commit interface with file selection
   - Commit message preview and editing
   - Release planning and version management

3. **Documentation Browsers**
   - Integration with git history for change tracking  
   - Automatic linking between commits and documentation updates
   - Version-based documentation browsing

### 5. Enhanced Mix Task Ecosystem

```bash
# Workflow Tasks
mix git.commit              # Atomic conventional commits
mix git.commit.interactive  # Interactive commit mode
mix git.push.tag           # Push with semantic tagging
mix git.push.tag --env=prod # Production release
mix git.status.full        # Enhanced status with validation

# Setup and Maintenance
mix git.install.hooks      # Install git hooks
mix git.configure          # Configure git workflow settings
mix git.validate.config    # Validate git configuration

# Analysis and Reporting  
mix git.analyze            # Analyze commit patterns
mix git.release.notes      # Generate release notes
mix git.version.next       # Preview next version
```

## Implementation Plan

### Phase 1: Core Mix Tasks (Week 1)
- [ ] Implement `Mix.Tasks.Git.Commit` with file grouping logic
- [ ] Implement `Mix.Tasks.Git.Push.Tag` with semantic versioning
- [ ] Create git hooks automation with `Mix.Tasks.Git.Install.Hooks`
- [ ] Add comprehensive validation pipeline integration

### Phase 2: UI Integration (Week 2)  
- [ ] Add git workflow widgets to dashboard
- [ ] Create interactive commit interface
- [ ] Implement real-time git status monitoring
- [ ] Add release management UI components

### Phase 3: Advanced Features (Week 3)
- [ ] Release notes automation with changelog generation
- [ ] Branch management and merge conflict resolution
- [ ] Integration with external services (GitHub/GitLab APIs)  
- [ ] Advanced commit analysis and developer metrics

### Phase 4: Documentation Integration (Week 4)
- [ ] Automatic documentation synchronization on commits
- [ ] Version-aware documentation browsing
- [ ] Integration with ADR workflow for architectural changes
- [ ] Commit-documentation cross-referencing system

## Benefits

### For Developers
1. **Reduced Cognitive Load** - No need to remember complex workflows
2. **Quality Assurance** - Built-in validation prevents broken commits
3. **Consistency** - Standardized commit messages and processes
4. **Efficiency** - One command replaces multiple manual steps
5. **Learning** - Conventional commit standards enforced automatically

### For Project Management
1. **Visibility** - Clear release history and version tracking
2. **Predictability** - Automated versioning based on semantic commits
3. **Documentation** - Automatic release notes and changelog generation
4. **Quality Gates** - No code reaches production without validation
5. **Audit Trail** - Comprehensive history of all changes

### For System Reliability
1. **Atomic Operations** - Each commit is a complete, tested unit
2. **Rollback Safety** - Every version is tagged and documented
3. **Integration Testing** - Full validation before any push
4. **Dependency Management** - Automated detection of breaking changes
5. **Environment Promotion** - Controlled progression from dev to prod

## Risks and Mitigations

### Risk: Developer Adoption Resistance
**Mitigation:** 
- Provide escape hatches for emergency situations
- Extensive documentation and training
- Gradual rollout with opt-in periods

### Risk: Automation Complexity
**Mitigation:**
- Start with simple implementations and iterate
- Comprehensive error handling and recovery
- Manual override capabilities for edge cases

### Risk: Performance Impact
**Mitigation:**
- Parallel execution where possible
- Caching of expensive operations (test results, validation)
- Configurable validation levels (quick vs. thorough)

## Success Metrics

### Quality Metrics
- **Zero broken commits** - All commits pass full validation
- **100% conventional commit compliance** - Automated message generation
- **Reduced time to production** - From hours to minutes
- **Documentation synchronization** - 100% up-to-date documentation

### Developer Experience Metrics
- **Workflow completion rate** - Developers complete full workflow
- **Time savings** - Reduction in manual workflow time
- **Error reduction** - Fewer deployment issues and rollbacks
- **Adoption rate** - Usage of automated vs manual workflows

### System Health Metrics
- **Deployment frequency** - Increased release velocity  
- **Mean time to recovery** - Faster issue resolution
- **Change failure rate** - Reduced production issues
- **Lead time for changes** - Faster feature delivery

## Related ADRs

- **ADR-0002:** Project Instructions and Workflow - Establishes workflow foundations
- **ADR-0009:** Mix Task Architecture with Dot Notation - Mix task organization standards  
- **ADR-0007:** Strict Compilation and CI Consistency - Quality gate requirements
- **ADR-0036:** Single Source of Truth Documentation - Documentation synchronization

## Documentation Updates Required

The following documents must be updated to reference this ADR and the new workflow:

### Core Documents
- **AGENTS.md** - Add git workflow standards for AI agents
- **README.md** - Update setup and development workflow sections  
- **MVP.md** - Add git automation to development workflow features

### Development Documentation  
- **docs/development/setup.md** - Git workflow setup instructions
- **docs/development/contributing.md** - Contribution workflow updates
- **docs/operations/deployment.md** - Automated deployment procedures

### Agent Guidelines
- **docs/agents/development-standards.md** - Git workflow compliance
- **docs/agents/code-review-checklist.md** - Automated validation integration
- **docs/agents/commit-message-standards.md** - Conventional commit requirements

---

**Implementation Priority:** High  
**Timeline:** 4 weeks  
**Dependencies:** ADR-0002, ADR-0009, ADR-0036  
**Review Date:** 2025-02-11

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
