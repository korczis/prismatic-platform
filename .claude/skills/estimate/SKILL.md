---
name: estimate
description: Analyze backlog items and generate time/cost estimates with confidence intervals.
---

# /estimate Command

Analyze backlog items and generate time/cost estimates with confidence intervals.

## Machine-Readable Specification

`command-spec yaml id: "estimate" version: "1.0.0" name: "/estimate" description: "Generate accurate project estimates from backlog analysis" usage: "/estimate <backlog_path> [options]" parameters: - name: "backlog_path" type: "string" required: true description: "Path to backlog files or directory" - name: "velocity_file" type: "string" required: false description: "Path to custom velocity metrics" default: "metrics/velocity.json" - name: "output" type: "string" required: false description: "Output directory for reports" default: "reports/estimate" - name: "detailed" type: "boolean" required: false description: "Generate detailed breakdown report" default: false - name: "format" type: "string" required: false description: "Output format (markdown, json, both)" default: "both" agent: "estimator.v1" pipeline: "pipelines/estimation.pipe.md" policies: - "policies/quality.md"`

## Examples

### Basic Usage

```bash
/estimate backlog/
```

Analyzes all files in `backlog/` directory and generates estimate report.

### Custom Velocity

```bash
/estimate backlog/sprint-1.md --velocity_file metrics/team-alpha-velocity.json
```

Uses custom velocity metrics for more accurate estimation.

### Detailed Report

```bash
/estimate backlog/ --detailed --format markdown
```

Generates comprehensive breakdown with confidence intervals and risk analysis.

### JSON Output Only

```bash
/estimate backlog/ --format json --output api/estimates/
```

Generates machine-readable JSON for dashboard integration.

## Output

Creates the following files in output directory:

- `summary.md` - Executive summary with totals - `breakdown.md` - Detailed per-item analysis (if
--detailed) - `risks.md` - Risk assessment and mitigation strategies - `summary.json` -
Machine-readable data

## Exit Codes

- `0` - Success - `1` - Invalid backlog path - `2` - Velocity file not found - `3` - Estimation
failed (insufficient data)

---

**Status**: Production Ready **Agent**: estimator.v1

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
