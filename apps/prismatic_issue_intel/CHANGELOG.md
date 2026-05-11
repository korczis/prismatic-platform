# Changelog — prismatic_issue_intel

All notable changes to this app are documented here. Adheres to [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.0] — 2026-05-10 (STEP 3: Complete Implementation)

Implementation of the Engineering Intelligence Issue System across all 6 phases (3.A → 3.F).

### Phase 3.A: Core Schema + Renderer ✅
- `PrismaticIssueIntel.Issue` canonical struct (23 fields, 22+1 sections per doctrine)
- 6 sub-schema modules: `Confidence`, `BlastRadius`, `RuntimeState`, `Recovery`, `Pattern`, `Coordination`
- `PrismaticIssueIntel.Renderer` behaviour with `to_markdown/2`, `to_json/2`, `to_kg_node/2`
- `PrismaticIssueIntel.Renderer.Default` reference implementation

### Phase 3.B: Source Cognition + KuzuDB ✅
- `PrismaticIssueIntel.SourceGraph` — module → file → dependency graph
- `PrismaticIssueIntel.LinkResolver` — auto-resolve linked_artifacts (NLLB compliance)
- `PrismaticIssueIntel.Issue.create/2` factory with auto-enrichment

### Phase 3.C: Operational Intelligence ✅
- `PrismaticIssueIntel.BlastRadius` — affected systems + worst-case estimation
- `PrismaticIssueIntel.RuntimeState` — cold-start/hot-reload/outage matrices
- `PrismaticIssueIntel.Validator` — multi-pillar compliance checking

### Phase 3.D: Validation + Scoring ✅
- `PrismaticIssueIntel.Scorer` — 0–100 rubric (confidence, coverage, completeness)
- `mix issue_intel.create` Mix task with 8 flags (`--strict`, `--fail-under`, `--explain-score`, etc.)
- CLI exit codes (0 success, 2 invalid input, 30 score gate, 40 validator errors)

### Phase 3.E: AI Hints + Coordination ✅
- `PrismaticIssueIntel.ChangeClassifier` — AI-assisted change surface estimation
- `PrismaticIssueIntel.WorktreeCoordinator` — scope declaration + metadata attachment
- 4 auto-fill hooks for autonomous execution signals

### Phase 3.F: GitLab Integration + Final ✅
- `PrismaticIssueIntel.GitLabIntegration` — issue payload builder (GITL pillar)
- `PrismaticIssueIntel.Hooks.GitLabAutoCreate` — dry-run + prepared state
- Updated CLI with `--gitlab` flag (Phase 4 will add actual API calls)
- **116 tests** passing (unit + snapshot + property-based)
- Doctrine compliance: NMND, TACH, SEAL, NLLB, CZE, HYGIENE, IINTEL

### Statistics
- **Lines of code**: 6,573 cumulative across 20 modules + 1 mix task
- **Test coverage**: 116 tests (Phase 3.F adds 3 GitLab integration tests)
- **Modules**: 20 (core + sub-schemas + hooks + integration)
- **Architecture docs**: 7 markdown refs in `docs/architecture/issue-intelligence/`

### Next Steps (Phase 4+)
- Full GitLab API integration (add HTTPoison/Req call in `GitLabIntegration.create_in_gitlab/3`)
- KuzuDB graph persistence (Phase 3.B framework ready)
- Web dashboard for issue browsing + bulk operations
- Auto-linking from GitHub Issues + Commits
- Intelligence Hub integration
