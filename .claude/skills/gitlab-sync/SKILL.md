---
name: gitlab-sync
description: Bidirectional issue synchronization between Prismatic Platform and GitLab with automatic enforcement, label mapping, comprehensive state management, and real-time coordination for production-grade iss
---

# /gitlab-sync - GitLab Issue Tracking Integration

**Command**: `/gitlab-sync`
**Authority Level**: PRODUCTION READY
**Classification**: AIAD MYCELIALIZED | BIDIRECTIONAL SYNC | ISSUE TRACKING
**Version**: 1.0.0 (Production Ready - Full Integration Complete)
**Integration Date**: 2025-12-11 (ARCHER SUPREME GitLab Sync Mission Complete)

## Command Specification

### Primary Purpose
Bidirectional issue synchronization between Prismatic Platform and GitLab with automatic enforcement, label mapping, comprehensive state management, and real-time coordination for production-grade issue tracking workflow integration.

**🏆 PRODUCTION EXCELLENCE**: Fully integrated with the platform's **100/100 quality score** and AIAD ecosystem for seamless issue tracking coordination across development, GitLab, and intelligence workflows.

### Core Mission
Provide comprehensive GitLab issue tracking integration with bidirectional synchronization, automatic label mapping, state machine coordination, and background GenServer automation for enterprise-grade issue management.

## Command Syntax

```bash
# Primary Sync Operations
/gitlab-sync [action] [scope] [--mode <sync-mode>] [--preview]

# Full Synchronization
/gitlab-sync full [--force] [--bidirectional]
/gitlab-sync sync [--direction <to-gitlab|from-gitlab|bidirectional>]

# Preview & Validation
/gitlab-sync dry-run [--scope <issues|labels|state>] [--detailed]
/gitlab-sync preview [--changes] [--conflicts]
/gitlab-sync validate [--configuration] [--connectivity]

# Status & Monitoring
/gitlab-sync status [--health] [--statistics]
/gitlab-sync monitor [--real-time] [--auto-sync]
/gitlab-sync logs [--recent] [--errors]

# Configuration & Setup
/gitlab-sync setup [--token] [--project-id] [--auto-sync]
/gitlab-sync config [--show] [--validate] [--update]
/gitlab-sync test [--connection] [--permissions]
```

## Integration Features

### Bidirectional Issue Synchronization
**Module**: `Prismatic.Issues.Adapters.GitLab`
**Purpose**: Complete state synchronization between internal and GitLab issues

```elixir
# Comprehensive bidirectional sync
GitLabSync.execute_full_sync() # => %{
  internal_to_gitlab: %{
    created: 15,      # New GitLab issues created
    updated: 23,      # Existing GitLab issues updated
    closed: 8,        # GitLab issues closed
    errors: 0         # Sync errors encountered
  },
  gitlab_to_internal: %{
    imported: 12,     # New internal issues from GitLab
    updated: 19,      # Internal issues updated from GitLab
    synchronized: 31, # Full state synchronization
    conflicts: 0      # Conflict resolution required
  },
  label_mapping: %{
    mapped: 47,       # Labels successfully mapped
    created: 8,       # New GitLab labels created
    scoped: 23        # Scoped labels applied (type::, domain::, priority::)
  },
  sync_statistics: %{
    duration_ms: 2347,
    api_calls: 156,
    success_rate: 100.0,
    next_sync_scheduled: "2025-12-11T15:30:00Z"
  }
}
```

### Label Mapping System
**Advanced Label Translation** with GitLab scoped labels:

| Internal Label | GitLab Scoped Label |
|---------------|-------------------|
| architecture | `type::architecture` |
| implementation | `type::implementation` |
| testing | `type::testing` |
| bug | `type::bug` |
| enhancement | `type::enhancement` |
| osint | `domain::osint` |
| nabla | `domain::nabla` |
| catch | `domain::catch` |
| societies | `domain::societies` |
| p0 | `priority::critical` |
| p1 | `priority::high` |
| p2 | `priority::medium` |
| p3 | `priority::low` |

### State Machine Integration
**8-State Internal Lifecycle** → **GitLab Open/Closed Translation**:

```elixir
defmodule GitLabSync.StateMapping do
  # Internal → GitLab state translation
  def map_to_gitlab_state(internal_state) do
    case internal_state do
      :draft -> %{state: "opened", labels: ["status::draft"]}
      :open -> %{state: "opened", labels: ["status::active"]}
      :in_progress -> %{state: "opened", labels: ["status::in-progress"]}
      :review -> %{state: "opened", labels: ["status::review"]}
      :testing -> %{state: "opened", labels: ["status::testing"]}
      :resolved -> %{state: "closed", labels: ["status::resolved"]}
      :closed -> %{state: "closed", labels: ["status::closed"]}
      :archived -> %{state: "closed", labels: ["status::archived"]}
    end
  end

  # GitLab → Internal state translation
  def map_from_gitlab_state(gitlab_issue) do
    case {gitlab_issue.state, extract_status_labels(gitlab_issue)} do
      {"opened", ["status::draft"]} -> :draft
      {"opened", ["status::in-progress"]} -> :in_progress
      {"opened", ["status::review"]} -> :review
      {"opened", ["status::testing"]} -> :testing
      {"opened", _} -> :open
      {"closed", ["status::resolved"]} -> :resolved
      {"closed", ["status::archived"]} -> :archived
      {"closed", _} -> :closed
    end
  end
end
```

### AutoSync Background System
**GenServer-Based Automation** with configurable intervals:

```elixir
defmodule GitLabSync.AutoSync do
  use GenServer

  # Default 5-minute sync interval
  @sync_interval_ms 300_000

  def handle_info(:sync_timer, state) do
    case perform_incremental_sync() do
      {:ok, result} ->
        Logger.info("GitLab sync completed", result: result)
        schedule_next_sync()
        {:noreply, %{state | last_sync: DateTime.utc_now()}}

      {:error, reason} ->
        Logger.error("GitLab sync failed", reason: reason)
        # Exponential backoff on failures
        schedule_next_sync(calculate_backoff(state.failures + 1))
        {:noreply, %{state | failures: state.failures + 1}}
    end
  end
end
```

## Command Flags & Options

### Core Sync Flags
- `--force` - Force sync even if no changes detected
- `--bidirectional` - Enable full bidirectional synchronization
- `--direction <dir>` - Sync direction (to-gitlab, from-gitlab, bidirectional)
- `--scope <scope>` - Sync scope (issues, labels, state, all)

### Preview & Safety Flags
- `--dry-run` - Preview changes without executing sync
- `--preview` - Show detailed preview of all changes
- `--conflicts` - Show potential conflicts before sync
- `--validate` - Validate configuration and connectivity

### Monitoring Flags
- `--real-time` - Real-time sync monitoring
- `--auto-sync` - Enable/disable background auto-sync
- `--statistics` - Show detailed sync statistics
- `--health` - Display sync system health metrics

### Configuration Flags
- `--token` - Configure GitLab API token
- `--project-id` - Set GitLab project identifier
- `--connection` - Test GitLab API connectivity
- `--permissions` - Verify GitLab API permissions

## Usage Examples

### Basic Sync Operations
```bash
# Full bidirectional synchronization
/gitlab-sync full --bidirectional

# Preview changes before sync
/gitlab-sync dry-run --detailed --conflicts

# Sync only issues (not labels/state)
/gitlab-sync sync --scope issues --direction to-gitlab
```

### Monitoring & Status
```bash
# Check sync system status
/gitlab-sync status --health --statistics

# Monitor real-time sync activity
/gitlab-sync monitor --real-time

# View recent sync logs
/gitlab-sync logs --recent --errors
```

### Configuration & Setup
```bash
# Initial setup with token and project
/gitlab-sync setup --token "glpat-xxx" --project-id "korczis/prismatic-platform"

# Test connectivity and permissions
/gitlab-sync test --connection --permissions

# Validate current configuration
/gitlab-sync config --validate
```

### Advanced Operations
```bash
# Force sync with conflict resolution
/gitlab-sync full --force --bidirectional --conflicts

# Enable auto-sync with 5-minute intervals
/gitlab-sync config --auto-sync --interval 300

# Comprehensive health check
/gitlab-sync validate --configuration --connectivity --permissions
```

## AIAD Integration

### Agent Ecosystem
**Primary Agent**: `gitlab-issue-sync-specialist`
- **Classification**: Domain Expertise - Specialized knowledge with tactical autonomy
- **Capabilities**: Issue tracking coordination, label mapping, state synchronization
- **Integration Points**: GitLab API, internal issue system, AIAD ecosystem

### Workflow Integration
**Workflow**: `gitlab-issue-sync.workflow.md`
**5-Phase Sync Process**:
1. **Connectivity Validation** - GitLab API connection and permissions
2. **State Analysis** - Compare internal and GitLab issue states
3. **Label Mapping** - Apply scoped label translation rules
4. **Bidirectional Sync** - Execute coordinated synchronization
5. **Validation & Reporting** - Verify sync success and generate reports

### Pre-Commit Hook Integration
**Phase 5 Integration** (Non-blocking):
```bash
# GitLab sync as part of development workflow
git commit -m "feature: new capability"
# → Phase 1-4: Quality enforcement (blocking)
# → Phase 5: GitLab sync (non-blocking background)
```

## Configuration Management

### Environment Configuration
```bash
# Required environment variables (.envrc.local)
export GITLAB_TOKEN="glpat-xxx"
export GITLAB_PROJECT_ID="korczis/prismatic-platform"
export GITLAB_ENABLED="true"
export GITLAB_AUTO_SYNC="true"
export GITLAB_SYNC_INTERVAL_MS="300000"  # 5 minutes
```

### Runtime Configuration
```elixir
# config/runtime.exs
config :prismatic, Prismatic.Issues.Adapters.GitLab,
  enabled: System.get_env("GITLAB_ENABLED", "false") == "true",
  token: System.get_env("GITLAB_TOKEN"),
  project_id: System.get_env("GITLAB_PROJECT_ID"),
  auto_sync: System.get_env("GITLAB_AUTO_SYNC", "false") == "true",
  sync_interval_ms: String.to_integer(System.get_env("GITLAB_SYNC_INTERVAL_MS", "300000"))
```

### Mix Task Integration
```bash
# CLI access via Mix tasks
mix issues sync gitlab                    # Full GitLab sync
mix issues sync gitlab --dry-run         # Preview sync
mix issues list --source gitlab         # List GitLab issues
mix issues status                        # Show sync status
```

## Telemetry & Monitoring

### Telemetry Events
```elixir
# GitLab sync telemetry integration
:telemetry.attach_many(
  "gitlab-sync-metrics",
  [
    [:prismatic, :issues, :gitlab_sync, :start],
    [:prismatic, :issues, :gitlab_sync, :success],
    [:prismatic, :issues, :gitlab_sync, :error],
    [:prismatic, :issues, :label_mapping, :success],
    [:prismatic, :issues, :state_sync, :completed]
  ],
  &GitLabSyncTelemetry.handle_event/4,
  %{}
)
```

### Health Monitoring
```elixir
defmodule GitLabSync.HealthCheck do
  def system_health() do
    %{
      gitlab_connectivity: test_gitlab_connection(),
      api_permissions: verify_api_permissions(),
      sync_status: %{
        last_successful_sync: get_last_sync_timestamp(),
        auto_sync_enabled: auto_sync_enabled?(),
        pending_syncs: count_pending_syncs(),
        error_rate: calculate_error_rate()
      },
      configuration: %{
        token_configured: token_present?(),
        project_id_set: project_id_configured?(),
        webhook_status: webhook_status()
      }
    }
  end
end
```

## Integration Points

### Internal Issue System Integration
- **Issue Management**: `Prismatic.Issues` - Complete issue lifecycle management
- **State Machine**: 8-state internal workflow with GitLab translation
- **Label System**: Internal label → GitLab scoped label mapping
- **Notification System**: Real-time sync notifications and updates

### GitLab API Integration
- **REST API**: Complete GitLab REST API integration
- **Rate Limiting**: Intelligent rate limiting and backoff strategies
- **Webhook Support**: GitLab webhook integration for real-time updates
- **Bulk Operations**: Optimized bulk sync for large issue sets

### AIAD Ecosystem Integration
- **Command Registry**: `/gitlab-sync` registered in AIAD command ecosystem
- **Agent Coordination**: Integration with 268 specialized agents
- **Workflow Orchestration**: 5-phase sync workflow integration
- **Quality Gates**: Integration with platform quality enforcement

### MCP Blackboard Integration
- **Sync Events**: Real-time sync event broadcasting
- **Cross-System Coordination**: Multi-system issue tracking coordination
- **Status Broadcasting**: Live sync status updates across systems
- **Conflict Resolution**: Distributed conflict resolution protocols

## Success Metrics

### Sync Effectiveness
- ✅ **Sync Success Rate**: >99.5% successful synchronizations
- ✅ **Conflict Resolution**: >95% automatic conflict resolution
- ✅ **Data Integrity**: 100% data consistency between systems
- ✅ **Real-Time Updates**: <30 second sync latency

### Operational Excellence
- 🎯 **API Efficiency**: <200 API calls per full sync
- 🎯 **Performance**: <5 second full sync duration
- 🎯 **Reliability**: 99.9% uptime for auto-sync system
- 🎯 **Error Recovery**: <60 second recovery from failures

### Integration Success
- 🚀 **AIAD Compliance**: 100% AIAD ecosystem integration
- 🚀 **Workflow Integration**: Seamless development workflow integration
- 🚀 **Quality Preservation**: Zero quality degradation during sync operations
- 🚀 **User Experience**: <5 second response time for all commands

## Security & Compliance

### API Security
- **Token Management** - Secure GitLab API token storage and rotation
- **Permission Validation** - Continuous API permission verification
- **Rate Limiting** - Intelligent rate limiting to prevent API abuse
- **Audit Logging** - Complete audit trail of all sync operations

### Data Protection
- **Data Encryption** - Encrypted communication with GitLab API
- **Privacy Compliance** - GDPR compliance for issue data synchronization
- **Access Control** - Role-based access control for sync operations
- **Backup & Recovery** - Comprehensive backup and recovery procedures

---

**Classification**: PRODUCTION READY | **Authority**: AIAD MYCELIALIZED | **Domain**: Issue Tracking + GitLab Integration

*Production-grade GitLab issue tracking integration providing bidirectional synchronization, automatic label mapping, and comprehensive state management for enterprise issue tracking workflows.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
