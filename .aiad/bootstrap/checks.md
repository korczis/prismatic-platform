# Bootstrap Preflight Checks

This document defines the preflight checks executed before .aiad/ loading.

## Version Compatibility

```yaml
check: version_compatible
required:
  manifest_version: ">=0.1.0"
  schema_version: "1.0.0"
action_on_fail: "error"
```

## File Presence

```yaml
check: required_files
files:
  - path: ".aiad/manifest.*"
    required: true
  - path: ".aiad/schemas/*.schema.json"
    required: false
action_on_fail: "warn"
```

## Schema Validation

```yaml
check: schema_validation
validate:
  - file: "manifest.*"
    schema: "schemas/manifest.schema.json"
  - file: "agents/*.agent.md"
    schema: "schemas/agent-spec.schema.json"
  - file: "commands/*.cmd.md"
    schema: "schemas/command-spec.schema.json"
  - file: "pipelines/*.pipe.md"
    schema: "schemas/pipeline-spec.schema.json"
action_on_fail: "error"
```

## Dependency Resolution

```yaml
check: dependencies
verify:
  - agents_have_valid_pipelines: true
  - commands_reference_valid_agents: true
  - pipelines_reference_valid_agents: true
action_on_fail: "warn"
```

## Performance Checks

```yaml
check: performance
limits:
  max_agents: 1000
  max_commands: 500
  max_pipelines: 200
  max_file_size_mb: 10
action_on_fail: "warn"
```

## Security Checks

```yaml
check: security
verify:
  - no_secrets_in_manifests: true
  - no_executable_code_in_specs: true
  - paths_within_project: true
action_on_fail: "error"
```

---

*Checks are executed in order. First failure halts remaining checks unless action is 'warn'.*

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
