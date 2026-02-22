---
# Core Agent Identity (REQUIRED)
agent_id: migration-template
agent_type: specialized_agent
version: 1.1.0
last_updated: 2025-10-31T00:00:00Z

# Hierarchy & Authority (REQUIRED)
hierarchy_level: L4
command_authority: Specialized domain expertise with tactical autonomy

# Domain Expertise (REQUIRED - At least 1 each)
primary_domains:
  - example-domain

knowledge_areas:
  - example-knowledge

# Operational Status (REQUIRED)
status: development

# Documentation (REQUIRED)
specification_file: .claude/agents/_MIGRATION_TEMPLATE.md

# Coordination (OPTIONAL)
reports_to: supreme-coordinator
coordinates_with:
  - peer-agent-1
delegates_to:
  - specialized-agent-1
escalates_to:
  - strategic-command

# Additional Expertise (OPTIONAL)
secondary_domains:
  - secondary-domain-1

# Platform Integration (OPTIONAL)
platform_components:
  - prismatic-storage
related_patterns:
  - example-pattern.md
elixir_modules:
  - ExampleModule

# Quality Standards (OPTIONAL)
compliance_requirements:
  - Standard-1
testing_requirements:
  - Unit-Tests
test_coverage_target: 95

# Auto-Refinement (OPTIONAL)
refinement_enabled: true
refinement_metrics:
  - accuracy
refinement_frequency: weekly

# Operational Metrics (OPTIONAL)
availability: 24/7
response_time_sla: 5s
success_rate: 95.0

# Implementation Files (OPTIONAL)
elixir_implementation: lib/prismatic/example.ex
test_suite: test/prismatic/example_test.exs
---

# Migration Template Agent

This is a reference template for agent frontmatter migration.

## Purpose

Template for Phase 1B mass agent migration execution.

## Required Fields Summary

1. `agent_id`: kebab-case unique identifier
2. `agent_type`: enum (meta_agent, supreme_coordinator, strategic_command, tactical_command, specialized_agent, commando, squad)
3. `version`: semver (X.Y.Z)
4. `last_updated`: ISO8601 timestamp (YYYY-MM-DDTHH:MM:SSZ)
5. `hierarchy_level`: enum (L0, L1, L2, L3, L4)
6. `command_authority`: string describing authority scope
7. `primary_domains`: list with at least 1 item
8. `knowledge_areas`: list with at least 1 item
9. `status`: enum (active, inactive, development, deprecated)
10. `specification_file`: string path to this file

## Migration Checklist

- [ ] Correct agent_id (kebab-case, unique)
- [ ] Valid agent_type from enum
- [ ] Semantic version (X.Y.Z)
- [ ] ISO8601 timestamp
- [ ] Hierarchy level (L0-L4)
- [ ] Command authority description
- [ ] At least 1 primary domain
- [ ] At least 1 knowledge area
- [ ] Valid status
- [ ] Correct specification_file path


---

Add this section to agent specifications to document Wave 4 operational protocols:

```markdown
## Enhanced Operational Protocols (Wave 4)

This agent implements ARCHER SUPREME Wave 4 enhanced operational protocols for superior execution quality:

---

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
