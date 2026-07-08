---
name: chronic
description: "The /chronic command invokes the Chronic Agent - a specialized documentation maintenance and synchronization…"
---

# `/chronic` - Documentation Maintenance Command

## Overview

The `/chronic` command invokes the **Chronic Agent** - a specialized documentation maintenance and synchronization specialist that systematically updates project-specific `.claude/` documentation to keep it accurate, complete, and synchronized with the codebase.

## Command Syntax

```bash
/chronic [OPTIONS]
```

## Options

| Option | Description | Example |
|--------|-------------|---------|
| *(none)* | Full documentation update with all phases | `/chronic` |
| `--quick` | Quick scan and critical updates only | `/chronic --quick` |
| `--agents` | Focus on agent registry updates | `/chronic --agents` |
| `--knowledge` | Focus on knowledge base articles | `/chronic --knowledge` |
| `--commands` | Focus on command documentation | `/chronic --commands` |
| `--verify` | Verification phase only, no updates | `/chronic --verify` |
| `--since=DATE` | Update docs for changes since date | `/chronic --since="2025-09-01"` |
| `--files=PATTERN` | Update only specific files | `/chronic --files=".claude/README.md"` |

## Use Cases

### 1. Regular Maintenance
**Scenario**: Weekly documentation maintenance

```bash
/chronic
```

**Workflow**:
1. Analyzes git commits from last week
2. Scans `.claude/` for outdated content
3. Updates all documentation files
4. Fixes broken links
5. Generates audit report

**Output**:
- Updated documentation files
- `.claude/audits/YYYY-MM-DD-chronic-update.md`
- `.claude/.last-chronic-update` timestamp

### 2. Quick Health Check
**Scenario**: Before important demo or presentation

```bash
/chronic --quick --verify
```

**Workflow**:
1. Quick scan of critical documentation
2. Validates all links
3. Reports issues without making changes

**Output**:
- Verification report with issues found
- No file modifications

### 3. Agent Registry Update
**Scenario**: After creating new agents

```bash
/chronic --agents
```

**Workflow**:
1. Scans `.claude/agents/*.md`
2. Updates agent count in README
3. Verifies agent registry consistency
4. Updates agent interaction patterns

**Output**:
- Updated `.claude/agents/README.md`
- Updated `.claude/README.md` agent count
- Agent registry verification report

### 4. Knowledge Base Refresh
**Scenario**: After adding new patterns or guides

```bash
/chronic --knowledge
```

**Workflow**:
1. Scans `.claude/knowledge/**/*.md`
2. Updates knowledge base index
3. Fixes broken cross-references
4. Standardizes formatting

**Output**:
- Updated knowledge base articles
- Refreshed `.claude/knowledge/README.md`

### 5. Command Documentation Sync
**Scenario**: After implementing new slash commands

```bash
/chronic --commands
```

**Workflow**:
1. Scans `.claude/commands/*.md`
2. Updates command registry JSON
3. Verifies command count
4. Updates command examples

**Output**:
- Updated `.claude/commands/registry.json`
- Refreshed command documentation

## Execution Phases

### Phase 1: Analysis (5 min)
- Git log analysis since last update
- File system structure scan
- Cross-reference with actual code
- Detect changes requiring documentation

### Phase 2: Planning (2 min)
- Identify files needing updates
- Prioritize by impact
- Generate execution plan
- Estimate completion time

### Phase 3: Execution (15-30 min)
- Update each identified file
- Maintain consistent formatting
- Preserve existing structure
- Add new content where needed
- Fix broken links

### Phase 4: Verification (3 min)
- Check all internal links
- Verify frontmatter consistency
- Validate markdown syntax
- Test code examples

### Phase 5: Reporting (2 min)
- Generate audit report
- Summary of changes
- Recommendations
- Update timestamp file

## Output Artifacts

### 1. Updated Documentation Files
All `.claude/**/*.md` files that needed updates with current information.

### 2. Audit Report
`.claude/audits/YYYY-MM-DD-chronic-update.md`:
```markdown
# Chronic Documentation Update - 2025-10-03

## Execution Summary
- Start Time: 2025-10-03 14:30:00
- End Time: 2025-10-03 14:52:00
- Duration: 22 minutes
- Mode: Full update

## Statistics
- Files scanned: 147
- Files updated: 23
- New content: 12 sections
- Links fixed: 8
- Format standardizations: 15

## Files Updated
1. `.claude/README.md`
   - Added navigation redesign (7±2 categories)
   - Updated agent count (38 → 39 with Chronic)
   - Fixed 3 broken links
...

## Recommendations
- Consider adding visual navigation diagram
- Update agent interaction workflow
- Create video tutorial for /chronic command

## Next Chronic Run
Recommended: 2025-10-10 (weekly maintenance)
```

### 3. Timestamp File
`.claude/.last-chronic-update`:
```
2025-10-03T14:52:00Z
```

## Integration with Workflow

### Before Major Commits
```bash
# Ensure documentation is current before committing
/chronic --verify

# If issues found, run full update
/chronic

# Commit both code and documentation
git add .
git commit -m "Feature X with updated documentation"
```

### Weekly Maintenance Routine
```bash
# Monday morning documentation refresh
/chronic

# Review audit report
cat .claude/audits/$(date +%Y-%m-%d)-chronic-update.md

# Commit if satisfied
git add .claude/
git commit -m "Weekly documentation maintenance via /chronic"
```

### After Feature Development
```bash
# Focus on specific areas
/chronic --agents --commands

# Verify completeness
/chronic --verify

# Commit documentation updates
git add .claude/
git commit -m "Update documentation for Feature X"
```

## Quality Standards

Chronic ensures all documentation meets these standards:

- ✅ **Valid Links**: All internal links use correct relative paths
- ✅ **Complete Frontmatter**: Every document has required metadata
- ✅ **Current Dates**: Timestamps reflect actual update dates
- ✅ **Tested Examples**: Code examples match current API
- ✅ **No Deprecated Content**: Removed or clearly marked
- ✅ **Consistent Formatting**: Markdown follows project standards
- ✅ **Proper Hierarchy**: Heading levels are logical
- ✅ **Cross-References**: Related docs are properly linked

## Success Metrics

### Documentation Accuracy
- **Target**: 98% accuracy rate
- **Measurement**: Cross-reference with actual codebase
- **Current**: Tracked in audit reports

### Link Validity
- **Target**: 100% valid internal links
- **Measurement**: Automated link checking
- **Current**: Reported in verification phase

### Update Frequency
- **Recommended**: Weekly full update
- **Minimum**: Bi-weekly
- **After Major Changes**: Immediate targeted update

## Examples

### Example 1: Full Weekly Update
```bash
$ /chronic

🔄 Chronic Agent - Documentation Maintenance
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Phase 1: Analysis (5 min)
✓ Analyzed 47 commits since 2025-09-26
✓ Scanned 147 documentation files
✓ Detected 23 files needing updates

Phase 2: Planning (2 min)
✓ Prioritized 23 files by impact
✓ Estimated completion: 18 minutes

Phase 3: Execution (18 min)
✓ Updated .claude/README.md (3 sections)
✓ Updated .claude/agents/chronic-documentation-specialist.md (new)
✓ Updated .claude/commands/chronic.md (new)
... (20 more files)

Phase 4: Verification (3 min)
✓ All 247 internal links valid
✓ Frontmatter consistent across 147 files
✓ Markdown syntax validated

Phase 5: Reporting (2 min)
✓ Generated .claude/audits/2025-10-03-chronic-update.md
✓ Updated .claude/.last-chronic-update

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✅ Documentation update complete!

Summary:
- Files updated: 23
- New content: 12 sections
- Links fixed: 8
- Duration: 22 minutes

Next recommended run: 2025-10-10
```

### Example 2: Quick Verification
```bash
$ /chronic --quick --verify

🔍 Chronic Agent - Quick Verification
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Scanning critical files...
✓ .claude/README.md - OK
✓ .claude/CLAUDE.md - OK
✓ .claude/agents/README.md - OK
⚠️ .claude/commands/registry.json - Out of date (2 commands missing)

Link validation...
✓ 247/247 internal links valid

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
⚠️ Issues found: 1

Recommendation: Run `/chronic --commands` to update command registry
```

### Example 3: Focused Agent Update
```bash
$ /chronic --agents

🤖 Chronic Agent - Agent Registry Update
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Scanning agent specifications...
✓ Found 39 agent files
✓ Detected 1 new agent (chronic-documentation-specialist.md)

Updating registry...
✓ Updated .claude/agents/README.md
✓ Updated .claude/README.md (agent count: 38 → 39)

Verifying...
✓ All agent files properly formatted
✓ All agent cross-references valid

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✅ Agent registry update complete!

Summary:
- Agents: 39
- New: 1 (Chronic Agent)
- Updated files: 2
```

## Troubleshooting

### Issue: Chronic reports many outdated files
**Solution**: This is expected after major development. Run full update:
```bash
/chronic
```

### Issue: Links still broken after update
**Solution**: Check if files were moved/renamed. Update references manually or run:
```bash
/chronic --verify
# Review broken link report
# Fix manually if structural changes
```

### Issue: Update takes too long
**Solution**: Use focused updates for specific areas:
```bash
/chronic --agents     # Just agents
/chronic --knowledge  # Just knowledge base
```

## Related Commands

- [`/brainstorm`](../../../sites/promo/content/commands/brainstorm.md) - Strategic ideation with agent coordination
- [`/code`](../../../sites/promo/content/commands/code.md) - Implementation with quality gates
- [`/doc`](../../../sites/promo/content/commands/doc.md) - Auto-documentation generation
- [`/review`](../../../sites/promo/content/commands/review.md) - Comprehensive code review

## Agent Specification

For full Chronic Agent specification, see: [`.claude/agents/chronic-documentation-specialist.md`](../../../sites/promo/content/agents/chronic-documentation-specialist.md)

---

**Command Type**: Documentation Maintenance
**Agent**: Chronic Documentation Specialist
**Authority**: Project-wide documentation control
**Execution Time**: 20-30 minutes (full), 5 minutes (quick)
**Frequency**: Weekly recommended
**Last Updated**: 2025-10-03

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
