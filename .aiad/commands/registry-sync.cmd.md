# Registry Sync Command

`command-spec yaml id: "registry-sync" name: "Registry Sync" command: "/registry-sync" version: "1.0.0" category: "ecosystem_management" classification: "maintenance" description: | Synchronizes AIAD registry documents with actual file system state. Detects drift between documented counts and actual agent/command counts, automatically updating all registry documents for consistency. authority: "supreme_registry_management" agent: "registry-auto-sync-coordinator" usage: basic: "/registry-sync" with_options: "/registry-sync [OPTIONS]" options: - name: "--status" description: "Show current sync status without making changes" default: false - name: "--comprehensive" description: "Force comprehensive sync with validation" default: false - name: "--history" description: "Show sync history" default: false - name: "--dry-run" description: "Show what would be changed without applying" default: false outputs: - updated_registry_documents - sync_status_report - drift_detection_log integration: agents: - registry-auto-sync-coordinator - evolution-orchestrator - gate-sentinel targets: - .claude/AGENT_REGISTRY.md - .claude/COMMAND_REGISTRY.md - CLAUDE.md - .aiad/agents/registry.jsonl mycelial: enabled: true propagation: - registry_update_events - count_change_announcements`

## Usage Examples

### Basic Sync

```bash
# Perform registry synchronization
/registry-sync

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

### Check Status Only

```bash
# View current state without changes
/registry-sync --status
```

### Comprehensive Sync

```bash
# Force full validation and sync
/registry-sync --comprehensive
```

### Dry Run

```bash
# See what would change
/registry-sync --dry-run
```

## Sync Process

1. **Count Phase** - Count agents: `find .aiad/agents -name '*.agent.md' | wc -l` - Count commands: `find .aiad/commands -name '*.cmd.md' | wc -l`

2. **Validate Phase** - Compare with documented counts - Calculate drift magnitude - Identify
affected documents

3. **Update Phase** - Update AGENT_REGISTRY.md - Update COMMAND_REGISTRY.md - Update CLAUDE.md -
Update registry.jsonl

4. **Verify Phase** - Re-count to confirm - Cross-check all documents - Log sync result

## Drift Detection

Reports detected drift:

```
Drift Detection Report
----------------------
Agents: 354 actual vs 343 documented (drift: +11)
Commands: 169 actual vs 169 documented (drift: 0)
Status: SYNC REQUIRED
```

## Safety Guarantees

- Atomic updates (all or nothing) - Rollback capability within 60 seconds - Audit trail for all
changes - No content modification, only counts

## Integration with /evolve

This command is automatically invoked by: - `/evolve --scope all` - Evolution registry-sync phase -
Post-agent-creation hooks

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
