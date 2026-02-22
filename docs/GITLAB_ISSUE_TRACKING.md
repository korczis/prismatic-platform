# GitLab Issue Tracking Integration

**Version**: 1.0.0 (ARCHER SUPREME - 2025-12-11)
**Status**: Production Ready
**Classification**: COSMIC CLEARANCE - ENTERPRISE INTEGRATION

---

## Overview

The Prismatic Platform includes a comprehensive, enterprise-grade GitLab issue tracking system that provides:

- **Bidirectional Synchronization** - Create, update, close issues on GitLab
- **Automatic Extraction** - Extract issues from text, specs, and prompts
- **State Machine** - 8-state lifecycle management
- **Pipeline Integration** - Trigger pipelines on status changes
- **Comment Sync** - Bidirectional comment synchronization
- **Label Mapping** - Priority/status/custom label translation
- **Webhook Support** - HTTP callbacks for external integrations
- **Telemetry** - Full observability with metrics

---

## Quick Start

### 1. Configure GitLab Token

Edit `.envrc.local` and add your GitLab Personal Access Token:

```bash
# .envrc.local
export GITLAB_TOKEN="glpat-xxxxxxxxxxxxxxxxxxxxx"
export GITLAB_PROJECT_ID="your-group/your-project"
export GITLAB_ENABLED="true"
export GITLAB_AUTO_SYNC="true"
```

**Token Permissions Required**:
- `api` - Full API access
- `read_repository` - Read repository
- `write_repository` - Write to repository (for MR linking)

### 2. Reload Environment

```bash
direnv allow
# or
source .envrc.local
```

### 3. Verify Configuration

```bash
# Test sync with dry-run
mix issues sync gitlab --dry-run

# If successful, perform actual sync
mix issues sync gitlab
```

---

## Configuration Reference

### Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `GITLAB_TOKEN` | (required) | GitLab Personal Access Token |
| `GITLAB_PROJECT_ID` | `prismatic/platform` | GitLab project path (group/project) |
| `GITLAB_ENABLED` | `true` | Enable/disable GitLab integration |
| `GITLAB_AUTO_SYNC` | `true` | Auto-sync on issue completion |
| `GITLAB_API_BASE` | `https://gitlab.com/api/v4` | GitLab API endpoint |
| `GITLAB_SYNC_INTERVAL` | `300000` | Auto-sync interval (ms) |

### Application Configuration

```elixir
# config/runtime.exs
config :prismatic, Prismatic.Issues.Adapters.GitLab,
  enabled: true,
  token: System.get_env("GITLAB_TOKEN"),
  project_id: "your-group/your-project",
  label_mapping: %{
    architecture: "type::architecture",
    implementation: "type::implementation",
    testing: "type::testing",
    bug: "type::bug"
  }
```

---

## CLI Commands

### Extract Issues

```bash
# From file
mix issues extract path/to/spec.md

# From stdin
cat spec.md | mix issues extract

# With options
mix issues extract spec.md --mode hybrid --auto-start
```

### List Issues

```bash
# All issues
mix issues list

# Filter by status
mix issues list --status in_progress

# Filter by priority
mix issues list --priority p1

# Filter by labels
mix issues list --labels architecture,testing
```

### Manage Issues

```bash
# Start working on issue
mix issues start L1.2.3

# Update progress
mix issues progress L1.2.3 75

# Complete issue
mix issues complete L1.2.3

# Show details
mix issues show L1.2.3
```

### Sync to GitLab

```bash
# Sync all issues
mix issues sync gitlab

# Dry-run (preview)
mix issues sync gitlab --dry-run

# Verbose output
mix issues sync gitlab --verbose
```

### Reports

```bash
# Text report
mix issues report

# Markdown report
mix issues report --format markdown

# JSON report
mix issues report --format json

# Statistics
mix issues stats
```

---

## API Usage

### Elixir API

```elixir
alias Prismatic.Issues

# Extract issues from text
{:ok, issues} = Issues.extract("""
1. Create user authentication
 1.1 Design auth schema
 1.2 Implement login endpoint
""")

# Start working on issue
{:ok, issue} = Issues.start_issue("L1.1")

# Update progress
{:ok, issue} = Issues.update_progress("L1.1", 50)

# Complete issue
{:ok, issue} = Issues.complete_issue("L1.1")

# Sync to GitLab
{:ok, results} = Issues.sync(:gitlab)
# => %{created: 2, updated: 1, closed: 0, errors: []}
```

### Direct Adapter Usage

```elixir
alias Prismatic.Issues.Adapters.GitLab

# Create single issue
{:ok, external_info} = GitLab.create(issue)

# Update issue
{:ok, response} = GitLab.update(issue)

# Close issue
{:ok, :closed} = GitLab.close(issue)

# Add comment
{:ok, response} = GitLab.add_comment(issue, "Status update: 50% complete")

# Fetch from GitLab
{:ok, issue} = GitLab.fetch("123")

# List remote issues
{:ok, issues} = GitLab.list_remote(state: "opened", per_page: 100)
```

---

## Issue Lifecycle

### State Machine

```
     ┌─────────┐    start    ┌─────────────┐   submit_review   ┌────────────┐
     │  todo   │ ──────────> │ in_progress │ ────────────────> │   review   │
     └────┬────┘             └──────┬──────┘                   └─────┬──────┘
          │                         │                                │
          │                         │ block                         │ approve
          │                    ┌────▼────┐                     ┌────▼────┐
          │                    │ blocked │                     │  done   │
          │                    └────┬────┘                     └─────────┘
          │                         │ unblock
          │                    ┌────▼────┐
          │                    │  ready  │ ─────┐
          └────────────────────┼─────────┘      │ start
                               └────────────────┘
```

### Status Events

| Event | From | To | Description |
|-------|------|-----|-------------|
| `start` | todo | in_progress | Begin working |
| `block` | in_progress | blocked | Blocked by dependency |
| `unblock` | blocked | ready | Blockers resolved |
| `submit_review` | in_progress | review | Submit for review |
| `approve` | review | done | Review approved |
| `reject` | review | in_progress | Review rejected |
| `complete` | in_progress | done | Direct completion |
| `cancel` | any | cancelled | Cancel issue |
| `reopen` | cancelled | todo | Reopen issue |

---

## Label Mapping

### Default Mappings

| Internal Label | GitLab Label |
|----------------|--------------|
| `architecture` | `type::architecture` |
| `implementation` | `type::implementation` |
| `testing` | `type::testing` |
| `documentation` | `type::documentation` |
| `bug` | `type::bug` |
| `enhancement` | `type::enhancement` |
| `osint` | `domain::osint` |
| `compliance` | `domain::compliance` |
| `quality` | `domain::quality` |

### Priority Labels

| Internal | GitLab |
|----------|--------|
| `p0` | `priority::critical` |
| `p1` | `priority::high` |
| `p2` | `priority::medium` |
| `p3` | `priority::low` |

### Custom Mappings

Add custom mappings in configuration:

```elixir
config :prismatic, Prismatic.Issues.Adapters.GitLab,
  label_mapping: %{
    my_custom_label: "custom::my-label",
    frontend: "domain::frontend",
    backend: "domain::backend"
  }
```

---

## Automatic Enforcement

### Pre-Commit Hook Integration

The platform includes automatic GitLab sync enforcement:

```bash
# Install enforcement hook
./scripts/setup-gitlab-enforcement.sh
```

This adds a pre-commit hook that:
1. Checks for completed issues
2. Syncs to GitLab automatically
3. Updates issue references in commit messages

### Workflow Integration

GitLab sync is integrated into standard workflows:

- **Issue Completion**: Auto-sync when issues are marked done
- **Session End**: Sync all modified issues
- **Quality Gates**: Include GitLab sync in quality checks

---

## AIAD Agent Integration

### Issue Tracking Specialist

```
/orchestrate "Issue Tracking Specialist: Sync all issues to GitLab"
```

### Available Commands

```
/issues extract <file>     # Extract issues from file
/issues list               # List all issues
/issues sync gitlab        # Sync to GitLab
/issues report             # Generate report
```

---

## Troubleshooting

### Common Issues

#### Token Invalid

```
Error: 401 Unauthorized
```

**Solution**: Verify your GitLab token has the required permissions:
- Go to GitLab > Settings > Access Tokens
- Create token with `api` scope
- Update `GITLAB_TOKEN` in `.envrc.local`

#### Project Not Found

```
Error: 404 Not Found
```

**Solution**: Verify project path:
- Format: `group/project` or `user/project`
- Check you have access to the project
- Update `GITLAB_PROJECT_ID`

#### Rate Limiting

```
Error: 429 Too Many Requests
```

**Solution**:
- Increase `GITLAB_SYNC_INTERVAL`
- Use batch operations
- Implement retry with backoff

### Debug Mode

Enable verbose logging:

```elixir
# config/dev.exs
config :logger, level: :debug
```

```bash
# Run with debug
MIX_LOG_LEVEL=debug mix issues sync gitlab
```

---

## Metrics & Telemetry

### Events Emitted

| Event | Description |
|-------|-------------|
| `[:prismatic, :issues, :created]` | Issue created |
| `[:prismatic, :issues, :updated]` | Issue updated |
| `[:prismatic, :issues, :completed]` | Issue completed |
| `[:prismatic, :issues, :synced]` | GitLab sync complete |
| `[:prismatic, :issues, :sync_error]` | Sync error |

### Metrics

- `prismatic.issues.total` - Total issue count
- `prismatic.issues.completed` - Completed issues
- `prismatic.issues.sync.duration` - Sync duration
- `prismatic.issues.sync.success` - Successful syncs
- `prismatic.issues.sync.errors` - Sync errors

---

## Best Practices

1. **Granular Issues** - Keep issues small (≤30 min estimated)
2. **Clear Dependencies** - Explicit dependency relationships
3. **Regular Syncs** - Sync frequently to keep GitLab updated
4. **Progress Updates** - Update progress as work progresses
5. **Proper Labels** - Use consistent label taxonomy
6. **Hierarchical IDs** - Use L1.2.3 format for organization

---

## Related Documentation

- **[CLAUDE.md](../CLAUDE.md)** - Main platform documentation
- **[AGENT_REGISTRY.md](../.claude/AGENT_REGISTRY.md)** - Agent catalog
- **[COMMAND_REGISTRY.md](../.claude/COMMAND_REGISTRY.md)** - Command reference
- **[Issues Module](../apps/prismatic/lib/prismatic/issues.ex)** - Source code

---

**Built with ARCHER SUPREME Authority** - Enterprise GitLab Integration for Prismatic Platform

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
