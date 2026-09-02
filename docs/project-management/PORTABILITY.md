# Portability & Multi-Environment Bootstrapping

**Version**: 1.0.0  
**Classification**: INFRASTRUCTURE & PORTABILITY SPECIFICATION  
**Doctrine**: GITL v1.4.0 · NMND · ZERO · PERF · SCTX

---

## 1. Portability Guarantees

The Prismatic Project Management Control Plane is built with strict portability invariants:

1. **No Embedded Numeric IDs**: Declarative specs (`boards.yml`, `labels.yml`, `workflow.yml`) use stable human-readable keys, label names, and milestone titles.
2. **Configurable Host & Project**: Supports GitLab.com, self-managed GitLab, different namespaces, forks, and disposable test projects via environment variables or CLI flags:
   ```bash
   GITLAB_PROJECT="my-org/my-project" just pm-apply
   # or
   python3 scripts/gitlab_pm_reconciler.py --project "staging-org/prismatic-test" --apply
   ```
3. **No Secret Coupling**: Zero credentials stored in repository code or configuration files. Authentication relies on `glab auth`, `GITLAB_TOKEN`, or CI job tokens.
4. **Graceful Degradation Across Tiers**: System automatically probes whether the target instance is GitLab Free, Premium, or Ultimate, adapting board list types and analytics calculations accordingly.

---

## 2. Bootstrapping a Fresh Repository / Project

To replicate this exact project management setup on a brand-new GitLab project from scratch:

```bash
# 1. Authenticate with GitLab CLI
glab auth login --hostname gitlab.com

# 2. Clone the repository
git clone https://gitlab.com/korczis/prismatic-platform.git
cd prismatic-platform

# 3. Dry-run reconciliation plan
just pm-plan

# 4. Apply all boards, lists, and label taxonomies
just pm-apply

# 5. Verify zero drift
just pm-drift
```

---

## 3. Self-Managed vs GitLab.com Feature Compatibility

| Environment | Rate Limit Handling | GraphQL Query Complexity | Multiple Boards | Reconciler Support |
|---|---|---|---|---|
| **GitLab.com (Free)** | Handled with exponential backoff (429) | Capped at 250 complexity | Fully Supported | ✅ Verified & Active |
| **GitLab.com (Premium)** | Higher burst limits | Higher complexity limits | Fully Supported | ✅ Compatible |
| **Self-Managed (Community Edition)** | Instance-configurable | Instance-configurable | Fully Supported | ✅ Compatible |
| **Self-Managed (Enterprise Edition)** | Instance-configurable | Instance-configurable | Fully Supported | ✅ Compatible |
