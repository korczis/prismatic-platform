%% GitHub Garden Reasoning Rules - Prolog Knowledge Base
%% Supplement to garden-reasoning.pl for GitHub repositories
%% Version: 1.0.0

%% ═══════════════════════════════════════════════════════════════
%% GITHUB REPOSITORY FACTS
%% ═══════════════════════════════════════════════════════════════

%% github_repo(Name, Language, Stars, Type, Domain)
%% Type: original | fork

%% Tier 1 - High Value Original Projects
github_repo(foremost, c, 342, original, forensics).
github_repo(libnids, c, 53, original, network_security).
github_repo(upx, c, 48, original, compression).
github_repo(osmocom_bb, c, 48, original, gsm_security).
github_repo(json2csv, ruby, 34, original, data_conversion).
github_repo(ucl, assembly, 14, original, compression).

%% Tier 2 - Elixir Ecosystem
github_repo(prismatic_gh, elixir, 0, original, platform).
github_repo(el_magico_cache, elixir, 0, original, caching).
github_repo(test_elixir, elixir, 0, original, testing).
github_repo(rest_benchmark, elixir, 0, original, benchmarking).
github_repo(chroxy, elixir, 0, fork, browser_automation).
github_repo(flame_on, elixir, 0, fork, performance).
github_repo(livebook, elixir, 0, fork, development).
github_repo(paper_trail, elixir, 0, fork, audit).
github_repo(triplex, elixir, 0, fork, multi_tenancy).
github_repo(casbin_ex, elixir, 0, fork, authorization).
github_repo(loki_logger, elixir, 0, fork, logging).
github_repo(playwright_elixir, elixir, 0, fork, browser_automation).
github_repo(erlog, erlang, 0, fork, logic_programming).

%% Tier 3 - Rust Ecosystem
github_repo(magic, rust, 2, original, signal_processing).
github_repo(vek, rust, 1, original, math).
github_repo(maze_rs, rust, 8, original, algorithms).
github_repo(address_formatter_rs, rust, 0, fork, formatting).
github_repo(valico, rust, 0, fork, validation).
github_repo(meval_rs, rust, 0, fork, math).
github_repo(alacritty, rust, 0, fork, terminal).

%% Tier 4 - Ruby Data Tools
github_repo(csv2psql, ruby, 5, original, database).
github_repo(esri, ruby, 1, original, gis).
github_repo(mongoriver, ruby, 0, fork, database).

%% Tier 5 - JavaScript/Web
github_repo(u_tygra, javascript, 0, original, web).
github_repo(bubbler, javascript, 0, original, graphics).
github_repo(live_json, javascript, 0, fork, liveview).
github_repo(web_spa, javascript, 1, original, web).
github_repo(ctu_cz, javascript, 1, original, open_data).

%% Tier 6 - Security Tools
github_repo(kx_flipperzero, c, 0, fork, hardware_hacking).
github_repo(portapack_mayhem, c, 0, fork, sdr).
github_repo(zeus, c, 3, fork, malware_research).

%% Tier 7 - Swift/iOS
github_repo(minerva_eye, swift, 0, original, ios).
github_repo(reading_phone_numbers, swift, 0, original, ios_ml).
github_repo(xml_mapper, swift, 0, fork, ios).
github_repo(qr_code_reader, swift, 0, fork, ios).

%% ═══════════════════════════════════════════════════════════════
%% GITHUB COMPONENT FACTS
%% ═══════════════════════════════════════════════════════════════

%% github_component(Name, SourceRepo, Type, Platform_Relevance)
github_component(prolog_engine, erlog, logic, critical).
github_component(audit_trail, paper_trail, audit, high).
github_component(chrome_pool, chroxy, browser, high).
github_component(auth_framework, casbin_ex, authorization, high).
github_component(flame_graphs, flame_on, performance, medium).
github_component(loki_logging, loki_logger, telemetry, medium).
github_component(json_export, json2csv, export, medium).
github_component(vector_similarity, vek, math, medium).
github_component(address_formatter, address_formatter_rs, osint, medium).
github_component(multi_tenant, triplex, architecture, medium).
github_component(file_carving, foremost, forensics, low).
github_component(ids_patterns, libnids, security, low).

%% ═══════════════════════════════════════════════════════════════
%% GITHUB EXTRACTION TARGETS
%% ═══════════════════════════════════════════════════════════════

%% github_extraction_target(Component, TargetApp, Priority, Effort)
github_extraction_target(prolog_engine, prismatic_logic, critical, '4 hours').
github_extraction_target(audit_trail, prismatic_audit, high, '2 hours').
github_extraction_target(chrome_pool, prismatic_crawlers, high, '4 hours').
github_extraction_target(auth_framework, prismatic_auth, high, '6 hours').
github_extraction_target(flame_graphs, prismatic_web, medium, '2 hours').
github_extraction_target(loki_logging, prismatic_telemetry, medium, '4 hours').
github_extraction_target(vector_similarity, prismatic_perf, medium, '8 hours').
github_extraction_target(address_formatter, prismatic_osint_sources, medium, '4 hours').

%% ═══════════════════════════════════════════════════════════════
%% GITHUB-GITLAB CROSS-REFERENCE RULES
%% ═══════════════════════════════════════════════════════════════

%% cross_platform_equivalent(GitHubRepo, GitLabRepo, Relationship)
cross_platform_equivalent(chroxy, browser_scout, alternative).
cross_platform_equivalent(playwright_elixir, browser_scout, alternative).
cross_platform_equivalent(paper_trail, sig, complementary).
cross_platform_equivalent(casbin_ex, sig, complementary).
cross_platform_equivalent(prismatic_gh, prismatic, same).

%% ═══════════════════════════════════════════════════════════════
%% GITHUB-SPECIFIC RULES
%% ═══════════════════════════════════════════════════════════════

%% High value GitHub repos (stars > 10 or critical domain)
high_value_github(Repo) :-
    github_repo(Repo, _, Stars, original, _),
    Stars >= 10.

high_value_github(Repo) :-
    github_repo(Repo, _, _, _, Domain),
    critical_domain(Domain).

critical_domain(forensics).
critical_domain(network_security).
critical_domain(platform).
critical_domain(logic_programming).

%% Elixir-compatible GitHub repos
elixir_relevant_github(Repo) :-
    github_repo(Repo, Lang, _, _, _),
    elixir_compatible_lang(Lang).

elixir_compatible_lang(elixir).
elixir_compatible_lang(erlang).
elixir_compatible_lang(rust).  %% Via Rustler NIFs

%% GitHub components extractable to platform
github_can_extract(Component, TargetApp) :-
    github_component(Component, _, _, _),
    github_extraction_target(Component, TargetApp, _, _).

%% Find best alternative between GitHub and GitLab
best_alternative(Feature, Source, Platform) :-
    (github_component(Feature, GHRepo, _, _) ->
        Source = GHRepo, Platform = github
    ;
        component(Feature, GLRepo, _, _),
        Source = GLRepo, Platform = gitlab
    ).

%% Combined garden query (both GitHub and GitLab)
all_garden_repos(Repos) :-
    findall(gh(Name), github_repo(Name, _, _, original, _), GHRepos),
    findall(gl(Name), repository(Name, _, _, _), GLRepos),
    append(GHRepos, GLRepos, Repos).

%% Find repos by language across platforms
repos_by_language(Lang, Repos) :-
    findall(gh(Name), github_repo(Name, Lang, _, _, _), GHRepos),
    findall(gl(Name), (repository(Name, _, _, _), repo_language(Name, Lang)), GLRepos),
    append(GHRepos, GLRepos, Repos).

%% Placeholder for GitLab language info
repo_language(sig, elixir).
repo_language(prismatic, elixir).
repo_language(kuzu_ex, elixir).
repo_language(v6, elixir).
repo_language(crisstal, elixir).
repo_language(browser_scout, elixir).
repo_language(code_weaver, elixir).

%% ═══════════════════════════════════════════════════════════════
%% UNIFIED EXTRACTION PLANNING
%% ═══════════════════════════════════════════════════════════════

%% Plan extraction from either platform
plan_extraction(Feature, Plan) :-
    (github_extraction_target(Feature, Target, Priority, Effort) ->
        Plan = github_plan(Feature, Target, Priority, Effort)
    ;
        extraction_target(Feature, Target),
        Plan = gitlab_plan(Feature, Target)
    ).

%% Get all extractable components unified
all_extractable_components(Components) :-
    findall(gh(C, T), github_extraction_target(C, T, _, _), GHComps),
    findall(gl(C, T), extraction_target(C, T), GLComps),
    append(GHComps, GLComps, Components).

%% Priority-based extraction order
extraction_priority_order(Component, Order) :-
    github_extraction_target(Component, _, Priority, _),
    priority_to_number(Priority, Order).
extraction_priority_order(Component, Order) :-
    component(Component, _, _, Complexity),
    complexity_priority(Complexity, Order).

priority_to_number(critical, 1).
priority_to_number(high, 2).
priority_to_number(medium, 3).
priority_to_number(low, 4).

%% ═══════════════════════════════════════════════════════════════
%% STATISTICS QUERIES
%% ═══════════════════════════════════════════════════════════════

%% Count GitHub repos by type
github_repo_count(Type, Count) :-
    findall(R, github_repo(R, _, _, Type, _), Repos),
    length(Repos, Count).

%% Total stars
total_github_stars(Total) :-
    findall(S, github_repo(_, _, S, _, _), Stars),
    sum_list(Stars, Total).

sum_list([], 0).
sum_list([H|T], Sum) :-
    sum_list(T, Rest),
    Sum is H + Rest.

%% ═══════════════════════════════════════════════════════════════
%% END OF GITHUB KNOWLEDGE BASE
%% ═══════════════════════════════════════════════════════════════
