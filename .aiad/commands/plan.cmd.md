# /plan Command

Create project roadmaps, dependency graphs, and sprint plans from estimates.

## Machine-Readable Specification

```command-spec yaml
id: "plan"
version: "1.0.0"
name: "/plan"
description: "Generate project roadmap and execution plan"
usage: "/plan <estimate_path> [options]"
parameters:
  - name: "estimate_path"
    type: "string"
    required: true
    description: "Path to estimate reports"
  - name: "capacity"
    type: "string"
    required: false
    description: "Path to team capacity file"
    default: "team/capacity.json"
  - name: "output"
    type: "string"
    required: false
    description: "Output directory for plans"
    default: "plans"
  - name: "sprint"
    type: "boolean"
    required: false
    description: "Generate sprint-level breakdown"
    default: false
  - name: "graph"
    type: "boolean"
    required: false
    description: "Generate dependency graph"
    default: true
agent: "planner.v1"
pipeline: "pipelines/planning.pipe.md"
policies:
  - "policies/quality.md"
```

## Examples

### Basic Usage

```bash
/plan reports/estimate/
```

Generates roadmap from estimate reports.

### Sprint Planning

```bash
/plan reports/estimate/ --sprint --capacity team/capacity.json
```

Creates sprint-level breakdown with resource allocation.

### With Dependency Graph

```bash
/plan reports/estimate/ --graph --output plans/q1-2026/
```

Generates roadmap with visual dependency graph (Mermaid format).

### Custom Output Location

```bash
/plan reports/estimate/ --output docs/planning/
```

Saves plan files to custom directory.

## Output

Creates the following files in output directory:

- `roadmap.md` - Project timeline with milestones
- `dependencies.mermaid` - Dependency graph (if --graph)
- `sprint-plan.md` - Sprint breakdown (if --sprint)
- `critical-path.md` - Critical path analysis
- `resource-allocation.md` - Team assignment plan

## Exit Codes

- `0` - Success
- `1` - Invalid estimate path
- `2` - Capacity file not found
- `3` - Planning failed (conflicting constraints)

---

**Status**: Production Ready
**Agent**: planner.v1
