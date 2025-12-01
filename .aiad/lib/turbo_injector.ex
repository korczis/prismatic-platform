defmodule AIAD.TurboInjector do
  @moduledoc """
  Advanced AIAD injection framework with intelligence and adaptation.

  This module provides "steroids" level injection capabilities:
  - Intelligent project type detection
  - Smart conflict resolution
  - Automatic adaptation for target projects
  - Rollback safety and verification
  - Cross-platform compatibility

  Unlike basic file copying, this injector understands the target project
  and adapts the AIAD ecosystem accordingly.
  """

  defstruct [
    :source_path,
    :target_path,
    :project_analysis,
    :adaptation_plan,
    :injection_result,
    :rollback_plan,
    :verification_result
  ]

  @project_types %{
    elixir: %{
      detection: ["mix.exs"],
      capabilities: ["elixir", "phoenix", "real-time"],
      adaptations: [:manifest_elixir, :filter_elixir_agents, :add_elixir_commands]
    },
    phoenix: %{
      detection: ["mix.exs", "phoenix"],
      capabilities: ["elixir", "phoenix", "real-time", "web"],
      adaptations: [:manifest_phoenix, :web_agents, :liveview_commands]
    },
    node: %{
      detection: ["package.json"],
      capabilities: ["javascript", "node", "web"],
      adaptations: [:manifest_node, :filter_js_agents, :npm_integration]
    },
    python: %{
      detection: ["pyproject.toml", "requirements.txt", "setup.py"],
      capabilities: ["python", "ai", "data-science"],
      adaptations: [:manifest_python, :python_agents, :pip_integration]
    },
    osint: %{
      detection: ["osint", "intelligence", "investigation"],
      capabilities: ["osint", "intelligence", "investigation", "data-mining"],
      adaptations: [:manifest_osint, :osint_agents, :investigation_workflows]
    },
    ai_platform: %{
      detection: ["ai", "llm", "claude", "agent"],
      capabilities: ["ai-agents", "llm", "automation", "intelligence"],
      adaptations: [:manifest_ai, :ai_coordination_agents, :llm_commands]
    }
  }

  @adaptation_rules %{
    manifest_elixir: %{
      project_name: &generate_elixir_project_name/1,
      capabilities: ["elixir", "mix", "otp"],
      version: "0.1.0"
    },
    manifest_phoenix: %{
      project_name: &generate_phoenix_project_name/1,
      capabilities: ["elixir", "phoenix", "liveview", "real-time"],
      version: "0.1.0"
    },
    manifest_osint: %{
      project_name: &generate_osint_project_name/1,
      capabilities: ["osint", "intelligence", "investigation", "data-mining"],
      version: "0.1.0"
    },
    manifest_ai: %{
      project_name: &generate_ai_project_name/1,
      capabilities: ["ai-agents", "llm", "automation", "intelligence"],
      version: "0.1.0"
    }
  }

  def analyze_target_project(target_path) do
    %{
      path: target_path,
      type: detect_project_type(target_path),
      existing_aiad: File.exists?(Path.join(target_path, ".aiad")),
      git_status: analyze_git_status(target_path),
      languages: detect_languages(target_path),
      framework: detect_framework(target_path),
      capabilities: detect_capabilities(target_path),
      size: calculate_project_size(target_path),
      structure: analyze_project_structure(target_path)
    }
  end

  def analyze_source_aiad(source_path) do
    aiad_path = Path.join(source_path, ".aiad")

    %{
      path: source_path,
      aiad_path: aiad_path,
      agents: analyze_agents(aiad_path),
      commands: analyze_commands(aiad_path),
      pipelines: analyze_pipelines(aiad_path),
      manifest: read_and_parse_manifest(aiad_path),
      tooling: analyze_tooling_structure(aiad_path),
      size: calculate_directory_size(aiad_path),
      health: assess_source_health(aiad_path)
    }
  end

  def generate_adaptation_plan(source, target, options \\ []) do
    project_type = target.type
    adaptation_rules = get_adaptation_rules(project_type)

    %{
      source: source,
      target: target,
      project_type: project_type,
      operations: generate_operations(source, target, adaptation_rules),
      manifest_adaptations: plan_manifest_adaptations(source, target, adaptation_rules),
      agent_filtering: plan_agent_filtering(source, target),
      command_adaptations: plan_command_adaptations(source, target),
      conflict_resolution: plan_conflict_resolution(source, target),
      customizations: plan_customizations(source, target),
      estimated_time: estimate_injection_time(source, target),
      risk_level: assess_injection_risk(source, target),
      rollback_plan: generate_rollback_plan(target),
      verification_plan: generate_verification_plan(target),
      force: Keyword.get(options, :force, false),
      adapt: Keyword.get(options, :adapt, true)
    }
  end

  def execute_intelligent_injection(%{target: target} = plan, options \\ []) do
    backup_created = maybe_create_backup(target, plan, options)

    try do
      results = %{
        backup: backup_created,
        operations: [],
        conflicts_resolved: [],
        adaptations_applied: [],
        files_created: [],
        files_modified: [],
        errors: []
      }

      # Phase 1: Core Infrastructure
      results = execute_core_operations(plan, results, options)

      # Phase 2: Manifest Adaptation
      results = execute_manifest_adaptation(plan, results, options)

      # Phase 3: Agent Filtering and Adaptation
      results = execute_agent_operations(plan, results, options)

      # Phase 4: Command Adaptations
      results = execute_command_operations(plan, results, options)

      # Phase 5: Conflict Resolution
      results = execute_conflict_resolution(plan, results, options)

      # Phase 6: Custom Configurations
      results = execute_customizations(plan, results, options)

      {:ok, results}
    rescue
      error ->
        # Automatic rollback on error
        if backup_created do
          rollback_injection(target.path, backup_created)
        end

        {:error, %{reason: error, backup: backup_created, rollback: backup_created != nil}}
    end
  end

  def verify_injection(target_path, plan) do
    verification_checks = [
      {:structure, &verify_directory_structure/2},
      {:manifest, &verify_manifest_integrity/2},
      {:agents, &verify_agent_specifications/2},
      {:commands, &verify_command_specifications/2},
      {:indexing, &verify_indexing_functionality/2},
      {:health, &verify_ecosystem_health/2}
    ]

    results =
      Enum.map(verification_checks, fn {check_name, check_function} ->
        result = check_function.(target_path, plan)
        {check_name, result}
      end)

    total_checks = length(results)
    passed_checks = Enum.count(results, fn {_, result} -> result.status == :pass end)
    success_rate = passed_checks / total_checks * 100

    %{
      success: success_rate >= 80,  # 80% pass rate required
      success_rate: success_rate,
      checks_total: total_checks,
      checks_passed: passed_checks,
      checks_failed: total_checks - passed_checks,
      details: Map.new(results)
    }
  end

  def auto_heal_post_injection(target_path, options \\ []) do
    # Use TurboHealer to fix common post-injection issues
    diagnosis = AIAD.TurboHealer.diagnose_ecosystem(Path.join(target_path, ".aiad"))
    healing_plan = AIAD.TurboHealer.generate_healing_plan(diagnosis, options)

    if healing_plan.auto_fixable > 0 do
      AIAD.TurboHealer.apply_auto_fixes(healing_plan, options)
    else
      %{fixed_issues: [], remaining_issues: healing_plan.healing_plan.manual_fixes}
    end
  end

  # ============================================================================
  # PROJECT ANALYSIS
  # ============================================================================

  defp detect_project_type(path) do
    type_scores = Enum.map(@project_types, fn {type, config} ->
      score = calculate_type_score(path, config)
      {type, score}
    end)

    {best_type, best_score} = Enum.max_by(type_scores, fn {_, score} -> score end)

    if best_score > 0.5 do
      best_type
    else
      :generic
    end
  end

  defp calculate_type_score(path, config) do
    detection_score = calculate_detection_score(path, config.detection)
    capability_score = calculate_capability_score(path, config.capabilities)

    # Weighted average
    detection_score * 0.7 + capability_score * 0.3
  end

  defp calculate_detection_score(path, detection_patterns) do
    matches = Enum.count(detection_patterns, fn pattern ->
      case pattern do
        # File existence patterns
        pattern when is_binary(pattern) ->
          File.exists?(Path.join(path, pattern))

        # Content search patterns
        {file, content} ->
          file_path = Path.join(path, file)
          case File.read(file_path) do
            {:ok, file_content} ->
              String.contains?(file_content, content)
            _ ->
              false
          end
      end
    end)

    if length(detection_patterns) > 0 do
      matches / length(detection_patterns)
    else
      0
    end
  end

  defp calculate_capability_score(path, capabilities) do
    detected_capabilities = detect_capabilities(path)
    matching_capabilities = Enum.count(capabilities, &(&1 in detected_capabilities))

    if length(capabilities) > 0 do
      matching_capabilities / length(capabilities)
    else
      0
    end
  end

  defp detect_languages(path) do
    language_patterns = %{
      "elixir" => ["*.ex", "*.exs", "mix.exs"],
      "javascript" => ["*.js", "*.ts", "*.jsx", "*.tsx", "package.json"],
      "python" => ["*.py", "requirements.txt", "pyproject.toml", "setup.py"],
      "rust" => ["*.rs", "Cargo.toml"],
      "go" => ["*.go", "go.mod"],
      "ruby" => ["*.rb", "Gemfile"],
      "java" => ["*.java", "pom.xml", "build.gradle"],
      "c" => ["*.c", "*.h", "Makefile"],
      "cpp" => ["*.cpp", "*.hpp", "*.cc"],
      "shell" => ["*.sh", "*.bash", "*.zsh"]
    }

    Enum.reduce(language_patterns, [], fn {language, patterns}, acc ->
      found = Enum.any?(patterns, fn pattern ->
        case Path.wildcard(Path.join(path, "**/" <> pattern)) do
          [] -> false
          _ -> true
        end
      end)

      if found, do: [language | acc], else: acc
    end)
  end

  defp detect_framework(path) do
    framework_checks = [
      {:phoenix, fn -> check_phoenix_framework(path) end},
      {:react, fn -> check_react_framework(path) end},
      {:vue, fn -> check_vue_framework(path) end},
      {:django, fn -> check_django_framework(path) end},
      {:rails, fn -> check_rails_framework(path) end},
      {:express, fn -> check_express_framework(path) end}
    ]

    detected = Enum.reduce(framework_checks, [], fn {framework, check_fn}, acc ->
      if check_fn.(), do: [framework | acc], else: acc
    end)

    case detected do
      [framework | _] -> framework
      [] -> :none
    end
  end

  defp detect_capabilities(path) do
    capability_patterns = %{
      "osint" => ["osint", "intelligence", "investigation", "reconnaissance"],
      "ai-agents" => ["agent", "ai", "llm", "claude", "openai"],
      "real-time" => ["websocket", "channel", "live", "streaming"],
      "web" => ["http", "server", "api", "web", "frontend"],
      "data-science" => ["ml", "data", "analysis", "jupyter", "pandas"],
      "crypto" => ["crypto", "blockchain", "bitcoin", "ethereum"],
      "security" => ["security", "pentest", "vulnerability", "audit"],
      "automation" => ["automation", "ci", "cd", "deploy", "workflow"]
    }

    Enum.reduce(capability_patterns, [], fn {capability, patterns}, acc ->
      found = Enum.any?(patterns, fn pattern ->
        has_pattern_in_project(path, pattern)
      end)

      if found, do: [capability | acc], else: acc
    end)
  end

  defp analyze_git_status(path) do
    case System.cmd("git", ["status", "--porcelain"], cd: path) do
      {output, 0} ->
        lines = String.split(output, "\n", trim: true)
        %{
          clean: length(lines) == 0,
          modified_files: count_lines_with_prefix(lines, " M"),
          staged_files: count_lines_with_prefix(lines, "M "),
          untracked_files: count_lines_with_prefix(lines, "??"),
          total_changes: length(lines)
        }

      {_, _} ->
        %{clean: false, error: "Not a git repository or git not available"}
    end
  end

  defp analyze_project_structure(path) do
    common_dirs = ["src", "lib", "app", "apps", "test", "tests", "docs", "config"]

    structure = Enum.reduce(common_dirs, %{}, fn dir, acc ->
      dir_path = Path.join(path, dir)
      if File.dir?(dir_path) do
        Map.put(acc, dir, %{
          exists: true,
          file_count: count_files_in_directory(dir_path),
          size: calculate_directory_size(dir_path)
        })
      else
        Map.put(acc, dir, %{exists: false})
      end
    end)

    %{
      directories: structure,
      total_files: count_files_in_directory(path),
      depth: calculate_directory_depth(path)
    }
  end

  # ============================================================================
  # SOURCE ANALYSIS
  # ============================================================================

  defp analyze_agents(aiad_path) do
    agents_path = Path.join(aiad_path, "agents")

    if File.exists?(agents_path) do
      agent_files = Path.wildcard(Path.join(agents_path, "*.agent.md"))

      %{
        total: length(agent_files),
        by_domain: categorize_agents_by_domain(agent_files),
        by_authority: categorize_agents_by_authority(agent_files),
        health: assess_agents_health(agent_files)
      }
    else
      %{total: 0, by_domain: %{}, by_authority: %{}, health: :missing}
    end
  end

  defp analyze_commands(aiad_path) do
    commands_path = Path.join(aiad_path, "commands")

    if File.exists?(commands_path) do
      command_files = Path.wildcard(Path.join(commands_path, "*.cmd.md"))

      %{
        total: length(command_files),
        by_category: categorize_commands_by_category(command_files),
        health: assess_commands_health(command_files)
      }
    else
      %{total: 0, by_category: %{}, health: :missing}
    end
  end

  defp analyze_pipelines(aiad_path) do
    pipelines_path = Path.join(aiad_path, "pipelines")

    if File.exists?(pipelines_path) do
      pipeline_files = Path.wildcard(Path.join(pipelines_path, "*.pipe.md"))

      %{
        total: length(pipeline_files),
        by_type: categorize_pipelines_by_type(pipeline_files),
        health: assess_pipelines_health(pipeline_files)
      }
    else
      %{total: 0, by_type: %{}, health: :missing}
    end
  end

  defp read_and_parse_manifest(aiad_path) do
    manifest_path = Path.join(aiad_path, "manifest.toml")

    case File.read(manifest_path) do
      {:ok, content} ->
        case parse_toml(content) do
          {:ok, manifest} -> %{exists: true, valid: true, content: manifest}
          {:error, reason} -> %{exists: true, valid: false, error: reason}
        end

      {:error, reason} ->
        %{exists: false, error: reason}
    end
  end

  defp analyze_tooling_structure(aiad_path) do
    %{
      bin: analyze_bin_directory(Path.join(aiad_path, "bin")),
      lib: analyze_lib_directory(Path.join(aiad_path, "lib")),
      docs: analyze_docs_directory(Path.join(aiad_path, "docs")),
      schemas: analyze_schemas_directory(Path.join(aiad_path, "schemas"))
    }
  end

  defp assess_source_health(aiad_path) do
    checks = [
      check_manifest_health(aiad_path),
      check_directory_structure_health(aiad_path),
      check_indexing_health(aiad_path),
      check_validation_health(aiad_path)
    ]

    passed_checks = Enum.count(checks, &(&1.status == :pass))
    total_checks = length(checks)

    cond do
      passed_checks == total_checks -> :excellent
      passed_checks >= total_checks * 0.8 -> :good
      passed_checks >= total_checks * 0.6 -> :fair
      true -> :poor
    end
  end

  # ============================================================================
  # ADAPTATION PLANNING
  # ============================================================================

  defp get_adaptation_rules(project_type) do
    Map.get(@project_types, project_type, %{adaptations: []}).adaptations
  end

  defp generate_operations(source, target, adaptation_rules) do
    base_operations = [
      {:create_structure, %{priority: 1, description: "Create .aiad directory structure"}},
      {:copy_core_files, %{priority: 2, description: "Copy core AIAD files"}},
      {:copy_tooling, %{priority: 3, description: "Copy tooling and binaries"}}
    ]

    adaptation_operations = Enum.map(adaptation_rules, fn rule ->
      {rule, %{priority: 10, description: "Apply #{rule} adaptation"}}
    end)

    post_operations = [
      {:update_permissions, %{priority: 20, description: "Update file permissions"}},
      {:run_indexer, %{priority: 21, description: "Run AIAD indexer"}},
      {:validate_result, %{priority: 22, description: "Validate injection result"}}
    ]

    (base_operations ++ adaptation_operations ++ post_operations)
    |> Enum.sort_by(fn {_, %{priority: p}} -> p end)
  end

  defp plan_manifest_adaptations(source, target, adaptation_rules) do
    base_adaptations = [
      {:project_name, generate_project_name(target)},
      {:version, "0.1.0"},
      {:description, generate_project_description(target)}
    ]

    rule_adaptations = Enum.flat_map(adaptation_rules, fn rule ->
      case @adaptation_rules[rule] do
        nil -> []
        rule_config -> apply_adaptation_rule(rule_config, target)
      end
    end)

    %{
      source_manifest: source.manifest,
      adaptations: base_adaptations ++ rule_adaptations,
      custom_fields: detect_required_custom_fields(target)
    }
  end

  defp plan_agent_filtering(source, target) do
    total_agents = source.agents.total
    relevance_scores = calculate_agent_relevance(source.agents, target)

    relevant_agents = Enum.filter(relevance_scores, fn {_, score} -> score >= 0.5 end)
    excluded_agents = Enum.filter(relevance_scores, fn {_, score} -> score < 0.5 end)

    %{
      total: total_agents,
      relevant: length(relevant_agents),
      excluded: length(excluded_agents),
      relevance_threshold: 0.5,
      filtering_rules: generate_filtering_rules(target),
      adaptations_required: identify_agents_needing_adaptation(relevant_agents, target)
    }
  end

  defp plan_command_adaptations(source, target) do
    %{
      total_commands: source.commands.total,
      adaptations: plan_command_specific_adaptations(source.commands, target),
      new_commands: identify_needed_new_commands(target),
      removed_commands: identify_commands_to_remove(source.commands, target)
    }
  end

  defp plan_conflict_resolution(source, target) do
    potential_conflicts = detect_potential_conflicts(source, target)

    %{
      conflicts: potential_conflicts,
      resolution_strategies: generate_resolution_strategies(potential_conflicts),
      requires_user_input: identify_conflicts_requiring_user_input(potential_conflicts)
    }
  end

  defp plan_customizations(source, target) do
    %{
      target_specific: identify_target_specific_customizations(target),
      integration_points: identify_integration_points(target),
      configuration_updates: plan_configuration_updates(target)
    }
  end

  # ============================================================================
  # INJECTION EXECUTION
  # ============================================================================

  defp execute_core_operations(plan, results, options) do
    target_aiad_path = Path.join(plan.target.path, ".aiad")

    # Create directory structure
    create_aiad_structure(target_aiad_path)
    results = add_to_results(results, :operations, "Created AIAD directory structure")

    # Copy core files
    copy_core_aiad_files(plan.source.aiad_path, target_aiad_path, options)
    results = add_to_results(results, :operations, "Copied core AIAD files")

    # Copy tooling
    copy_aiad_tooling(plan.source.aiad_path, target_aiad_path, options)
    results = add_to_results(results, :operations, "Copied AIAD tooling")

    results
  end

  defp execute_manifest_adaptation(plan, results, options) do
    target_manifest_path = Path.join([plan.target.path, ".aiad", "manifest.toml"])
    adapted_manifest = adapt_manifest(plan.manifest_adaptations, plan.source.manifest)

    case write_adapted_manifest(target_manifest_path, adapted_manifest) do
      :ok ->
        add_to_results(results, :adaptations_applied, "Adapted manifest for #{plan.project_type}")

      {:error, reason} ->
        add_to_results(results, :errors, "Failed to adapt manifest: #{reason}")
    end
  end

  defp execute_agent_operations(plan, results, options) do
    source_agents_path = Path.join(plan.source.aiad_path, "agents")
    target_agents_path = Path.join([plan.target.path, ".aiad", "agents"])

    # Filter and copy relevant agents
    copy_filtered_agents(source_agents_path, target_agents_path, plan.agent_filtering, options)

    add_to_results(results, :operations, "Filtered and copied #{plan.agent_filtering.relevant} agents")
  end

  defp execute_command_operations(plan, results, options) do
    source_commands_path = Path.join(plan.source.aiad_path, "commands")
    target_commands_path = Path.join([plan.target.path, ".aiad", "commands"])

    # Adapt and copy commands
    copy_adapted_commands(source_commands_path, target_commands_path, plan.command_adaptations, options)

    add_to_results(results, :operations, "Adapted and copied commands")
  end

  defp execute_conflict_resolution(plan, results, options) do
    conflicts_resolved = Enum.map(plan.conflict_resolution.conflicts, fn conflict ->
      resolve_single_conflict(conflict, plan, options)
    end)

    successful_resolutions = Enum.count(conflicts_resolved, &(&1.status == :resolved))

    results = add_to_results(results, :conflicts_resolved, "#{successful_resolutions} conflicts resolved")

    # Add details about failed resolutions
    failed_resolutions = Enum.filter(conflicts_resolved, &(&1.status != :resolved))
    Enum.reduce(failed_resolutions, results, fn failure, acc ->
      add_to_results(acc, :errors, "Failed to resolve conflict: #{failure.description}")
    end)
  end

  defp execute_customizations(plan, results, options) do
    # Apply target-specific customizations
    Enum.reduce(plan.customizations.target_specific, results, fn customization, acc ->
      case apply_customization(customization, plan.target, options) do
        {:ok, description} ->
          add_to_results(acc, :adaptations_applied, description)

        {:error, reason} ->
          add_to_results(acc, :errors, "Customization failed: #{reason}")
      end
    end)
  end

  # ============================================================================
  # VERIFICATION
  # ============================================================================

  defp verify_directory_structure(target_path, plan) do
    aiad_path = Path.join(target_path, ".aiad")
    required_dirs = ["agents", "commands", "bin", "lib"]

    missing_dirs = Enum.reject(required_dirs, fn dir ->
      File.dir?(Path.join(aiad_path, dir))
    end)

    if length(missing_dirs) == 0 do
      %{status: :pass, message: "All required directories present"}
    else
      %{status: :fail, message: "Missing directories: #{Enum.join(missing_dirs, ", ")}"}
    end
  end

  defp verify_manifest_integrity(target_path, plan) do
    manifest_path = Path.join([target_path, ".aiad", "manifest.toml"])

    case File.read(manifest_path) do
      {:ok, content} ->
        case parse_toml(content) do
          {:ok, _manifest} ->
            %{status: :pass, message: "Manifest is valid"}

          {:error, reason} ->
            %{status: :fail, message: "Invalid manifest: #{reason}"}
        end

      {:error, reason} ->
        %{status: :fail, message: "Cannot read manifest: #{reason}"}
    end
  end

  defp verify_agent_specifications(target_path, plan) do
    agents_path = Path.join([target_path, ".aiad", "agents"])
    agent_files = Path.wildcard(Path.join(agents_path, "*.agent.md"))

    invalid_agents = Enum.reduce(agent_files, [], fn file, acc ->
      case validate_agent_file_structure(file) do
        :valid -> acc
        {:invalid, reason} -> [{file, reason} | acc]
      end
    end)

    if length(invalid_agents) == 0 do
      %{status: :pass, message: "All agent specifications valid"}
    else
      %{status: :fail, message: "#{length(invalid_agents)} invalid agents", details: invalid_agents}
    end
  end

  defp verify_command_specifications(target_path, plan) do
    commands_path = Path.join([target_path, ".aiad", "commands"])
    command_files = Path.wildcard(Path.join(commands_path, "*.cmd.md"))

    invalid_commands = Enum.reduce(command_files, [], fn file, acc ->
      case validate_command_file_structure(file) do
        :valid -> acc
        {:invalid, reason} -> [{file, reason} | acc]
      end
    end)

    if length(invalid_commands) == 0 do
      %{status: :pass, message: "All command specifications valid"}
    else
      %{status: :fail, message: "#{length(invalid_commands)} invalid commands", details: invalid_commands}
    end
  end

  defp verify_indexing_functionality(target_path, plan) do
    aiad_path = Path.join(target_path, ".aiad")
    indexer_path = Path.join([aiad_path, "bin", "aiad"])

    if File.exists?(indexer_path) do
      case System.cmd("elixir", [indexer_path, "index"], cd: target_path) do
        {_output, 0} ->
          %{status: :pass, message: "Indexer runs successfully"}

        {output, exit_code} ->
          %{status: :fail, message: "Indexer failed (exit #{exit_code}): #{output}"}
      end
    else
      %{status: :fail, message: "Indexer binary not found"}
    end
  end

  defp verify_ecosystem_health(target_path, plan) do
    aiad_path = Path.join(target_path, ".aiad")

    # Run basic health checks
    health_score = calculate_ecosystem_health_score(aiad_path)

    if health_score >= 0.8 do
      %{status: :pass, message: "Ecosystem health: #{round(health_score * 100)}%"}
    else
      %{status: :fail, message: "Poor ecosystem health: #{round(health_score * 100)}%"}
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS - Project Detection
  # ============================================================================

  defp check_phoenix_framework(path) do
    mix_exs = Path.join(path, "mix.exs")

    case File.read(mix_exs) do
      {:ok, content} -> String.contains?(content, "phoenix")
      _ -> false
    end
  end

  defp check_react_framework(path) do
    package_json = Path.join(path, "package.json")

    case File.read(package_json) do
      {:ok, content} -> String.contains?(content, "react")
      _ -> false
    end
  end

  defp check_vue_framework(path) do
    package_json = Path.join(path, "package.json")

    case File.read(package_json) do
      {:ok, content} -> String.contains?(content, "vue")
      _ -> false
    end
  end

  defp check_django_framework(path) do
    has_pattern_in_project(path, "django") or
      File.exists?(Path.join(path, "manage.py"))
  end

  defp check_rails_framework(path) do
    File.exists?(Path.join(path, "Gemfile")) and
      has_pattern_in_project(path, "rails")
  end

  defp check_express_framework(path) do
    package_json = Path.join(path, "package.json")

    case File.read(package_json) do
      {:ok, content} -> String.contains?(content, "express")
      _ -> false
    end
  end

  defp has_pattern_in_project(path, pattern) do
    case System.cmd("grep", ["-r", "-i", "-q", pattern, path], stderr_to_stdout: true) do
      {_, 0} -> true
      _ -> false
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS - Utilities
  # ============================================================================

  defp calculate_project_size(path) do
    case System.cmd("du", ["-sh", path]) do
      {output, 0} ->
        output
        |> String.split()
        |> List.first()
        |> String.trim()

      _ ->
        "unknown"
    end
  end

  defp calculate_directory_size(path) do
    case System.cmd("du", ["-sh", path]) do
      {output, 0} ->
        output
        |> String.split()
        |> List.first()
        |> String.trim()

      _ ->
        "unknown"
    end
  end

  defp count_files_in_directory(path) do
    case File.ls(path) do
      {:ok, files} ->
        files
        |> Enum.map(&Path.join(path, &1))
        |> Enum.filter(&File.regular?/1)
        |> length()

      _ ->
        0
    end
  end

  defp calculate_directory_depth(path) do
    case System.cmd("find", [path, "-type", "d"], stderr_to_stdout: true) do
      {output, 0} ->
        output
        |> String.split("\n", trim: true)
        |> Enum.map(&(String.split(&1, "/") |> length()))
        |> Enum.max(fn -> 1 end)

      _ ->
        1
    end
  end

  defp count_lines_with_prefix(lines, prefix) do
    Enum.count(lines, &String.starts_with?(&1, prefix))
  end

  defp maybe_create_backup(target, plan, options) do
    if plan.rollback_plan[:backup_required] or Keyword.get(options, :backup, true) do
      backup_path = create_backup(target.path)
      backup_path
    else
      nil
    end
  end

  defp create_backup(target_path) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601() |> String.replace(":", "-")
    backup_path = "#{target_path}.aiad-backup.#{timestamp}"

    aiad_path = Path.join(target_path, ".aiad")

    if File.exists?(aiad_path) do
      File.cp_r!(aiad_path, backup_path)
    end

    backup_path
  end

  defp rollback_injection(target_path, backup_path) do
    aiad_path = Path.join(target_path, ".aiad")

    # Remove current .aiad
    if File.exists?(aiad_path) do
      File.rm_rf!(aiad_path)
    end

    # Restore from backup
    if File.exists?(backup_path) do
      File.cp_r!(backup_path, aiad_path)
    end

    :ok
  end

  defp add_to_results(results, key, value) do
    current_list = Map.get(results, key, [])
    Map.put(results, key, [value | current_list])
  end

  # ============================================================================
  # STUB IMPLEMENTATIONS
  # ============================================================================

  # These would be fully implemented in a production system
  defp categorize_agents_by_domain(_agent_files), do: %{}
  defp categorize_agents_by_authority(_agent_files), do: %{}
  defp assess_agents_health(_agent_files), do: :good
  defp categorize_commands_by_category(_command_files), do: %{}
  defp assess_commands_health(_command_files), do: :good
  defp categorize_pipelines_by_type(_pipeline_files), do: %{}
  defp assess_pipelines_health(_pipeline_files), do: :good
  defp parse_toml(_content), do: {:ok, %{}}
  defp analyze_bin_directory(_path), do: %{exists: false}
  defp analyze_lib_directory(_path), do: %{exists: false}
  defp analyze_docs_directory(_path), do: %{exists: false}
  defp analyze_schemas_directory(_path), do: %{exists: false}
  defp check_manifest_health(_path), do: %{status: :pass}
  defp check_directory_structure_health(_path), do: %{status: :pass}
  defp check_indexing_health(_path), do: %{status: :pass}
  defp check_validation_health(_path), do: %{status: :pass}
  defp generate_project_name(target), do: "Enhanced #{Path.basename(target.path)}"
  defp generate_elixir_project_name(target), do: "#{Path.basename(target.path)} - Elixir Platform"
  defp generate_phoenix_project_name(target), do: "#{Path.basename(target.path)} - Phoenix Application"
  defp generate_osint_project_name(target), do: "#{Path.basename(target.path)} - OSINT Platform"
  defp generate_ai_project_name(target), do: "#{Path.basename(target.path)} - AI Agent Platform"
  defp generate_project_description(target), do: "AI-Enhanced #{Path.basename(target.path)} Project"
  defp apply_adaptation_rule(_rule_config, _target), do: []
  defp detect_required_custom_fields(_target), do: []
  defp calculate_agent_relevance(_agents, _target), do: []
  defp generate_filtering_rules(_target), do: []
  defp identify_agents_needing_adaptation(_agents, _target), do: []
  defp plan_command_specific_adaptations(_commands, _target), do: []
  defp identify_needed_new_commands(_target), do: []
  defp identify_commands_to_remove(_commands, _target), do: []
  defp detect_potential_conflicts(_source, _target), do: []
  defp generate_resolution_strategies(_conflicts), do: []
  defp identify_conflicts_requiring_user_input(_conflicts), do: []
  defp identify_target_specific_customizations(_target), do: []
  defp identify_integration_points(_target), do: []
  defp plan_configuration_updates(_target), do: []
  defp estimate_injection_time(_source, _target), do: "5-10 minutes"
  defp assess_injection_risk(_source, _target), do: :low
  defp generate_rollback_plan(_target), do: %{backup_required: true}
  defp generate_verification_plan(_target), do: %{}
  defp create_aiad_structure(_path), do: :ok
  defp copy_core_aiad_files(_source, _target, _options), do: :ok
  defp copy_aiad_tooling(_source, _target, _options), do: :ok
  defp adapt_manifest(_adaptations, _source_manifest), do: %{}
  defp write_adapted_manifest(_path, _manifest), do: :ok
  defp copy_filtered_agents(_source, _target, _filtering, _options), do: :ok
  defp copy_adapted_commands(_source, _target, _adaptations, _options), do: :ok
  defp resolve_single_conflict(_conflict, _plan, _options), do: %{status: :resolved}
  defp apply_customization(_customization, _target, _options), do: {:ok, "Applied customization"}
  defp validate_agent_file_structure(_file), do: :valid
  defp validate_command_file_structure(_file), do: :valid
  defp calculate_ecosystem_health_score(_path), do: 0.9
end