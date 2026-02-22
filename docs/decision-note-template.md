# Decision Note Template (ADR-0031 Model Review)

Copy this template into your PR description when making architectural changes requiring model validation.

---

## Decision Note (For Model Review)

**Context**
* Repository: Prismatic  
* Governing ADRs: ADR-0031 'Front-end Conventions & Governance (TypeScript + Composition)'; ADR-0002 'Project Instructions & Workflow'
* Change summary: [ONE-PARAGRAPH SUMMARY OF WHAT YOU'RE CHANGING]
* Diff synopsis: 
  * `path/to/file1.ts`: [created|modified|deleted] - [reason]
  * `path/to/file2.ts`: [created|modified|deleted] - [reason]  
* Rationale: [WHY THIS CHANGE VS ALTERNATIVES]

**Mandatory Compliance Checks**

✅ **ADR Present & Updated**: 
- [ ] No architectural impact (skip) 
- [ ] ADR-XXXX referenced and updated for this change

✅ **Entry Point Policy**:
- [ ] `app.ts` remains sole entry point  
- [ ] No reintroduction of `app.js`

✅ **Single Responsibility**:
- [ ] One module/class per file maintained
- [ ] Filename matches primary exported symbol
- [ ] Multi-purpose files split appropriately

✅ **Composable Design**:
- [ ] Small, pure functions preferred
- [ ] No god objects or monoliths introduced
- [ ] Stable interfaces between modules

✅ **Explicit Dependencies**:
- [ ] No hidden coupling across features
- [ ] All imports/exports documented
- [ ] Dependency injection used where appropriate

**Expected Model Response**

*Leave this section for the automated model review*

**Verdict**: [✅ compliant | ❌ non-compliant]  
**Violations**: [numbered list with file paths + exact rule broken]  
**Required Actions**: [concrete, minimal diffs or ADR amendments]  
**Risk Note**: [what breaks if we accept as-is]  
**Confidence**: [% and reasoning]

---

## Usage Instructions

1. **Copy this template** into your PR description
2. **Fill out all bracketed sections** with your specific change details  
3. **Check all applicable boxes** in the compliance section
4. **Submit PR** - model validation will run automatically
5. **Address any violations** flagged by the model before merge

## Model Validation Triggers

Your PR will trigger model review if it contains:
- Changes to `app.ts` or core entry points
- New TypeScript files in `assets/js/`
- References to ADR-0031 or architectural ADRs
- File splitting patterns (1 file → multiple files)
- Breaking changes to interfaces/exports

## Emergency Bypass

If you need to bypass model review for critical fixes:
1. Add `[EMERGENCY]` to PR title
2. Obtain 2 architecture team approvals  
3. Create incident report ADR within 48h post-merge

---

**Questions?** Ask in #architecture or tag @architecture-team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
