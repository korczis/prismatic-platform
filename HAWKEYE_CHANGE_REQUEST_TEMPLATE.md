# HAWKEYE CHANGE REQUEST TEMPLATE

**USE THIS TEMPLATE FOR ANY HAWKEYE SCOPE CHANGE REQUESTS**

---

## Change Request Information

**Date**: [YYYY-MM-DD]
**Requester**: [Name/Handle]
**GitLab Issue**: #[Number]
**Priority**: [Critical | High | Medium | Low]
**Change Type**: [Bug Fix | Security | Compliance | Feature]

---

## Business Justification

### Problem Statement
[Describe the specific problem this change solves]

### Business Impact
[Explain how this affects users, revenue, or operations]

### Risk of NOT Making This Change
[What happens if we don't do this?]

---

## Technical Scope

### Files to be Modified
```
- [ ] path/to/file1.ex
- [ ] path/to/file2.ex
```

### Database Changes
- [ ] NO database changes required
- [ ] Schema modification needed (REQUIRES APPROVAL)

### API Changes
- [ ] NO API changes required
- [ ] New endpoint needed (REQUIRES APPROVAL)

### Dependencies
- [ ] NO new dependencies
- [ ] New library needed (REQUIRES APPROVAL)

---

## Implementation Plan

### Approach
[Brief description of how you'll implement this]

### Testing Strategy
- [ ] Unit tests will be added
- [ ] Integration tests will be added
- [ ] Manual testing completed

### Rollback Plan
[How do we revert if something goes wrong?]

---

## Scope Compliance Checklist

**ALL items must be checked for approval:**

- [ ] Change is within current MVB scope
- [ ] No new features being added
- [ ] No UI/UX modifications
- [ ] Fixes existing functionality only
- [ ] Has corresponding GitLab issue
- [ ] Business justification provided
- [ ] Technical approach documented
- [ ] Testing plan defined
- [ ] Rollback strategy exists

---

## Approvals

**Required Signatures:**

- [ ] Product Owner: _______________ Date: _______
- [ ] Technical Lead: ______________ Date: _______
- [ ] QA Representative: ___________ Date: _______

---

## Decision

**Status**: [APPROVED | REJECTED | DEFERRED]
**Reason**: [Explanation]
**Approved By**: [Name]
**Date**: [YYYY-MM-DD]

---

## Notes

[Any additional context or conditions for approval]

---

**SUBMIT TO**: GitLab issue with label `hawkeye-change-request`
**REVIEW SLA**: 24 hours for critical, 72 hours for others

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
