# Tvrdé manažerské zábrany — Executive Hard Gating (Executive Hard Gating Policy)

**VERSION**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**AUTHORITY**: ARCHER SUPREME COSMIC CLEARANCE
**ENFORCEMENT**: ABSOLUTE - NO BYPASS, NO EXCEPTIONS
**PURPOSE**: Prevent architect addiction, enforce executive mindset

---

## 🇨🇿 Manažerské shrnutí

Tato doktrína je tvrdá zábrana proti syndromu "architecture addiction" — sklonu zakladatele platformy donekonečna refaktorovat, optimalizovat a vylepšovat technickou vrstvu místo toho, aby přinášel obchodní hodnotu. Pilíř vynucuje **executive mindset**: každý commit, každá session, každá akce musí mít prokazatelnou vazbu na generování příjmů, snižování rizika, konkurenční výhodu nebo tržní příležitost.

Platforma tento pilíř vynucuje proto, že technická excelence bez obchodní exekuce je samoúčel — slovy doktríny "intelectual masturbation". Solo zakladatel s 92 umbrella aplikacemi a nulovým ARR je klasickým ohroženým případem; proto systém zavádí tvrdé pre-commit gates, které blokují commity obsahující "refactor", "optimize", "enhance", "architecture", "framework", "ecosystem", "agent", "orchestrator", "pipeline" — slova typická pro architektonickou prokrastinaci. Naopak povolené termíny zahrnují "revenue", "customer", "sale", "pilot", "demo", "ship", "deliver", "deploy", "compliance", "audit".

V praxi se pilíř projevuje čtyřmi tvrdými branami: (1) denní executive report (rozhodnutí, killy, dodávky, revenue justification, risk assessment) — bez něj žádný commit; (2) detekce architektonické závislosti přes zakázané termíny v commit message; (3) povinná deklarace business outcome na začátku každé Claude session; (4) whitelist revenue-generujících aplikací (`apps/prismatic_perimeter/`, `apps/prismatic_api/`, `sites/promo/`) — práce mimo tento okruh musí být explicitně zdůvodněna.

Důsledky porušení jsou eskalační: L1 warning → L2 blokovaný commit → L3 zablokované veškeré dění → L4 ruční review na úrovni Cosmic Clearance. Po 30 dnech bez prokázaného zákazníka aktivuje "nuclear option": totální technický lockdown, vynucený sales mode, externí accountability. Cílem je systematické behaviorální podmínění přechodu architekt → exekutiva.

## Original English specification

## CORE PRINCIPLE

**NO TECHNICAL WORK WITHOUT BUSINESS JUSTIFICATION**

Every commit, every session, every action must demonstrate clear path to:
- Revenue generation
- Risk reduction
- Competitive advantage
- Market opportunity

---

## HARD GATES (AUTOMATIC BLOCKING)

### Gate 1: Daily Executive Accountability
**TRIGGER**: Any git commit attempt
**REQUIREMENT**: Must complete daily executive report in last 24h
**LOCATION**: `~/.executive_daily_report_$(date +%Y-%m-%d)`
**BYPASS**: FORBIDDEN

**Required Report Format**:
```
DATE: $(date)
DECISIONS_MADE: [list 3 concrete decisions]
KILLS_EXECUTED: [list things stopped/killed]
DELIVERY_SHIPPED: [what went external/revenue-generating]
REVENUE_JUSTIFICATION: [how today's work generates money]
RISK_ASSESSMENT: [what risk am I taking]
```

### Gate 2: Architecture Addiction Detection
**TRIGGER**: Commit messages containing forbidden words
**FORBIDDEN TERMS**:
- "refactor", "optimize", "enhance", "improve"
- "architecture", "framework", "platform", "ecosystem"
- "gen 18", "gen 19", "gen 20", "mycelial", "epistemic"
- "agent", "orchestrator", "pipeline", "synthesis"

**ALLOWED TERMS**:
- "revenue", "customer", "sale", "pilot", "demo"
- "ship", "deliver", "launch", "deploy"
- "risk", "compliance", "audit", "security"

### Gate 3: Session Justification Gate
**TRIGGER**: Session start (Claude interaction)
**REQUIREMENT**: Must specify business outcome target
**FORMAT**: "This session will generate [SPECIFIC BUSINESS OUTCOME] by [DEADLINE]"

### Gate 4: Non-Revenue Work Blocker
**TRIGGER**: Work on non-revenue-generating applications
**MONITORED PATHS**:
- `apps/prismatic_*` (unless whitelisted for revenue)
- `.aiad/` directory modifications
- Documentation without customer impact

**WHITELIST** (Revenue-generating apps only):
- `apps/prismatic_perimeter/` (EASM MVP, customer-ready)
- `apps/prismatic_api/` (Revenue API)
- `sites/promo/` (Marketing/Sales)

---

## ENFORCEMENT MECHANISMS

### Pre-Commit Hook Integration
**FILE**: `.githooks/pre-commit-executive-gating`
**PRIORITY**: Phase 1 (runs before all other checks)
**EXIT CODES**:
- 0: Approved (executive behavior detected)
- 1: Blocked (architect behavior detected)
- 2: Missing daily report
- 3: Architecture addiction detected

### Daily Accountability System
**AUTOMATION**: cron job at 9:00 AM
**ACTION**: Block all development until report completed
**ESCALATION**: Email/Slack notification after 30 minutes
**NUCLEAR OPTION**: Disable git after 2 hours

### Session Enforcement
**INTEGRATION**: Claude Code startup hook
**BEHAVIOR**: Force business outcome declaration
**TRACKING**: Log all sessions with business justification
**REPORTING**: Weekly executive summary

---

## VIOLATION RESPONSES

| Level | Trigger | Response | Authority |
|-------|---------|----------|-----------|
| **L1** | Soft violation (warning words) | Warning + required justification | Agent |
| **L2** | Hard violation (forbidden terms) | COMMIT BLOCKED until rewrite | System |
| **L3** | Missing daily report | ALL DEVELOPMENT BLOCKED | Supreme |
| **L4** | Pattern of violations | ESCALATION + manual review | Cosmic |

---

## BYPASS PROTOCOLS

**EMERGENCY BYPASS**: Only for genuine production emergencies
**AUTHORIZATION**: Manual override code required
**DOCUMENTATION**: All bypasses logged and reviewed
**ABUSE PREVENTION**: Max 1 bypass per 30 days

**Override Code**: Generated daily, sent via separate channel

---

## METRICS & KPIs

### Executive Behavior Score
- **+10**: Revenue-justified work
- **+5**: Risk reduction work
- **+3**: Customer-facing work
- **0**: Maintenance work
- **-5**: Architecture work
- **-10**: "Improvement" work without business case

### Weekly Targets
- **Executive Score**: Must be > 50 per week
- **Revenue Actions**: Minimum 3 per week
- **Architecture Violations**: Maximum 0 per week
- **Daily Reports**: 7/7 completion required

---

## HARD GATING IMPLEMENTATION

### Installation Commands
```bash
# Install the hard gating system
./scripts/install-executive-gating.sh

# Enable daily enforcement
crontab -e  # Add: 0 9 * * * ~/.executive_gating/daily_enforcement.sh

# Integrate with git hooks
ln -sf .aiad/hooks/executive-gating.hook .git/hooks/pre-commit
```

### Configuration
```bash
# Set executive mode (global)
git config --global executive.mode true
git config --global executive.daily_report_required true
git config --global executive.architecture_blocking true

# Revenue-focused applications (whitelist)
echo "apps/prismatic_perimeter/" >> ~/.executive_gating/revenue_apps
echo "apps/prismatic_api/" >> ~/.executive_gating/revenue_apps
echo "sites/promo/" >> ~/.executive_gating/revenue_apps
```

---

## SUCCESS CRITERIA

After 30 days of hard gating enforcement, must demonstrate:

1. **Revenue Stream**: At least 1 paying customer or signed contract
2. **Decision Velocity**: Average < 2 hours per strategic decision
3. **Delivery Record**: Weekly external deliveries (demos/pilots/products)
4. **Architecture Addiction**: Zero violations for 14 consecutive days

---

## NUCLEAR OPTION

If executive transformation fails after 30 days:
- **TOTAL TECHNICAL LOCKDOWN**: No access to non-revenue code
- **FORCED SALES MODE**: Only customer interaction allowed
- **EXTERNAL ACCOUNTABILITY**: Daily reports to external party
- **ULTIMATUM**: Transform or exit technical work entirely

---

**REMEMBER**: This system exists because technical excellence without business execution is intellectual masturbation. The goal is to force the transition from architect → executive through systematic behavioral conditioning.

---

**ENFORCEMENT AUTHORITY**: ARCHER SUPREME COSMIC CLEARANCE
**NO MERCY. NO DOUBTS. NO EXCEPTIONS.**
```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```
