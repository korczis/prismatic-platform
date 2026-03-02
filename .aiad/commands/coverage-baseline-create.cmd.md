# /coverage-baseline-create Command

**ARCHER SUPREME Baseline Management** - Real baseline creation with GitLab artifact storage and
branch-specific tracking.

`command-spec yaml id: "coverage-baseline-create" name: "/coverage-baseline-create" agent: "coverage-enforcement-supreme" version: "1.0.0" priority: "high" description: "Create new coverage baseline from current state with GitLab storage" parameters: - name: "branch" type: "string" required: false description: "Target branch for baseline (defaults to current branch)" - name: "force" type: "boolean" required: false default: false description: "Force overwrite existing baseline" - name: "upload-gitlab" type: "boolean" required: false default: true description: "Upload baseline to GitLab artifacts" - name: "comment" type: "string" required: false description: "Comment describing baseline creation reason" execution: mix_task: "coverage.enforce" timeout: 120 working_dir: "." parameter_mapping: branch: "--branch" force: "--force" upload-gitlab: "--publish-gitlab" comment: "--comment" base_args: ["--create-baseline"] success_criteria: - "baseline_created" - "coverage_measured" - "gitlab_upload_successful" error_handling: - measurement_failure: "abort" - gitlab_upload_failure: "continue_local" - existing_baseline_conflict: "require_force"`

## Real Implementation

### Baseline Creation Process 1. **Measure Current Coverage**: Execute `mix test --cover` 2. **Parse
Coverage Data**: Extract percentage, lines, files 3. **Store Locally**: ETS table + local file
backup 4. **Upload to GitLab**: Create artifacts with metadata 5. **Verify Storage**:
Read-after-write verification

### GitLab Artifact Structure

```json
{
  "baseline": {
    "branch": "main",
    "commit_sha": "abc123f7890",
    "coverage_percentage": 83.4,
    "lines_covered": 4532,
    "lines_total": 5431,
    "created_at": "2025-12-14T12:30:00Z",
    "created_by": "coverage-enforcement-supreme",
    "comment": "Initial baseline after refactoring"
  },
  "metadata": {
    "platform": "prismatic-platform",
    "enforcer": "ARCHER-SUPREME",
    "version": "1.0.0",
    "verification": "read-after-write"
  }
}

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage Examples

### Basic Baseline Creation

```bash
# Create baseline for current branch
/coverage-baseline-create

# Create baseline for specific branch
/coverage-baseline-create --branch develop

# Force overwrite existing baseline
/coverage-baseline-create --force --comment "Post-refactoring baseline reset"
```

### Advanced Operations

```bash
# Create baseline without GitLab upload (local only)
/coverage-baseline-create --upload-gitlab false

# Create baseline with detailed comment
/coverage-baseline-create --comment "Baseline after major test suite overhaul - increased from 75% to 85%"
```

## Real Error Scenarios

### 1. Existing Baseline Conflict

```
❌ Baseline already exists for branch 'main'
📊 Existing: 83.4% (commit: def456a, created: 2025-12-10)
📊 Current:  85.6% (commit: abc123f)

Use --force to overwrite existing baseline
Exit Code: 1
```

### 2. GitLab Upload Failure

```
✅ Coverage measured: 85.6%
✅ Baseline created locally
❌ GitLab upload failed: 403 Forbidden
⚠️  Continuing with local baseline only

Exit Code: 0 (baseline created locally)
```

### 3. Coverage Measurement Failure

```
❌ Failed to measure coverage
❌ Tests failed: 3 failures, 42 total
❌ Cannot create baseline from failing tests

Fix test failures before creating baseline
Exit Code: 2
```

## Success Output

```
🎯 Creating coverage baseline...
📊 Measuring current coverage...
✅ Coverage: 85.6% (4532/5291 lines)
📝 Comment: Initial baseline after refactoring
✅ Baseline created locally
📤 Uploading to GitLab...
✅ GitLab artifact uploaded: artifacts/12345/baseline.json
✅ Verification: baseline readable from GitLab
📈 Baseline set: 85.6% for branch 'main'

Exit Code: 0
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
