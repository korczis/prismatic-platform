# Compilation Warnings - Categorized Reference

## Quick Statistics

| Category | Count | Severity | Effort |
|----------|-------|----------|--------|
| Unreachable Clauses | 17 | 🔴 Critical | 4-6h |
| Undefined Modules/Functions | 12 | 🔴 Critical | 4-6h |
| Type Mismatches | 4 | 🔴 Critical | 2-3h |
| Unused Functions | 62 | 🟡 Low/🟠 Medium | 2-4h |
| Unused Variables | 19 | 🟡 Low | 10min |
| Unused Aliases/Imports | 7 | 🟡 Low | 2min |
| Routing Issues | 3 | 🟠 Medium | 30min |
| Duplicate Routes | 3 | 🟠 Medium | 30min |
| Template Overrides | 6 | 🟢 Info | N/A |
| Configuration Issues | 5 | 🟡 Low | 10min |
| Formatting/Style | 3 | 🟡 Low | 5min |
| Deprecated APIs | 2 | 🟡 Low | 5min |
| **TOTAL** | **160** | | **16-25h** |

---

## 1. Unreachable Clauses (17) - 🔴 CRITICAL

### DueDiligenceLive - Duplicate Function Definitions
```elixir
File: apps/prismatic_web/lib/prismatic_web/live/due_diligence_live.ex

Line 764: defp display_investigation_subject/1 (ORIGINAL)
Line 811: defp display_investigation_subject/1 (UNREACHABLE - duplicate)

Line 771: defp format_datetime/1 (ORIGINAL)
Line 822: defp format_datetime/1 (UNREACHABLE - duplicate)
Line 823: defp format_datetime/1 (UNREACHABLE - duplicate)
```

**Fix**: Remove duplicate function definitions at lines 811, 822, 823

---

### LiveView handle_event/3 Pattern Matching Issues

```elixir
File: apps/prismatic_web/lib/prismatic_web/live/adapter_creation_live.ex
Line 163: handle_info/2 - unreachable clause

File: apps/prismatic_web/lib/prismatic_web/live/osint_live.ex
Line 96: handle_event/3 - unreachable clause

File: apps/prismatic_web/lib/prismatic_web/live/blackboard_frames_live.ex
Line 143: handle_event/3 - unreachable clause

File: apps/prismatic_web/lib/prismatic_web/live/prompt_manager_live.ex
Line 612: load_prompts/1 - unreachable clause
Line 651: load_versions/1 - unreachable clause
Line 665: maybe_load_tab_data/2 - unreachable clause

File: apps/prismatic_web/lib/prismatic_web/live/prompt_ide_live.ex
Line 120: handle_event/3 - unreachable clause
Line 140: handle_event/3 - unreachable clause
Line 153: handle_event/3 - unreachable clause

File: apps/prismatic_web/lib/prismatic_web/live/ide/inspector_live.ex
Line 126: handle_event/3 - unreachable clause
Line 144: handle_event/3 - unreachable clause
Line 148: handle_event/3 - unreachable clause
Line 157: handle_event/3 - unreachable clause
Line 161: handle_event/3 - unreachable clause
Line 317: load_memory_data/1 - unreachable clause

File: apps/prismatic_web/lib/prismatic_web/live/link_analysis_live.ex
Line 51: mount/3 - unreachable clause
Line 116: handle_event/3 - unreachable clause
Line 152: handle_event/3 - unreachable clause
Line 186: handle_event/3 - unreachable clause
Line 221: handle_event/3 - unreachable clause
Line 232: handle_event/3 - unreachable clause
Line 305: handle_event/3 - unreachable clause
```

**Fix**: Review pattern matching order - specific patterns must come before catch-alls

---

### LLM Adapter Configuration Issues

```elixir
File: apps/prismatic_web/lib/prismatic_web/llm/providers/lmstudio_adapter.ex
Line 120: get_config/0 - unreachable clause

File: apps/prismatic_web/lib/prismatic_web/llm/providers/ollama_adapter.ex
Line 125: get_config/0 - unreachable clause
```

**Fix**: Review config pattern matching logic

---

### Other Unreachable Clauses

```elixir
File: apps/prismatic_web/lib/prismatic_web/contexts/osint_persistent.ex
Line 281: advanced_search/1 - unreachable clause

File: lib/mix/tasks/prismatic.legal.test_suite.ex
Line 180: run_custom_test_suite/1 - unreachable clause
```

---

## 2. Undefined Modules/Functions (12) - 🔴 CRITICAL

### Missing Modules

```elixir
# PromptLibrary module doesn't exist
File: apps/prismatic_web/lib/prismatic_web/live/llm_hub_live.ex
Line 383: PrismaticWeb.LLM.PromptLibrary.get_by_slug_version/1
Line 651: PrismaticWeb.LLM.PromptLibrary.search/1

# OsintInvestigateLive module doesn't exist
File: apps/prismatic_web/lib/prismatic_web/router.ex
Line 124-125: PrismaticWeb.OsintInvestigateLive.__live__/0

# InvestigationsController module doesn't exist
File: apps/prismatic_web/lib/prismatic_web/router.ex
Line 308-309: PrismaticWeb.InvestigationsController.init/1
```

**Fix**: Implement missing modules or remove routes

---

### Missing Functions in Existing Modules

```elixir
# CoreComponents missing modal functions
File: apps/prismatic_web/lib/prismatic_web/live/blackboard_live.ex
Line 543: PrismaticWeb.CoreComponents.show_modal/1 (undefined or private)
Line 691: PrismaticWeb.CoreComponents.hide_modal/1 (undefined or private)

# Repo missing pagination
File: apps/prismatic_web/lib/prismatic_web/controllers/prompt_api_controller.ex
Line 105: PrismaticWeb.Repo.paginate/2 (undefined or private)

# PromptLibrary missing create_version/3
File: apps/prismatic_web/lib/prismatic_web/controllers/prompt_api_controller.ex
Line 516: PrismaticWeb.PromptLibrary.create_version/3 (undefined or private)
```

**Fix**: Add missing functions or fix function names

---

### Missing Dependencies

```elixir
# CSV module not available
File: apps/prismatic_web/lib/prismatic_web/live/google_dorks_live.ex
Line 270: CSV.encode/1 (module CSV not available)
```

**Fix**: Add `{:csv, "~> 3.0"}` to mix.exs

---

## 3. Type Mismatches (4) - 🔴 CRITICAL

### Component Attribute Type Errors

```elixir
# Modal component size attribute
File: apps/prismatic_web/lib/prismatic_web/components/modals_forms.ex
Line 164: attribute "size" must be :string, got: :small (atom)

Fix: Change :small to "small"
```

---

### Undefined Component Attributes

```elixir
# stat_card missing "color" attribute (6 occurrences)
File: apps/prismatic_web/lib/prismatic_web/live/blackboard_live.ex
Lines: 567, 573, 579, 585, 761, 767, 773, 784
Warning: undefined attribute "color" for PrismaticWeb.CoreComponents.stat_card/1

# icon missing "aria-hidden" attribute
File: apps/prismatic_web/components/sync_button.ex
Line 59: undefined attribute "aria-hidden" for PrismaticWeb.CoreComponents.icon/1
```

**Fix**: Add attributes to component schemas or remove usages

---

### Task Type Incompatibility

```elixir
File: apps/prismatic_web/lib/prismatic_web/live/sync_manager.ex
Line 162: incompatible types given to Task.shutdown/2
```

**Fix**: Ensure correct types for Task.shutdown (pid/name, timeout)

---

### Map Access Type Error

```elixir
File: apps/prismatic_web/lib/prismatic_web/live/link_analysis_live.ex
Line 178: expected map/struct when accessing .paths
```

**Fix**: Add nil check: `socket.assigns[:data]?.paths`

---

## 4. Unused Functions (62) - 🟡 Low / 🟠 Medium

### PrismaticWeb.OsintLive (28 functions) - MAJOR CLEANUP NEEDED

```elixir
File: apps/prismatic_web/lib/prismatic_web/live/osint_live.ex

Investigation Functions:
- Line 1538: start_email_investigation/4
- Line 1554: run_investigation_modules/4
- Line 1637: investigate_social_media/1
- Line 1670: investigate_breaches/1
- Line 1870: investigate_domain/1
- Line 1905: investigate_whois/1
- Line 1927: investigate_dns_records/1
- Line 1962: investigate_ssl_certificate/1
- Line 1989: enumerate_subdomains/1
- Line 2019: investigate_domain_reputation/1
- Line 2055: investigate_domain_history/1
- Line 2086: investigate_corporate_links/2
- Line 2114: investigate_geolocation/2
- Line 2131: investigate_reputation/2

Breach Check Functions:
- Line 1700: check_hibp_breaches/1
- Line 1775: check_dehashed_database/1
- Line 1803: check_domain_breaches/1
- Line 1832: check_paste_sites/1
- Line 1859: breach_severity_score/1

Social Media Search:
- Line 2186: search_linkedin/2
- Line 2220: search_twitter/2
- Line 2257: search_facebook/2
- Line 2281: search_github/2
- Line 2314: search_instagram/1

Utility Functions:
- Line 1632: extract_domain/1
- Line 2078: generate_random_string/1
- Line 2338: perform_google_search/1
- Line 2406: calculate_duration/1
```

**Analysis**: Most appear to be legacy code from old monolithic OSINT implementation. Should be removed or migrated to new modular system.

---

### PrismaticWeb.LegalPerformanceAnalyticsLive (12 functions)

```elixir
File: apps/prismatic_web/lib/prismatic_web/live/legal_performance_analytics_live.ex

Line 135: initialize_case_analysis/0
Line 177: calculate_performance_metrics/1
Line 190: load_benchmark_cases/0
Line 239: analyze_legal_strategies/0
Line 369: calculate_legal_roi/0
Line 519: calculate_case_strength/1
Line 537: calculate_time_efficiency/1
Line 548: calculate_cost_effectiveness/1
Line 556: assess_evidence_quality/1
Line 567: analyze_strategic_position/1
Line 577: calculate_settlement_probability/1
Line 589: assess_litigation_risk/1
Line 603: measure_resource_efficiency/1
```

**Analysis**: Appears to be placeholder implementation. Either implement or document as future features.

---

### Other Modules (22 functions)

```elixir
# EuOsintProviders
File: apps/prismatic_web/lib/prismatic_web/contexts/eu_osint_providers.ex
Line 1111: _get_country_name/1
Line 1118: _get_tier_name/1
Line 1125: _get_category_name/1

# GoogleDorksLive
File: apps/prismatic_web/lib/prismatic_web/live/google_dorks_live.ex
Line 298: popularity_badge_class/1
Line 307: sort_icon/2
Line 321: next_sort_direction/2

# OsintPersonProfileLive
File: apps/prismatic_web/lib/prismatic_web/live/osint_person_profile_live.ex
Line 199: format_currency/1

# DueDiligenceLive
File: apps/prismatic_web/lib/prismatic_web/live/due_diligence_live.ex
Line 750: category_border_color/1

# IdeLive.Transcript
File: apps/prismatic_web/live/ide/transcript_live.ex
Line 305: get_event_icon/1
Line 322: get_event_color_class/1
Line 339: format_timestamp/1

# IdeLive.Browser
File: apps/prismatic_web/live/ide/browser_live.ex
Line 413: get_icon_svg/1

# AgentMonitoringLive
File: apps/prismatic_web/lib/prismatic_web/live/agent_monitoring_live.ex
Line 211: status_color/1

# AgentManagementLive
File: apps/prismatic_web/lib/prismatic_web/live/agent_management_live.ex
Line 231: status_color/1

# McpController
File: apps/prismatic_web/lib/prismatic_web/controllers/mcp_controller.ex
Line 581: get_client_ip/1

# SocialCore schemas
File: lib/social_core/schema/profile.ex
Line 143: set_timestamps/1

File: lib/social_core/schema/relationship.ex
Line 147: set_timestamps/1

# EuOsintProvidersLive
File: apps/prismatic_web/lib/prismatic_web/live/eu_osint_providers_live.ex
Line 842: build_path/3 (default values never used)
```

---

## 5. Unused Variables (19) - 🟡 Low

### Hot Code Swapping - Underscore Variable Usage

```elixir
# These are intentionally prefixed with _ but used in logging
# Fix: Remove underscore prefix

File: apps/prismatic/lib/prismatic/agents/memory.ex
Line 544: _old_vsn used in Logger.info

File: apps/prismatic/lib/prismatic/mcp/exec/server.ex
Line 320: _old_vsn used in Logger.info

File: apps/prismatic_web/lib/prismatic_web/llm/chat_session.ex
Line 221: _old_vsn used in Logger.info

File: apps/prismatic_web/lib/prismatic_web/llm/memory_manager.ex
Line 482: _old_vsn used in Logger.info

File: apps/prismatic_web/lib/prismatic_web/llm/orchestrator.ex
Line 391: _old_vsn used in Logger.info
```

**Fix**: Change `_old_vsn` to `old_vsn` (remove underscore)

---

### Upgrade System Variables

```elixir
File: apps/prismatic/lib/prismatic/upgrades/executor.ex
Line 114: checkpoints (unused)
Line 156: result (unused)

File: apps/prismatic/lib/prismatic/upgrades/planner.ex
Line 430: dependencies (unused in check_no_circular_dependencies/2)
```

**Fix**: Prefix with underscore or use in implementation

---

### Controller Variables

```elixir
File: apps/prismatic_web/lib/prismatic_web/controllers/prompt_api_controller.ex
Line 688: provider (unused)
Line 689: model (unused)
Line 690: options (unused)

File: apps/prismatic_web/lib/prismatic_web/controllers/mcp_controller.ex
Line 607: reason (unused in authenticate_mcp/2)
Line 626: reason (unused in authorize_mcp_exec/2)
```

**Fix**: Prefix with underscore if truly unused

---

### LiveView Variables

```elixir
File: apps/prismatic_web/lib/prismatic_web/live/prompt_ide_live.ex
Line 336: prompt, context_attachments (unused in execute_dry_run/2)
Line 342: prompt, context_attachments (unused in start_execution/2)
Line 348: execution_id (unused in cancel_execution/1)
```

**Fix**: Prefix with underscore or remove from pattern match

---

### Property Intelligence Variables

```elixir
File: lib/prismatic_property_intelligence/valuation_agent.ex
Line 299: property_data (unused in fetch_market_data/1)

File: lib/prismatic_property_intelligence/property_crawler.ex
Line 530: opts (unused in execute_sync_crawl/2)
```

---

## 6. Unused Aliases/Imports (7) - 🟡 Low

```elixir
File: lib/mix/tasks/upgrade.execute.ex
Line 40: alias Planner (unused)

File: apps/prismatic_web/lib/prismatic_web/controllers/prompt_api_controller.ex
Line 46: alias Types (unused)

File: apps/prismatic_web/lib/prismatic_web/live/investigations/dashboard_live.ex
Line 14: alias DataSourceResult (unused)
Line 14: alias Template (unused)

File: apps/prismatic_web/lib/prismatic_web/live/osint_timeline_live.ex
Line 17: alias Investigation (unused)

File: apps/prismatic_web/lib/prismatic_web/live/osint_relationships_live.ex
Line 17: alias Investigation (unused)

File: lib/prismatic_property_intelligence/ml/valuation_model.ex
Line 39: import Nx.Defn (unused)

File: lib/prismatic_property_intelligence/valuation_agent.ex
Line 67: alias Storage (unused)
```

**Fix**: Remove all unused imports/aliases

---

## 7. Routing Issues (3) - 🟠 Medium

### Missing Routes

```elixir
# Facebook Intelligence routes
File: apps/prismatic_web/lib/prismatic_web/live/facebook_intelligence_live.ex
Line 58: no route for "/osint/social/facebook?section=#{section}"
Line 63: no route for "/osint/social/facebook?section=profiles&profile_id=#{id}"

# PromptIDE execution route
File: apps/prismatic_web/lib/prismatic_web/live/prompt_ide_live.ex
Line 202: no route for "/prompt-ide?execution_id=#{id}"

# Investigation report route
File: apps/prismatic_web/lib/prismatic_web/live/investigations/dashboard_live.ex
Line 238: no route for "/investigations/#{assigns.investigation.id}/report"
```

**Fix**: Add missing routes to router.ex

---

## 8. Duplicate Routes (3) - 🟠 Medium

```elixir
File: apps/prismatic_web/lib/prismatic_web/router.ex

Line 207: matches same pattern as line 109
Line 308: matches same pattern as line 255
Line 309: matches same pattern as line 256
```

**Fix**: Consolidate duplicate route definitions

---

## 9. Template Override Warnings (6) - 🟢 Informational

These LiveViews define render/1 while also having .html.heex templates (intentional override):

```elixir
- PrismaticWeb.CzechLegalOsintLive
- PrismaticWeb.EnterpriseMarketLive
- PrismaticWeb.EnterpriseDependenciesLive
- PrismaticWeb.EnterpriseFinancialLive
- PrismaticWeb.EnterpriseRevenueLive
- PrismaticWeb.EnterpriseRiskLive
```

**Action**: None needed (intentional pattern) or add explanatory comment

---

## 10. Configuration Issues (5) - 🟡 Low

### Module Attributes Never Used

```elixir
File: apps/prismatic_web/lib/prismatic_web/channels/sse_consumer.ex
Line 49: @timeout module attribute set but never used

File: lib/prismatic_property_intelligence/property_crawler.ex
Line 47: @crawler_pool_size module attribute set but never used
```

**Fix**: Use the configuration or remove it

---

### Default Values Never Used

```elixir
File: apps/prismatic_web/lib/prismatic_web/live/eu_osint_providers_live.ex
Line 842: default values for build_path/3 never used

File: lib/social_fb/client.ex
Line 196: default values for request/4 never used
```

**Fix**: Remove defaults or ensure they're actually needed

---

## 11. Formatting/Style Issues (3) - 🟡 Low

```elixir
# Heredoc indentation
File: apps/prismatic_web/lib/prismatic_web/live/llm_hub_live.ex
Line 823: outdented heredoc line

# Form attribute override
File: apps/prismatic_web/lib/prismatic_web/live/agent_management_live.html.heex
Line 35: Setting "name" to "id" overrides form element ID

# Grouped functions
File: apps/prismatic_web/lib/prismatic_web/live/due_diligence_live.ex
Lines 764/811, 771/822: Clauses should be grouped together

# Range syntax
Warning: 0..-4 should be written as 0..-4//-1 (explicit step)
```

**Fix**: Run `mix format` and fix manual issues

---

## 12. Deprecated APIs (2) - 🟡 Low

```elixir
# OpenApiSpex
File: apps/prismatic_web/lib/prismatic_web/api_spec.ex
Line 41: OpenApiSpex.Server.from_endpoint/2 deprecated
Fix: Use from_endpoint/1 instead

# Tesla
Warning: `use Tesla.Builder` soft-deprecated
Fix: Add config: config :tesla, disable_deprecated_builder_warning: true
Or update to new API
```

---

## Quick Action Checklist

### Immediate (This Week) - P0 Critical

- [ ] Fix DueDiligenceLive duplicate functions (lines 811, 822, 823)
- [ ] Implement PrismaticWeb.LLM.PromptLibrary module
- [ ] Add CSV dependency: `{:csv, "~> 3.0"}`
- [ ] Fix modal functions (show_modal, hide_modal)
- [ ] Fix component attribute types (size: "small", add "color", "aria-hidden")
- [ ] Fix Task.shutdown/2 type issue (sync_manager.ex:162)
- [ ] Add nil check for map access (link_analysis_live.ex:178)
- [ ] Fix all unreachable handle_event/3 clauses (review pattern matching order)
- [ ] Fix adapter get_config/0 unreachable clauses
- [ ] Remove undefined routes or implement controllers

### Short-term (Next 2 Weeks) - P1 High

- [ ] Add missing Facebook Intelligence routes
- [ ] Add PromptIDE execution route
- [ ] Add investigation report route
- [ ] Consolidate duplicate routes (router.ex lines 109/207, 255/308, 256/309)

### Medium-term (Next Month) - P2 Medium

- [ ] Clean up OsintLive (28 unused functions)
- [ ] Clean up LegalPerformanceAnalyticsLive (12 unused functions)
- [ ] Clean up other unused functions (22 remaining)
- [ ] Update OpenApiSpex API usage
- [ ] Update Tesla usage or add suppression config

### Low Priority - P3 Ongoing

- [ ] Fix underscore variable usage (5 _old_vsn occurrences)
- [ ] Prefix/remove other unused variables (14 occurrences)
- [ ] Remove unused aliases/imports (7 occurrences)
- [ ] Remove unused module attributes (2 occurrences)
- [ ] Fix formatting issues (heredoc, grouped functions)
- [ ] Fix range syntax

---

## Files Summary

### Critical Files (P0)
- `apps/prismatic_web/lib/prismatic_web/live/due_diligence_live.ex`
- `apps/prismatic_web/lib/prismatic_web/llm/prompt_library.ex` (NEW)
- `apps/prismatic_web/lib/prismatic_web/components/core_components.ex`
- `apps/prismatic_web/lib/prismatic_web/components/modals_forms.ex`
- `apps/prismatic_web/lib/prismatic_web/live/link_analysis_live.ex`
- `apps/prismatic_web/lib/prismatic_web/live/sync_manager.ex`
- Multiple LiveView files with unreachable clauses

### High Priority Files (P1)
- `apps/prismatic_web/lib/prismatic_web/router.ex`

### Medium Priority Files (P2)
- `apps/prismatic_web/lib/prismatic_web/live/osint_live.ex`
- `apps/prismatic_web/lib/prismatic_web/live/legal_performance_analytics_live.ex`
- `apps/prismatic_web/lib/prismatic_web/api_spec.ex`

---

**Total effort to zero warnings**: 16-25 hours
**Critical path effort (P0)**: 12-18 hours

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
