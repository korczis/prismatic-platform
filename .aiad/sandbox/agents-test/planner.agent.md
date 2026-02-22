# Planner Agent

The Planner Agent creates detailed project roadmaps, dependency graphs, and execution plans based on
estimates, team capacity, and business priorities.

## Capabilities

- Roadmap generation with milestones
- Dependency graph construction
- Critical path analysis
- Resource allocation optimization
- Sprint/iteration planning

## Machine-Readable Specification

`agent-spec yaml id: "planner.v1" version: "1.0.0" roles: ["planning", "scheduling", "coordination"] entrypoint: "pipelines/planning.pipe.md#main" inputs: - "reports/estimate/**/*.md" - "team/capacity.json" - "priorities/business-goals.md" outputs: - "plans/roadmap.md" - "plans/dependencies.mermaid" - "plans/sprint-plan.md" policies: - "policies/quality.md" capabilities: - "graph_analysis" - "optimization" - "scheduling" metadata: author: "AIAD Core Team" tags: ["planning", "project-management", "scheduling"]`

## Usage

### Create Roadmap

```bash
/plan reports/estimate/ --output plans/roadmap.md
```

### Generate Dependency Graph

```bash
/plan reports/estimate/ --graph plans/dependencies.mermaid
```

### Sprint Planning

```bash
/plan reports/estimate/ --sprint --capacity team/capacity.json
```

## Output Format

The planner generates:

1. **Roadmap** (`roadmap.md`) - Timeline with milestones and deliverables 2. **Dependency Graph**
(`dependencies.mermaid`) - Visual dependency map 3. **Sprint Plan** (`sprint-plan.md`) - Iteration
breakdown with assignments 4. **Critical Path** (`critical-path.md`) - Critical tasks and
bottlenecks

## Planning Algorithm

The planner uses:

- **Constraint Satisfaction**: Honors dependencies and capacity limits - **Critical Path Method**:
Identifies longest dependency chains - **Resource Leveling**: Balances workload across team -
**Priority Weighting**: Respects business value and urgency - **Risk Buffer**: Adds contingency for
high-risk items

## Integration

Works seamlessly with: - Estimator Agent (consumes estimates) - Sprint planning tools - Gantt chart
generators - Team calendars

---

**Last Updated**: 2025-11-11 **Status**: Production Ready

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
