
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/gitlab-enforce`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# GitLab Enforcement Command

**Command**: `/gitlab-enforce`
**Agent**: `brutal-gitlab-enforcer`
**Classification**: COSMIC CLEARANCE - ABSOLUTE AUTHORITY
**Usage**: Force GitLab enforcement operations

---

## Command Specification

```yaml
command-spec:
  id: "gitlab-enforce"
  name: "/gitlab-enforce"
  command: gitlab-enforce
  agent: brutal-gitlab-enforcer
  classification: COSMIC_CLEARANCE
  authority: ABSOLUTE

  actions:
    - install     # Install brutal enforcement system
    - status      # Show enforcement status and compliance
    - audit       # Run compliance audit and find orphaned operations
    - emergency   # Create emergency issues for orphaned operations
    - validate    # Validate GitLab configuration and connectivity
    - configure   # Setup enforcement configuration
    - override    # Create emergency override (1-hour timeout)
    - monitor     # Real-time monitoring dashboard
    - test        # Test enforcement pipeline
    - disable     # Temporarily disable enforcement (emergency only)

  parameters:
    scope:
      - all         # All operations (default)
      - commands    # AIAD commands only
      - git         # Git operations only
      - agents      # Agent operations only
      - session     # Session context operations only

    mode:
      - brutal      # Full brutal enforcement (default)
      - standard    # Standard enforcement without auto-creation
      - audit       # Audit mode (report only, no blocking)

    priority:
      - immediate   # Execute immediately
      - scheduled   # Schedule for next maintenance window
      - background  # Execute in background

  options:
    - force       # Force execution even if conflicts detected
    - dry-run     # Show what would be done without executing
    - verbose     # Detailed output
    - quiet       # Minimal output
    - emergency   # Emergency protocol activation

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Usage Examples

### Installation & Setup

```bash
# Install brutal enforcement system
/gitlab-enforce install --mode brutal --scope all

# Setup configuration interactively
/gitlab-enforce configure

# Validate configuration
/gitlab-enforce validate --verbose
```

### Status & Monitoring

```bash
# Check enforcement status
/gitlab-enforce status

# Run compliance audit
/gitlab-enforce audit --scope all --verbose

# Real-time monitoring
/gitlab-enforce monitor
```

### Emergency Operations

```bash
# Create emergency override (1-hour timeout)
/gitlab-enforce override --emergency "GitLab API outage - critical production fix"

# Emergency issue creation for orphaned operations
/gitlab-enforce emergency --scope git --priority immediate

# Disable enforcement temporarily (emergency only)
/gitlab-enforce disable --emergency --duration 30min
```

### Testing & Validation

```bash
# Test enforcement pipeline
/gitlab-enforce test --scope commands --dry-run

# Validate specific operation type
/gitlab-enforce validate --scope agents --verbose
```

---

## Action Descriptions

### `install`
**Purpose**: Install and configure brutal enforcement system
**Requirements**: GitLab token and project ID configured
**Actions**:
- Install pre-commit hooks
- Deploy enforcement modules
- Setup AIAD interceptors
- Configure monitoring
- Run validation tests

### `status`
**Purpose**: Display current enforcement status and compliance metrics
**Output**:
- Enforcement configuration status
- Recent compliance statistics
- GitLab API connectivity
- Hook installation status
- Performance metrics

### `audit`
**Purpose**: Run comprehensive compliance audit
**Actions**:
- Scan all recent operations
- Identify orphaned operations without issues
- Check GitLab issue references
- Generate compliance report
- Recommend corrective actions

### `emergency`
**Purpose**: Handle emergency scenarios and orphaned operations
**Actions**:
- Create emergency issues for orphaned operations
- Generate emergency override codes
- Execute emergency protocols
- Handle GitLab API outages
- Restore operation continuity

### `validate`
**Purpose**: Validate GitLab configuration and enforcement pipeline
**Checks**:
- GitLab API connectivity
- Token permissions
- Project accessibility
- Hook installation
- Module compilation

### `configure`
**Purpose**: Setup and configure enforcement system
**Configuration**:
- GitLab token and project
- Enforcement modes and scopes
- Notification settings
- Performance thresholds
- Emergency protocols

### `override`
**Purpose**: Create emergency override for critical situations
**Restrictions**:
- 1-hour timeout (auto-expires)
- Audit trail required
- Emergency justification mandatory
- Limited to critical scenarios

### `monitor`
**Purpose**: Real-time enforcement monitoring dashboard
**Metrics**:
- Issue creation rate
- Enforcement success rate
- Operation compliance
- GitLab API performance
- Emergency override usage

### `test`
**Purpose**: Test enforcement pipeline without affecting operations
**Tests**:
- Mock command interception
- Mock issue creation
- Hook execution validation
- API connectivity
- Performance benchmarks

### `disable`
**Purpose**: Temporarily disable enforcement (emergency only)
**Restrictions**:
- Emergency scenarios only
- Maximum 30 minutes
- Requires emergency justification
- Auto-re-enables after timeout

---

## Command Flow Examples

### Installation Flow

```bash
/gitlab-enforce install
```

**Agent Execution**:
1. Verify prerequisites (GitLab token, project)
2. Install pre-commit hook (`.git/hooks/pre-commit`)
3. Deploy enforcement modules
4. Setup AIAD command interceptors
5. Create monitoring scripts
6. Run validation tests
7. Display installation summary

### Status Check Flow

```bash
/gitlab-enforce status --verbose
```

**Agent Output**:
```
🚨 BRUTAL GITLAB ENFORCEMENT - STATUS REPORT
=============================================

📋 Configuration:
   GITLAB_ENFORCEMENT_ENABLED: true
   GITLAB_BRUTAL_MODE: true
   GITLAB_PROJECT_ID: korczis/prismatic-platform
   GITLAB_TOKEN: configured ✓

🔧 Installation Status:
   Pre-commit hook: INSTALLED ✓
   Enforcement modules: DEPLOYED ✓
   AIAD interceptors: ACTIVE ✓
   Monitoring: RUNNING ✓

📊 Recent Compliance (Last 50 operations):
   Operations enforced: 48/50 (96%)
   Issues created: 43
   Emergency overrides: 0
   Orphaned operations: 2

⚡ Performance Metrics:
   Avg issue creation time: 3.2s
   GitLab API success rate: 99.8%
   Hook execution time: 2.1s

🚨 Issues Detected:
   - 2 orphaned git commits without issue references
   - Recommend running: /gitlab-enforce emergency --scope git
```

### Emergency Protocol Flow

```bash
/gitlab-enforce emergency --scope git --priority immediate
```

**Agent Execution**:
1. Scan git history for orphaned commits
2. Identify commits without GitLab issue references
3. Create emergency issues for each orphaned commit
4. Link commits to new issues retroactively
5. Update compliance statistics
6. Generate emergency report

### Override Creation Flow

```bash
/gitlab-enforce override --emergency "GitLab API outage during critical production deployment"
```

**Agent Execution**:
1. Validate emergency justification
2. Generate emergency override code
3. Set 1-hour expiration timer
4. Create audit log entry
5. Display override instructions
6. Setup automatic re-enabling

---

## Integration Points

### AIAD Command Interception

**Automatic Integration**:
- All AIAD commands are intercepted
- Issue creation enforced before execution
- Results linked to issues after completion
- Compliance tracked in real-time

### Git Hook Integration

**Pre-commit Enforcement**:
- Every commit checked for issue references
- Orphaned commits get emergency issues
- Automatic commit message updates
- Performance optimized (<15 seconds)

### MCP Blackboard Coordination

**Distributed Operations**:
- Share enforcement status across MCP network
- Coordinate issue creation across instances
- Sync compliance metrics
- Replicate enforcement patterns

---

## Error Handling

### GitLab API Failures

**Scenario**: GitLab API returns 500 error
**Response**:
```
❌ GitLab API unavailable (HTTP 500)
🔄 Retrying in 30 seconds...
🚨 Operations BLOCKED until API recovers
💾 Storing operations in emergency queue
📊 Queue size: 5 operations
```

### Token Expiration

**Scenario**: GitLab token expired (401)
**Response**:
```
❌ GitLab token expired
🚫 ALL operations BLOCKED
🔧 Update token: export GITLAB_TOKEN="new-token"
📋 Or configure: /gitlab-enforce configure
🚨 No emergency bypass available for invalid credentials
```

### Project Not Found

**Scenario**: GitLab project returns 404
**Response**:
```
❌ GitLab project not found: korczis/prismatic-platform
🔍 Verify project exists: https://gitlab.com/korczis/prismatic-platform
🔧 Update project: export GITLAB_PROJECT_ID="correct/project"
📋 Or configure: /gitlab-enforce configure
```

---

## Security Considerations

### Token Security

**Protection Measures**:
- Tokens never logged in plain text
- Environment variable storage only
- Automatic token validation
- Secure API communication (HTTPS only)

### Override Security

**Emergency Override Protection**:
- 1-hour maximum duration
- Automatic expiration (no manual disable needed)
- Complete audit trail
- Justification required
- Usage monitoring and alerts

### Operation Security

**Enforcement Security**:
- All enforcement actions logged
- Tampering detection
- Hook integrity verification
- Module signature validation

---

## Performance Optimization

### Caching Strategy

**Issue Cache**:
- Recently created issues cached locally
- Duplicate prevention
- Fast lookup for related operations
- Cache invalidation on GitLab updates

### API Optimization

**GitLab API Efficiency**:
- Batch operations where possible
- Rate limit compliance
- Connection pooling
- Intelligent retry with backoff

### Hook Optimization

**Git Hook Performance**:
- Lazy loading of enforcement modules
- Parallel API calls where safe
- Minimal file system operations
- Optimized regex patterns

---

## Maintenance Procedures

### Regular Maintenance

**Daily Tasks**:
- Check compliance statistics
- Monitor API performance
- Review emergency override usage
- Validate hook functionality

**Weekly Tasks**:
- Audit orphaned operations
- Update enforcement patterns
- Review performance metrics
- Test disaster recovery

### Incident Response

**GitLab Outage Response**:
1. Detect API unavailability
2. Switch to emergency mode
3. Queue operations locally
4. Monitor for recovery
5. Restore queued operations
6. Validate system integrity

---

**Authority**: ARCHER SUPREME - ABSOLUTE ENFORCEMENT
**Classification**: COSMIC CLEARANCE
**Implementation**: Zero Exceptions - Zero Bypasses

*"Brutal enforcement ensures perfect compliance."*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
