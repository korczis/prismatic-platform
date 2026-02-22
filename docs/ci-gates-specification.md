# CI Gates Specification - Frontend Governance (ADR-0031)

This document specifies the automated enforcement mechanisms for frontend conventions.

## Gate 1: Structure Validation

**Purpose**: Enforce single-responsibility files and prevent `app.js` reintroduction

**Trigger**: Any PR touching `assets/` directory

**Implementation**: 
```bash
# Check for app.js (forbidden)
if [ -f "assets/js/app.js" ]; then
  echo "❌ VIOLATION: app.js detected. Use app.ts only (ADR-0031)"
  exit 1
fi

# Check for multiple exports per file
npx eslint assets/js --rule '@typescript-eslint/prefer-export:error'
npx eslint assets/js --rule 'import/no-multiple-exports:error'

# Filename must match primary export
./scripts/validate-file-naming.sh assets/js/
```

**Exit Conditions**: 
- PASS: No `app.js`, single primary export per file, matching filenames
- FAIL: Violations detected → blocks merge

## Gate 2: TypeScript Compilation

**Purpose**: Ensure type safety and strict compilation

**Trigger**: Any PR touching `.ts` or `.tsx` files

**Implementation**:
```bash
cd assets/
npm run build:check  # TypeScript strict mode compilation
npm run lint:ts      # ESLint TypeScript rules
npm run test:types   # Type-only test validation
```

**Exit Conditions**:
- PASS: Clean compilation, no lint errors
- FAIL: Type errors or lint violations → blocks merge

## Gate 3: Model Policy Review

**Purpose**: Validate architectural changes against ADR policies

**Trigger**: PRs with architectural impact (detected by file patterns or ADR mention)

**Patterns Triggering Model Review**:
- Changes to `app.ts`
- New TypeScript files in core directories
- ADR references in PR description
- Files splitting (1 → N files pattern)

**Implementation**:
```bash
# Generate diff summary
git diff --name-status origin/main...HEAD > /tmp/pr-diff.txt

# Extract PR metadata
PR_TITLE="$1"
PR_BODY="$2" 
ADR_ID=$(echo "$PR_BODY" | grep -oE "ADR-[0-9]{4}")

# Call Anthropic model with policy prompt
./scripts/model-policy-check.sh \
  --title "$PR_TITLE" \
  --body "$PR_BODY" \
  --diff /tmp/pr-diff.txt \
  --adr "$ADR_ID"
```

**Model Response Format**:
```json
{
  "verdict": "compliant|non-compliant", 
  "violations": ["file:line - rule broken"],
  "required_actions": ["concrete fix 1", "concrete fix 2"],
  "risk_note": "what breaks if accepted as-is",
  "confidence": 85
}
```

**Exit Conditions**:
- PASS: Model returns `verdict: "compliant"` with confidence >70%
- FAIL: Model flags violations → blocks merge
- MANUAL: Confidence <70% → requires human architecture review

## Gate 4: Composability Analysis

**Purpose**: Detect coupling violations and enforce clean interfaces

**Trigger**: PRs modifying multiple TypeScript files

**Implementation**:
```bash
# Generate dependency graph
npx madge --ts-config tsconfig.json --graph deps.svg assets/js/

# Check for circular dependencies  
npx madge --circular assets/js/

# Validate interface stability
./scripts/check-breaking-changes.sh assets/js/
```

**Exit Conditions**:
- PASS: No cycles, stable interfaces, explicit dependencies
- FAIL: Coupling violations detected → blocks merge

## Exception Handling

**Waiver Process**:
1. Create waiver ADR with expiry date (max 30 days)
2. Add `[WAIVER: ADR-XXXX]` to PR title  
3. Gates check for valid waiver before blocking
4. Auto-reminder 7 days before expiry

**Emergency Bypass**:
- `[EMERGENCY]` in PR title skips all gates
- Requires 2 architecture team approvals
- Creates incident report ADR within 48h

## Implementation Scripts

**File Structure**:
```
scripts/
├── ci-gates/
│   ├── structure-check.sh      # Gate 1
│   ├── typescript-check.sh     # Gate 2  
│   ├── model-policy-check.sh   # Gate 3
│   ├── composability-check.sh  # Gate 4
│   └── waiver-handler.sh       # Exception logic
└── validate-file-naming.sh     # Naming convention check
```

**GitHub Actions Integration**:
```yaml
# .github/workflows/frontend-governance.yml
name: Frontend Governance (ADR-0031)

on: [pull_request]

jobs:
  structure-gate:
    if: contains(github.event.pull_request.changed_files.*.filename, 'assets/')
    run: ./scripts/ci-gates/structure-check.sh
    
  typescript-gate: 
    if: contains(github.event.pull_request.changed_files.*.filename, '.ts')
    run: ./scripts/ci-gates/typescript-check.sh
    
  model-review:
    if: contains(github.event.pull_request.body, 'ADR-')
    run: ./scripts/ci-gates/model-policy-check.sh
    env:
      ANTHROPIC_API_KEY: ${{ secrets.ANTHROPIC_API_KEY }}
```

## Monitoring and Metrics

**Weekly Reports**:
- Gate success/failure rates
- Most common violation types
- Time to resolution for blocked PRs

**Alerting**:
- >20% gate failure rate → investigate rule calibration
- Model confidence <60% → review policy clarity
- Emergency bypasses → mandatory architecture review

---

**Implementation Status**: Ready for deployment  
**Dependencies**: GitHub Actions, Anthropic API access, Node.js/TypeScript tooling  
**Owner**: Architecture Team  
**Review**: Quarterly effectiveness assessment

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
