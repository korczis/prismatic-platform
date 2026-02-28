%% Garden Reasoning Rules - Prolog Knowledge Base
%% Version: 1.0.0
%% Purpose: Logical reasoning about garden repositories, extractions, and patterns
%%
%% Usage with Erlog (Elixir Prolog):
%%   {:ok, engine} = :erlog.new()
%%   :erlog.consult(engine, 'garden-reasoning.pl')
%%   :erlog.prove(engine, {:can_extract, Component, From, To})

%% ═══════════════════════════════════════════════════════════════
%% REPOSITORY FACTS
%% ═══════════════════════════════════════════════════════════════

%% repository(Name, Tier, Status, FileCount)
repository(sig, 1, production, 770).
repository(prismatic, 1, production, 179).
repository(code_weaver, 2, beta, 87).
repository(crisstal, 2, beta, 114).
repository(kuzu_ex, 2, beta, 29).
repository(browser_scout, 2, beta, 4).
repository(v6, 2, beta, 32).
repository(grasp, 2, beta, 17).
repository(prismatic_legacy, 4, archive, 1302).
repository(platform, 4, archive, 331).
repository(job_processor, 3, library, 3).
repository(dispatcher, 3, library, 6).
repository(simple_geocoder, 3, library, 15).
repository(comtesse, 5, experimental, 10).
repository(prismatic_scrapper, 5, experimental, 20).

%% ═══════════════════════════════════════════════════════════════
%% COMPONENT FACTS
%% ═══════════════════════════════════════════════════════════════

%% component(Name, SourceRepo, Type, Complexity)
component(blackboard, sig, architecture, medium).
component(osint_providers, sig, data_source, high).
component(state_machine, sig, utility, low).
component(kuzu_client, kuzu_ex, sdk, medium).
component(kuzu_dsl, kuzu_ex, dsl, medium).
component(browser_pool, browser_scout, pool, medium).
component(playwright_bridge, browser_scout, integration, high).
component(rust_nifs, v6, performance, high).
component(broadway_pipeline, v6, pipeline, medium).
component(flow_processor, v6, pipeline, low).
component(crawler, crisstal, scraping, medium).
component(parser, crisstal, parsing, low).
component(rate_limiter, crisstal, utility, low).
component(lsp_server, code_weaver, server, high).
component(ast_analysis, code_weaver, analysis, medium).
component(ai_completions, code_weaver, ai, medium).
component(multi_level_cache, prismatic_legacy, caching, medium).
component(entity_resolver, prismatic_legacy, matching, high).
component(circuit_breaker, prismatic_legacy, resilience, medium).
component(job_dag, job_processor, workflow, low).

%% ═══════════════════════════════════════════════════════════════
%% TARGET APPLICATION FACTS
%% ═══════════════════════════════════════════════════════════════

%% target_app(Name, Domain)
target_app(prismatic_agents, agents).
target_app(prismatic_osint_sources, osint).
target_app(prismatic_storage_kuzudb, storage).
target_app(prismatic_crawlers, scraping).
target_app(prismatic_perf, performance).
target_app(prismatic_workflows, workflows).
target_app(prismatic_storage_core, storage).
target_app(prismatic_code_intelligence, code).
target_app(prismatic_resilience, reliability).

%% ═══════════════════════════════════════════════════════════════
%% EXTRACTION MAPPING FACTS
%% ═══════════════════════════════════════════════════════════════

%% extraction_target(Component, TargetApp)
extraction_target(blackboard, prismatic_agents).
extraction_target(osint_providers, prismatic_osint_sources).
extraction_target(kuzu_client, prismatic_storage_kuzudb).
extraction_target(kuzu_dsl, prismatic_storage_kuzudb).
extraction_target(browser_pool, prismatic_crawlers).
extraction_target(playwright_bridge, prismatic_crawlers).
extraction_target(rust_nifs, prismatic_perf).
extraction_target(broadway_pipeline, prismatic_workflows).
extraction_target(flow_processor, prismatic_workflows).
extraction_target(crawler, prismatic_crawlers).
extraction_target(parser, prismatic_crawlers).
extraction_target(rate_limiter, prismatic_crawlers).
extraction_target(lsp_server, prismatic_code_intelligence).
extraction_target(ast_analysis, prismatic_code_intelligence).
extraction_target(ai_completions, prismatic_code_intelligence).
extraction_target(multi_level_cache, prismatic_storage_core).
extraction_target(entity_resolver, prismatic_agents).
extraction_target(circuit_breaker, prismatic_resilience).
extraction_target(job_dag, prismatic_workflows).

%% ═══════════════════════════════════════════════════════════════
%% DEPENDENCY FACTS
%% ═══════════════════════════════════════════════════════════════

%% depends_on(Component, Dependency)
depends_on(osint_providers, rate_limiter).
depends_on(osint_providers, circuit_breaker).
depends_on(crawler, parser).
depends_on(crawler, rate_limiter).
depends_on(browser_pool, playwright_bridge).
depends_on(ai_completions, ast_analysis).
depends_on(lsp_server, ast_analysis).
depends_on(kuzu_dsl, kuzu_client).

%% ═══════════════════════════════════════════════════════════════
%% TECHNOLOGY FACTS
%% ═══════════════════════════════════════════════════════════════

%% uses_technology(Component, Technology)
uses_technology(rust_nifs, rust).
uses_technology(rust_nifs, rustler).
uses_technology(broadway_pipeline, broadway).
uses_technology(flow_processor, flow).
uses_technology(blackboard, genserver).
uses_technology(blackboard, pubsub).
uses_technology(browser_pool, poolboy).
uses_technology(playwright_bridge, playwright).
uses_technology(playwright_bridge, nodejs).
uses_technology(crawler, req).
uses_technology(parser, floki).
uses_technology(kuzu_client, kuzudb).
uses_technology(lsp_server, json_rpc).
uses_technology(multi_level_cache, nebulex).
uses_technology(multi_level_cache, redis).

%% ═══════════════════════════════════════════════════════════════
%% EXTRACTION RULES
%% ═══════════════════════════════════════════════════════════════

%% Can extract if component exists and has a target
can_extract(Component, From, To) :-
    component(Component, From, _, _),
    extraction_target(Component, To).

%% Extraction is ready if all dependencies are extracted
extraction_ready(Component) :-
    component(Component, _, _, _),
    \+ (depends_on(Component, Dep), \+ is_extracted(Dep)).

%% Check if component is already extracted (placeholder - would be dynamic)
is_extracted(_) :- fail.  %% Default: nothing extracted yet

%% Get extraction priority
extraction_priority(Component, Priority) :-
    component(Component, _, _, Complexity),
    complexity_priority(Complexity, Priority).

complexity_priority(low, 3).
complexity_priority(medium, 2).
complexity_priority(high, 1).

%% ═══════════════════════════════════════════════════════════════
%% REPOSITORY RULES
%% ═══════════════════════════════════════════════════════════════

%% Repository is extractable if tier 1, 2, or 3
is_extractable_repo(Repo) :-
    repository(Repo, Tier, _, _),
    Tier =< 3.

%% Repository has high value
high_value_repo(Repo) :-
    repository(Repo, Tier, _, FileCount),
    (Tier == 1 ; FileCount > 100).

%% Get all components from a repository
repo_components(Repo, Components) :-
    findall(C, component(C, Repo, _, _), Components).

%% ═══════════════════════════════════════════════════════════════
%% PATTERN MATCHING RULES
%% ═══════════════════════════════════════════════════════════════

%% Find component by type
component_of_type(Type, Component) :-
    component(Component, _, Type, _).

%% Find components using technology
uses_tech(Tech, Component) :-
    uses_technology(Component, Tech).

%% Find all GenServer-based components
genserver_components(Components) :-
    findall(C, uses_technology(C, genserver), Components).

%% Find all pipeline components
pipeline_components(Components) :-
    findall(C, component(C, _, pipeline, _), Components).

%% ═══════════════════════════════════════════════════════════════
%% DEPENDENCY ANALYSIS RULES
%% ═══════════════════════════════════════════════════════════════

%% Transitive dependencies
transitive_depends(A, B) :-
    depends_on(A, B).
transitive_depends(A, C) :-
    depends_on(A, B),
    transitive_depends(B, C).

%% All dependencies of a component
all_dependencies(Component, Deps) :-
    findall(D, transitive_depends(Component, D), Deps).

%% Dependency depth
dependency_depth(Component, 0) :-
    \+ depends_on(Component, _).
dependency_depth(Component, Depth) :-
    depends_on(Component, Dep),
    dependency_depth(Dep, DepDepth),
    Depth is DepDepth + 1.

%% ═══════════════════════════════════════════════════════════════
%% EXTRACTION PLANNING RULES
%% ═══════════════════════════════════════════════════════════════

%% Extraction order (dependencies first)
extraction_order(Component, Order) :-
    all_dependencies(Component, Deps),
    length(Deps, Order).

%% Optimal extraction sequence
optimal_extraction_sequence(Target, Sequence) :-
    extraction_target(_, Target),
    findall(C, extraction_target(C, Target), Components),
    sort_by_dependencies(Components, Sequence).

%% Sort components by dependency count
sort_by_dependencies(Components, Sorted) :-
    map_list_to_pairs(extraction_order, Components, Pairs),
    keysort(Pairs, SortedPairs),
    pairs_values(SortedPairs, Sorted).

%% Helper predicates
map_list_to_pairs(_, [], []).
map_list_to_pairs(Goal, [H|T], [K-H|Pairs]) :-
    call(Goal, H, K),
    map_list_to_pairs(Goal, T, Pairs).

pairs_values([], []).
pairs_values([_-V|T], [V|Values]) :-
    pairs_values(T, Values).

%% ═══════════════════════════════════════════════════════════════
%% RECOMMENDATION RULES
%% ═══════════════════════════════════════════════════════════════

%% Recommend extraction based on needs
recommend_extraction(Need, Component) :-
    need_matches_type(Need, Type),
    component_of_type(Type, Component),
    extraction_ready(Component).

need_matches_type(coordination, architecture).
need_matches_type(data, data_source).
need_matches_type(scraping, scraping).
need_matches_type(performance, performance).
need_matches_type(storage, sdk).

%% Recommend repository for exploration
recommend_repo(Topic, Repo) :-
    topic_matches_repo(Topic, Repo),
    is_extractable_repo(Repo).

topic_matches_repo(osint, sig).
topic_matches_repo(graph, kuzu_ex).
topic_matches_repo(scraping, crisstal).
topic_matches_repo(browser, browser_scout).
topic_matches_repo(performance, v6).
topic_matches_repo(lsp, code_weaver).
topic_matches_repo(cache, prismatic_legacy).

%% ═══════════════════════════════════════════════════════════════
%% QUERY HELPERS
%% ═══════════════════════════════════════════════════════════════

%% List all extractable components
all_extractable(List) :-
    findall(component(C, From, To), can_extract(C, From, To), List).

%% List components by target app
components_for_app(App, Components) :-
    findall(C, extraction_target(C, App), Components).

%% Get extraction summary
extraction_summary(Component, Summary) :-
    component(Component, From, Type, Complexity),
    extraction_target(Component, To),
    all_dependencies(Component, Deps),
    Summary = summary(Component, From, To, Type, Complexity, Deps).

%% ═══════════════════════════════════════════════════════════════
%% END OF KNOWLEDGE BASE
%% ═══════════════════════════════════════════════════════════════
