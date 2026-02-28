# GitLab CI Validation Pattern

**Pattern ID**: `gitlab-ci-validation` **Category**: CI/CD | Quality Gates **Version**: 1.0.0
**Created**: 2025-11-29

## Pattern Description

Systematic validation of GitLab CI configuration to prevent pipeline failures from YAML errors.

## Problem Statement

Invalid GitLab CI YAML causes pipelines to fail immediately with **zero jobs**, showing:

- `status: failed`
- `started_at: null`
- `finished_at: <same as created_at>`
- `jobs: []`

This is often misdiagnosed as runner issues or CI minutes exhaustion.

## Validation Command

```bash
# Via GitLab API
curl -s --header "PRIVATE-TOKEN: $GITLAB_PAT" \
  "https://gitlab.com/api/v4/projects/<PROJECT_ID>/ci/lint?ref=main" \
  | jq '{valid, errors}'
```

## Common Validation Errors

### 1. Invalid Environment Action

```yaml
# ❌ WRONG - "rollback" is not valid
environment:
  action: rollback

# ✅ CORRECT - Valid values: start, stop, prepare, verify, access
environment:
  action: stop
```

### 2. Invalid YAML Syntax

```yaml
# ❌ WRONG - Missing quotes around special chars
script:
  - echo $VAR == value

# ✅ CORRECT
script:
  - 'echo $VAR == value'
```

### 3. Invalid Includes

```yaml
# ❌ WRONG - File doesn't exist
include:
  - local: '.gitlab-ci/missing.yml'

# ✅ CORRECT - Verify file exists
include:
  - local: '.gitlab-ci/templates.yml'
```

## Diagnostic Checklist

When pipeline fails with no jobs:

1. **Check CI Lint**
1.
```bash
curl -s --header "PRIVATE-TOKEN: $PAT" \
  "https://gitlab.com/api/v4/projects/ID/ci/lint?ref=main" | jq
```
1. **Check Pipeline Details**
1.
```bash
curl -s --header "PRIVATE-TOKEN: $PAT" \
  "https://gitlab.com/api/v4/projects/ID/pipelines/PIPELINE_ID" | jq '{yaml_errors, status}'
```
1. **Verify Includes Exist**
1.
```bash
ls -la .gitlab-ci/*.yml
```
1. **Local YAML Validation**
1.
```bash
yamllint .gitlab-ci.yml .gitlab-ci/*.yml
```

## Prevention

1. **Pre-commit Hook**: Validate YAML before commit
1. **Local Lint**: Run `yamllint` on CI files
1. **API Validation**: Check lint before push
1. **Modular Templates**: Isolate changes to minimize blast radius

## Related Documents

- [GitLab CI Overview](../../docs/GITLAB-CI-OVERVIEW.md)
- [Valid environment actions](https://docs.gitlab.com/ee/ci/yaml/#environmentaction)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
