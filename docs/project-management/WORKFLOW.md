# Canonical Delivery Workflow & Quality Gates

**Version**: 1.0.0  
**Classification**: WORKFLOW STATE MACHINE  
**Doctrine**: GITL v1.4.0 · NMND · ZERO · PERF · TACH · SEAL

---

## 1. Workflow State Machine

```mermaid
stateDiagram-v2
    [*] --> Todo: Definition of Ready (Score >= 90)
    Todo --> InProgress: Agent Claims Work / Worktree Created
    InProgress --> Review: MR Opened (Closes #NNN) / Local Tests Pass
    InProgress --> Todo: Blocked / Descheduled
    Review --> Verification: CI Checks Green / Code Review Approved
    Review --> InProgress: Changes Requested / CI Failure
    Verification --> Done: Quality Gates Pass (`just quality`)
    Verification --> InProgress: Regression Detected / Verification Failure
    Done --> [*]: Evidence Pinned / Issue Closed
```

---

## 2. Definition of Ready (DoR)

An issue is **Ready** to be pulled into implementation if and only if it satisfies all of the following:

1. **Structured Title**: Conventional commit style (`<type>(<scope>): <description>`), < 100 characters.
2. **Assigned Release Milestone**: Must belong to an active release milestone (`[REL-04]`..`[REL-08]`).
3. **Strict Priority Classification**: Exactly one `priority/P0`..`priority/P3` label.
4. **Engineering Type**: Exactly one `type/*` label (`feat`, `fix`, `refactor`, `test`, etc.).
5. **Architectural Scope**: At least one `scope/*` label (`core`, `osint`, `web`, `security`, etc.).
6. **Designated Owner**: Assigned to an agent or developer (`@korczis`).
7. **Problem Statement & Summary**: Clear rationale explaining *why* this change is necessary.
8. **Explicit Acceptance Criteria**: Testable, unambiguous exit conditions.
9. **Linked Context Graph**: Related ADRs, doctrine policies, and affected application modules.
10. **Quality Score Gate**: Minimum score of **90/100** evaluated by `scripts/gitl-create-issue.sh`.

---

## 3. Definition of Done (DoD)

An issue is **Done** if and only if all of the following evidence exists:

1. **Implementation Merged**: Code committed to the target branch or merged via Merge Request.
2. **Regression Test Suite Passing**: Automated tests in place proving the fix/feature, with 0 test failures (`mix test`).
3. **Doctrine Gate Clean**: `mix check.doctrines` reports 0 violations across 23 pillars (NMND, ZERO, SEAL, PERF, TACH).
4. **Pre-Commit Enforcement**: Pre-commit hooks pass cleanly without `--no-verify`.
5. **Documentation Synchronized**: Moduledocs (`@moduledoc`, `@doc`), READMEs, and ADRs updated.
6. **GITL Traceability Trail**: Commits carry explicit issue trailers (`Refs: #NNN` or `Closes #NNN`).

---

## 4. Work In Progress (WIP) Policy & Aging Limits

| State | Scoped Label | Target WIP Limit | Max Age Threshold | Action on Breach |
|---|---|---|---|---|
| **Todo** | `status/todo` | 15–30 buffer | 14 days | Backlog pruning or milestone re-prioritization |
| **In Progress** | `status/in-progress` | **10** total (≤ 2 / agent) | **5 days** | WIP freeze; pair-programming or blast-radius reduction |
| **Review** | `status/review` | **5** total | **3 days** | Dedicated review sprint; prioritize PR approvals |
| **Verification** | `status/ready-for-verification` | **5** total | **2 days** | Automated staging run; unblock pre-merge checks |
| **Done** | `status/done` / `status/done-evidence-found` | Unlimited | Permanent | Archived |

---

## 5. State Transition Criteria Matrix

| Transition | From State | To State | Mandatory Trigger | Automation / Verification |
|---|---|---|---|---|
| **T1: Intake** | *Draft* | `status/todo` | `gitl-create-issue.sh --strict` | Score ≥ 90 validator |
| **T2: Start** | `status/todo` | `status/in-progress` | `just wt-new <agent> <slug>` | Worktree & path claims registered |
| **T3: Submit** | `status/in-progress` | `status/review` | `glab mr create` with `Closes #NNN` | GitLab MR pipeline triggered |
| **T4: Verify** | `status/review` | `status/ready-for-verification` | Approval from Code Reviewer | `just quality` execution |
| **T5: Close** | `status/ready-for-verification` | `status/done` | MR merged to `main` | Hook confirms commit-issue linkage |
