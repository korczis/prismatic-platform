# Kill Matrix — per-component verdicts


**527 components** · KEEP: 201 · ARCHIVE: 110 · INVESTIGATE: 99 · MERGE: 80 · DELETE: 32 · WRAP_TEMPORARILY: 5


## artifact-storage (8)

| Component | Kind | Status | Verdict | Target |
|---|---|---|---|---|
| `.gitlab-ci.yml:hawkeye_snapshot` | ci_job | unclear | **INVESTIGATE** | Artifact |
| `.gitlab-ci.yml:hawkeye_snapshot_nightly` | ci_job | unclear | **INVESTIGATE** | Artifact |
| `.gitlab-ci/chatgpt-sync.yml` | ci_include | active | **INVESTIGATE** | Artifact |
| `justfile:pack (4180-4182), pack-brutal (4185-4187), pack-full (4190-4192), pack-chatgpt (4195-4197), pack-since (4201-4203), pack-app (4207-4209), pack-recent (4212-4214), pack-preview (4217-4219), pack-json (4222-4224), pack-verify (4228-4230), pack-dd (4233-4235), sync-chatgpt (4238-4240), chatgpt-status (4243-4245)` | just_recipe | active | **KEEP** | Artifact |
| `scripts/chatgpt-status-pack.sh` | script | active | **MERGE** | Artifact |
| `scripts/ci/pack-sources-ci.sh` | script | active | **KEEP** | Artifact |
| `scripts/gitpack.sh` | script | unclear | **ARCHIVE** | Artifact |
| `scripts/pack-sources.sh` | script | active | **KEEP** | Artifact |

## build-cache (8)

| Component | Kind | Status | Verdict | Target |
|---|---|---|---|---|
| `.github/workflows (8+ workflows, inline cache steps)` | ci_job | active | **MERGE** | Cache |
| `.gitlab-ci.yml:warmup:plt` | ci_job | active | **MERGE** | Cache |
| `.gitlab-ci/scripts/cache-manager.sh` | script | active | **MERGE** | Cache |
| `.gitlab-ci/templates.yml` | ci_include | active | **KEEP** | none |
| `.gitlab-ci/warmup.yml:warmup:plt` | ci_job | dead | **DELETE** | Cache |
| `scripts/ci/local-gitlab-ci.sh` | script | unclear | **WRAP_TEMPORARILY** | Validation |
| `scripts/lib/steroid.sh` | script | unclear | **INVESTIGATE** | none |
| `scripts/smart-incremental-build.sh` | script | dead | **ARCHIVE** | Fingerprint |

## build-orchestration (15)

| Component | Kind | Status | Verdict | Target |
|---|---|---|---|---|
| `.github/workflows/deploy.yml:build` | ci_job | unclear | **INVESTIGATE** | Artifact |
| `.github/workflows/promo-e2e.yml:build-validation` | ci_job | active | **KEEP** | Runner |
| `.github/workflows/release-automation.yml:create-release` | ci_job | legacy | **ARCHIVE** | none |
| `.github/workflows/release-automation.yml:determine-release` | ci_job | unclear | **INVESTIGATE** | none |
| `.github/workflows/release-automation.yml:generate-changelog` | ci_job | legacy | **ARCHIVE** | none |
| `.github/workflows/rust.yml:build` | ci_job | active | **KEEP** | Runner |
| `.gitlab-ci/pipeline-efficiency.yml` | ci_include | active | **MERGE** | Runner |
| `.gitlab-ci/scripts/warmup-ultra.sh` | script | active | **KEEP** | Cache |
| `.gitlab-ci/templates.yml:.timeout_warmup/.retry_infra_only (vs pipeline-efficiency.yml)` | other | active | **MERGE** | Runner |
| `justfile:compile (2298-2327)` | just_recipe | active | **KEEP** | Runner |
| `justfile:promo-targets (4282-4285), promo-build (4297-4299), promo-preview (4307-4309), zola-doctor (4314-4316)` | just_recipe | active | **KEEP** | Runner |
| `justfile:serve (2364-2399), serve-iex (2402-2412), alias s` | just_recipe | active | **KEEP** | Services |
| `mix.exs` | module | active | **KEEP** | Validation |
| `mix.exs:check.strict` | alias | active | **KEEP** | Runner |
| `sites/promo/scripts/safe-zola-build.sh` | script | active | **KEEP** | Runner |

## cleanup-gc (12)

| Component | Kind | Status | Verdict | Target |
|---|---|---|---|---|
| `.githooks/simple-doctrine-update.sh` | script | dead | **DELETE** | none |
| `.githooks/update-agents-doctrine-enforcement.sh` | script | dead | **DELETE** | none |
| `.github/workflows/dx-brutalist-analysis.yml:cleanup` | ci_job | dead | **DELETE** | none |
| `.gitlab-ci.yml:cache:maintenance` | ci_job | active | **WRAP_TEMPORARILY** | Cache |
| `apps/prismatic/lib/mix/tasks/autoheal.ex` | mix_task | active | **INVESTIGATE** | Runner |
| `apps/prismatic/lib/mix/tasks/cache.smart.ex` | mix_task | unclear | **INVESTIGATE** | Cache |
| `justfile:clean (2252-2268)` | just_recipe | active | **INVESTIGATE** | Cache |
| `justfile:hygiene-scan/hygiene-clean/hygiene-check/hygiene-emergency (2271-2296)` | just_recipe | active | **KEEP** | Cache |
| `mix autoheal.baseline (NONEXISTENT TASK)` | other | dead | **DELETE** | none |
| `scripts/hygiene-root-artifacts.sh` | script | active | **KEEP** | Validation |
| `scripts/hygiene/emergency_cleanup.sh` | script | active | **KEEP** | Validation |
| `scripts/session-context-archive.sh (+ compress-session-context.sh)` | script | unclear | **INVESTIGATE** | Docs |

## dependency-setup (12)

| Component | Kind | Status | Verdict | Target |
|---|---|---|---|---|
| `.github/dependabot.yml` | other | unclear | **INVESTIGATE** | none |
| `.github/workflows/ci.yml:setup` | ci_job | active | **KEEP** | Cache |
| `.gitlab-ci.yml:warmup:ultra` | ci_job | active | **MERGE** | Cache |
| `.gitlab-ci/warmup.yml` | ci_include | active | **MERGE** | Cache |
| `.gitlab-ci/warmup.yml:warmup:build` | ci_job | active | **KEEP** | Cache |
| `.gitlab-ci/warmup.yml:warmup:ultra` | ci_job | dead | **DELETE** | Cache |
| `justfile:_setup_runtime (3699-3715), _setup_deps (3717-3729), _setup_services (3731-3751), _setup_database (3753-3764), _setup_mcp (3766-3776), _verify_setup (3778-3793)` | just_recipe | active | **INVESTIGATE** | Env |
| `justfile:dx-fix (1840-1907, alias f)` | just_recipe | active | **KEEP** | Env |
| `justfile:setup (2220-2250)` | just_recipe | active | **KEEP** | Env |
| `scripts/ci/wait-for-postgres.sh` | script | active | **KEEP** | Services |
| `scripts/setup.sh` | script | unclear | **INVESTIGATE** | Env |
| `scripts/start-services.sh (+ service-management.sh, verify-services.sh)` | script | unclear | **INVESTIGATE** | Services |

## deploy-validation (42)

| Component | Kind | Status | Verdict | Target |
|---|---|---|---|---|
| `.aiad/commands/deploy-unified.md` | doc | dead | **ARCHIVE** | Runner |
| `.aiad/policies/production-validation-doctrine.policy.md` | doc | active | **KEEP** | Runner |
| `.claude/skills/deploy-production/SKILL.md` | doc | active | **WRAP_TEMPORARILY** | Runner |
| `.github/workflows/archive/deploy-flyio.yml` | ci_job | dead | **ARCHIVE** | none |
| `.github/workflows/archive/deployment.yml` | ci_job | dead | **ARCHIVE** | none |
| `.github/workflows/archive/fly-deploy.yml` | ci_job | dead | **ARCHIVE** | none |
| `.github/workflows/deploy-promo.yml:deploy` | ci_job | active | **KEEP** | Runner |
| `.github/workflows/deploy.yml:production` | ci_job | unclear | **INVESTIGATE** | none |
| `.github/workflows/deploy.yml:rollback` | ci_job | unclear | **INVESTIGATE** | none |
| `.github/workflows/deploy.yml:staging` | ci_job | unclear | **INVESTIGATE** | none |
| `.github/workflows/deployment_quality_gates.yml:deployment_readiness` | ci_job | legacy | **DELETE** | none |
| `.github/workflows/enterprise-deployment.yml:deploy-production` | ci_job | legacy | **ARCHIVE** | none |
| `.github/workflows/enterprise-deployment.yml:deploy-staging` | ci_job | legacy | **ARCHIVE** | none |
| `.github/workflows/enterprise-deployment.yml:post-deployment` | ci_job | legacy | **ARCHIVE** | none |
| `.github/workflows/enterprise-deployment.yml:pre-deployment` | ci_job | legacy | **ARCHIVE** | none |
| `.gitlab-ci/blue-green-deploy.yml` | ci_include | dead | **ARCHIVE** | none |
| `.gitlab-ci/deploy.enhanced.yml` | ci_include | dead | **DELETE** | none |
| `.gitlab-ci/deploy.yml` | ci_include | active | **KEEP** | Runner |
| `.gitlab-ci/docker-k8s-deploy.yml` | ci_include | dead | **ARCHIVE** | none |
| `.gitlab-ci/review-apps.yml` | ci_include | active | **KEEP** | Runner |
| `.gitlab-ci/scripts/blue-green-orchestrator.sh` | script | dead | **ARCHIVE** | none |
| `.gitlab-ci/scripts/infrastructure-validator.sh` | script | dead | **DELETE** | none |
| `.gitlab-ci/ultra-performance.yml` | ci_include | active | **MERGE** | Telemetry |
| `justfile:deploy (2672-2704)` | just_recipe | legacy | **MERGE** | Runner |
| `justfile:deploy-promo-safe (4321-4331), promo-deploy (4346-4348), promo-verify-links (4352-4363), promo-validate (4339-4341)` | just_recipe | active | **KEEP** | Runner |
| `justfile:pre-deploy-validate (2711-2716), post-deploy-validate (2719-2724), smoke-test (2727-2732), validate-routes (2735-2745), deploy-validate (2748-2769), deploy-production (2772-2803), production-status (2806-2811), production-recover (2814-2829), deploy-dry-run (2832-2837)` | just_recipe | active | **INVESTIGATE** | Runner |
| `justfile:rollback (3686-3693)` | just_recipe | dead | **DELETE** | none |
| `scripts/atomic-deploy.sh` | script | unclear | **INVESTIGATE** | Runner |
| `scripts/auto-patch-release.sh` | script | dead | **ARCHIVE** | none |
| `scripts/blue-green-deploy.sh` | script | unclear | **INVESTIGATE** | Runner |
| `scripts/ci/migration-safety-check.sh` | script | active | **INVESTIGATE** | Validation |
| `scripts/ci/nmnd-compliance-gate.sh` | script | active | **KEEP** | Validation |
| `scripts/deploy-production.sh (+ scripts/deploy/production/deploy-production.sh)` | script | unclear | **INVESTIGATE** | Runner |
| `scripts/deploy.sh` | script | unclear | **INVESTIGATE** | Runner |
| `scripts/deployment-health-gate.sh` | script | dead | **ARCHIVE** | Validation |
| `scripts/deployment_verification_full.exs` | script | active | **KEEP** | Validation |
| `scripts/emergency-rollback.sh (+ scripts/emergency_rollback.sh, scripts/rollback/emergency-rollback.sh)` | script | unclear | **INVESTIGATE** | Runner |
| `scripts/gitlab-deploy.sh` | script | unclear | **INVESTIGATE** | Runner |
| `scripts/semantic-release-elixir.js` | script | active | **KEEP** | Runner |
| `scripts/validate-production.sh` | script | active | **KEEP** | Validation |
| `scripts/validate-routes.sh` | script | active | **KEEP** | Validation |
| `scripts/zero-downtime-deploy.sh (+ zero-downtime-deploy-orchestrator.sh, zero-downtime-verification.sh, production/zero-downtime-deploy.sh)` | script | unclear | **INVESTIGATE** | Runner |

## doctrine-gates (172)

| Component | Kind | Status | Verdict | Target |
|---|---|---|---|---|
| `.aiad/commands/hygiene-unified.md` | doc | dead | **ARCHIVE** | Validation |
| `.aiad/policies/team-no-bypass-doctrine.policy.md` | doc | active | **KEEP** | Validation |
| `.aiad/policies/{absolute-no-verify-ban,no-verify-absolute-prohibition,quality-bypass-absolute-prohibition,skip-quality-gates-prohibition}.policy.md` | doc | legacy | **MERGE** | Validation |
| `.claude/skills/guardrails/SKILL.md` | doc | active | **MERGE** | Validation |
| `.claude/skills/perf-gate/SKILL.md` | doc | unclear | **INVESTIGATE** | Validation |
| `.githooks/commit-msg` | hook | active | **KEEP** | Validation |
| `.githooks/commit-msg.d/10-gitl-issue-linkage` | hook | dead | **MERGE** | Validation |
| `.githooks/legacy/` | other | dead | **ARCHIVE** | none |
| `.githooks/post-commit-quality-dna-sync` | hook | dead | **ARCHIVE** | none |
| `.githooks/pre-commit-ansi-blocker` | hook | dead | **ARCHIVE** | none |
| `.githooks/pre-commit-archer-supreme` | hook | legacy | **ARCHIVE** | none |
| `.githooks/pre-commit-archer-supreme-validation` | hook | dead | **ARCHIVE** | none |
| `.githooks/pre-commit-bypass-guard` | hook | legacy | **ARCHIVE** | none |
| `.githooks/pre-commit-forbidden-patterns` | hook | dead | **ARCHIVE** | none |
| `.githooks/pre-commit-ip-leakage-prevention` | hook | legacy | **INVESTIGATE** | Validation |
| `.githooks/pre-commit-nmnd-supreme` | hook | dead | **ARCHIVE** | none |
| `.githooks/pre-commit-regression-test-enforcement` | hook | dead | **MERGE** | Validation |
| `.githooks/pre-commit-security` | hook | legacy | **ARCHIVE** | none |
| `.githooks/pre-commit-shellcheck` | hook | dead | **INVESTIGATE** | Validation |
| `.githooks/pre-commit.d/01-universal-doctrine-enforcement` | hook | legacy | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/03-ai-review-gate` | hook | active | **KEEP** | Validation |
| `.githooks/pre-commit.d/05-nmnd-enforcement` | hook | dead | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/10-fllm-compliance` | hook | dead | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/10-javascript-production` | hook | legacy | **INVESTIGATE** | Validation |
| `.githooks/pre-commit.d/15-m5m-enforcement` | hook | dead | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/20-tach-enforcement` | hook | dead | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/22-nmsc-enforcement` | hook | dead | **INVESTIGATE** | Validation |
| `.githooks/pre-commit.d/22-zero-enforcement` | hook | legacy | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/24-perf-enforcement` | hook | dead | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/26-seal-enforcement` | hook | legacy | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/27-submodule-integrity-guard` | hook | dead | **INVESTIGATE** | Validation |
| `.githooks/pre-commit.d/28-deps-enforcement` | hook | dead | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/30-docs-enforcement` | hook | dead | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/32-otel-enforcement` | hook | dead | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/34-gitl-enforcement` | hook | dead | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/36-know-enforcement` | hook | dead | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/38-rdme-enforcement` | hook | legacy | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/40-real-enforcement` | hook | dead | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/42-nllb-enforcement` | hook | legacy | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/44-cze-language-check` | hook | active | **INVESTIGATE** | Validation |
| `.githooks/pre-commit.d/45-orchestration-fanout-check` | hook | dead | **INVESTIGATE** | Validation |
| `.githooks/pre-commit.d/45-pvl-ect-jse-stack` | hook | dead | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/46-team-no-bypass-check` | hook | legacy | **INVESTIGATE** | Validation |
| `.githooks/pre-commit.d/47-burl-base-url-hygiene` | hook | active | **KEEP** | Validation |
| `.githooks/pre-commit.d/47-bypass-counter` | hook | legacy | **INVESTIGATE** | Validation |
| `.githooks/pre-commit.d/48-cdup-component-duplication` | hook | active | **KEEP** | Validation |
| `.githooks/pre-commit.d/49-mloc-migration-locality-check` | hook | legacy | **INVESTIGATE** | Validation |
| `.githooks/pre-commit.d/50-apple-metadata-prevention` | hook | legacy | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/52-skill-frontmatter-validation` | hook | legacy | **INVESTIGATE** | Validation |
| `.githooks/pre-commit.d/55-iintel-schema-check` | hook | legacy | **INVESTIGATE** | Validation |
| `.githooks/pre-commit.d/55-promo-claim-validation` | hook | legacy | **INVESTIGATE** | Validation |
| `.githooks/pre-commit.d/75-perf-doctrine-enhanced` | hook | dead | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/75-session-context-timestamp-enforcement` | hook | dead | **INVESTIGATE** | Validation |
| `.githooks/pre-commit.d/95-nclb-validation` | hook | dead | **ARCHIVE** | Validation |
| `.githooks/pre-commit.d/javascript-nwb-validation` | hook | dead | **ARCHIVE** | Validation |
| `.githooks/pre-push` | hook | active | **MERGE** | Validation |
| `.githooks/pre-push-ai-review` | hook | active | **KEEP** | Scope |
| `.githooks/pre-push-aiad-gate-marker` | hook | active | **KEEP** | Validation |
| `.githooks/pre-push-bypass-guard` | hook | legacy | **ARCHIVE** | none |
| `.githooks/pre-push-hbfs` | hook | legacy | **ARCHIVE** | none |
| `.githooks/pre-push-quality-gates` | hook | unclear | **ARCHIVE** | none |
| `.githooks/pre-push-security` | hook | dead | **ARCHIVE** | none |
| `.githooks/pre-push-six-sigma` | hook | legacy | **ARCHIVE** | none |
| `.githooks/pre-push-validation` | hook | dead | **ARCHIVE** | none |
| `.github/codeql/codeql-config.yml` | other | dead | **DELETE** | none |
| `.github/workflows/archive/quality-gates.yml` | ci_job | dead | **ARCHIVE** | none |
| `.github/workflows/archive/security-audit.yml` | ci_job | dead | **ARCHIVE** | none |
| `.github/workflows/ci.yml:fllm-ratchet` | ci_job | active | **MERGE** | Validation |
| `.github/workflows/ci.yml:nllb-broken-images-ratchet` | ci_job | active | **MERGE** | Validation |
| `.github/workflows/ci.yml:nllb-ratchet-test` | ci_job | active | **KEEP** | Validation |
| `.github/workflows/ci.yml:ratchet-baseline-slack` | ci_job | active | **KEEP** | Validation |
| `.github/workflows/ci.yml:tach-ratchet` | ci_job | active | **MERGE** | Validation |
| `.github/workflows/ci.yml:zero-ratchet` | ci_job | active | **MERGE** | Validation |
| `.github/workflows/deprecated/scheduled.yml` | ci_job | dead | **ARCHIVE** | none |
| `.github/workflows/security.yml:audit` | ci_job | active | **KEEP** | Validation |
| `.gitlab-ci.yml:submodule:integrity:guard` | ci_job | active | **KEEP** | Validation |
| `.gitlab-ci/docs-enforcement.yml` | ci_include | active | **KEEP** | Docs |
| `.gitlab-ci/doctrine-enforcement.yml` | ci_include | active | **KEEP** | Validation |
| `.gitlab-ci/doctrine-enforcement.yml:doctrine:enforcement` | ci_job | active | **KEEP** | Validation |
| `.gitlab-ci/doctrine-enforcement.yml:doctrine:no-verify-detector` | ci_job | active | **MERGE** | Validation |
| `.gitlab-ci/doctrine-enforcement.yml:doctrine:readme-freshness` | ci_job | active | **MERGE** | Validation |
| `.gitlab-ci/doctrine-enforcement.yml:reference_graph:validate` | ci_job | unclear | **INVESTIGATE** | Validation |
| `.gitlab-ci/evolution.yml` | ci_include | active | **INVESTIGATE** | Validation |
| `.gitlab-ci/no-verify-detector.yml` | ci_include | active | **KEEP** | Validation |
| `.gitlab-ci/quality-gates.yml` | ci_include | dead | **ARCHIVE** | Validation |
| `.gitlab-ci/quality-gates.yml:quality:detect:{precommit,prepush,ci}` | ci_job | dead | **ARCHIVE** | Validation |
| `.gitlab-ci/quality-gates.yml:quality:evidence:validate + quality:tamper:detect` | ci_job | dead | **ARCHIVE** | Validation |
| `.gitlab-ci/quality-gates.yml:quality:lockdown:check` | ci_job | dead | **DELETE** | none |
| `.gitlab-ci/quality-gates.yml:quality:release + quality:scheduled` | ci_job | dead | **ARCHIVE** | Validation |
| `.gitlab-ci/quality-gates.yml:quality:verify:{precommit,prepush,ci}` | ci_job | dead | **ARCHIVE** | Validation |
| `.gitlab-ci/quality.yml:quality:epistemic` | ci_job | dead | **DELETE** | Validation |
| `.gitlab-ci/repo-hygiene.yml` | ci_include | active | **KEEP** | Validation |
| `.gitlab-ci/scripts/credo-nmnd-enforcement.sh` | script | active | **KEEP** | Validation |
| `.gitlab-ci/scripts/enterprise-quality-gates.sh` | script | dead | **DELETE** | none |
| `.gitlab-ci/scripts/nmnd-quality-gate.sh` | script | active | **INVESTIGATE** | Validation |
| `.gitlab-ci/scripts/quality-unified.sh` | script | active | **KEEP** | Validation |
| `.gitlab-ci/security.yml` | ci_include | active | **KEEP** | Validation |
| `.gitlab-ci/six-sigma.yml` | ci_include | dead | **DELETE** | none |
| `.gitlab-ci/skip-quality-gates-enforcer.yml` | ci_include | dead | **DELETE** | none |
| `.gitlab-ci/supply-chain.yml` | ci_include | active | **KEEP** | Validation |
| `.gitlab-ci/tamper-guard.yml` | ci_include | active | **KEEP** | Validation |
| `.gitlab-ci/ultra-quality.yml` | ci_include | active | **KEEP** | Validation |
| `apps/prismatic/lib/mix/tasks/check/doctrines.ex` | mix_task | active | **KEEP** | Validation |
| `apps/prismatic/lib/mix/tasks/check/doctrines/zero.ex` | module | active | **KEEP** | Validation |
| `apps/prismatic/lib/mix/tasks/hygiene.scan.ex` | mix_task | dead | **DELETE** | Validation |
| `apps/prismatic/lib/mix/tasks/quality/gates_fast.ex` | mix_task | active | **KEEP** | Validation |
| `justfile:add-markers (4371-4372), tach-exempt-staged (4375-4376), real-exempt-staged (4379-4380)` | just_recipe | active | **INVESTIGATE** | Validation |
| `justfile:ai-review (2879-2884), ai-review-mock (2887-2892), ai-review-override (2895-2900), ai-review-mock-pass/warning/fail (2971-2992), ai-review-test (2963-2968)` | just_recipe | active | **KEEP** | Validation |
| `justfile:ai-review-show (2903-2913), ai-review-export (2916-2927), ai-review-stats (3022-3050), ai-review-validate (2930-2960), ai-review-clean (2995-3001), ai-review-override-create (3004-3019)` | just_recipe | active | **INVESTIGATE** | Validation |
| `justfile:enforce-quality (609-619)` | just_recipe | unclear | **MERGE** | Validation |
| `justfile:operational-discipline-check (964-966)` | just_recipe | active | **KEEP** | Validation |
| `justfile:rdme-audit-apps (1492-1495), rdme-audit-apps-json (1498-1501), rdme-scaffold-apps (1504-1507), rdme-scaffold-apps-apply (1510-1513), rdme-scaffold-app (1516-1519)` | just_recipe | active | **KEEP** | Validation |
| `justfile:test-submodule-integrity (1657-1660)` | just_recipe | active | **KEEP** | Validation |
| `justfile:validate-all-doctrines (+ validate-zero, validate-tach, ...)` | just_recipe | legacy | **MERGE** | Validation |
| `justfile:validate-all-doctrines (1610-1612)` | just_recipe | active | **MERGE** | Validation |
| `justfile:validate-complete-doctrine (955-961)` | just_recipe | active | **MERGE** | Validation |
| `justfile:validate-doctrine (593-606)` | just_recipe | active | **MERGE** | Validation |
| `justfile:validate-doctrine-mission (1615-1620), validate-prompt-registry (1623-1628), validate-docs-prompt-corpus (1631-1636)` | just_recipe | active | **KEEP** | Validation |
| `justfile:validate-doctrine-universal (1004-1009)` | just_recipe | unclear | **INVESTIGATE** | Validation |
| `justfile:validate-fllm (848-852)` | just_recipe | active | **KEEP** | Validation |
| `justfile:validate-fllm-components (855-859), validate-fllm-colors (862-867), validate-fllm-typography (870-874), validate-fllm-responsive (877-881), validate-fllm-documentation (884-890)` | just_recipe | unclear | **ARCHIVE** | Validation |
| `justfile:validate-gitl (1318-1361), gitl-audit (1364-1376), gitl-create-issue (1380-1382)` | just_recipe | active | **INVESTIGATE** | Validation |
| `justfile:validate-know (1385-1424), know-glossary-gaps (1427-1459)` | just_recipe | active | **KEEP** | Validation |
| `justfile:validate-m5m (893-900), validate-m5m-timing (903-907), validate-m5m-breaks (910-914), validate-m5m-tracking (917-921)` | just_recipe | unclear | **ARCHIVE** | Validation |
| `justfile:validate-nclb (973-978), validate-nclb-claims (981-985), validate-nclb-evidence (988-993), validate-nclb-consistency (996-1001), fix-nclb (1012-1017), report-nclb (1020-1025), refresh-nclb (1028-1033)` | just_recipe | active | **KEEP** | Validation |
| `justfile:validate-nllb (1584-1589), validate-nllb-zola (1591-1595), validate-nllb-routes (1597-1601), validate-nllb-xrefs (1603-1607)` | just_recipe | active | **KEEP** | Validation |
| `justfile:validate-perf (1205-1225), validate-seal (1228-1253), validate-deps (1256-1275), validate-docs (1278-1297), validate-otel (1300-1315)` | just_recipe | active | **MERGE** | Validation |
| `justfile:validate-permanent (622-631)` | just_recipe | unclear | **INVESTIGATE** | Validation |
| `justfile:validate-ratchet-baselines (636-640), validate-push-gate-fail-closed (645-649), validate-pre-push-compile-waiver (655-659), validate-audit-append (665-669), validate-pre-push-gate-fails-closed (676-680), validate-pre-push-zola-lock-trust (682-686), validate-pre-push-marker-scope (688-692), validate-wait-for-postgres (699-703), validate-pre-receive-gate (709-713), validate-merge-result-fail-closed (719-723), validate-pre-push-stdin-forwarding (728-732), validate-commit-gate-wiring (737-741), validate-pre-push-waiver-classification (746-750), validate-check-database-read-only (755-759), validate-service-readiness (764-768), validate-precommit-merge-skip (771-775), validate-bypass-scanner (780-784), validate-merge-result-gate (792-796), validate-ai-review-invocation (809-813), validate-merge-result-config-isolation (815-819), validate-envrc-local (823-827), validate-dx-plugin (831-835), validate-set-e-arithmetic (840-845)` | just_recipe | active | **INVESTIGATE** | Validation |
| `justfile:validate-rdme (1462-1468), validate-rdme-links (1471-1475), rdme-coverage (1478-1481), rdme-generate-missing (1484-1487)` | just_recipe | active | **INVESTIGATE** | Validation |
| `justfile:validate-real (1522-1565), real-audit (1568-1581)` | just_recipe | active | **MERGE** | Validation |
| `justfile:validate-tach (1049-1065)` | just_recipe | active | **MERGE** | Validation |
| `justfile:validate-ultimate-best-practices (928-934), validate-ultimate-fix (937-940), validate-ultimate-strict (943-946), validate-ultimate-app (949-952)` | just_recipe | active | **KEEP** | Validation |
| `justfile:validate-zero (1177-1202)` | just_recipe | active | **MERGE** | Validation |
| `mix quality.gates.check (NONEXISTENT TASK)` | other | dead | **DELETE** | Validation |
| `mix zero.audit / mix zero.fix / mix gen.pillar.tasks (NONEXISTENT TASKS)` | other | dead | **DELETE** | none |
| `mix.exs:check.precommit` | alias | active | **KEEP** | Validation |
| `mix.exs:hygiene.scan` | alias | unclear | **MERGE** | Validation |
| `scripts/advanced-quality-gates.sh (+ activate-quality-gates.sh, autonomous-quality-assurance.sh, quality-evolution-engine.sh, setup-quality-gates.sh, test-quality-gates.sh, run-ir-hierarchy-quality-gates.sh)` | script | dead | **ARCHIVE** | Validation |
| `scripts/ai_review.sh` | script | active | **KEEP** | Validation |
| `scripts/ai_review_parser.sh` | script | active | **KEEP** | Validation |
| `scripts/calculate-qdp.sh (+ ci-qdp-check.sh, ci-qdp-gate.sh, pre-commit-qdp.sh, daily-qdp-elimination.sh, enhanced-qdp-discovery.sh, setup-qdp-enforcement.sh, verify-quality-debt-elimination.sh)` | script | dead | **ARCHIVE** | Validation |
| `scripts/check_operational_discipline.sh` | script | active | **KEEP** | Validation |
| `scripts/ci/check_submodule_integrity.sh` | script | active | **KEEP** | Validation |
| `scripts/ci/performance-gate.sh` | script | unclear | **INVESTIGATE** | Validation |
| `scripts/ci/quality-parity-check.sh` | script | active | **KEEP** | Validation |
| `scripts/ci/quality-parity-self-test.sh` | script | active | **KEEP** | Validation |
| `scripts/ci/scan-bypass-patterns.sh` | script | active | **KEEP** | Validation |
| `scripts/ci/validate_hygiene.sh` | script | active | **KEEP** | Validation |
| `scripts/enforce-no-verify-prohibition.sh` | script | active | **KEEP** | Validation |
| `scripts/git-no-verify-blocker.sh` | script | dead | **DELETE** | none |
| `scripts/git-no-verify-guard.sh` | script | active | **KEEP** | none |
| `scripts/hooks/aiad-commit-gate.sh` | script | active | **KEEP** | Validation |
| `scripts/hooks/aiad-override-policy.sh` | hook | active | **KEEP** | Validation |
| `scripts/hygiene-check.sh` | script | active | **KEEP** | Validation |
| `scripts/pre_commit_quality_gates.sh (+ setup_deployment_quality_gates.sh)` | script | legacy | **ARCHIVE** | Validation |
| `scripts/promo-sanitize.sh` | script | active | **KEEP** | Validation |
| `scripts/stabilization/doctrine_bypass_inventory.sh` | script | unclear | **INVESTIGATE** | Validation |
| `scripts/test_skill_frontmatter.sh (+ fix_skill_frontmatter.py)` | script | active | **KEEP** | Validation |
| `scripts/validate-cross-platform-claims.sh` | script | active | **KEEP** | Validation |
| `scripts/validate-decision-pipeline-audit.sh` | script | active | **KEEP** | Validation |
| `scripts/validate-fllm-compliance.sh` | script | active | **MERGE** | Validation |
| `scripts/validate-fllm-fouc.sh` | script | active | **KEEP** | Validation |
| `scripts/validate-i18n-audit.sh` | script | active | **KEEP** | Validation |
| `scripts/validate-nllb.sh` | script | active | **KEEP** | Validation |
| `scripts/validate-promo-broken-images.sh` | script | active | **MERGE** | Validation |
| `scripts/validate-promo-broken-refs.sh` | script | active | **KEEP** | Validation |
| `scripts/validate-rdme.sh` | script | active | **KEEP** | Validation |
| `scripts/validate-session-claims.sh` | script | active | **INVESTIGATE** | Validation |
| `scripts/validate-set-e-arithmetic.sh` | script | active | **KEEP** | Validation |
| `scripts/validate-tach-missing-tests.sh` | script | active | **KEEP** | Validation |
| `scripts/validate-zero-bare-rescue.sh` | script | active | **KEEP** | Validation |

## documentation (22)

| Component | Kind | Status | Verdict | Target |
|---|---|---|---|---|
| `.claude/modules/reference/protocols/core-enforcement-protocols.md` | doc | CONTRADICTORY | **INVESTIGATE** | Docs |
| `.githooks/README.md` | doc | legacy | **MERGE** | Docs |
| `.githooks/pre-commit.d/README.md` | doc | legacy | **MERGE** | Docs |
| `.github/workflows/README.md` | doc | legacy | **KEEP** | Docs |
| `.github/workflows/release-automation.yml:post-release-actions` | ci_job | dead | **DELETE** | none |
| `.gitlab-ci/OPTIMIZATION_REPORT.md` | doc | legacy | **ARCHIVE** | Docs |
| `.gitlab-ci/README.md` | doc | legacy | **KEEP** | Docs |
| `CLAUDE.md` | doc | CONTRADICTORY | **INVESTIGATE** | Docs |
| `apps/prismatic/lib/mix/tasks/check/consistency.ex` | mix_task | active | **MERGE** | Validation |
| `apps/prismatic/lib/mix/tasks/prismatic.stats.validate.ex` | mix_task | active | **MERGE** | Validation |
| `apps/prismatic/lib/mix/tasks/stats.update_docs.ex` | mix_task | active | **MERGE** | Docs |
| `apps/prismatic/lib/mix/tasks/truth.report.ex` | mix_task | unclear | **MERGE** | Docs |
| `apps/prismatic/lib/mix/tasks/truth.validate.ex` | mix_task | active | **KEEP** | Validation |
| `docs/ai-review/ENFORCEMENT_CONTRACT.md` | doc | CONTRADICTORY | **INVESTIGATE** | Docs |
| `docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md` | doc | STALE | **INVESTIGATE** | Docs |
| `docs/development/dx-flight-deck.md` | doc | PARTIALLY_CURRENT | **KEEP** | Docs |
| `docs/development/git-worktree-operating-system.md` | doc | PARTIALLY_CURRENT | **KEEP** | Docs |
| `docs/guides/development.md` | doc | STALE | **ARCHIVE** | Docs |
| `justfile:docs (3526-3568)` | just_recipe | active | **KEEP** | Docs |
| `justfile:sync-context (4154-4173)` | just_recipe | active | **KEEP** | Docs |
| `scripts/ (exclusion note — ~380 files not inventoried)` | other | active | **INVESTIGATE** | none |
| `scripts/session_context_new.sh (+ validate-session-context-names.sh, fix-session-context-names.sh, test-session-context-enforcement.sh)` | script | active | **KEEP** | Docs |

## dx-alias (17)

| Component | Kind | Status | Verdict | Target |
|---|---|---|---|---|
| `.aiad/commands/{cicd-unified,guardrails,pre-push,hooks,quality-gates,cascade,gitlab-ci}.md` | doc | active | **MERGE** | Docs |
| `.claude/skills/git/SKILL.md` | doc | active | **KEEP** | Runner |
| `justfile:default (517), dx (1667-1698), dx-aiad (1701-1725), dx-registry (1728-1750), find (2059-2114), quick (2117-2135), help (4054-4141), status (54-83), discover (86-119), network (122-149)` | just_recipe | active | **INVESTIGATE** | Docs |
| `justfile:dx-code (1910-1945, alias dev:2198), dx-test (1948-1976), dx-deploy (1979-2011), dx-onboard (2014-2056)` | just_recipe | active | **KEEP** | Docs |
| `justfile:dx-flight (2138-2142), dx-prompt (2145-2149), dx-route (2152-2157), dx-app (2160-2165), dx-file (2168-2173), dx-feature (2176-2181)` | just_recipe | active | **KEEP** | Docs |
| `justfile:lock/smoke/demo-seed/screenshots/package-demo (4011-4015) + _legacy_lock/_legacy_smoke/_legacy_demo_seed/_legacy_screenshots/_legacy_package_demo (4017-4047) + _legacy_ci (4034-4039)` | alias | legacy | **ARCHIVE** | none |
| `justfile:precommit + justfile:ci` | just_recipe | active | **KEEP** | Validation |
| `mix.exs:check.fast` | alias | active | **KEEP** | Validation |
| `scripts/ai_context_sync.sh` | script | active | **KEEP** | Docs |
| `scripts/aiad-prompt-list.sh (+ aiad-prompt-render.sh, aiad-prompt-validate.sh)` | script | active | **KEEP** | Docs |
| `scripts/bulk-add-markers.sh` | script | active | **KEEP** | none |
| `scripts/dx-flight.sh` | script | active | **KEEP** | Docs |
| `scripts/git-trees.sh` | script | legacy | **ARCHIVE** | Docs |
| `scripts/gitl-create-issue.sh` | script | active | **KEEP** | Docs |
| `scripts/lib/aiad-prompt-lib.sh` | script | active | **KEEP** | Docs |
| `scripts/lib/common.sh` | script | active | **KEEP** | Runner |
| `scripts/scripts.sh` | script | legacy | **ARCHIVE** | Docs |

## env-resolution (8)

| Component | Kind | Status | Verdict | Target |
|---|---|---|---|---|
| `.claude/skills/env-check/SKILL.md` | doc | active | **MERGE** | Env |
| `justfile:1-47 (settings + exported vars)` | other | active | **KEEP** | Env |
| `justfile:_check_database (3900-3934), db-reset (3936-3961)` | just_recipe | active | **KEEP** | Services |
| `justfile:_ensure_services (3795-3819), _check_services (3821-3881), _check_pool_sizes (3883-3898)` | just_recipe | active | **KEEP** | Services |
| `justfile:services (3456-3474), services-start/stop/restart/status (3987-4003)` | just_recipe | active | **KEEP** | Services |
| `scripts/run-platform-service.sh` | script | active | **WRAP_TEMPORARILY** | Env |
| `scripts/worktree-env.sh` | script | active | **MERGE** | Env |
| `scripts/wt/lib.sh` | script | active | **KEEP** | Env |

## hook-dispatch (30)

| Component | Kind | Status | Verdict | Target |
|---|---|---|---|---|
| `.claude/skills/cicd-unified/SKILL.md` | doc | active | **KEEP** | Validation |
| `.claude/skills/commit/SKILL.md` | doc | active | **KEEP** | Runner |
| `.claude/skills/hooks/SKILL.md` | doc | active | **MERGE** | Validation |
| `.githooks/post-checkout-trinity` | hook | legacy | **ARCHIVE** | none |
| `.githooks/post-commit` | hook | active | **KEEP** | Telemetry |
| `.githooks/pre-commit` | hook | active | **KEEP** | Validation |
| `.githooks/pre-commit.d/54-worktree-claimed-paths` | hook | unclear | **INVESTIGATE** | Scope |
| `apps/prismatic/lib/mix/tasks/aiad/commit_gate.ex` | mix_task | unclear | **INVESTIGATE** | Runner |
| `justfile:hook-analyze (4579-4582), hook-execute (4585-4588), hook-metrics (4591-4594), hook-benchmark (4597-4607), hook-docs (4610-4615)` | just_recipe | unclear | **INVESTIGATE** | Runner |
| `justfile:hooks-check (181-210)` | just_recipe | active | **KEEP** | Env |
| `justfile:hooks-install (157-179)` | just_recipe | active | **MERGE** | Env |
| `justfile:hooks-run (227-238)` | just_recipe | active | **KEEP** | Runner |
| `justfile:hooks-uninstall (212-225)` | just_recipe | active | **INVESTIGATE** | Env |
| `justfile:install-hooks (4653-4656)` | just_recipe | active | **KEEP** | Env |
| `justfile:setup-hooks (1036-1042)` | just_recipe | active | **DELETE** | Env |
| `scripts/ci/install-hooks.sh` | script | active | **KEEP** | Env |
| `scripts/ci/quality-fast.sh (relationship record: .githooks/pre-commit inline Layer-1)` | other | active | **MERGE** | Validation |
| `scripts/enforce.sh` | script | legacy | **ARCHIVE** | Runner |
| `scripts/git-hooks/commit-msg` | hook | dead | **DELETE** | none |
| `scripts/hook-executor.sh` | script | unclear | **INVESTIGATE** | Validation |
| `scripts/hooks/install.sh` | script | active | **MERGE** | Runner |
| `scripts/hooks/post-bash-verify.sh` | hook | dead | **DELETE** | none |
| `scripts/hooks/post-write-quality.sh` | hook | active | **KEEP** | Runner |
| `scripts/hooks/pre-write-check.sh` | hook | active | **KEEP** | Runner |
| `scripts/install-archer-supreme-hooks.sh (+ install-no-mercy-hooks.sh, install-coverage-hooks.sh, install-ultimate-enforcement-hooks.sh, install-executive-gating.sh, setup-hardwired-gating.sh, setup-absolute-enforcement-v7.sh, absolute-enforcement-setup.sh, setup-core-lock-enforcement.sh, setup-credo-enforcement.sh, credo-pre-commit-hook.sh, setup-gitlab-enforcement.sh, install-brutal-gitlab-enforcement.sh, enforcement/HARD_ENFORCEMENT_v8.sh, setup-hbfs.sh)` | script | dead | **ARCHIVE** | Runner |
| `scripts/install-git-hooks.sh` | script | unclear | **INVESTIGATE** | Runner |
| `scripts/pre-commit-no-mercy.sh (+ pre-commit-orchestrator.sh, pre-commit-supreme-v2.sh)` | script | dead | **ARCHIVE** | Runner |
| `scripts/setup-hooks.sh` | script | legacy | **ARCHIVE** | Runner |
| `scripts/setup-quality-enforcement.sh` | script | legacy | **ARCHIVE** | Runner |
| `scripts/trinity-git-hooks-installer.sh (+ trinity-hooks-manager.sh)` | script | dead | **ARCHIVE** | Runner |

## local-ci (13)

| Component | Kind | Status | Verdict | Target |
|---|---|---|---|---|
| `justfile:ci (576-580)` | just_recipe | active | **KEEP** | Runner |
| `justfile:ci-list (4420-4422), ci-local (4429-4432), ci-lint (4435-4437), ci-trace (4440-4442)` | just_recipe | active | **INVESTIGATE** | Runner |
| `justfile:ci-local-fast (4659-4662), ci-local-full (4665-4668), ci-local-full-fast (4671-4674), ci-local-merge-result (4677-4680)` | just_recipe | active | **INVESTIGATE** | Runner |
| `justfile:ci-local-gitlab-list (4683-4686), ci-local-gitlab-job (4689-4692), ci-local-gitlab-quality (4695-4698), ci-runner-doctor (4713-4716)` | just_recipe | active | **MERGE** | Runner |
| `justfile:ci-parity-check (4701-4704), ci-parity-self-test (4707-4710)` | just_recipe | active | **KEEP** | Validation |
| `justfile:runner-status (4392-4394), runner-setup (4398-4400), runner-restart (4403-4407), runner-unregister (4410-4412), runner-tune (4415-4417), runner-upgrade (4445-4450)` | just_recipe | active | **KEEP** | Runner |
| `mix.exs:check.ci` | alias | active | **INVESTIGATE** | Validation |
| `scripts/ci/local-ci-doctor.sh` | script | unclear | **MERGE** | Runner |
| `scripts/ci/local-ci-env.sh` | script | dead | **INVESTIGATE** | Env |
| `scripts/ci/local-ci-services.sh` | script | unclear | **INVESTIGATE** | Services |
| `scripts/ci/local-gitlab-quality.sh` | script | active | **MERGE** | Validation |
| `scripts/ci/local-gitlab-runner.sh + scripts/ci/local-gitlab-quality.sh + scripts/ci/quality-full.sh` | script | active | **MERGE** | Runner |
| `scripts/setup-local-gitlab-runner.sh` | script | active | **KEEP** | Runner |

## local-runner (2)

| Component | Kind | Status | Verdict | Target |
|---|---|---|---|---|
| `justfile:run (489-502), scripts-list (505-510)` | just_recipe | active | **KEEP** | Runner |
| `scripts/ci/local-gitlab-runner.sh` | script | active | **KEEP** | Runner |

## remote-ci (17)

| Component | Kind | Status | Verdict | Target |
|---|---|---|---|---|
| `.aiad/workflows/gitlab-cicd-recovery.workflow.md` | doc | unclear | **INVESTIGATE** | Validation |
| `.claude/skills/gitlab-ci/SKILL.md` | doc | active | **MERGE** | Validation |
| `.gitlab-ci.yml` | ci_include | active | **KEEP** | Runner |
| `.gitlab-ci/container-security.yml` | ci_include | dead | **INVESTIGATE** | Validation |
| `.gitlab-ci/enterprise-pipeline.yml` | ci_include | unclear | **MERGE** | Runner |
| `.gitlab-ci/merge-trains.yml` | ci_include | active | **INVESTIGATE** | Validation |
| `.gitlab-ci/release.yml` | ci_include | active | **INVESTIGATE** | Runner |
| `.gitlab-ci/version-management.yml` | ci_include | unclear | **INVESTIGATE** | Runner |
| `apps/prismatic/lib/mix/tasks/quality/gates_ci.ex` | mix_task | dead | **ARCHIVE** | Validation |
| `scripts/ci/gitlab-ci-lint-api.sh` | script | unclear | **KEEP** | Validation |
| `scripts/ci/lint_gitlab_ci.sh` | script | active | **KEEP** | Validation |
| `scripts/ci/validate-ci-yaml.sh` | script | dead | **DELETE** | none |
| `scripts/ci/validate-gitlab-ci.sh` | script | legacy | **ARCHIVE** | none |
| `scripts/gitlab-ci-status.sh` | script | unclear | **DELETE** | none |
| `scripts/gitlab-reality-sync.sh` | script | unclear | **INVESTIGATE** | Telemetry |
| `scripts/gitlab/create-milestone-issues.sh` | script | dead | **ARCHIVE** | none |
| `scripts/gitlab/sync-milestones.sh` | script | dead | **ARCHIVE** | none |

## scope-detection (4)

| Component | Kind | Status | Verdict | Target |
|---|---|---|---|---|
| `.aiad/commands/git-trees.md` | doc | active | **KEEP** | Scope |
| `.gitlab-ci/perimeter-boundaries.yml` | ci_include | dead | **INVESTIGATE** | Scope |
| `apps/prismatic/lib/mix/tasks/check/doctrines/helpers.ex` | mix_task | active | **KEEP** | Scope |
| `scripts/ci/quality-merge-result.sh` | script | active | **MERGE** | Validation |

## telemetry (33)

| Component | Kind | Status | Verdict | Target |
|---|---|---|---|---|
| `.githooks/lib/audit.sh` | script | active | **KEEP** | Telemetry |
| `.githooks/post-commit-ai-review` | hook | active | **KEEP** | Telemetry |
| `.githooks/post-commit-dx-brutalist` | hook | legacy | **ARCHIVE** | none |
| `.github/workflows/dx-brutalist-analysis.yml:dx-brutalist-analysis` | ci_job | legacy | **DELETE** | none |
| `.github/workflows/pr-automation.yml` | ci_job | unclear | **INVESTIGATE** | none |
| `.github/workflows/production-monitoring.yml:production-health-check` | ci_job | legacy | **ARCHIVE** | Telemetry |
| `.gitlab-ci.yml:ci:runner:diagnostics` | ci_job | active | **KEEP** | Runner |
| `.gitlab-ci/monitoring.yml` | ci_include | dead | **DELETE** | none |
| `.gitlab-ci/pipeline-efficiency.yml:pipeline:analytics` | ci_job | active | **INVESTIGATE** | Telemetry |
| `.gitlab-ci/ultra-monitoring.yml` | ci_include | active | **INVESTIGATE** | Telemetry |
| `apps/prismatic/lib/mix/tasks/health.report.ex (+ health.monitor.ex)` | mix_task | unclear | **INVESTIGATE** | Telemetry |
| `apps/prismatic/lib/mix/tasks/health.score.ex` | mix_task | active | **KEEP** | Telemetry |
| `apps/prismatic/lib/mix/tasks/logs.autoheal.ex` | mix_task | active | **KEEP** | Telemetry |
| `justfile:claude-doctor (4626-4628), claude-session-probe (4631-4634), claude-guardian (4637-4640), claude-freeze-diagnostics (4644-4648)` | just_recipe | active | **KEEP** | Telemetry |
| `justfile:doctor (3644-3684)` | just_recipe | active | **KEEP** | Telemetry |
| `justfile:emergency (3616-3642)` | just_recipe | active | **MERGE** | Telemetry |
| `justfile:emergency-guardian-start/stop/status/logs (3575-3592), integration-monitor (3595-3597), production-monitor (3599-3602), emergency-dashboard (3604-3607), emergency-procedures (3609-3614)` | just_recipe | active | **KEEP** | Telemetry |
| `justfile:health (1753-1837, alias h)` | just_recipe | active | **MERGE** | Telemetry |
| `justfile:metrics (3361-3382)` | just_recipe | active | **MERGE** | Telemetry |
| `scripts/benchmark-performance.sh (+ benchmark-credo-nmnd.sh, benchmark_startup.exs, startup_benchmark.exs, validate-benchmarks.sh)` | script | unclear | **INVESTIGATE** | Telemetry |
| `scripts/ci/quality-dna-snapshot.sh` | script | active | **INVESTIGATE** | Telemetry |
| `scripts/dev-observer.sh` | script | active | **KEEP** | Services |
| `scripts/dev/claude_freeze_doctor.sh` | script | active | **KEEP** | Telemetry |
| `scripts/dev/claude_session_probe.sh` | script | active | **KEEP** | Telemetry |
| `scripts/dev/claude_tmux_guardian.sh` | script | active | **KEEP** | Telemetry |
| `scripts/emergency/emergency-health-guardian.sh` | script | active | **KEEP** | Telemetry |
| `scripts/emergency/integration-failure-monitor.sh (+ production-monitor.sh, emergency-dashboard.sh, emergency-alert-processor.sh)` | script | active | **KEEP** | Telemetry |
| `scripts/hook-dependency-analyzer.sh` | script | active | **KEEP** | Telemetry |
| `scripts/hook-metrics-aggregator.sh` | script | active | **KEEP** | Telemetry |
| `scripts/hooks/session-init.sh` | hook | unclear | **INVESTIGATE** | Telemetry |
| `scripts/hooks/session-save.sh` | hook | unclear | **INVESTIGATE** | Telemetry |
| `scripts/hooks/session-tracker.sh` | hook | unclear | **INVESTIGATE** | Telemetry |
| `scripts/production-monitor.sh (+ monitor-production-health.sh, monitor-production-health.exs, production/health-monitor.sh)` | script | dead | **ARCHIVE** | Telemetry |

## test-orchestration (39)

| Component | Kind | Status | Verdict | Target |
|---|---|---|---|---|
| `.claude/skills/test-sprint/SKILL.md` | doc | active | **MERGE** | Runner |
| `.github/workflows/chart-integration-tests.yml` | ci_job | dead | **DELETE** | none |
| `.github/workflows/ci.yml:test` | ci_job | active | **INVESTIGATE** | Runner |
| `.github/workflows/mcp-testing.yml:test` | ci_job | active | **KEEP** | Runner |
| `.github/workflows/promo-e2e.yml:e2e-tests` | ci_job | active | **KEEP** | Runner |
| `.github/workflows/promo-e2e.yml:mobile-tests` | ci_job | active | **MERGE** | Runner |
| `.github/workflows/promo-e2e.yml:template-tests` | ci_job | active | **KEEP** | Runner |
| `.github/workflows/standalone-isolation-test.yml:test-standalone` | ci_job | active | **KEEP** | Runner |
| `.gitlab-ci/integration.yml` | ci_include | active | **MERGE** | Validation |
| `.gitlab-ci/integration.yml:integration:full-circle` | ci_job | active | **MERGE** | Validation |
| `.gitlab-ci/integration.yml:integration:full-report` | ci_job | active | **KEEP** | Validation |
| `.gitlab-ci/integration.yml:integration:health-check` | ci_job | active | **KEEP** | Validation |
| `.gitlab-ci/integration.yml:integration:{chatgpt-gitlab-bridge,aiad-coordination,3nl-layers,mycelial-network,mendel-evolution,e2e-scenarios,error-recovery}` | ci_job | active | **MERGE** | Validation |
| `.gitlab-ci/navigation.yml` | ci_include | dead | **ARCHIVE** | none |
| `.gitlab-ci/sparkline-contracts.yml` | ci_include | active | **KEEP** | Validation |
| `.gitlab-ci/templates.yml:.test_fast (vs .gitlab-ci/test.yml:.test_fast)` | other | legacy | **DELETE** | Validation |
| `.gitlab-ci/test.yml` | ci_include | active | **KEEP** | Validation |
| `.gitlab-ci/test.yml:test:all` | ci_job | active | **KEEP** | Validation |
| `.gitlab-ci/test.yml:test:contract` | ci_job | active | **KEEP** | Validation |
| `.gitlab-ci/test.yml:test:integration:critical` | ci_job | active | **KEEP** | Validation |
| `.gitlab-ci/test.yml:test:integration:lean4` | ci_job | active | **KEEP** | Validation |
| `.gitlab-ci/test.yml:test:stale` | ci_job | active | **INVESTIGATE** | Validation |
| `.gitlab-ci/test.yml:test:unit` | ci_job | active | **KEEP** | Validation |
| `justfile:check-osint (562-572)` | just_recipe | active | **KEEP** | Validation |
| `justfile:coverage (3334-3359)` | just_recipe | active | **MERGE** | Runner |
| `justfile:e2e-browser-setup (1110-1118), e2e-browser (1121-1124), e2e-browser-headed (1127-1130)` | just_recipe | active | **KEEP** | Runner |
| `justfile:test (2330-2361, alias t:2202)` | just_recipe | active | **MERGE** | Runner |
| `justfile:test-all (1645-1648)` | just_recipe | active | **MERGE** | Runner |
| `justfile:test-fast (1639-1642)` | just_recipe | active | **MERGE** | Runner |
| `justfile:test-tach (1068-1083), test-tach-unit (1086-1089), test-tach-property (1092-1095), test-tach-integration (1098-1101), test-tach-e2e (1104-1107), test-tach-benchmark (1133-1136), tach-coverage-report (1139-1146), tach-audit (1149-1174)` | just_recipe | active | **MERGE** | Runner |
| `scripts/ci/test_check_submodule_integrity.sh` | script | active | **KEEP** | Validation |
| `scripts/ci/test_hopax_ci.sh` | script | dead | **ARCHIVE** | none |
| `scripts/ci/verify-lean4-integration.sh` | script | legacy | **ARCHIVE** | none |
| `scripts/lib/test-framework.sh` | script | active | **KEEP** | Runner |
| `scripts/run_comprehensive_tests.sh (+ run_integration_tests.sh, test_phases.sh, optimize-test-performance.sh, generate_test_skeleton.sh)` | script | dead | **ARCHIVE** | Runner |
| `scripts/test-core-engine.sh` | script | unclear | **INVESTIGATE** | Runner |
| `scripts/test-standalone-isolation.sh` | script | active | **KEEP** | Validation |
| `scripts/test/wt/ (run.sh, test_unit.sh, test_integration.sh)` | script | active | **KEEP** | Validation |
| `scripts/tests/run-all-tests.sh` | script | unclear | **INVESTIGATE** | Runner |

## validation-graph (65)

| Component | Kind | Status | Verdict | Target |
|---|---|---|---|---|
| `.aiad/commands/quality-enforce.md` | doc | legacy | **MERGE** | Validation |
| `.aiad/commands/quality-unified.md` | doc | dead | **ARCHIVE** | Validation |
| `.aiad/workflows/cascade-quality-improvement.workflow.md` | doc | legacy | **ARCHIVE** | Validation |
| `.aiad/workflows/quality-gate-enforcement.workflow.md` | doc | legacy | **MERGE** | Validation |
| `.claude/skills/cascade/SKILL.md` | doc | active | **MERGE** | Validation |
| `.claude/skills/compile-zero/SKILL.md` | doc | active | **MERGE** | Validation |
| `.claude/skills/credo-sprint/SKILL.md` | doc | legacy | **ARCHIVE** | Validation |
| `.claude/skills/pre-push/SKILL.md` | doc | legacy | **MERGE** | Validation |
| `.claude/skills/quality-gates/SKILL.md` | doc | legacy | **ARCHIVE** | Validation |
| `.claude/skills/quality-sprint/SKILL.md` | doc | legacy | **ARCHIVE** | Validation |
| `.claude/skills/quality/SKILL.md` | doc | active | **KEEP** | Validation |
| `.claude/skills/validate/SKILL.md` | doc | unclear | **MERGE** | Validation |
| `.githooks/validate-universal-doctrine.sh` | script | dead | **ARCHIVE** | none |
| `.github/workflows/aiad.yml:validate` | ci_job | active | **KEEP** | Validation |
| `.github/workflows/archive/aiad-validation.yml` | ci_job | dead | **ARCHIVE** | none |
| `.github/workflows/archive/ci.yml` | ci_job | dead | **ARCHIVE** | none |
| `.github/workflows/archive/main-ci.yml` | ci_job | dead | **ARCHIVE** | none |
| `.github/workflows/ci.yml:ci-full` | ci_job | active | **KEEP** | Validation |
| `.github/workflows/ci.yml:quality` | ci_job | active | **KEEP** | Validation |
| `.github/workflows/ci.yml:summary` | ci_job | dead | **KEEP** | Validation |
| `.github/workflows/deployment_quality_gates.yml:quality_gates` | ci_job | legacy | **MERGE** | Validation |
| `.github/workflows/deprecated/feature-day.yml` | ci_job | dead | **ARCHIVE** | none |
| `.github/workflows/mcp-testing.yml:validate-config` | ci_job | active | **KEEP** | Validation |
| `.github/workflows/release-automation.yml:pre-release-tests` | ci_job | legacy | **ARCHIVE** | Validation |
| `.gitlab-ci.yml:ci:config:self-check` | ci_job | active | **KEEP** | Validation |
| `.gitlab-ci/integration.yml:integration:ontology:validate` | ci_job | active | **MERGE** | Validation |
| `.gitlab-ci/quality.yml` | ci_include | dead | **ARCHIVE** | Validation |
| `.gitlab-ci/quality.yml:quality:check` | ci_job | dead | **INVESTIGATE** | Validation |
| `.gitlab-ci/quality.yml:quality:ci` | ci_job | dead | **INVESTIGATE** | Validation |
| `.gitlab-ci/quality.yml:quality:dialyzer` | ci_job | dead | **ARCHIVE** | Validation |
| `.gitlab-ci/scripts/verify-credo-nmnd-integration.sh` | script | unclear | **MERGE** | Validation |
| `.gitlab-ci/shellcheck.yml` | ci_include | active | **KEEP** | Validation |
| `.gitlab-ci/test.yml:hawkeye:isolation` | ci_job | active | **KEEP** | Validation |
| `apps/prismatic/lib/mix/tasks/quality.gates_parallel.ex` | mix_task | dead | **DELETE** | none |
| `apps/prismatic/lib/mix/tasks/quality/gates.ex` | mix_task | unclear | **INVESTIGATE** | Validation |
| `apps/prismatic/lib/mix/tasks/quality/gates_supreme.ex` | mix_task | legacy | **ARCHIVE** | Validation |
| `apps/prismatic/lib/mix/tasks/ratchet.check.ex` | mix_task | legacy | **WRAP_TEMPORARILY** | Validation |
| `justfile:archer (245-251), archer-scan (254-259), archer-validate (262-267), archer-eliminate (270-275), archer-categorize (278-283)` | just_recipe | active | **MERGE** | Validation |
| `justfile:audit (3143-3159)` | just_recipe | active | **MERGE** | Validation |
| `justfile:check (543-546, alias fast:550, alias c:2193)` | just_recipe | active | **KEEP** | Validation |
| `justfile:debt-status (457-474), debt-scan (477-482)` | just_recipe | active | **INVESTIGATE** | Validation |
| `justfile:fix (3079-3100), fix-quick (2205-2208), fix-syntax (3964-3973), fix-warnings (3975-3985)` | just_recipe | active | **INVESTIGATE** | Validation |
| `justfile:format (3128-3141)` | just_recipe | active | **INVESTIGATE** | Validation |
| `justfile:format-check (1651-1654)` | just_recipe | active | **KEEP** | Validation |
| `justfile:lint (3102-3126)` | just_recipe | active | **KEEP** | Validation |
| `justfile:precommit (554-558, alias pre-commit:2212)` | just_recipe | active | **KEEP** | Validation |
| `justfile:quality (2843-2872)` | just_recipe | active | **MERGE** | Validation |
| `justfile:quality-ultimate (3057-3076)` | just_recipe | active | **MERGE** | Validation |
| `justfile:strict (583-586)` | just_recipe | active | **KEEP** | Validation |
| `justfile:supply-chain-audit (3166-3172), supply-chain-sbom (3175-3185), supply-chain-monitor (3188-3210), supply-chain-update (3213-3237), supply-chain-full (3240-3264), supply-chain-ci (3267-3273)` | just_recipe | active | **KEEP** | Validation |
| `scripts/ci/quality-fast.sh` | script | active | **KEEP** | Validation |
| `scripts/ci/quality-full.sh` | script | active | **KEEP** | Validation |
| `scripts/ci/test-quality-gates.sh` | script | legacy | **ARCHIVE** | none |
| `scripts/quality-full.sh` | script | dead | **DELETE** | Validation |
| `scripts/quality-quick.sh` | script | legacy | **ARCHIVE** | Validation |
| `scripts/quality-v2.sh` | script | legacy | **ARCHIVE** | Validation |
| `scripts/quality.sh` | script | legacy | **ARCHIVE** | Validation |
| `scripts/shellcheck-lint.sh` | script | active | **KEEP** | Validation |
| `scripts/validate-command-orchestration.sh` | script | active | **KEEP** | Validation |
| `scripts/validate-docs-prompt-corpus.sh` | script | active | **KEEP** | Validation |
| `scripts/validate-doctrine-mission-integration.sh` | script | active | **KEEP** | Validation |
| `scripts/validate-prompt-registry-integration.sh` | script | active | **KEEP** | Validation |
| `scripts/validate-scripts.sh` | script | unclear | **MERGE** | Validation |
| `scripts/validate-ultimate-best-practices.sh` | script | active | **KEEP** | Validation |
| `scripts/verify.sh` | script | unclear | **INVESTIGATE** | Validation |

## worktree-lifecycle (8)

| Component | Kind | Status | Verdict | Target |
|---|---|---|---|---|
| `.aiad/policies/wos-worktree-os-doctrine.policy.md` | doc | active | **KEEP** | Worktree |
| `.githooks/commit-msg.d/20-worktree-tag-suggest` | hook | dead | **ARCHIVE** | Worktree |
| `.githooks/post-checkout-wt-warn` | hook | dead | **ARCHIVE** | Worktree |
| `.githooks/pre-commit.d/53-worktree-root-guard` | hook | legacy | **INVESTIGATE** | Worktree |
| `justfile:wt-new (4467-4470), wt-list (4473-4476), wt-current (4479-4482), wt-status (4485-4488), wt-doctor (4491-4494), wt-claim (4497-4500), wt-unclaim (4503-4506), wt-sync (4509-4512), wt-env (4515-4518), wt-test (4521-4524), wt-merge (4527-4530), wt-abandon (4533-4536), wt-clean (4539-4542), wt-prune (4545-4548), wt-open-conflicts (4551-4554), wt-repair-metadata (4557-4560), wt-help (4563-4566)` | just_recipe | active | **KEEP** | Worktree |
| `justfile:wt-test-suite (4569-4572)` | just_recipe | active | **KEEP** | Worktree |
| `scripts/wt/operations.sh` | script | active | **KEEP** | Worktree |
| `scripts/wt/wt` | script | active | **KEEP** | Worktree |

---

## DELETE verdicts — full justification


### `.gitlab-ci/warmup.yml:warmup:plt`
- **Why**: Explicitly documented as overridden (.gitlab-ci.yml:29). Its 20m timeout would time out anyway (root comment: PLT needs 13-18min plus compile). Migration prerequisite: none.
- **Current callers**: NONE at runtime — root .gitlab-ci.yml:347 overrides this job name (root comment line 29 says so explicitly)
- **Migration prerequisite**: canonical capability `Cache` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: .gitlab-ci/warmup.yml:103-126; .gitlab-ci.yml:29,347-386

### `.githooks/simple-doctrine-update.sh`
- **Why**: One-shot migration script misfiled in .githooks; zero callers (grep of justfile+scripts+hooks+CI). Prerequisite: none — pure convenience script whose migration already ran.
- **Current callers**: UNKNOWN — greps of justfile+scripts+hooks+CI found no reference
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: caller grep => NONE

### `.githooks/update-agents-doctrine-enforcement.sh`
- **Why**: Same class as simple-doctrine-update.sh: completed one-shot migration, zero callers.
- **Current callers**: UNKNOWN — greps of justfile+scripts+hooks+CI found no reference
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: caller grep => NONE

### `.github/workflows/dx-brutalist-analysis.yml:cleanup`
- **Why**: Functionally a no-op: runs on a separate runner with no checkout, so the .tmp files from the analysis job are never present. Pure waste of a runner.
- **Current callers**: .github/workflows/dx-brutalist-analysis.yml (needs: dx-brutalist-analysis, if always())
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: .github/workflows/dx-brutalist-analysis.yml:195-205 (no actions/checkout step)

### `mix autoheal.baseline (NONEXISTENT TASK)`
- **Why**: Remove/replace all references (CLAUDE.md, trinity templates, tooling-status.sh); no implementation ever existed to migrate.
- **Current callers**: CLAUDE.md:588 (Evolution Commands); scripts/tooling-status.sh:45 (echo/doc); scripts/trinity-git-hooks-installer.sh:118; .githooks/pre-push:109 and .githooks/commit-msg:73 (self_healing_integration — invoked only from 'post-commit' dispatch branch; actual .githooks/post-commit is a different 'Project Synapse' script, so unreachable)
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: CLAUDE.md:588; .githooks/pre-push:102-110; .githooks/commit-msg:73

### `.gitlab-ci/warmup.yml:warmup:ultra`
- **Why**: Root config always overrides same-named jobs from includes; this copy is unreachable. Evidence: root defines warmup:ultra at .gitlab-ci.yml:307-341. Migration prerequisite: none (root definition is the live one). Bonus defect: reports.junit pointed at a non-JUnit JSON file (warmup.yml:67-68).
- **Current callers**: NONE at runtime — root .gitlab-ci.yml:307 overrides this job name
- **Migration prerequisite**: canonical capability `Cache` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: .gitlab-ci/warmup.yml:48-97; .gitlab-ci.yml:307-341 (winning definition); .gitlab-ci/warmup.yml:67-68 (junit: warmup_metrics.json)

### `.github/workflows/deployment_quality_gates.yml:deployment_readiness`
- **Why**: Placeholder job by its own admission (line 186: '# In a real workflow, you would create and push the tag here'); produces nothing but log noise. No caller depends on its outputs (grep of workflows/justfile/scripts found none). Prereq: none.
- **Current callers**: .github/workflows/deployment_quality_gates.yml (needs: quality_gates, if main)
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: .github/workflows/deployment_quality_gates.yml:158-187; .github/workflows/deployment_quality_gates.yml:186

### `.gitlab-ci/deploy.enhanced.yml`
- **Why**: No callers (root include absent, grep hits are archive docs only), untouched since 2026-02-28, fully superseded by deploy.yml Atomic v3. Migration prerequisite: none.
- **Current callers**: UNKNOWN — not included from .gitlab-ci.yml; only doc/archive references (docs/reports/archive/DEPLOYMENT_SUMMARY.md:75) and one historical permission entry in .claude/settings.local.json
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: .gitlab-ci.yml:20-103 (absent); .gitlab-ci/deploy.enhanced.yml:18,68,86,159,194,240; git log -1: 0950f4a08b 2026-02-28

### `.gitlab-ci/scripts/infrastructure-validator.sh`
- **Why**: Zero callers AND validates infrastructure directories (terraform/, k8s/) that the 2026 infra audit says do not meaningfully exist (docs/infrastructure/hashicorp/00-discovery-audit.md:65); untouched since 2026-03-11. Migration prerequisite: none.
- **Current callers**: UNKNOWN — greps of justfile+scripts+hooks+CI found no reference
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: grep 'infrastructure-validator' repo-wide: only the file itself; .gitlab-ci/scripts/infrastructure-validator.sh:20-25,97,270,442,580,670; git log -1: fddcdd6293 2026-03-11

### `justfile:rollback (3686-3693)`
- **Why**: Vacuous placeholder; the real path is production-recover. Callers: none found in scripts/hooks/CI; only a help-text mention. Migration prerequisite: update help text and any docs pointing at `just rollback` to production-recover.
- **Current callers**: justfile:help mentions deploy/rollback (105)
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: justfile:3686-3693; justfile:105

### `.github/codeql/codeql-config.yml`
- **Why**: No workflow consumes it (only upload-sarif is used, which does not read codeql-config). The custom queries target Elixir (queries/elixir/*.ql), a language CodeQL does not support — they can never run. Prerequisite: confirm GitHub default-setup CodeQL is not enabled on the repo (config sets disable-default-setup: false).
- **Current callers**: UNKNOWN — grep of .github/workflows/*.yml found only codeql-action/upload-sarif in security.yml; no codeql init/analyze step references this config
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: .github/codeql/codeql-config.yml:1-22; .github/codeql/queries/elixir/process-sleep-performance.ql; grep -rln codeql .github/workflows/*.yml → only security.yml (upload-sarif)

### `.gitlab-ci/quality-gates.yml:quality:lockdown:check`
- **Why**: Unreachable job invoking a nonexistent task. Migration prerequisite: none.
- **Current callers**: UNKNOWN — file not included
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: .gitlab-ci/quality-gates.yml:109-134; grep Aiad.Lockdown apps -> no matches

### `.gitlab-ci/quality.yml:quality:epistemic`
- **Why**: Doubly dead: file is not included AND `mix epistemic.gate` has no Mix.Tasks module (grep 'Mix.Tasks.Epistemic.Gate' over apps returns nothing; only apps/prismatic/lib/mix/tasks/epistemic/enforce_contracts.ex exists). Migration prerequisite: none — no caller, no callee.
- **Current callers**: UNKNOWN — file not included by root config
- **Migration prerequisite**: canonical capability `Validation` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: .gitlab-ci/quality.yml:106-124; grep 'Mix.Tasks.Epistemic.Gate' apps -> no matches

### `.gitlab-ci/scripts/enterprise-quality-gates.sh`
- **Why**: Zero callers anywhere (evidence: caller greps across .gitlab-ci*, justfile, scripts/, .githooks/, .github/ returned nothing); even its namesake enterprise-pipeline.yml re-implements the checks inline. Migration prerequisite: none.
- **Current callers**: UNKNOWN — greps of justfile+scripts+hooks+CI (with and without extension filters) found no reference
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: grep 'enterprise-quality-gates' repo-wide: only the file itself; .gitlab-ci/scripts/enterprise-quality-gates.sh:33-37,63,91,200,255,300,417,506,597; git log -1: fc9c0e3398 2026-06-06 (only shell-hardening sweep)

### `.gitlab-ci/six-sigma.yml`
- **Why**: Explicitly eliminated (ultra-quality.yml:6, OPTIMIZATION_REPORT.md:90,208), no include since the v6 consolidation, untouched since 2026-02-28. Migration prerequisite: fix the stale include example in .githooks/README.md:287.
- **Current callers**: UNKNOWN — not included; root include comment says ultra-quality 'Replaces quality.yml + quality-gates.yml + six-sigma.yml' (.gitlab-ci.yml:30); stale example include remains in .githooks/README.md:287
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: .gitlab-ci.yml:30; .gitlab-ci/ultra-quality.yml:6; .gitlab-ci/OPTIMIZATION_REPORT.md:90,208

### `.gitlab-ci/skip-quality-gates-enforcer.yml`
- **Why**: Fully subsumed by the live no-verify-detector.yml environment check (17-var superset); no include, last touched only by a mechanical image bump (2026-06-07). Migration prerequisite: update docs/ci/GITLAB_CI_HARDENING_REPORT.md:31 and the 2025-12-27 security report that list it as active.
- **Current callers**: UNKNOWN — not included from .gitlab-ci.yml (lines 20-103); docs/ci/GITLAB_CI_HARDENING_REPORT.md:31 claims it runs 'every push/MR' but that report predates the current include list
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: .gitlab-ci.yml:20-103 (absent); .gitlab-ci/skip-quality-gates-enforcer.yml:18-26,87; .gitlab-ci/no-verify-detector.yml:31-43 (superset)

### `apps/prismatic/lib/mix/tasks/hygiene.scan.ex`
- **Why**: Shadowed and redundant with both the bash script and the HYGIENE pillar module. Migration prerequisite: confirm no app-local invocation (grep found none), then remove either task or alias so one implementation owns the name.
- **Current callers**: UNKNOWN — alias shadowing makes `mix hygiene.scan` at root run scripts/hygiene-check.sh instead; no other caller found
- **Migration prerequisite**: canonical capability `Validation` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: apps/prismatic/lib/mix/tasks/hygiene.scan.ex:1,32; mix.exs:633-634 (Mix alias precedence over tasks)

### `mix quality.gates.check (NONEXISTENT TASK)`
- **Why**: Rename all call sites to quality.gates_fast (or the merged gate) and fix the gates_fast moduledoc. Evidence: no `defmodule Mix.Tasks.Quality.Gates.Check` in apps/*/lib (grep over all non-deps .ex).
- **Current callers**: .gitlab-ci/evolution.yml:123 (LIVE on schedule/web/api/tag: `mix quality.gates.check || QUALITY_DEGRADED=true` — always fails, so autoheal fix always triggers: vacuous guard); .githooks/pre-push:168 and .githooks/commit-msg:132 (in 'pre-commit' branch of trinity dispatch — unreachable under those filenames); .gitlab-ci/six-sigma.yml:118,224 (file not included in .gitlab-ci.yml); apps/prismatic/lib/mix/tasks/quality/gates_fast.ex:18-20 (moduledoc usage examples)
- **Migration prerequisite**: canonical capability `Validation` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: grep 'defmodule Mix.Tasks.Quality' apps/*/lib → no Gates.Check; .gitlab-ci/evolution.yml:123; .githooks/pre-push:168

### `mix zero.audit / mix zero.fix / mix gen.pillar.tasks (NONEXISTENT TASKS)`
- **Why**: Documentation vaporware (matches memory note 'doctrine enforcement ground truth'). Either implement as thin wrappers over existing ZERO tooling or excise from the production checklist — currently the P0 deployment plan is unexecutable as written.
- **Current callers**: CLAUDE.md:365-368 (zero.audit/zero.fix); CLAUDE.md:374 (gen.pillar.tasks BURL CDUP SCTX)
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: grep 'defmodule Mix\.Tasks\.Zero' apps → empty; grep gen.pillar apps → empty; CLAUDE.md:365-374

### `scripts/git-no-verify-blocker.sh`
- **Why**: No caller/installer references it anywhere in repo greps; git-no-verify-guard.sh is the referenced variant (bypass-guard exclusion list, enforce-no-verify-prohibition.sh). Migration prerequisite: confirm no developer shell profile aliases it (out-of-repo), then remove.
- **Current callers**: UNKNOWN — greps of justfile+scripts+hooks+CI found no reference (only its own header suggesting a manual alias)
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: scripts/git-no-verify-blocker.sh:14-19 (manual-alias-only install docs); grep of justfile/.githooks/.gitlab-ci*/.github/mix.exs/scripts returned only self-references

### `.github/workflows/release-automation.yml:post-release-actions`
- **Why**: Self-described placeholders (lines 489, 500); the generated doc is never committed or uploaded, so the job produces nothing. Notification jobs (failure-notification, success-notification, lines 502-556) are likewise echo-only.
- **Current callers**: .github/workflows/release-automation.yml (needs: create-release)
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: .github/workflows/release-automation.yml:445-500; .github/workflows/release-automation.yml:489; .github/workflows/release-automation.yml:500

### `justfile:setup-hooks (1036-1042)`
- **Why**: Strict subset of hooks-install (chmods only pre-commit, not all hooks). No callers found in justfile/scripts/hooks/CI greps. Migration prerequisite: none beyond removing doc mentions.
- **Current callers**: UNKNOWN — greps of justfile+scripts+hooks+CI found no reference
- **Migration prerequisite**: canonical capability `Env` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: justfile:1036-1042; justfile:157-179

### `scripts/git-hooks/commit-msg`
- **Why**: Nothing installs or references scripts/git-hooks/; the live commit-msg path is .githooks/commit-msg via core.hooksPath. Callers evidence: grep of installers (install.sh, install-git-hooks.sh, trinity installer) found no scripts/git-hooks reference. Migration prerequisite: port any unique verify_commit_scope.sh rules into the .githooks commit-msg chain first.
- **Current callers**: UNKNOWN — greps of justfile+scripts+hooks+CI found no reference; core.hooksPath points at .githooks/ whose commit-msg is the Trinity-generated hook
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: scripts/git-hooks/commit-msg:1-9 (delegates to verify_commit_scope.sh); .githooks/commit-msg:1-3 (Trinity master hook is the installed one); empty grep for 'scripts/git-hooks' outside check-aiad-enforcement.sh's generic find at scripts/check-aiad-enforcement.sh:156

### `scripts/hooks/post-bash-verify.sh`
- **Why**: Self-declared 'no-op placeholder for future enhancements'; costs a process spawn on every Bash tool call. Caller evidence: only .claude-plugin/hooks/hooks.json:31. Migration prerequisite: remove the hooks.json entry in the same change.
- **Current callers**: .claude-plugin/hooks/hooks.json:31
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: scripts/hooks/post-bash-verify.sh:10-13 ('Currently a no-op placeholder'); .claude-plugin/hooks/hooks.json:31

### `scripts/ci/validate-ci-yaml.sh`
- **Why**: No callers anywhere (justfile/scripts/hooks/CI/docs grep negative); its core pattern is also broken — `grep -rn "^\s*- |"` treats '|' literally in BRE only by accident and `\s` is a GNU extension, so on Alpine/BSD grep it matches nothing and always exits 0 (a vacuous guard, the class the repo's own memory doctrine flags). Migration prerequisite: if the literal-block rule still matters, add one check line to lint_gitlab_ci.sh; otherwise none — nothing consumes this script.
- **Current callers**: UNKNOWN — greps of justfile+scripts+hooks+CI found no reference
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: scripts/ci/validate-ci-yaml.sh:24 (pattern); scripts/ci/validate-ci-yaml.sh:55 (points to .aiad/guides/GITLAB-CI-YAML-PATTERNS.md); caller grep negative across justfile/scripts/.githooks/.gitlab-ci*/.github/docs

### `scripts/gitlab-ci-status.sh`
- **Why**: SEAL violation: committed credential 'glpat-…' at scripts/gitlab-ci-status.sh:8 — the token must be treated as compromised and rotated regardless of file disposition. No callers found; gitlab-deploy.sh provides the same status capability with env-based auth. Migration prerequisite: rotate/revoke the PAT, then remove the file (and note it persists in git history).
- **Current callers**: UNKNOWN — greps of justfile+scripts+hooks+CI found no reference
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: scripts/gitlab-ci-status.sh:8 (export GL_PAT="glpat-…" literal); scripts/gitlab-deploy.sh:12-16 (env-var-based alternative); empty caller grep

### `.github/workflows/dx-brutalist-analysis.yml:dx-brutalist-analysis`
- **Why**: The 'analysis' heredoc at line 110 uses quoted 'EOF' so even its shell variables never expand — the committed report is verbatim static fiction claiming '100/100 quality score' and 'Progress dominates maintenance' regardless of reality. It also pushes commits to main from CI (lines 170-188), violating the repo's no-auto-commit and hook doctrines. No consumer of .claude/reports/dx-brutalist found in justfile/scripts/hooks/CI greps. Prereq for deletion: none.
- **Current callers**: .github/workflows/dx-brutalist-analysis.yml on: push main (apps/.aiad/.claude/.github/scripts paths), cron '0 9 * * 1', workflow_dispatch
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: .github/workflows/dx-brutalist-analysis.yml:110-158 (quoted heredoc, static claims); .github/workflows/dx-brutalist-analysis.yml:170-188 (git push from CI); MEMORY feedback_no_auto_commit

### `.gitlab-ci/monitoring.yml`
- **Why**: Explicitly replaced (root comment), no include, untouched since 2026-02-28; its security:audit job name now lives in security.yml. Migration prerequisite: none.
- **Current callers**: UNKNOWN — not included; root comment explicitly says ultra-monitoring 'Replaces monitoring.yml' (.gitlab-ci.yml:51)
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: .gitlab-ci.yml:51 ('Replaces monitoring.yml'); .gitlab-ci/monitoring.yml:15,81,126,172,208,259; git log -1: 0950f4a08b 2026-02-28

### `.github/workflows/chart-integration-tests.yml`
- **Why**: The file is CORRUPTED: it contains literal ANSI color escape sequences on 413 of 479 lines (od dump shows \033[38;2;248;248;242m prefixes from a colored-output tool piped into the file) — it is not valid YAML and GitHub cannot parse it. Also pins Elixir 1.15.x (two majors stale). Migration prerequisite: none for deletion; if chart tests are wanted, recreate clean inside promo-e2e.yml.
- **Current callers**: UNKNOWN — file cannot be parsed by GitHub Actions, so it has no effective trigger
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: od -c .github/workflows/chart-integration-tests.yml → ESC[38;2;... bytes at offset 0; grep -c $'\033' → 413 lines; .github/workflows/chart-integration-tests.yml:22 (elixir 1.15.x)

### `.gitlab-ci/templates.yml:.test_fast (vs .gitlab-ci/test.yml:.test_fast)`
- **Why**: Delete the templates.yml:.test_fast copy (lines 375-391): it is unreachable (shadowed by test.yml's later include) and a drift trap. Migration prerequisite: none — grep shows all .test_fast extenders live in test.yml which carries its own definition.
- **Current callers**: test:unit, test:contract, test:stale, test:all (extend .test_fast)
- **Migration prerequisite**: canonical capability `Validation` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: .gitlab-ci/templates.yml:375-391; .gitlab-ci/test.yml:60-97; .gitlab-ci.yml:28,31 (include order determines winner)

### `apps/prismatic/lib/mix/tasks/quality.gates_parallel.ex`
- **Why**: Zero callers (greps of justfile+scripts+hooks+CI found no reference); functionality fully covered by gates/gates_supreme. Migration prerequisite: none — nothing invokes it.
- **Current callers**: UNKNOWN — greps of justfile+scripts+hooks+CI found no reference
- **Migration prerequisite**: canonical capability `none` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: apps/prismatic/lib/mix/tasks/quality.gates_parallel.ex:1-40,347-505

### `scripts/quality-full.sh`
- **Why**: Name collision with the canonical CI gate is actively dangerous (wrong script one tab-complete away). Callers evidence: only scripts/README.md:120. Migration prerequisite: fix that README row to point at scripts/ci/quality-full.sh.
- **Current callers**: scripts/README.md:120 (docs only) — every other 'quality-full.sh' grep hit resolves to scripts/ci/quality-full.sh
- **Migration prerequisite**: canonical capability `Validation` active (EPIC 1-5) — deletion executes in EPIC 6
- **Deletion gate**: caller re-audit (EPIC 6 §1) shows zero live runtime/tooling callers; evidence: diff of headers: root=45L generic, ci=140L 'canonical, mirrors CI'; grep -rn 'scripts/quality-full.sh' → only scripts/README.md:120

## MERGE verdicts — source → target

| Source | Target capability | Unique behavior to preserve |
|---|---|---|
| `scripts/chatgpt-status-pack.sh` | Artifact | Justfile-wired but functionally a thin layer over pack-sources' chatgpt profile; fold into pack-sources. |
| `.github/workflows (8+ workflows, inline cache steps)` | Cache | Key-format drift means workflows silently miss each other's caches (aiad.yml pins 'mix-1.17' while others embed env/matrix); extract one composite action or reusable workflow for Elixir setup+cache. |
| `.gitlab-ci.yml:warmup:plt` | Cache | PLT building exists in 5 places with 3 different freshness policies. Keep root's freshness-checked version as canonical, delete warmup.yml twin, make scripts delegate. |
| `.gitlab-ci/scripts/cache-manager.sh` | Cache | Two live callers but its warm path is a weaker duplicate of warmup-ultra.sh and its freshness predicate (mix.lock -nt) is copy-pasted in 3 places; fold warm into the warmup script and keep purge/monitor as the single cac |
| `.gitlab-ci/pipeline-efficiency.yml` | Runner | Second template library layered over templates.yml with colliding names and a THIRD cache-template family (.cache_*_smart) that greps show no job extends (verify before delete). .resource_large advertises saas-linux-larg |
| `.gitlab-ci/templates.yml:.timeout_warmup/.retry_infra_only (vs pipeline-efficiency.yml)` | Runner | One definition per template name. Pick the pipeline-efficiency values (documented v2 calibration) and delete the templates.yml copies, or vice versa — but not both. |
| `.gitlab-ci.yml:warmup:ultra` | Cache | Keep ONE warmup:ultra definition. Root and warmup.yml define the same job with diverging cache keys, rules, timeout (root extends .timeout_warmup which resolves to 20m from pipeline-efficiency.yml, warmup.yml hardcodes 3 |
| `.gitlab-ci/warmup.yml` | Cache | Keep warmup:build here; remove the shadowed warmup:ultra/warmup:plt twins (or move root's overrides here). Two-thirds of the file is dead-in-effect YAML that reads as authoritative. |
| `.gitlab-ci/ultra-performance.yml` | Telemetry | Only 2 jobs, both advisory, both duplicating deploy.yml's health/performance gates; fold into deploy.yml's verify stage and free the performance:regression name collision. |
| `justfile:deploy (2672-2704)` | Runner | Two deploy mechanisms coexist: config-file based (fly.staging.toml) here vs --app prismatic-prod in deploy-validate/deploy-production. CLAUDE.md documents the three-phase pipeline as canonical; this one should be folded  |
| `.aiad/policies/{absolute-no-verify-ban,no-verify-absolute-prohibition,quality-bypass-absolute-prohibition,skip-quality-gates-prohibition}.policy.md` | Validation | 735 combined lines (139+166+188+242) saying one sentence five different ways; TEAM policy (v2026, with hook 46 + CI pillar + narrow-case protocol) is the enforced canonical statement. Merge the env-var blacklist and audi |
| `.claude/skills/guardrails/SKILL.md` | Validation | Functionally a subset of /cicd-unified validate+repair. Its own parity table has drifted from reality: it mandates '.githooks/pre-push must use mix check.ci' (SKILL.md:141) but the actual .githooks/pre-push runs a trinit |
| `.githooks/commit-msg.d/10-gitl-issue-linkage` | Validation | Two copies of the same GITL v3.0.0 rules; the .d copy is dead and will silently drift from the live inline copy. Keep one. |
| `.githooks/pre-commit-regression-test-enforcement` | Validation | Recently maintained (Jul 2026) yet unreachable — effort is going into a dead copy while the live inline copy is the one enforcing. Consolidate into one implementation. |
| `.githooks/pre-push` | Validation | 852-line Trinity hook mixes policy (bypass audit, marker checks — stays in hook) with business logic (GitLab sync, Zola deploy-lock forensics, quality dispatch — extract to canonical capabilities). Execution DEFERRED: .g |
| `.github/workflows/ci.yml:fllm-ratchet` | Validation | Runs the identical script that the quality job already runs inside mix check.precommit (mix.exs:537) — same pipeline executes it twice. Merge the five standalone ratchet jobs into one fast-fail ratchet job or rely on che |
| `.github/workflows/ci.yml:nllb-broken-images-ratchet` | Validation | Fifth copy of the same ratchet job template; consolidate into one matrix/loop ratchet job. Script exists; not in check.precommit alias so it is the only CI runner of this specific script. |
| `.github/workflows/ci.yml:tach-ratchet` | Validation | Identical quadruple execution pattern as zero-ratchet (standalone job + check.precommit + check.ci + pre-push hook). |
| `.github/workflows/ci.yml:zero-ratchet` | Validation | Same script runs in this job, in the quality job via check.precommit, in ci-full via check.ci, and in the pre-push hook — four invocations of one validation on one push. One canonical ratchet stage suffices. |
| `.gitlab-ci/doctrine-enforcement.yml:doctrine:no-verify-detector` | Validation | Three separate CI surfaces detect no-verify bypasses, and this one degenerates into a duplicate full doctrine run because the changed-files scoping is computed but unused (lines 98-102: CHANGED_FILES interpolated into an |
| `.gitlab-ci/doctrine-enforcement.yml:doctrine:readme-freshness` | Validation | Standalone pillar job whose pillar is also part of the full doctrine:enforcement run in the same pipelines; both advisory. Merge into one job with per-pillar reporting once the debt is paid. |
| `justfile:enforce-quality (609-619)` | Validation | Yet another quality composition with no callers; fold into the canonical quality graph. |
| `justfile:validate-all-doctrines (+ validate-zero, validate-tach, ...)` | Validation | Replace recipe bodies with `mix check.doctrines --pillar X` calls (or delete recipes); current greps drift from zero.ex's check table and cannot fail, giving false assurance. |
| `justfile:validate-all-doctrines (1610-1612)` | Validation | Runs 12 validators but prints '17 pillars' — count drift; composed of advisory shadows so it passes when the real gate would fail. Replace with `mix check.doctrines` delegation. |
| `justfile:validate-complete-doctrine (955-961)` | Validation | One of FIVE overlapping 'validate everything' entries (validate-doctrine, -universal, -complete, -all-doctrines, mix check.doctrines); pick one graph. |
| `justfile:validate-doctrine (593-606)` | Validation | Grep reimplementation scanning only root lib/, while the enforced gate is mix check.doctrines over apps too — guaranteed drift; should delegate to the mix task. |
| `justfile:validate-perf (1205-1225), validate-seal (1228-1253), validate-deps (1256-1275), validate-docs (1278-1297), validate-otel (1300-1315)` | Validation | Five grep reimplementations of pillars that check.doctrines enforces in Elixir; every future pattern change must be made twice or the surfaces drift (MEMORY 2026-08-13: 'real gate = mix.exs'). Delegate all to the mix tas |
| `justfile:validate-real (1522-1565), real-audit (1568-1581)` | Validation | Advisory shadow of the hook implementation; glob apps/*/lib/**/*.ex misses depth>2 files in bash default globbing — pattern differs from the hook's. |
| `justfile:validate-tach (1049-1065)` | Validation | Advisory shadow of the real TACH gate; the ❌ branch has no exit 1 so automated-commit-deploy.sh gets a false pass from it. |
| `justfile:validate-zero (1177-1202)` | Validation | Third independent ZERO implementation with different patterns than the ratchet; advisory-only despite doctrine claiming ZERO is pre-commit BLOCKING — drift between docs and this recipe. |
| `mix.exs:hygiene.scan` | Validation | Five hygiene implementations coexist; the alias silently hides one of them. Pick one canonical hygiene checker and delete the alias/task pair that loses. |
| `scripts/validate-fllm-compliance.sh` | Validation | Justfile-wired but 4 more validate-flowbite-*.sh siblings exist with no found callers; one FLLM validator should absorb all five. |
| `scripts/validate-promo-broken-images.sh` | Validation | Active in GitHub CI but structurally a clone of validate-promo-broken-refs.sh; both should be one promo-integrity validator in the canonical Validation capability. |
| `.githooks/README.md` | Docs | Rewrite around the actual four active dispatchers + their delegate chain; drop profile-installer narrative or mark historical. |
| `.githooks/pre-commit.d/README.md` | Docs | Rewrite to describe reality (4 wired scripts, hook-executor secondary path, remainder archived); the 'fallback' claim actively misleads. |
| `apps/prismatic/lib/mix/tasks/check/consistency.ex` | Validation | Third overlapping doc-claims validator; consolidate truth.validate + prismatic.stats.validate + check.consistency into one truth engine with three report modes. |
| `apps/prismatic/lib/mix/tasks/prismatic.stats.validate.ex` | Validation | Second full doc-claims engine parallel to PlatformTruth; runs nowhere in actual remote CI. Merge with truth.validate into one truth engine, one claims registry. |
| `apps/prismatic/lib/mix/tasks/stats.update_docs.ex` | Docs | Three separate code paths can rewrite the same doc numbers (stats.update_docs, prismatic.stats.validate --fix, truth.validate's quality-dna regen). One writer should exist. |
| `apps/prismatic/lib/mix/tasks/truth.report.ex` | Docs | Reporting mode of the same truth engine; fold into truth.validate --report or the canonical truth task. |
| `.aiad/commands/{cicd-unified,guardrails,pre-push,hooks,quality-gates,cascade,gitlab-ci}.md` | Docs | Whole-file duplication with no sync mechanism: diffs are 12 lines (pre-push, hooks, quality-gates — frontmatter only) to 49 lines (cicd-unified, guardrails, cascade — frontmatter + fanout block). Where the pair diverged  |
| `.claude/skills/env-check/SKILL.md` | Env | Fourth surface for environment doctoring (mix dev.setup, just setup, just wt-doctor, /cicd-unified diagnose already exist). Fold into /cicd-unified diagnose or a single doctor recipe. |
| `scripts/worktree-env.sh` | Env | Env derivation semantics (MIX_BUILD_PATH, ports, tmp dirs via 'wt env --export') move into canonical Env capability (EPIC 2); the sourced interface survives as a thin wrapper until EPIC 4 WOS integration, then DELETE-in- |
| `.claude/skills/hooks/SKILL.md` | Validation | Hook installation now exists in 3 skill surfaces (hooks, cicd-unified hooks-install, pre-push --install-hooks) all wrapping the same `just hooks-install`/core.hooksPath. One canonical action inside /cicd-unified suffices |
| `justfile:hooks-install (157-179)` | Env | THREE recipes install hooks the same way (hooks-install, setup-hooks, install-hooks). scripts/ci/install-hooks.sh is the richest (adds executability audit + parity check); keep one recipe delegating to it. |
| `scripts/ci/quality-fast.sh (relationship record: .githooks/pre-commit inline Layer-1)` | Validation | Either make the hook call scripts/ci/quality-fast.sh (making the header true and the logic single-sourced) or delete the false claim and register the hook's inline grep as the canonical fast ZERO scan; parity-check canno |
| `scripts/hooks/install.sh` | Runner | At least four scripts independently set core.hooksPath / install hooks; one canonical installer should absorb them. This one is the cleanest (idempotent, verify/uninstall modes) and the one .githooks/README.md documents  |
| `justfile:ci-local-gitlab-list (4683-4686), ci-local-gitlab-job (4689-4692), ci-local-gitlab-quality (4695-4698), ci-runner-doctor (4713-4716)` | Runner | Second of the two 'run GitLab job locally' stacks; merge with gitlab-ci-local-family under one Runner capability with an engine flag. |
| `scripts/ci/local-ci-doctor.sh` | Runner | No callers, but the most thorough of the three doctor implementations (only one checking ports and exit-code-differentiating warnings). Merge its checks into the surviving router's doctor (local-gitlab-runner.sh doctor,  |
| `scripts/ci/local-gitlab-quality.sh` | Validation | Semantic duplicate of quality-full.sh with a job-name veneer plus a hardcoded remote-only list (lines 96-101) that is not derived from .gitlab-ci.yml and can silently drift. Merge into quality-full.sh (or generate both f |
| `scripts/ci/local-gitlab-runner.sh + scripts/ci/local-gitlab-quality.sh + scripts/ci/quality-full.sh` | Runner | Three competing 'CI-equivalence' definitions (check.ci alias, quality-unified.sh, these local runners) guarantee parity drift; scripts/ci/quality-parity-self-test.sh:195-211 even tests for check.doctrines presence in scr |
| `.claude/skills/gitlab-ci/SKILL.md` | Validation | Its add-quality-gate action invents per-gate CI jobs, directly violating guardrails rule 3 ('Never add new CI jobs without mapping to canonical workflow', guardrails SKILL.md:167) and bypassing mix check.* delegation. Re |
| `.gitlab-ci/enterprise-pipeline.yml` | Runner | Largest duplication hotspot in scope: re-implements security, quality, build and TWO deploy strategies already owned by security.yml/ultra-quality.yml/deploy.yml; its unique bits (buildx multi-arch, registry push) should |
| `scripts/ci/quality-merge-result.sh` | Validation | Load-bearing semantics to PRESERVE verbatim: worktree-identity assertion HEAD==BASE_SHA (#1929, GIT_DIR leak class) and empty-merge-is-normal differential semantics (#1930), plus the no-config-write doctrine documented i |
| `justfile:emergency (3616-3642)` | Telemetry | Subset of doctor with suppressed exit codes; one diagnostics entry with a --no-fail flag suffices. |
| `justfile:health (1753-1837, alias h)` | Telemetry | Fourth health surface; its service checks are weaker (pgrep, HTTP-to-Redis) than _check_services which the repo already regression-tested — health should call _check_services and doctor. |
| `justfile:metrics (3361-3382)` | Telemetry | Fourth env-health surface (status/health/doctor/metrics); documented in-file as report-only vs doctor as the exit-code authority — fold into one Telemetry/Env report. |
| `.claude/skills/test-sprint/SKILL.md` | Runner | Duplicates /quality's test phase and check.ci's test step but with DIFFERENT semantics: check.ci excludes integration/e2e/slow/property/performance/external tags (mix.exs:583) while test-sprint runs everything — a source |
| `.github/workflows/promo-e2e.yml:mobile-tests` | Runner | Could be folded into the e2e-tests matrix (projects are just additional --project flags on the same harness), halving setup cost; otherwise fine. |
| `.gitlab-ci/integration.yml` | Validation | GATING MISMATCH: the include only loads on schedule/web/api/tag pipelines, yet 6 jobs carry merge_request_event rules with per-path changes: filters (e.g. :147-150) — those MR rules can NEVER fire because the file isn't  |
| `.gitlab-ci/integration.yml:integration:full-circle` | Validation | This one full run makes the 7 tag-filtered sibling jobs redundant — they re-execute strict subsets of the same file at full setup cost each. |
| `.gitlab-ci/integration.yml:integration:{chatgpt-gitlab-bridge,aiad-coordination,3nl-layers,mycelial-network,mendel-evolution,e2e-scenarios,error-recovery}` | Validation | 7x duplicated setup to run subsets of a file already run whole by integration:full-circle in the same pipeline. The change-based MR rules that justified per-tag granularity are unreachable due to the root include gate. C |
| `justfile:coverage (3334-3359)` | Runner | Fourth coverage entry point (test all, test-all, tach-coverage-report, coverage); consolidate. |
| `justfile:test (2330-2361, alias t:2202)` | Runner | Four overlapping test-orchestration surfaces (test, test-fast/test-all, test-tach-*, coverage) differ only in tag lists; one parameterized Runner entry should own tag semantics. |
| `justfile:test-all (1645-1648)` | Runner | Third full-suite spelling (test-all vs test all vs coverage); consolidate under one Runner entry. |
| `justfile:test-fast (1639-1642)` | Runner | Exact duplicate of `just test fast`; keep one spelling (canonical block wins, parametrized test loses or vice versa). |
| `justfile:test-tach (1068-1083), test-tach-unit (1086-1089), test-tach-property (1092-1095), test-tach-integration (1098-1101), test-tach-e2e (1104-1107), test-tach-benchmark (1133-1136), tach-coverage-report (1139-1146), tach-audit (1149-1174)` | Runner | test-tach's `2>&1 / tail -5` swallows non-zero exits for layers 1-3 too under pipefail? No — pipefail preserves them, but `// echo` on e2e/benchmark converts failure to pass; tag-based orchestration should be one Runner  |
| `.aiad/commands/quality-enforce.md` | Validation | Fourth restatement of the compile/credo/quality.gates/test quartet (also in pre-push, quality-gates, cascade, and the workflow). QDP concept is unique but its command surface should delegate to /quality. |
| `.aiad/workflows/quality-gate-enforcement.workflow.md` | Validation | Fifth restatement of the gate quartet, plus two phantom qdp.* tasks (no qdp file under any apps mix/tasks). The quality.* subtask inventory is the useful part and belongs in /quality's doc. Merge, do not multiply. |
| `.claude/skills/cascade/SKILL.md` | Validation | Backing mix tasks are real (apps/prismatic/lib/mix/tasks/cascade.scan.ex, cascade.fix.ex) so the capability stays; but the skill is named as replaced by /quality and exists in 3 places (skill, aiad command, workflow). Ke |
| `.claude/skills/compile-zero/SKILL.md` | Validation | Compile phase duplicates /quality --quick and mix check.fast (mix.exs:518-521); the only unique value is the warning-taxonomy fix guidance, which belongs inside /quality fix mode. |
| `.claude/skills/pre-push/SKILL.md` | Validation | Its 'ci-mirror' scope (SKILL.md:70-77: credo --strict + mix quality.gates + full mix test --cover) does NOT mirror today's CI: real mix check.ci uses credo --mute-exit-status, health.score --min 60, and a tag-excluded te |
| `.claude/skills/validate/SKILL.md` | Validation | Frontmatter of /quality names validate as replaced, yet /validate is still registered and referenced by /commit. Body is a 707-line orchestration epic whose frontmatter promises the same compile/credo/test/doctrine phase |
| `.github/workflows/deployment_quality_gates.yml:quality_gates` | Validation | Parallel, divergent re-implementation of ci.yml's quality+test on the same triggers with a different toolchain (Elixir 1.19.4/OTP 27.3.1 vs ci.yml 1.17/27). Its 'Generate Quality Report' step runs if:always() with a quot |
| `.gitlab-ci/integration.yml:integration:ontology:validate` | Validation | Textbook YAML-duplicates-script case: replace the 40 lines of inline loops with `./.aiad/bin/load-ontology.sh validate` like its siblings. Also both branches degrade to 'Skipped' when tools are missing — validation can s |
| `.gitlab-ci/scripts/verify-credo-nmnd-integration.sh` | Validation | Never invoked by any automation; its assertions belong inside the ci:config:self-check lint (scripts/ci/lint_gitlab_ci.sh) so drift is caught automatically instead of by an unrun manual script. |
| `justfile:archer (245-251), archer-scan (254-259), archer-validate (262-267), archer-eliminate (270-275), archer-categorize (278-283)` | Validation | `archer` is a fourth spelling of pre-commit; the 2>/dev/null//echo pattern silently converts missing mix tasks into fake success (advisory-gate hazard). |
| `justfile:audit (3143-3159)` | Validation | Superseded by supply-chain-audit which wraps the platform's own supply_chain.* tasks; keep one dependency-security entry. |
| `justfile:quality (2843-2872)` | Validation | At least five divergent definitions of 'quality' exist (just quality, mix quality, quality-ultimate, enforce-quality, scripts/ci/quality-*.sh); each runs a different tool set. Canonicalize on one Validation graph with na |
| `justfile:quality-ultimate (3057-3076)` | Validation | Composition-only recipe stacking overlapping validators; fold into the one canonical quality graph as a level. |
| `scripts/validate-scripts.sh` | Validation | Not wired into any gate; only its unit test references it. Its unique rules should merge into shellcheck-lint.sh; then archive. |
