# /coverage-enforce Command

**ARCHER SUPREME Coverage Enforcement** - Real-time test coverage enforcement with GitLab
integration and quality gate blocking.

`command-spec yaml id: "coverage-enforce" name: "/coverage-enforce" agent: "coverage-enforcement-supreme" version: "1.0.0" priority: "supreme" description: "Execute full coverage enforcement workflow with GitLab integration" parameters: - name: "mode" type: "string" required: false default: "full" description: "Enforcement mode: full, check-only, baseline-create, emergency-override" options: ["full", "check-only", "baseline-create", "emergency-override"] - name: "publish-gitlab" type: "boolean" required: false default: true description: "Publish results to GitLab (MR comments, artifacts)" - name: "analyze-trends" type: "boolean" required: false default: false description: "Include coverage trend analysis in results" - name: "emergency-reason" type: "string" required: false description: "Required reason for emergency override mode" - name: "threshold" type: "float" required: false default: 80.0 description: "Override default coverage threshold percentage" - name: "branch" type: "string" required: false description: "Override branch detection for baseline comparison" execution: mix_task: "coverage.enforce" timeout: 180 working_dir: "." parameter_mapping: mode: check-only: "--check-only" baseline-create: "--create-baseline" emergency-override: "--emergency-override" publish-gitlab: "--publish-gitlab" analyze-trends: "--analyze-trends" emergency-reason: "--reason" threshold: "--threshold" branch: "--branch" success_criteria: - "coverage_measured" - "enforcement_rules_applied" - "no_degradation_detected" - "gitlab_integration_successful" error_handling: - coverage_degradation: "block_execution" - gitlab_api_failure: "continue_local" - measurement_failure: "retry_once" integrations: quality_gates: true pre_commit_hooks: true gitlab_ci: true aiad_agents: true`

## Command Usage

### Basic Enforcement

```bash
# Full coverage enforcement workflow
/coverage-enforce

# Check coverage without enforcement
/coverage-enforce --mode check-only

# Create new baseline for current branch
/coverage-enforce --mode baseline-create

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

### Advanced Operations

```bash
# Emergency override with reason (critical fixes only)
/coverage-enforce --mode emergency-override --emergency-reason "Critical security fix CVE-2024-1234"

# Full enforcement with GitLab publishing and trends
/coverage-enforce --publish-gitlab --analyze-trends

# Custom threshold enforcement
/coverage-enforce --threshold 85.0

# Specific branch enforcement
/coverage-enforce --branch develop
```

### CI/CD Integration

```yaml
# GitLab CI pipeline integration
test_coverage_enforcement:
  stage: quality
  script:
    - /coverage-enforce --publish-gitlab --analyze-trends
  rules:
    - if: $CI_PIPELINE_SOURCE == "merge_request_event"
  artifacts:
    reports:
      coverage_report:
        coverage_format: cobertura
        path: coverage/cobertura.xml
```

## Real Implementation Details

### 1. Mix Task Execution - **Command**: `mix coverage.enforce` - **Implementation**:
`lib/mix/tasks/coverage.enforce.ex` - **Timeout**: 180 seconds for comprehensive coverage analysis -
**Exit Codes**: - `0`: Enforcement passed - `1`: Coverage degradation detected - `2`: Coverage
measurement failed - `3`: GitLab integration failed

### 2. Quality Gates Integration - **Module**: `Prismatic.Autoevolve.QualityGates` - **Gate
Weight**: 20% of overall quality score - **Blocking**: YES - Failed enforcement blocks commits -
**Integration**: Automatic inclusion in `mix quality.gates`

### 3. GitLab Integration - **API Calls**: Real GitLab API v4 integration - **Artifacts**: Coverage
data uploaded as GitLab artifacts - **MR Comments**: Automated coverage reports in merge requests -
**Variables**: Coverage metrics set as CI/CD variables

### 4. Pre-commit Enforcement - **Hook**: `.git/hooks/pre-commit` - **Execution**: Automatic before
every commit - **Blocking**: Prevents degrading commits from being created - **Override**: Emergency
override path available

## Error Scenarios & Handling

### 1. Coverage Degradation Detected

```
❌ Coverage: 82.1% (-1.5% from baseline)
❌ Enforcement: FAILED - Coverage degraded (not allowed)

💡 Suggestions:
   1. Write more tests to improve coverage
   2. Remove unused code
   3. Use --emergency-override for critical fixes

Exit Code: 1 (blocks commit/pipeline)
```

### 2. GitLab Integration Failure

```
⚠️  GitLab API Error: 401 Unauthorized
✅ Coverage: 85.6% (+2.3% from baseline)
✅ Enforcement: PASSED (local enforcement)
⚠️  GitLab publish failed (continuing with local baseline)

Exit Code: 0 (enforcement passed locally)
```

### 3. Measurement Failure

```
❌ Failed to measure coverage: mix test command failed
❌ Exit code 2: Test compilation errors

Retry attempt 1/1...
❌ Retry failed: persistent compilation issues

Exit Code: 2 (measurement failed)
```

## Success Scenarios

### 1. Coverage Improvement

```
✅ Coverage: 85.6% (+2.3% from baseline)
✅ Enforcement: PASSED - Coverage improved
📊 Trend: improving (+1.7% over 10 commits)
📤 Published to GitLab: MR comment + artifacts

Exit Code: 0
```

### 2. Coverage Maintained

```
✅ Coverage: 83.4% (0.0% from baseline)
✅ Enforcement: PASSED - Coverage maintained
📈 Baseline: 83.4% (commit: abc123f)

Exit Code: 0
```

### 3. Emergency Override

```
⚠️  Coverage: 82.1% (-1.5% from baseline)
⚠️  Enforcement: OVERRIDDEN - Emergency fix allowed
📝 Reason: Critical security fix CVE-2024-1234
📤 Override logged to GitLab for audit trail

Exit Code: 0 (override granted)
```

## Agent Coordination

This command coordinates with the Coverage Enforcement Supreme agent to:

1. **Execute Coverage Measurement**: Real `mix test --cover` execution 2. **Apply Enforcement
Rules**: Zero-tolerance degradation checking 3. **GitLab Integration**: Real API calls for artifacts
and comments 4. **Quality Gate Integration**: Real integration with quality system 5. **Audit
Trail**: Complete logging for compliance and debugging

## Dependencies

### Required Mix Tasks - `mix test --cover` (ExCoveralls) - `mix coverage.enforce` (Custom
implementation) - `mix quality.gates` (Quality system integration)

### Required Modules - `Prismatic.Autoevolve.CoverageEnforcement` -
`Prismatic.Autoevolve.GitLabWriteback` - `Prismatic.Autoevolve.QualityGates` - `Prismatic.Autoevolve.RealityArtifacts`

### Environment Variables - `GITLAB_TOKEN`: GitLab API authentication - `GITLAB_PROJECT_ID`: GitLab
project identifier - `CI_MERGE_REQUEST_IID`: GitLab MR context (CI only)

## Testing Strategy

### 1. Unit Tests - Coverage measurement accuracy - Enforcement rule logic - GitLab API integration
- Error handling scenarios

### 2. Integration Tests - Full workflow testing - GitLab API real calls (sandbox) - Quality gates
integration - Pre-commit hook testing

### 3. E2E Tests - Commit workflow testing - Pipeline integration testing - Emergency override
testing - Baseline management testing

---

**ARCHER SUPREME Authority**: ULTIMATE **Zero Simulation**: REAL implementation only **Production
Ready**: YES **Quality Gate**: CRITICAL (blocking) **GitLab Integration**: FULL API

*No mocks. No stubs. No placeholders. Real coverage enforcement.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
