# /falcon-strike - Command Specification

**Command**: `/falcon-strike` **Agent**: `falcon-strike-specialist` **Category**: intelligence
**Priority**: normal

## Description

Rapid multi-vector intelligence assault on high-value targets

## Command Specification

`command-spec yaml command-spec: id: "falcon-strike" name: "/falcon-strike" version: "1.0.0" agent: "osint-intelligence-operative" invocation: prefix: "/" argument_hint: "[target-list] [assault-type]" model: "claude-opus-4.5" tools: [Task, WebFetch, Bash, Grep] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg2" position: 2 required: false type: "string" metadata: category: "intelligence" priority: "normal" source: ".claude/commands/falcon-strike.md" migrated_at: "2025-11-13T21:04:58.547533Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **osint-intelligence-operative** agent, which provides: - Strategic
execution capabilities - Expert domain knowledge - Coordinated multi-agent workflows -
Quality-assured deliverables

## Parameters

- **$1** (arg1): (required) - **$2** (arg2): (optional)

## Original Documentation

# 🚀 Operation Falcon Strike - Rapid Intelligence Assault

**Classification**: SECRET **Operational Authority**: Intel OSINT Specialist + AI Coordination
Expert **Mission Type**: Rapid Dominance Intelligence

Execute rapid multi-vector intelligence assault with simultaneous target engagement.

## Mission Parameters - **Target List**: $1 - **Assault Type**: $2 (default: blitz-penetration) -
**Strike Teams**: Multiple parallel vectors - **Resource Allocation**: UNLIMITED

## Strike Formation Deployment

Initiating Falcon Strike operation against targets: **$1** with assault type: **${2:-blitz-penetration}**

### Strike Team Alpha: Registry Blitz - **Specialty**: Registry penetration and analysis -
**Agents**: 3 specialists - **Target**: Czech business registries

### Strike Team Bravo: Social Penetration - **Specialty**: Social engineering and influence
detection - **Agents**: 2 specialists - **Target**: Public social profiles

### Strike Team Charlie: Technical Assault - **Specialty**: Technical surveillance and
reconnaissance - **Agents**: 2 specialists - **Target**: Digital footprint analysis

### Strike Team Delta: Financial Intelligence - **Specialty**: Financial analysis and correlation -
**Agents**: 2 specialists - **Target**: Economic intelligence

## Lightning Assault Execution

Deploying multi-agent coordination for simultaneous assault:

1. **Multi-Vector Target Analysis**: $1 2. **Parallel Strike Team Deployment**:
${2:-blitz-penetration} 3. **Real-time Intelligence Fusion** 4. **Rapid Analysis and Correlation**
5. **Consolidated Intelligence Package**

Engaging Intel OSINT Specialist with AI Coordination Expert for maximum assault effectiveness...

---

**Migration Information**: - **Source**: .claude/commands/falcon-strike.md - **Migrated**:
2025-11-13T21:04:58.549040Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
