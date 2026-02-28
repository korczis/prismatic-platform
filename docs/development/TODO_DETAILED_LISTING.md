# Complete TODO Listing - Prismatic Platform

**Generated**: 2025-11-04
**Format**: File:Line | Ticket | Priority | Category | Description

---

## PLAT-Series TODOs (Tracked)

./apps/prismatic/lib/mix/tasks/hygiene.scan.ex:59:        suggestion: "Format: # TODO(PLAT-456): Description [priority:high, security]"
./apps/prismatic/lib/mix/tasks/ratchet.check.ex:116:    # TODO(PLAT-311): Integrate credo properly with faster execution [priority:medium, build_tooling]
./apps/prismatic/lib/mix/tasks/ratchet.check.ex:123:    # TODO(PLAT-312): Integrate with ExCoveralls for real coverage reporting [priority:medium, build_tooling]
./apps/prismatic/lib/mix/tasks/routes.scaffold.ex:209:      # TODO(PLAT-310): Add assertions [priority:medium, testing]
./apps/prismatic/lib/prismatic/agents/agent.ex:387:            # TODO(PLAT-007): Async task support for long-running operations [priority:medium]
./apps/prismatic/lib/prismatic/agents/eliminator/mcp_coordinator.ex:347:    # TODO(PLAT-1103): Actually use registration_data when implementing real MCP HTTP endpoint [priority:high, data]
./apps/prismatic/lib/prismatic/agents/memory.ex:621:    # TODO(PLAT-1104): Implement database persistence [priority:high, data]
./apps/prismatic/lib/prismatic/agents/registry.ex:287:    # TODO(PLAT-2030): Load agents from database if persistence is enabled [priority:medium, data]
./apps/prismatic/lib/prismatic/agents/validation/validation_orchestrator.ex:367:      # TODO(PLAT-1105): Uncomment when get_validation_session_status/1 is implemented [priority:high, misc]
./apps/prismatic/lib/prismatic/agents/validation/validation_orchestrator.ex:825:        # TODO(PLAT-1106): Uncomment when check_agent_health returns these error types [priority:low, observability]
./apps/prismatic/lib/prismatic/blackboard/persistence.ex:587:    # TODO(PLAT-1117): Implement actual health checks via PrismaticStorage.Health [priority:high, data, observability]
./apps/prismatic/lib/prismatic/catch.ex:179:    # TODO(PLAT-2028): Implement soft delete with deleted_at timestamp [priority:medium, data]
./apps/prismatic/lib/prismatic/catch.ex:309:    # TODO(PLAT-2029): Implement proper cryptographic signing with private keys [priority:high, security]
./apps/prismatic/lib/prismatic/catch/jobs/ingest_evidence_job.ex:164:    # TODO(PLAT-2031): Implement OCR using Tesseract or cloud OCR service [priority:medium, feature]
./apps/prismatic/lib/prismatic/catch/jobs/ingest_evidence_job.ex:171:    # TODO(PLAT-2032): Implement text extraction for PDFs, DOCX, etc. [priority:medium, feature]
./apps/prismatic/lib/prismatic/cross_domain/supervisor.ex:189:          # TODO(PLAT-1132): Implement actual state retrieval via GenServer.call [priority:high, misc]
./apps/prismatic/lib/prismatic/data_sources/connectors/czech_justice.ex:113:    # TODO(PLAT-1133): Implement proper HTML parsing with Floki [priority:high, misc]
./apps/prismatic/lib/prismatic/data_sources/connectors/czech_media.ex:148:      # TODO(PLAT-1134): Implement proper scraping or use news APIs [priority:high, misc]
./apps/prismatic/lib/prismatic/data_sources/connectors/czech_media.ex:165:    # TODO(PLAT-1135): Implement real sentiment analysis [priority:high, misc]
./apps/prismatic/lib/prismatic/evidence/vault.ex:460:    # TODO(PLAT-305): Persist to PrismaticStorage for durability [priority:high, infrastructure]
./apps/prismatic/lib/prismatic/evidence/vault.ex:489:    # TODO(PLAT-306): Load from PrismaticStorage/PostgreSQL [priority:high, infrastructure]
./apps/prismatic/lib/prismatic/investigations.ex:272:        # TODO(PLAT-2027): Implement date range filtering for investigations [priority:medium, feature]
./apps/prismatic/lib/prismatic/llm/agent.ex:496:    # TODO(PLAT-1144): Implement context window truncation based on token limits [priority:high, misc]
./apps/prismatic/lib/prismatic/llm/agent/decorators/archive.ex:208:    # TODO(PLAT-1137): Implement actual storage backends [priority:high, data]
./apps/prismatic/lib/prismatic/llm/chat_session_supervisor.ex:301:    # TODO(PLAT-1145): Re-enable when PrismaticWeb.LLM.ChatSession is available in this context [priority:low, misc]
./apps/prismatic/lib/prismatic/mcp/manifest.ex:486:        # TODO(PLAT-1147): Implement when Blackboard messaging is available [priority:high, misc]
./apps/prismatic/lib/prismatic/mcp/manifest.ex:498:        # TODO(PLAT-1148): Implement when Blackboard messaging is available [priority:high, misc]
./apps/prismatic/lib/prismatic/mcp/state.ex:327:          # TODO(PLAT-1149): Implement when Blackboard available [priority:high, misc]
./apps/prismatic/lib/prismatic/mcp/state.ex:342:          # TODO(PLAT-1150): Implement when Blackboard available [priority:high, misc]
./apps/prismatic/lib/prismatic/mcp/state.ex:357:          # TODO(PLAT-1151): Implement when Blackboard available [priority:high, misc]
./apps/prismatic/lib/prismatic/mcp/state.ex:377:          # TODO(PLAT-1152): Implement when Blackboard available [priority:high, misc]
./apps/prismatic/lib/prismatic/mcp/state.ex:392:          # TODO(PLAT-1153): Implement when Blackboard available [priority:high, misc]
./apps/prismatic/lib/prismatic/osint/czech_legal/agents/court_cases_agent.ex:276:    # TODO(PLAT-1161): Phase 2.5 - Implement HTML parsing for justice.cz [priority:high, misc]
./apps/prismatic/lib/prismatic/osint/czech_legal/agents/court_cases_agent.ex:310:    # TODO(PLAT-1162): Phase 2.5 - Implement proper HTML parsing [priority:high, misc]
./apps/prismatic/lib/prismatic/osint/czech_legal/alert.ex:118:          # TODO(PLAT-1165): Add when CourtEntity schema is created
./apps/prismatic/lib/prismatic/osint/czech_legal/alert.ex:226:      # :entity_id,  # TODO(PLAT-1166): Uncomment when CourtEntity schema is created [priority:low, misc]
./apps/prismatic/lib/prismatic/osint/czech_legal/alert.ex:260:    # TODO(PLAT-1167): Uncomment when CourtEntity schema is created [priority:low, misc]
./apps/prismatic/lib/prismatic/osint/czech_legal/clients/base.ex:112:    # TODO(PLAT-1168): Add Floki dependency for proper HTML parsing [priority:medium, misc]
./apps/prismatic/lib/prismatic/osint/czech_legal/clients/commercial_register.ex:130:    # TODO(PLAT-1169): Implement HTML parsing with Floki [priority:high, misc]
./apps/prismatic/lib/prismatic/osint/czech_legal/clients/commercial_register.ex:152:    # TODO(PLAT-1170): Implement HTML parsing with Floki [priority:high, misc]
./apps/prismatic/lib/prismatic/osint/czech_legal/clients/court_cases.ex:398:    # TODO(PLAT-1171): Implement actual HTML parsing with Floki [priority:high, misc]
./apps/prismatic/lib/prismatic/osint/czech_legal/clients/court_cases.ex:426:    # TODO(PLAT-1172): Implement actual HTML parsing with Floki [priority:high, misc]
./apps/prismatic/lib/prismatic/osint/czech_legal/clients/court_cases.ex:561:  # TODO(PLAT-1400): Phase 2 - HTML Parsing Helpers (commented out for Phase 1) [priority:medium, data]
./apps/prismatic/lib/prismatic/osint/czech_legal/clients/executors.ex:345:    # TODO(PLAT-1173): Implement actual JSON/HTML parsing [priority:high, misc]
./apps/prismatic/lib/prismatic/osint/czech_legal/clients/executors.ex:385:    # TODO(PLAT-1174): Implement actual JSON/HTML parsing [priority:high, misc]
./apps/prismatic/lib/prismatic/osint/czech_legal/clients/executors.ex:426:    # TODO(PLAT-1175): Implement actual JSON/HTML parsing [priority:high, misc]
./apps/prismatic/lib/prismatic/osint/czech_legal/clients/isir.ex:121:    # TODO(PLAT-1176): Implement HTML parsing with Floki [priority:high, misc]
./apps/prismatic/lib/prismatic/osint/czech_legal/clients/isir.ex:152:    # TODO(PLAT-1177): Implement HTML parsing with Floki [priority:high, misc]
./apps/prismatic/lib/prismatic/osint/meilisearch_sync_worker.ex:58:  # TODO(PLAT-1178): Use these in retry logic implementation [priority:high, misc]
./apps/prismatic/lib/prismatic/osint/person.ex:186:    # TODO(PLAT-1179): Add source_id to PersonRelationship schema and migration [priority:medium, misc]
./apps/prismatic/lib/prismatic/osint/person.ex:188:    # TODO(PLAT-1180): Add target_id to PersonRelationship schema and migration [priority:medium, misc]
./apps/prismatic/lib/prismatic/osint/person.ex:190:    # TODO(PLAT-1181): Add person_id to InvestigationEvent schema and migration [priority:medium, misc]
./apps/prismatic/lib/prismatic/osint/person.ex:192:    # TODO(PLAT-1182): Create Property schema if needed [priority:low, misc]
./apps/prismatic/lib/prismatic/osint/sources/email_intelligence_adapter.ex:47:  # TODO(PLAT-1192): Define SourceBehaviour and implement it properly [priority:high, misc]
./apps/prismatic/lib/prismatic/osint/sync_validator.ex:249:           # TODO(PLAT-1193): Implement when query interface is available [priority:high, data]
./apps/prismatic/lib/prismatic/osint/sync_validator.ex:289:    # TODO(PLAT-1194): Implement when PostgreSQL OSINT table exists [priority:high, misc]
./apps/prismatic/lib/prismatic/prompt_engine/executor.ex:108:    # TODO(PLAT-1195): Load prompt template by name and substitute parameters [priority:low, data, reporting]
./apps/prismatic/lib/prismatic/realtime_intelligence_generator.ex:291:          # TODO(PLAT-1200): Get real system load [priority:high, data]
./apps/prismatic/lib/prismatic/realtime_intelligence_generator.ex:509:        # TODO(PLAT-1201): Get real count [priority:high, data]
./apps/prismatic/lib/prismatic/reference_data/loader.ex:202:    # TODO(PLAT-1202): Implement IP delegations loader [priority:high, data]
./apps/prismatic/lib/prismatic/reference_data/loader.ex:208:    # TODO(PLAT-1203): Implement country statistics loader [priority:high, data]
./apps/prismatic/lib/prismatic/reference_data/loader.ex:214:    # TODO(PLAT-1204): Implement language dictionaries loader (lazy - 183MB) [priority:high, data]
./apps/prismatic/lib/prismatic/registries/czech_registry_client.ex:646:        # TODO(PLAT-1205): Implement actual date parsing [priority:high, misc]
./apps/prismatic/lib/prismatic/search/event_handler.ex:221:    # TODO(PLAT-1208): Implement document deletion from Meilisearch [priority:high, misc]
./apps/prismatic/lib/prismatic/search/rag.ex:428:    # TODO(PLAT-1209): Implement semantic reranking with cross-encoder [priority:high, misc]
./apps/prismatic/lib/prismatic/search/service.ex:496:    # TODO(PLAT-1210): Persist to audit log table [priority:low, misc]
./apps/prismatic/lib/prismatic/societies.ex:525:    # TODO(PLAT-002): Implement society runs tracking [priority:medium]
./apps/prismatic/lib/prismatic/societies.ex:535:    # TODO(PLAT-003): Implement society artifacts tracking [priority:medium]
./apps/prismatic/test/support/orchestrator_case.ex:282:    # TODO(PLAT-TEST): Implement ReplayManager.get_timeline/1 function
./apps/prismatic_agents/lib/prismatic_agents/supreme_coordination/strategic_command.ex:194:    # TODO(PLAT-005): Register with Agent Registry once integration complete [priority:medium]
./apps/prismatic_agents/lib/prismatic_agents/supreme_coordination/strategic_command.ex:357:    # TODO(PLAT-2007): Implement intelligent estimation based on task complexity [priority:medium, feature]
./apps/prismatic_agents/lib/prismatic_agents/supreme_coordination/strategic_command.ex:393:      # TODO(PLAT-006): Implement actual agent coordination [priority:high]
./apps/prismatic_agents/lib/prismatic_agents/supreme_coordination/tactical_command.ex:192:    # TODO(PLAT-006): Register with Agent Registry once integration complete [priority:medium]
./apps/prismatic_agents/lib/prismatic_agents/tooling/agent_discovery.ex:374:            # TODO(PLAT-DISCOVERY-001): Implement proper YAML list parsing
./apps/prismatic_claude/lib/prismatic_claude/blackboard.ex:479:    # TODO(PLAT-3006): Implement memory entry recording [priority:medium, memory]
./apps/prismatic_claude/lib/prismatic_claude/bridges/irc_bridge.ex:590:    # TODO(PLAT-3001): Persist to storage [priority:medium, storage]
./apps/prismatic_claude/lib/prismatic_claude/bridges/mcp_bridge.ex:599:    # TODO(PLAT-3002): Get actual collection window from storage [priority:low, storage]
./apps/prismatic_claude/lib/prismatic_claude/bridges/mcp_bridge.ex:604:    # TODO(PLAT-3003): Implement actual provenance verification [priority:medium, security]
./apps/prismatic_claude/lib/prismatic_claude/bridges/mcp_bridge.ex:633:    # TODO(PLAT-3004): Implement actual evidence cleanup based on retention policy [priority:low, maintenance]
./apps/prismatic_claude/lib/prismatic_claude/bridges/mcp_bridge.ex:639:    # TODO(PLAT-3005): Persist to storage [priority:medium, storage]
./apps/prismatic_claude/lib/prismatic_claude/launcher.ex:15:  - TODO(PLAT-2041): Implement `start_run/1` - Launch agent with configuration
./apps/prismatic_claude/lib/prismatic_claude/launcher.ex:16:  - TODO(PLAT-2042): Implement `cancel_run/1` - Gracefully terminate running agent
./apps/prismatic_claude/lib/prismatic_claude/launcher.ex:17:  - TODO(PLAT-2043): Add `get_run_status/1` - Query run execution status
./apps/prismatic_claude/lib/prismatic_claude/launcher.ex:18:  - TODO(PLAT-2044): Add `list_active_runs/0` - List all currently executing runs
./apps/prismatic_claude/lib/prismatic_claude/replay/aggregator.ex:17:  - TODO(PLAT-2049): Implement `generate_society_report/1` - Create society execution report
./apps/prismatic_claude/lib/prismatic_claude/replay/aggregator.ex:18:  - TODO(PLAT-2050): Add multi-run comparison analytics
./apps/prismatic_claude/lib/prismatic_claude/replay/aggregator.ex:19:  - TODO(PLAT-2051): Implement performance trend analysis
./apps/prismatic_claude/lib/prismatic_claude/replay/aggregator.ex:20:  - TODO(PLAT-2052): Add collaboration pattern detection
./apps/prismatic_claude/lib/prismatic_claude/runtime_adapter.ex:16:  - TODO(PLAT-2045): Implement `run/2` - Execute task on specified runtime
./apps/prismatic_claude/lib/prismatic_claude/runtime_adapter.ex:17:  - TODO(PLAT-2046): Add runtime discovery and selection logic
./apps/prismatic_claude/lib/prismatic_claude/runtime_adapter.ex:18:  - TODO(PLAT-2047): Implement runtime health checks
./apps/prismatic_claude/lib/prismatic_claude/runtime_adapter.ex:19:  - TODO(PLAT-2048): Add runtime performance monitoring
./apps/prismatic_czech_courts/lib/prismatic_czech_courts/application.ex:17:      # TODO(PLAT-1222): Add Oban supervisor for crawlers [priority:medium, infrastructure]
./apps/prismatic_czech_courts/lib/prismatic_czech_courts/application.ex:20:      # TODO(PLAT-1223): Add telemetry supervisor [priority:medium, infrastructure]
./apps/prismatic_czech_courts/mix.exs:57:      # TODO(PLAT-1224): Add meilisearch when httpoison conflict is resolved [priority:medium, misc]
./apps/prismatic_kernel/lib/prismatic_kernel/core/kernel.ex:696:    # TODO(PLAT-1225): Implement proper validation pipeline [priority:high, misc]
./apps/prismatic_kernel/lib/prismatic_kernel/core/safety_controller.ex:5:  TODO(PLAT-ROUTE): Implement safety checks and constraints [priority:high]
./apps/prismatic_kernel/lib/prismatic_kernel/core/safety_controller.ex:65:    # TODO(PLAT-ROUTE): Implement actual safety checks
./apps/prismatic_property_intelligence/lib/prismatic_property_intelligence/cuzk_client.ex:414:    # TODO(PLAT-331): Implement with Floki HTML parser [priority:medium, backend_features]
./apps/prismatic_storage/lib/prismatic_storage/analytics.ex:30:  # @max_timeseries_points 1000  # TODO(PLAT-1226): implement timeseries limits [priority:high, misc]

---

## ARCHER-Series TODOs (Tracked)

./apps/prismatic_web/lib/prismatic_web/intelligence/exporter.ex:171:    # TODO(ARCHER-SUPREME-004): Uncomment success clause when load_export_content/1 is
./apps/prismatic_web/lib/prismatic_web/intelligence/exporter.ex:181:    # TODO(ARCHER-SUPREME-005): Uncomment success clause when delete_export_files/1 is
./apps/prismatic_web/lib/prismatic_web/live/investigation_live.ex:16:  # TODO(ARCHER-SUPREME-021): Blackboard alias unused - removed
./apps/prismatic_web/lib/prismatic_web/live/investigation_live.ex:76:    # TODO(ARCHER-SUPREME-001): Uncomment success clause when
./apps/prismatic_web/lib/prismatic_web/live/investigation_live.ex:222:    # TODO(ARCHER-SUPREME-002): Uncomment success clause when
./apps/prismatic_web/lib/prismatic_web/live/ops/cognitive_ops_live.ex:141:    # TODO(ARCHER-SUPREME-003): Uncomment error clauses when
./apps/prismatic_web/lib/prismatic_web/live/osint_intelligence_live.ex:15:  # TODO(ARCHER-SUPREME-028): Unused aliases - removed
./apps/prismatic_web/lib/prismatic_web/live/prompt_manager_live.ex:689:      # TODO(ARCHER-SUPREME-006): Uncomment error clause when function can return errors [priority:low, error-handling]
./apps/prismatic_web/lib/prismatic_web/live/route_status_live.ex:8:  # TODO(ARCHER-SUPREME-020): Routes alias unused - removed
./apps/prismatic_web/lib/prismatic_web/llm/chat_session.ex:16:  # alias PrismaticWeb.LLM.Providers.AnthropicAdapter  # TODO(ARCHER-SUPREME-024): unused
./apps/prismatic_web/lib/prismatic_web/llm/chat_session.ex:17:  # alias PrismaticWeb.LLM.Providers.LMStudioAdapter  # TODO(ARCHER-SUPREME-025): unused
./apps/prismatic_web/lib/prismatic_web/llm/chat_session.ex:18:  # alias PrismaticWeb.LLM.Providers.OllamaAdapter  # TODO(ARCHER-SUPREME-026): unused
./apps/prismatic_web/lib/prismatic_web/llm/chat_session.ex:19:  # alias PrismaticWeb.LLM.Providers.OpenAIAdapter  # TODO(ARCHER-SUPREME-027): unused
./apps/prismatic_web/lib/prismatic_web/telemetry/ci_metrics.ex:23:  # alias PrismaticWeb.Repo  # TODO(ARCHER-SUPREME-023): Repo alias unused - commented
./apps/prismatic_web/lib/prismatic_web/telemetry/ci_metrics.ex:24:  # alias Ecto.Multi  # TODO(ARCHER-SUPREME-022): Multi alias unused - commented

---

## Untracked TODOs (Need Ticket Assignment)

./apps/prismatic/lib/prismatic/agents/mendel.ex:60:  # alias Prismatic.Agents.Orchestrator  # TODO: Re-enable when used
./apps/prismatic/lib/prismatic/agents/mendel.ex:61:  # alias Prismatic.Blackboard  # TODO: Re-enable when used
./apps/prismatic/lib/prismatic/mendel.ex:406:    # TODO: Implement plan complexity calculation
./apps/prismatic/lib/prismatic/mendel.ex:411:    # TODO: Implement task execution logic
./apps/prismatic/lib/prismatic/mendel.ex:418:      # TODO: Integration with Blackboard
./apps/prismatic/lib/prismatic/mendel.ex:424:    # TODO: Implement learning update
./apps/prismatic/lib/prismatic/mendel.ex:434:    # TODO: Implement plan summary
./apps/prismatic/lib/prismatic/mendel.ex:441:      genetic_generation: 0, # TODO: Implement
./apps/prismatic/lib/prismatic/mendel.ex:447:    # TODO: Calculate actual uptime
./apps/prismatic/lib/prismatic/mendel.ex:452:    # TODO: Track last tick time
./apps/prismatic/lib/prismatic/mendel.ex:457:    # TODO: Implement forced evolution
./apps/prismatic/lib/prismatic/mendel/mcp/registry.ex:726:    # TODO: Implement sophisticated capability learning
./apps/prismatic/lib/prismatic/mendel/planner.ex:369:    # TODO: Implement sophisticated dependency analysis
./apps/prismatic/lib/prismatic/mendel/planner.ex:375:    # TODO: Implement comprehensive cycle detection
./apps/prismatic/lib/prismatic/mendel/planner.ex:567:      overall_risk: :medium  # TODO: Calculate overall risk
./apps/prismatic/lib/prismatic/mendel/supervisor.ex:137:    # TODO: Track actual supervisor uptime
./apps/prismatic/lib/prismatic/modalities.ex:809:        # TODO: Filter by modality_slug once we have modality registry
./apps/prismatic/lib/prismatic/modalities/resonance_graph.ex:456:    # TODO: Use Module.__info__(:attributes) or custom registry
./apps/prismatic/lib/prismatic/pubsub/bridge.ex:44:  # alias Prismatic.Blackboard  # TODO: Re-enable when Blackboard integration complete
./apps/prismatic/lib/prismatic/pubsub/bridge.ex:45:  # alias PrismaticAgents.Orchestrator  # TODO: Re-enable when orchestrator calls uncommented
./apps/prismatic/lib/prismatic/runtime/alerting.ex:398:    # TODO: Implement Slack webhook call
./apps/prismatic/lib/prismatic/runtime/alerting.ex:405:    # TODO: Implement email sending
./apps/prismatic/lib/prismatic/runtime/alerting.ex:412:    # TODO: Implement PagerDuty API call
./apps/prismatic/lib/prismatic/runtime/coordinator.ex:59:  # alias Prismatic.Blackboard  # TODO: Re-enable when used
./apps/prismatic/lib/prismatic/runtime/replay_manager.ex:63:  # alias Prismatic.Runtime.Event  # TODO: Re-enable when used
./apps/prismatic/lib/prismatic/runtime/replay_manager.ex:64:  # alias Prismatic.Blackboard  # TODO: Re-enable when used
./apps/prismatic/lib/prismatic/runtime/telemetry.ex:342:    # TODO: Implement Prometheus exporter
./apps/prismatic/lib/prismatic/runtime/telemetry.ex:349:    # TODO: Implement StatsD exporter
./apps/prismatic_claude/deps/axon/lib/axon.ex:3544:  # TODO: Revisit later with new decoupled structs
./apps/prismatic_claude/deps/axon/lib/axon.ex:3572:    # TODO: Check compatibility
./apps/prismatic_claude/deps/axon/lib/axon/compiler.ex:81:      # TODO: Legacy parameter map support. Remove on v1.0
./apps/prismatic_claude/deps/axon/lib/axon/compiler.ex:499:      # TODO: Add this back in
./apps/prismatic_claude/deps/axon/lib/axon/compiler.ex:736:      # TODO: How should hooks be handled here?
./apps/prismatic_claude/deps/axon/lib/axon/compiler.ex:737:      # TODO: I think we can actually handle parameter freezing and access
./apps/prismatic_claude/deps/axon/lib/axon/compiler.ex:1203:    # TODO: We might just need to forward the template
./apps/prismatic_claude/deps/axon/lib/axon/loop.ex:343:        # TODO: is this expensive? Will it compute the entire forward?
./apps/prismatic_claude/deps/axon/lib/axon/loop.ex:480:        # TODO: Is this expensive
./apps/prismatic_claude/deps/axon/lib/axon/loop.ex:1355:      # TODO: This is a strong assumption
./apps/prismatic_claude/deps/axon/lib/axon/loop.ex:1628:    # TODO: Can we infer here?
./apps/prismatic_claude/deps/axon/lib/axon/model_state.ex:42:  # TODO: Don't assume these have the same shapes
./apps/prismatic_claude/deps/axon/lib/axon/model_state.ex:49:  # TODO: Mask syntax with strings?
./apps/prismatic_claude/deps/axon/lib/axon/shared.ex:235:  # TODO: These should be contained somewhere else, like another library
./apps/prismatic_claude/deps/broadway/lib/broadway/topology.ex:510:    # TODO: Allow max_restarts and max_seconds as configuration
./apps/prismatic_claude/deps/cachex/lib/cachex.ex:1034:  # TODO: maybe rename TTL to be expiration?
./apps/prismatic_claude/deps/cachex/lib/cachex.ex:1064:  # TODO: maybe rename TTL to be expiration?
./apps/prismatic_claude/deps/cachex/lib/cachex/services/locksmith.ex:140:  # TODO: figure out how to remove atomically
./apps/prismatic_claude/deps/cachex/lib/cachex/services/overseer.ex:163:  # TODO: this can be optimized further (i.e. at all)
./apps/prismatic_claude/deps/credo/lib/credo/check.ex:539:    # TODO: list all tags
./apps/prismatic_claude/deps/credo/lib/credo/check/consistency/exception_names/collector.ex:49:    # TODO: how is this `case` necessary
./apps/prismatic_claude/deps/credo/lib/credo/check/consistency/space_around_operators.ex:97:  # TODO: Consider moving these checks inside the Collector.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
