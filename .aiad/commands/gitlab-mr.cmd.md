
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

**MANDATORY FIRST ACTION** (binding for `/gitlab-mr`):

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


# GitLab Merge Request Command

**Command**: `/gitlab-mr` **Agent**: `gitlab-mr-specialist` **Type**: Domain Command **Version**:
1.0.0

## Purpose

Manage GitLab merge requests, code review automation, approval workflows, and quality validation for
the Prismatic Platform.

## Command Specification

`command-spec yaml command-spec: name: gitlab-mr version: 1.0.0 agent: gitlab-mr-specialist category: code-review parameters: - name: action type: string required: true enum: - create - review - check-approvals - analyze-risk - add-labels - update-description - validate-quality - merge description: MR action to perform - name: mr type: string required: false description: MR number (e.g., !123) - name: title type: string required: false description: MR title (for create action) - name: template type: string required: false enum: [feature, bugfix, refactor, docs, hotfix] description: MR template to use - name: depth type: string required: false enum: [quick, standard, comprehensive] default: standard description: Review depth level workflows: - mr-creation-workflow - code-review-workflow - approval-management integration: - .gitlab/merge_request_templates/ - .gitlab/CODEOWNERS - GitLab API`

## Usage

### Create Merge Request

```bash
/gitlab-mr create --title="Feature: Add GraphQL API" --template=feature

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

Creates a new merge request with comprehensive description using specified template.

**Actions**: - Generates MR description from template - Analyzes changes and suggests labels - Links
related issues - Requests appropriate reviewers - Sets up approval requirements

### Review Merge Request

```bash
/gitlab-mr review --mr=!123 --depth=comprehensive
```

Performs comprehensive code review of specified MR.

**Review Areas**: - Code quality and style - Test coverage - Documentation completeness - Breaking
changes - Security concerns - Performance implications - Architecture alignment

### Check Approval Status

```bash
/gitlab-mr check-approvals --mr=!123
```

Checks approval status and identifies blocking issues.

**Output**: - Current approval count - Required approvals remaining - Code owner approval status -
Security approval status (if required) - Blocking issues

### Analyze MR Risk

```bash
/gitlab-mr analyze-risk --mr=!123
```

Analyzes risk level of merge request.

**Risk Factors**: - Lines of code changed - Number of files modified - Breaking changes present -
Test coverage impact - Dependencies modified - Security implications - Deployment complexity

**Output**:

```markdown
## MR Risk Analysis - !123

### Risk Level: MEDIUM

### Risk Factors
- 📊 Size: 342 LOC (MEDIUM)
- 📁 Files: 12 files modified (MEDIUM)
- 🔴 Breaking Changes: Yes (HIGH)
- 🧪 Test Coverage: +2.3% (LOW)
- 📦 Dependencies: 2 updated (MEDIUM)
- 🔒 Security: No concerns (LOW)

### Recommendations
- ✅ Request additional reviewer for breaking changes
- ✅ Update CHANGELOG.md
- ✅ Add migration guide
- ⚠️  Consider staging deployment first
```

### Add Labels

```bash
/gitlab-mr add-labels --mr=!123
```

Automatically adds appropriate labels based on MR content.

**Label Categories**: - **Status**: draft, review, approved - **Type**: feature, bugfix, refactor,
docs - **Priority**: critical, high, normal, low - **Area**: backend, frontend, infrastructure,
database - **Impact**: breaking, enhancement, maintenance

### Update Description

```bash
/gitlab-mr update-description --mr=!123
```

Updates MR description to ensure completeness.

**Updates**: - Adds missing sections - Links related issues - Updates quality gate checklist - Adds
testing instructions - Documents breaking changes

### Validate Quality

```bash
/gitlab-mr validate-quality --mr=!123
```

Validates MR meets all quality requirements before merge.

**Validations**: - ✅ All CI/CD jobs passing - ✅ All quality gates passed - ✅ Required approvals
obtained - ✅ No merge conflicts - ✅ Documentation updated - ✅ Tests added/updated - ✅ CHANGELOG
updated (if needed)

### Merge Request

```bash
/gitlab-mr merge --mr=!123
```

Merges MR after final validation.

**Pre-Merge Checks**: - All validations passing - All approvals obtained - No blocking threads -
Pipeline succeeded - No merge conflicts

**Actions**: - Performs final validation - Merges MR - Deletes source branch (optional) - Updates
related issues - Sends notifications

## MR Templates

### Feature Template

```markdown
## Summary
[Brief description of the feature]

## Motivation
[Why this feature is needed - business value, user benefit]

## Implementation Details
- [Key implementation point 1]
- [Key implementation point 2]
- [Key implementation point 3]

## API Changes
[Document any API changes or "None"]

## Database Changes
[Document any schema changes or "None"]

## Testing
- [ ] Unit tests added/updated
- [ ] Integration tests added/updated
- [ ] Manual testing completed
- [ ] Edge cases covered

## Quality Gates
- [ ] Zero compilation warnings (dev/test/prod)
- [ ] All tests passing
- [ ] Credo strict mode passing
- [ ] Quality gates passing
- [ ] Code formatted (mix format)
- [ ] Documentation updated

## Breaking Changes
[List any breaking changes or "None"]

## Deployment Notes
[Any special deployment considerations or "Standard deployment"]

## Screenshots/Demos
[If applicable - screenshots, GIFs, or video demos]

## Related Issues
Closes #XXX
Related to #YYY

## Checklist
- [ ] Documentation updated
- [ ] CHANGELOG.md updated
- [ ] Migration guide added (if breaking changes)
- [ ] Environment variables documented (if new)
- [ ] Security considerations reviewed
```

### Bugfix Template

```markdown
## Bug Description
[Clear description of the bug behavior]

## Expected Behavior
[What should happen]

## Actual Behavior
[What actually happens]

## Root Cause Analysis
[Technical explanation of what caused the bug]

## Fix Implementation
[Explanation of how the bug was fixed]

## Reproduction Steps (Before Fix)
1. [Step 1]
2. [Step 2]
3. [Bug occurs]

## Verification Steps (After Fix)
1. [Step 1]
2. [Step 2]
3. [Bug no longer occurs]

## Testing
- [ ] Reproduction test added
- [ ] Fix verified manually
- [ ] Regression tests updated
- [ ] Edge cases tested

## Quality Gates
- [ ] All compilation checks passing
- [ ] All tests passing
- [ ] No new quality violations

## Impact Assessment
- **Severity**: [Critical/High/Medium/Low]
- **Affected Users**: [All/Subset/None]
- **Affected Features**: [List features]

## Related Issues
Fixes #XXX
```

## Code Review Automation

### Automated Review Checks

#### Code Quality

```markdown
## Code Quality Review

### Formatting
- ✅ Code is properly formatted (mix format)
- ✅ No trailing whitespace
- ✅ Consistent indentation

### Naming Conventions
- ✅ Module names follow PascalCase
- ✅ Function names follow snake_case
- ✅ Variables are descriptive

### Documentation
- ⚠️  3 functions missing @doc
- ✅ Module documentation present
- ✅ Complex logic documented
```

#### Security Review

```markdown
## Security Review

### Vulnerability Scan
- ✅ No new dependencies with known vulnerabilities
- ✅ No secrets detected in code
- ✅ No SQL injection risks

### Authentication/Authorization
- ✅ Proper authentication checks
- ✅ Authorization enforced
- ⚠️  Consider rate limiting for new API endpoint
```

#### Performance Review

```markdown
## Performance Review

### Database Queries
- ✅ No N+1 query issues detected
- ⚠️  Consider adding index on users.email
- ✅ Proper query optimization

### Caching
- ✅ Appropriate caching strategy
- ✅ Cache invalidation handled
```

## Approval Workflows

### Standard Approval Flow 1. **Code Owner Approval** (Required) - At least one code owner must
approve - Based on CODEOWNERS file

2. **Quality Gates** (Automatic) - All CI/CD checks must pass - All quality gates must pass

3. **Security Review** (Conditional) - Required for changes to security-sensitive code - Required
for dependency updates

4. **Architecture Review** (Conditional) - Required for architectural changes - Required for
breaking changes

### High-Risk MR Approval Flow 1. **Multiple Code Owner Approvals** (2+ required) 2. **Quality
Gates** (Automatic) 3. **Security Review** (Required) 4. **Architecture Review** (Required) 5. **QA
Verification** (Required) 6. **Staging Deployment Test** (Required)

## Quality Gate Integration

### Pre-Merge Quality Gates All MRs must pass these quality gates:

```yaml
quality_gates:
  compilation:
    dev: REQUIRED
    test: REQUIRED
    prod: REQUIRED
    warnings: ZERO

  static_analysis:
    credo: STRICT_MODE
    memory_safety: ZERO_VIOLATIONS
    timing_patterns: ZERO_VIOLATIONS
    todo_format: ALL_WITH_TICKETS

  testing:
    unit_tests: ALL_PASSING
    integration_tests: ALL_PASSING
    coverage: MAINTAINED_OR_INCREASED

  security:
    dependency_scan: NO_CRITICAL
    secret_detection: NO_SECRETS
    sast: NO_CRITICAL

  documentation:
    api_docs: UPDATED_IF_CHANGED
    changelog: UPDATED_IF_NEEDED
```

## Best Practices

1. **Use templates consistently** - Ensures complete MR descriptions 2. **Request specific
reviewers** - Based on code ownership 3. **Keep MRs small and focused** - <500 LOC when possible 4.
**Link to related issues** - For traceability 5. **Add labels immediately** - For proper
categorization 6. **Write comprehensive descriptions** - Provide context 7. **Address all review
comments** - Don't merge with unresolved threads 8. **Ensure pipelines pass** - Before requesting
review 9. **Update documentation** - Alongside code changes 10. **Test thoroughly** - Before marking
as ready for review

## Related Commands

- `/gitlab-ci` - CI/CD pipeline management - `/gitlab-api` - GitLab API operations - `/review` -
Comprehensive code review - `/validate` - Validation workflows

## Related Agents

- `gitlab-mr-specialist` - Primary agent - `gitlab-ci-specialist` - CI/CD integration -
`code-review-automation-agent` - Automated review - `qa-review-specialist` - QA verification

## Related Workflows

- `mr-creation-workflow.md` - MR creation process - `code-review-workflow.md` - Code review process
- `approval-management.workflow.md` - Approval workflows

---

**Maintained by**: AIAD Standard v1.0.0 **Last Updated**: 2025-11-13 **Command Path**: `.aiad/commands/gitlab-mr.cmd.md`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
