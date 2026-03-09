# Session Context Management

Essential skill for managing, analyzing, and maintaining session context hygiene across the platform's operational history.

## Core Knowledge

Session contexts capture complete operational timelines, mission results, and strategic intelligence across the platform. The system maintains:
- **Active sessions**: Current and recent operational contexts
- **Archive structure**: Organized by year-month for historical analysis
- **Hygiene enforcement**: Automated size, age, and count management
- **Intelligence extraction**: Pattern analysis across session history

## Session Structure Patterns

### Session File Naming Convention
```
YYYY-MM-DD-mission-type-classification-status.md
2026-02-24-archer-supreme-power-graph-restoration-complete.md
PLAT-XXX-project-name-phase-status.md
evolution-mycelial-fusion-steroids-YYYY-MM-DD.md
```

### Standard Session Template
```markdown
# Mission Title

**Date**: YYYY-MM-DD
**Mission Type**: Classification
**Protocol**: Authority Level
**Status**: COMPLETE/IN-PROGRESS
**Result**: MISSION ACCOMPLISHED ✅/❌

## Mission Summary
Brief executive summary of objectives and outcomes

## Phase Execution Report
Detailed phase-by-phase execution timeline

## Key Metrics Achieved
Quantified success indicators

## Strategic Intelligence
Patterns, insights, and learnings for future operations
```

## Session Hygiene Commands

```bash
# Check session hygiene status
.githooks/session-hygiene-enforcer.sh --check

# Automatic compression with archive
.githooks/session-hygiene-enforcer.sh --auto-fix

# Session analysis across timeframes
mix session.analyze --timeframe "last-30-days"
mix session.analyze --pattern "archer-supreme"
mix session.analyze --metrics --trends

# Manual session compression
mix session.compress --archive --preserve-intelligence
```

## Hygiene Thresholds

| Metric | Warning | Critical | Action |
|--------|---------|----------|---------|
| **File Size** | >75KB | >100KB | Auto-compress |
| **File Age** | >30 days | >60 days | Archive |
| **Session Count** | >50 active | >75 active | Bulk archive |
| **Directory Size** | >50MB | >100MB | Aggressive compression |

## Analysis Patterns

### Mission Pattern Analysis
```bash
# Analyze Archer Supreme mission patterns
grep -r "COSMIC CLEARANCE" .claude/session-context/ | wc -l
grep -r "MISSION ACCOMPLISHED" .claude/session-context/ | wc -l

# Evolution pattern tracking
grep -r "fusion.*steroids" .claude/session-context/
grep -r "intelligence amplification" .claude/session-context/

# Quality metrics progression
grep -r "Quality.*100/100" .claude/session-context/
```

### Session Intelligence Extraction
```bash
# Extract strategic patterns
mix session.extract --patterns "mission-success-factors"
mix session.extract --intelligence "infrastructure-improvements"
mix session.extract --metrics "quality-progression"

# Cross-reference session insights
mix session.correlate --missions --outcomes
mix session.correlate --patterns --frequency
```

## Key Session Types

| Type | Purpose | Retention |
|------|---------|-----------|
| **Archer Supreme** | Impossible mission execution | Permanent |
| **PLAT Projects** | Structured delivery implementations | 2 years |
| **Evolution** | Platform evolution and mycelial operations | Permanent |
| **Quality Gates** | Quality enforcement and improvement | 1 year |
| **Infrastructure** | System restoration and enhancement | Permanent |
| **Intelligence** | OSINT and investigation operations | Permanent |

## Pre-Commit Integration

Session hygiene is enforced through `.githooks/pre-commit` Phase 3:

```bash
# Phase 3: Session Hygiene Enforcement (PLAT-103)
echo "Phase 3: Session Hygiene Enforcement (PLAT-103)"
if [[ -f .githooks/session-hygiene-enforcer.sh ]]; then
    .githooks/session-hygiene-enforcer.sh --check --warn-only
fi
```

## Archive Structure

```
.claude/session-context/
├── LATEST_SESSION.md                    # Current active session
├── README.md                           # Session context overview
├── STORAGE_INFRASTRUCTURE.md           # Storage policies
├── archive/
│   ├── 2025-pre-december/             # Historical sessions
│   ├── 2025-12/                       # December 2025
│   ├── 2026-01/                       # January 2026
│   └── 2026-02/                       # February 2026
└── due-diligence/                      # Specialized DD contexts
```

## Rules and Constraints

- **Mandatory context preservation**: All Archer Supreme missions must document context
- **Intelligence extraction**: Strategic patterns must be preserved for future operations
- **Hygiene enforcement**: Automated compression prevents context bloat
- **Archive organization**: Historical contexts organized chronologically
- **Cross-reference integrity**: Session insights must be correlatable

## Anti-Patterns to Avoid

- Creating sessions without proper classification headers
- Skipping context preservation in Phase 5 operations
- Manual archive management (use automated tools)
- Storing sensitive intelligence in session contexts
- Breaking session naming conventions

## Related Skills

- `archer-supreme-operations.md` - Mission execution requiring context preservation
- `platform-evolution.md` - Evolution operations generating strategic context
- `quality-gates.md` - Quality improvements tracked through sessions
- `intelligence-infrastructure.md` - OSINT operations requiring context analysis