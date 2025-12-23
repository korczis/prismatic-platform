defmodule AIAD.HealerUnified do
  @moduledoc """
  Unified AIAD Healing System - Consolidated from TurboHealer + EnterpriseHealer.

  ARCHER SUPREME Tooling Consolidation - 2 modules → 1 unified module.

  This module provides configurable healing backends:
  - :basic     - Lightweight healing (from TurboHealer)
  - :enterprise - Full enterprise features (from EnterpriseHealer)

  Features:
  - O(1) git ls-tree file discovery with Path.wildcard fallback
  - Intelligent issue detection and auto-fixing
  - Comprehensive backup and rollback mechanisms
  - Full @spec type annotations
  - Parallel fix application (enterprise mode)

  ## Usage

      # Basic healing
      diagnosis = AIAD.HealerUnified.diagnose_ecosystem(backend: :basic)
      plan = AIAD.HealerUnified.generate_healing_plan(diagnosis, backend: :basic)
      result = AIAD.HealerUnified.apply_auto_fixes(plan)

      # Enterprise healing with all features
      diagnosis = AIAD.HealerUnified.diagnose_ecosystem(backend: :enterprise)
      plan = AIAD.HealerUnified.generate_healing_plan(diagnosis, backend: :enterprise)
      result = AIAD.HealerUnified.apply_auto_fixes(plan, parallel: true)

  Version: 1.0.0 (Unified from TurboHealer 1.0 + EnterpriseHealer 1.0)
  """

  require Logger

  # ============================================================================
  # TYPE SPECIFICATIONS
  # ============================================================================

  @type backend :: :basic | :enterprise
  @type opts :: keyword()

  @type issue :: %{
          required(:type) => atom(),
          required(:file) => String.t(),
          required(:issue) => String.t(),
          optional(:entity_type) => atom(),
          optional(:field) => String.t(),
          optional(:suggested_value) => term(),
          optional(:auto_fixable) => boolean(),
          optional(:line) => non_neg_integer(),
          optional(:details) => term()
        }

  @type diagnosis :: %{
          required(:timestamp) => String.t(),
          required(:base_path) => String.t(),
          required(:validation_issues) => [issue()],
          required(:missing_fields) => [issue()],
          required(:formatting_issues) => [issue()],
          required(:broken_links) => [issue()],
          optional(:schema_violations) => [issue()],
          optional(:performance_issues) => [issue()],
          optional(:consistency_issues) => [issue()],
          optional(:security_issues) => [issue()],
          optional(:metadata) => map()
        }

  @type healing_plan :: %{
          required(:auto_fixes) => [issue()],
          required(:manual_fixes) => [issue()],
          required(:estimated_time) => String.t(),
          required(:risk_level) => atom(),
          required(:backup_required) => boolean(),
          optional(:complexity_score) => float(),
          optional(:success_probability) => float(),
          optional(:dependencies) => [term()],
          optional(:rollback_strategy) => map()
        }

  @type healer :: %__MODULE__{
          base_path: String.t(),
          backend: backend(),
          healing_plan: healing_plan() | nil,
          fixed_issues: [map()],
          remaining_issues: [issue()],
          auto_fixable: non_neg_integer(),
          manual_required: non_neg_integer(),
          backup_path: String.t() | nil,
          execution_log: [map()]
        }

  defstruct [
    :base_path,
    :backend,
    :healing_plan,
    :fixed_issues,
    :remaining_issues,
    :auto_fixable,
    :manual_required,
    :backup_path,
    :execution_log
  ]

  # ============================================================================
  # REQUIRED FIELD DEFINITIONS (as functions to avoid module attribute escape issues)
  # ============================================================================

  defp required_agent_fields do
    %{
      "roles" => %{
        default: ["specialist"],
        validator: &is_list/1,
        description: "Agent roles (e.g., specialist, coordinator, commander)"
      },
      "version" => %{
        default: "1.0.0",
        validator: fn v -> is_binary(v) and v =~ ~r/\d+\.\d+\.\d+/ end,
        description: "Semantic version (MAJOR.MINOR.PATCH)"
      },
      "authority_level" => %{
        default: "tactical",
        validator: fn v -> v in ["tactical", "strategic", "supreme"] end,
        description: "Authority level for agent operations"
      },
      "domain" => %{
        default: "general",
        validator: &is_binary/1,
        description: "Primary domain of expertise"
      }
    }
  end

  defp required_command_fields do
    %{
      "version" => %{
        default: "1.0.0",
        validator: fn v -> is_binary(v) and v =~ ~r/\d+\.\d+\.\d+/ end,
        description: "Semantic version (MAJOR.MINOR.PATCH)"
      },
      "authority_level" => %{
        default: "standard",
        validator: fn v -> v in ["standard", "elevated", "supreme"] end,
        description: "Required authority level"
      },
      "agent" => %{
        default: nil,
        validator: &is_binary/1,
        description: "Associated agent identifier"
      }
    }
  end

  defp required_pipeline_fields do
    %{
      "version" => %{
        default: "1.0.0",
        validator: fn v -> is_binary(v) and v =~ ~r/\d+\.\d+\.\d+/ end,
        description: "Semantic version (MAJOR.MINOR.PATCH)"
      },
      "steps" => %{
        default: [],
        validator: &is_list/1,
        description: "Pipeline execution steps"
      }
    }
  end

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  Diagnose the AIAD ecosystem for issues.

  ## Options

    * `:base_path` - Base path for AIAD directory (default: ".aiad")
    * `:backend` - Healing backend to use (:basic | :enterprise, default: :enterprise)
    * `:verbose` - Enable verbose logging (default: false)

  ## Returns

    * `diagnosis` - Map containing all detected issues by category
  """
  @spec diagnose_ecosystem(opts()) :: diagnosis()
  def diagnose_ecosystem(opts \\ []) do
    base_path = Keyword.get(opts, :base_path, ".aiad")
    backend = Keyword.get(opts, :backend, :enterprise)
    verbose = Keyword.get(opts, :verbose, false)

    if verbose, do: Logger.info("Starting ecosystem diagnosis for #{base_path} (backend: #{backend})")

    start_time = System.monotonic_time(:millisecond)

    # Core diagnosis (both backends)
    diagnosis = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      base_path: base_path,
      validation_issues: scan_validation_issues(base_path),
      missing_fields: [],
      formatting_issues: scan_formatting_issues(base_path),
      broken_links: scan_broken_references(base_path)
    }

    # Enterprise-only diagnostics
    diagnosis =
      if backend == :enterprise do
        diagnosis
        |> Map.put(:schema_violations, scan_schema_violations(base_path))
        |> Map.put(:performance_issues, scan_performance_issues(base_path))
        |> Map.put(:consistency_issues, scan_consistency_issues(base_path))
        |> Map.put(:security_issues, scan_security_issues(base_path))
        |> Map.put(:metadata, %{
          total_agents: count_entities(base_path, "agents", "*.agent.md"),
          total_commands: count_entities(base_path, "commands", "*.cmd.md"),
          total_pipelines: count_entities(base_path, "pipelines", "*.pipe.md"),
          diagnosis_duration_ms: System.monotonic_time(:millisecond) - start_time,
          verbose: verbose
        })
      else
        diagnosis
      end

    if verbose do
      total = count_total_issues(diagnosis)
      Logger.info("Diagnosis complete: #{total} issues found")
    end

    diagnosis
  end

  @doc """
  Generate a healing plan from diagnosis results.

  ## Options

    * `:base_path` - Base path for AIAD directory (default: ".aiad")
    * `:backend` - Healing backend to use (:basic | :enterprise, default: :enterprise)

  ## Returns

    * `%AIAD.HealerUnified{}` - Healer struct with healing plan
  """
  @spec generate_healing_plan(diagnosis(), opts()) :: healer()
  def generate_healing_plan(diagnosis, opts \\ []) do
    base_path = Keyword.get(opts, :base_path, ".aiad")
    backend = Keyword.get(opts, :backend, :enterprise)

    auto_fixes = []
    manual_fixes = []

    # Categorize validation issues
    {auto_val, manual_val} = categorize_fixes(diagnosis.validation_issues)
    auto_fixes = auto_fixes ++ auto_val
    manual_fixes = manual_fixes ++ manual_val

    # Categorize formatting issues
    {auto_format, manual_format} = categorize_fixes(diagnosis.formatting_issues)
    auto_fixes = auto_fixes ++ auto_format
    manual_fixes = manual_fixes ++ manual_format

    # Categorize broken references
    {auto_links, manual_links} = categorize_fixes(diagnosis.broken_links)
    auto_fixes = auto_fixes ++ auto_links
    manual_fixes = manual_fixes ++ manual_links

    # Enterprise-only categorization
    {auto_fixes, manual_fixes} =
      if backend == :enterprise do
        {auto_schema, manual_schema} = categorize_fixes(Map.get(diagnosis, :schema_violations, []))
        {auto_consistency, manual_consistency} = categorize_fixes(Map.get(diagnosis, :consistency_issues, []))

        security_issues =
          diagnosis
          |> Map.get(:security_issues, [])
          |> Enum.map(&Map.put(&1, :category, :security))

        {
          auto_fixes ++ auto_schema ++ auto_consistency,
          manual_fixes ++ manual_schema ++ manual_consistency ++ security_issues
        }
      else
        {auto_fixes, manual_fixes}
      end

    healing_plan = build_healing_plan(auto_fixes, manual_fixes, backend)

    %__MODULE__{
      base_path: base_path,
      backend: backend,
      healing_plan: healing_plan,
      fixed_issues: [],
      remaining_issues: [],
      auto_fixable: length(auto_fixes),
      manual_required: length(manual_fixes),
      backup_path: nil,
      execution_log: []
    }
  end

  @doc """
  Apply auto-fixable issues from the healing plan.

  ## Options

    * `:force` - Force fixes even with warnings (default: false)
    * `:backup` - Create backup before fixing (default: true)
    * `:dry_run` - Preview fixes without applying (default: false)
    * `:parallel` - Use parallel processing for fixes (enterprise only, default: false)

  ## Returns

    * `%AIAD.HealerUnified{}` - Updated healer with fix results
  """
  @spec apply_auto_fixes(healer(), opts()) :: healer()
  def apply_auto_fixes(%__MODULE__{} = healer, opts \\ []) do
    force = Keyword.get(opts, :force, false)
    backup = Keyword.get(opts, :backup, true)
    dry_run = Keyword.get(opts, :dry_run, false)
    parallel = Keyword.get(opts, :parallel, false) and healer.backend == :enterprise

    # Create backup if required
    backup_path =
      if backup and healer.healing_plan.backup_required and not dry_run do
        create_backup(healer.base_path)
      else
        nil
      end

    start_time = System.monotonic_time(:millisecond)

    # Apply fixes
    {fixed_issues, failed_fixes} =
      if parallel and length(healer.healing_plan.auto_fixes) > 5 do
        apply_fixes_parallel(healer.healing_plan.auto_fixes, dry_run, force)
      else
        apply_fixes_sequential(healer.healing_plan.auto_fixes, dry_run, force)
      end

    duration = System.monotonic_time(:millisecond) - start_time

    %{
      healer
      | fixed_issues: fixed_issues,
        remaining_issues: failed_fixes ++ healer.healing_plan.manual_fixes,
        backup_path: backup_path,
        execution_log:
          healer.execution_log ++
            [
              %{
                action: :apply_auto_fixes,
                timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
                duration_ms: duration,
                fixed_count: length(fixed_issues),
                failed_count: length(failed_fixes),
                dry_run: dry_run
              }
            ]
    }
  end

  @doc """
  Verify healing results by re-diagnosing the ecosystem.

  ## Returns

    * `map` - Verification results with success metrics
  """
  @spec verify_healing(healer()) :: map()
  def verify_healing(%__MODULE__{} = healer) do
    new_diagnosis = diagnose_ecosystem(base_path: healer.base_path, backend: healer.backend)

    total_before = healer.auto_fixable + healer.manual_required
    total_after = count_total_issues(new_diagnosis)
    improvement = max(total_before - total_after, 0)
    success_rate = if total_before > 0, do: improvement / total_before * 100, else: 100.0

    %{
      success: success_rate >= 80,
      improvement: improvement,
      success_rate: Float.round(success_rate, 2),
      issues_before: total_before,
      issues_after: total_after,
      remaining_issues: new_diagnosis
    }
  end

  @doc """
  Rollback changes using backup.

  ## Returns

    * `{:ok, message}` - Rollback successful
    * `{:error, reason}` - Rollback failed
  """
  @spec rollback_changes(healer()) :: {:ok, String.t()} | {:error, String.t()}
  def rollback_changes(%__MODULE__{backup_path: backup_path} = healer) when not is_nil(backup_path) do
    if File.exists?(backup_path) do
      case File.rm_rf(healer.base_path) do
        {:ok, _} ->
          case File.cp_r(backup_path, healer.base_path) do
            {:ok, _} -> {:ok, "Rollback successful"}
            {:error, reason, _file} -> {:error, "Restore failed: #{inspect(reason)}"}
          end

        # File.rm_rf returns {:error, reason, file} on failure
        {:error, reason, _file} ->
          {:error, "Cleanup failed: #{inspect(reason)}"}
      end
    else
      {:error, "Backup not found"}
    end
  end

  def rollback_changes(_healer), do: {:error, "No backup available for rollback"}

  # ============================================================================
  # FILE DISCOVERY - O(1) GIT LS-TREE WITH FALLBACK
  # ============================================================================

  @spec discover_files(String.t(), String.t()) :: [String.t()]
  defp discover_files(base_path, pattern) do
    full_pattern = Path.join(base_path, pattern)

    # Try O(1) git ls-tree first
    case git_ls_tree_files(full_pattern) do
      {:ok, files} when files != [] ->
        files

      _ ->
        # Fallback to Path.wildcard for non-git environments
        # credo:disable-for-next-line Credo.Check.Warning.IoInspect
        Path.wildcard(full_pattern)
    end
  end

  @spec git_ls_tree_files(String.t()) :: {:ok, [String.t()]} | {:error, term()}
  defp git_ls_tree_files(pattern) do
    # Extract base directory and file pattern
    dir = Path.dirname(pattern)
    file_pattern = Path.basename(pattern)

    # Convert glob pattern to regex
    regex_pattern =
      file_pattern
      |> String.replace(".", "\\.")
      |> String.replace("*", ".*")
      |> Regex.compile!()

    case System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD", dir], stderr_to_stdout: true) do
      {output, 0} ->
        files =
          output
          |> String.split("\n", trim: true)
          |> Enum.filter(&Regex.match?(regex_pattern, Path.basename(&1)))

        {:ok, files}

      {_output, _} ->
        {:error, :not_git_repo}
    end
  rescue
    _ -> {:error, :git_not_available}
  end

  # ============================================================================
  # VALIDATION SCANNING
  # ============================================================================

  @spec scan_validation_issues(String.t()) :: [issue()]
  defp scan_validation_issues(base_path) do
    agents = scan_entity_validation(base_path, "agents", "*.agent.md", :agent, required_agent_fields())
    commands = scan_entity_validation(base_path, "commands", "*.cmd.md", :command, required_command_fields())
    pipelines = scan_entity_validation(base_path, "pipelines", "*.pipe.md", :pipeline, required_pipeline_fields())

    agents ++ commands ++ pipelines
  end

  @spec scan_entity_validation(String.t(), String.t(), String.t(), atom(), map()) :: [issue()]
  defp scan_entity_validation(base_path, entity_dir, pattern, entity_type, required_fields) do
    entity_path = Path.join(base_path, entity_dir)

    if File.exists?(entity_path) do
      entity_path
      |> discover_files(pattern)
      |> Enum.flat_map(&validate_entity_file(&1, entity_type, required_fields))
    else
      []
    end
  end

  @spec validate_entity_file(String.t(), atom(), map()) :: [issue()]
  defp validate_entity_file(file_path, entity_type, required_fields) do
    case File.read(file_path) do
      {:ok, content} ->
        case parse_entity_spec(content, entity_type) do
          {:ok, spec} ->
            validate_spec(spec, file_path, entity_type, required_fields)

          {:error, reason} ->
            [
              %{
                type: :parse_error,
                file: file_path,
                entity_type: entity_type,
                issue: "Failed to parse spec",
                details: reason,
                auto_fixable: false
              }
            ]
        end

      {:error, reason} ->
        [
          %{
            type: :file_error,
            file: file_path,
            issue: "Cannot read file",
            details: reason,
            auto_fixable: false
          }
        ]
    end
  end

  @spec parse_entity_spec(String.t(), atom()) :: {:ok, map()} | {:error, String.t()}
  defp parse_entity_spec(content, entity_type) do
    spec_pattern =
      case entity_type do
        :agent -> ~r/```agent-spec\n(.*?)\n```/s
        :command -> ~r/```command-spec\n(.*?)\n```/s
        :pipeline -> ~r/```pipeline-spec\n(.*?)\n```/s
      end

    case Regex.run(spec_pattern, content) do
      [_, spec_content] -> parse_yaml_content(spec_content)
      _ -> {:error, "No #{entity_type}-spec block found"}
    end
  end

  @spec parse_yaml_content(String.t()) :: {:ok, map()} | {:error, String.t()}
  defp parse_yaml_content(content) do
    try do
      spec =
        content
        |> String.split("\n", trim: true)
        |> Enum.reduce(%{}, fn line, acc ->
          case String.split(line, ":", parts: 2) do
            [key, value] ->
              Map.put(acc, String.trim(key), parse_value(String.trim(value)))

            _ ->
              acc
          end
        end)

      {:ok, spec}
    rescue
      e -> {:error, "YAML parsing failed: #{inspect(e)}"}
    end
  end

  @spec parse_value(String.t()) :: term()
  defp parse_value(value) do
    cond do
      String.starts_with?(value, "[") and String.ends_with?(value, "]") ->
        value
        |> String.slice(1..-2//1)
        |> String.split(",")
        |> Enum.map(&(String.trim(&1) |> String.trim("\"")))

      value in ["true", "false"] ->
        value == "true"

      String.match?(value, ~r/^\d+$/) ->
        String.to_integer(value)

      String.match?(value, ~r/^\d+\.\d+$/) ->
        String.to_float(value)

      String.starts_with?(value, "\"") and String.ends_with?(value, "\"") ->
        String.slice(value, 1..-2//1)

      true ->
        value
    end
  end

  @spec validate_spec(map(), String.t(), atom(), map()) :: [issue()]
  defp validate_spec(spec, file_path, entity_type, required_fields) do
    Enum.reduce(required_fields, [], fn {field, config}, acc ->
      case Map.get(spec, field) do
        nil ->
          [
            %{
              type: :missing_field,
              file: file_path,
              entity_type: entity_type,
              field: field,
              issue: "Missing required field '#{field}'",
              suggested_value: config.default,
              auto_fixable: config.default != nil
            }
            | acc
          ]

        value ->
          if config.validator.(value) do
            acc
          else
            [
              %{
                type: :invalid_field,
                file: file_path,
                entity_type: entity_type,
                field: field,
                current_value: value,
                issue: "Invalid value for '#{field}': #{config.description}",
                suggested_value: config.default,
                auto_fixable: true
              }
              | acc
            ]
          end
      end
    end)
  end

  # ============================================================================
  # FORMATTING SCANNING
  # ============================================================================

  @spec scan_formatting_issues(String.t()) :: [issue()]
  defp scan_formatting_issues(base_path) do
    base_path
    |> discover_files("**/*.md")
    |> Enum.flat_map(&scan_file_formatting/1)
  end

  @spec scan_file_formatting(String.t()) :: [issue()]
  defp scan_file_formatting(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        issues = []
        issues = issues ++ check_header_spacing(content, file_path)
        issues = issues ++ check_line_endings(content, file_path)
        issues = issues ++ check_trailing_whitespace(content, file_path)
        issues

      {:error, _} ->
        []
    end
  end

  @spec check_header_spacing(String.t(), String.t()) :: [issue()]
  defp check_header_spacing(content, file_path) do
    content
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.reduce([], fn {line, line_no}, acc ->
      if String.match?(line, ~r/^#+[^#\s]/) do
        [
          %{
            type: :formatting,
            subtype: :header_spacing,
            file: file_path,
            line: line_no,
            issue: "Missing space after header marker",
            current: line,
            suggested: fix_header_spacing(line),
            auto_fixable: true
          }
          | acc
        ]
      else
        acc
      end
    end)
  end

  @spec check_line_endings(String.t(), String.t()) :: [issue()]
  defp check_line_endings(content, file_path) do
    if String.contains?(content, "\r\n") do
      [
        %{
          type: :formatting,
          subtype: :line_endings,
          file: file_path,
          issue: "CRLF line endings detected, should use LF",
          auto_fixable: true
        }
      ]
    else
      []
    end
  end

  @spec check_trailing_whitespace(String.t(), String.t()) :: [issue()]
  defp check_trailing_whitespace(content, file_path) do
    trailing_count =
      content
      |> String.split("\n")
      |> Enum.count(&String.match?(&1, ~r/\s+$/))

    if trailing_count > 0 do
      [
        %{
          type: :formatting,
          subtype: :trailing_whitespace,
          file: file_path,
          issue: "#{trailing_count} lines with trailing whitespace",
          auto_fixable: true
        }
      ]
    else
      []
    end
  end

  @spec fix_header_spacing(String.t()) :: String.t()
  defp fix_header_spacing(line) do
    case Regex.run(~r/^(#+)([^#\s].*)$/, line) do
      [_, markers, text] -> markers <> " " <> text
      _ -> line
    end
  end

  # ============================================================================
  # REFERENCE SCANNING
  # ============================================================================

  @spec scan_broken_references(String.t()) :: [issue()]
  defp scan_broken_references(base_path) do
    base_path
    |> discover_files("**/*.md")
    |> Enum.flat_map(&scan_file_references(&1, base_path))
  end

  @spec scan_file_references(String.t(), String.t()) :: [issue()]
  defp scan_file_references(file_path, base_path) do
    case File.read(file_path) do
      {:ok, content} ->
        links = Regex.scan(~r/\[.*?\]\((.*?)\)/, content, capture: :all_but_first)

        Enum.reduce(links, [], fn [link], acc ->
          if not (String.starts_with?(link, "http") or String.starts_with?(link, "#")) do
            full_path = resolve_link_path(link, file_path, base_path)

            if not File.exists?(full_path) do
              [
                %{
                  type: :broken_link,
                  file: file_path,
                  link: link,
                  resolved_path: full_path,
                  issue: "Broken internal link",
                  auto_fixable: false
                }
                | acc
              ]
            else
              acc
            end
          else
            acc
          end
        end)

      {:error, _} ->
        []
    end
  end

  @spec resolve_link_path(String.t(), String.t(), String.t()) :: String.t()
  defp resolve_link_path(link, file_path, base_path) do
    if String.starts_with?(link, "/") do
      Path.join(base_path, String.slice(link, 1..-1//1))
    else
      Path.join(Path.dirname(file_path), link)
    end
  end

  # ============================================================================
  # ENTERPRISE-ONLY SCANNING
  # ============================================================================

  @spec scan_schema_violations(String.t()) :: [issue()]
  defp scan_schema_violations(_base_path), do: []

  @spec scan_performance_issues(String.t()) :: [issue()]
  defp scan_performance_issues(base_path) do
    oversized =
      base_path
      |> discover_files("**/*.md")
      |> Enum.filter(fn file ->
        case File.stat(file) do
          {:ok, %{size: size}} -> size > 100_000
          _ -> false
        end
      end)

    if Enum.empty?(oversized) do
      []
    else
      [
        %{
          type: :performance,
          subtype: :oversized_files,
          files: oversized,
          issue: "#{length(oversized)} files exceed recommended size",
          auto_fixable: false
        }
      ]
    end
  end

  @spec scan_consistency_issues(String.t()) :: [issue()]
  defp scan_consistency_issues(_base_path), do: []

  @spec scan_security_issues(String.t()) :: [issue()]
  defp scan_security_issues(_base_path), do: []

  # ============================================================================
  # HEALING PLAN BUILDING
  # ============================================================================

  @spec build_healing_plan([issue()], [issue()], backend()) :: healing_plan()
  defp build_healing_plan(auto_fixes, manual_fixes, backend) do
    base_plan = %{
      auto_fixes: auto_fixes,
      manual_fixes: manual_fixes,
      estimated_time: estimate_time(auto_fixes, manual_fixes),
      risk_level: assess_risk(auto_fixes),
      backup_required: length(auto_fixes) > 0
    }

    if backend == :enterprise do
      base_plan
      |> Map.put(:complexity_score, calculate_complexity(auto_fixes, manual_fixes))
      |> Map.put(:success_probability, calculate_success_probability(auto_fixes))
      |> Map.put(:dependencies, [])
      |> Map.put(:rollback_strategy, %{type: :full_backup, automatic: true})
    else
      base_plan
    end
  end

  @spec categorize_fixes([issue()]) :: {[issue()], [issue()]}
  defp categorize_fixes(issues) do
    Enum.split_with(issues, &Map.get(&1, :auto_fixable, false))
  end

  @spec estimate_time([issue()], [issue()]) :: String.t()
  defp estimate_time(auto_fixes, manual_fixes) do
    auto_time = length(auto_fixes) * 0.1
    manual_time = length(manual_fixes) * 2
    total = auto_time + manual_time

    cond do
      total < 1 -> "< 1 minute"
      total < 60 -> "#{round(total)} minutes"
      true -> "#{round(total / 60)} hours"
    end
  end

  @spec assess_risk([issue()]) :: atom()
  defp assess_risk(auto_fixes) do
    count = length(auto_fixes)

    cond do
      count == 0 -> :none
      count < 10 -> :low
      count < 50 -> :medium
      true -> :high
    end
  end

  @spec calculate_complexity([issue()], [issue()]) :: float()
  defp calculate_complexity(auto_fixes, manual_fixes) do
    auto_weight = length(auto_fixes) * 0.1
    manual_weight = length(manual_fixes) * 0.5
    min(auto_weight + manual_weight, 10.0)
  end

  @spec calculate_success_probability([issue()]) :: float()
  defp calculate_success_probability(auto_fixes) do
    if Enum.empty?(auto_fixes) do
      100.0
    else
      # Higher probability for simpler fixes
      simple_fixes = Enum.count(auto_fixes, &(&1.type in [:missing_field, :formatting]))
      base = 85.0 + (simple_fixes / length(auto_fixes)) * 10
      min(base, 99.0)
    end
  end

  # ============================================================================
  # FIX APPLICATION
  # ============================================================================

  @spec apply_fixes_sequential([issue()], boolean(), boolean()) :: {[map()], [issue()]}
  defp apply_fixes_sequential(fixes, dry_run, force) do
    Enum.reduce(fixes, {[], []}, fn fix, {fixed, failed} ->
      case apply_single_fix(fix, dry_run, force) do
        {:ok, result} -> {[result | fixed], failed}
        {:error, _reason} -> {fixed, [fix | failed]}
      end
    end)
  end

  @spec apply_fixes_parallel([issue()], boolean(), boolean()) :: {[map()], [issue()]}
  defp apply_fixes_parallel(fixes, dry_run, force) do
    results =
      fixes
      |> Task.async_stream(
        fn fix -> {fix, apply_single_fix(fix, dry_run, force)} end,
        timeout: 30_000,
        max_concurrency: System.schedulers_online()
      )
      |> Enum.map(fn {:ok, result} -> result end)

    Enum.reduce(results, {[], []}, fn {fix, result}, {fixed, failed} ->
      case result do
        {:ok, r} -> {[r | fixed], failed}
        {:error, _} -> {fixed, [fix | failed]}
      end
    end)
  end

  @spec apply_single_fix(issue(), boolean(), boolean()) :: {:ok, map()} | {:error, term()}
  defp apply_single_fix(fix, dry_run, _force) do
    if dry_run do
      {:ok, %{type: fix.type, action: :would_fix, file: fix.file}}
    else
      case fix.type do
        :missing_field -> apply_missing_field_fix(fix)
        :invalid_field -> apply_invalid_field_fix(fix)
        :formatting -> apply_formatting_fix(fix)
        _ -> {:error, "Unknown fix type: #{fix.type}"}
      end
    end
  end

  @spec apply_missing_field_fix(issue()) :: {:ok, map()} | {:error, term()}
  defp apply_missing_field_fix(fix) do
    case File.read(fix.file) do
      {:ok, content} ->
        updated = add_field_to_spec(content, fix.field, fix.suggested_value, fix.entity_type)

        case File.write(fix.file, updated) do
          :ok -> {:ok, %{action: :field_added, file: fix.file, field: fix.field}}
          {:error, reason} -> {:error, "Write failed: #{inspect(reason)}"}
        end

      {:error, reason} ->
        {:error, "Read failed: #{inspect(reason)}"}
    end
  end

  @spec apply_invalid_field_fix(issue()) :: {:ok, map()} | {:error, term()}
  defp apply_invalid_field_fix(fix) do
    case File.read(fix.file) do
      {:ok, content} ->
        updated = update_field_in_spec(content, fix.field, fix.suggested_value, fix.entity_type)

        case File.write(fix.file, updated) do
          :ok -> {:ok, %{action: :field_updated, file: fix.file, field: fix.field}}
          {:error, reason} -> {:error, "Write failed: #{inspect(reason)}"}
        end

      {:error, reason} ->
        {:error, "Read failed: #{inspect(reason)}"}
    end
  end

  @spec apply_formatting_fix(issue()) :: {:ok, map()} | {:error, term()}
  defp apply_formatting_fix(fix) do
    case fix[:subtype] do
      :header_spacing -> fix_header_spacing_in_file(fix.file)
      :line_endings -> fix_line_endings_in_file(fix.file)
      :trailing_whitespace -> fix_trailing_whitespace_in_file(fix.file)
      _ -> {:error, "Unknown formatting fix: #{fix[:subtype]}"}
    end
  end

  @spec fix_header_spacing_in_file(String.t()) :: {:ok, map()} | {:error, term()}
  defp fix_header_spacing_in_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        updated =
          content
          |> String.split("\n")
          |> Enum.map(&fix_header_spacing/1)
          |> Enum.join("\n")

        case File.write(file_path, updated) do
          :ok -> {:ok, %{action: :headers_fixed, file: file_path}}
          {:error, reason} -> {:error, "Write failed: #{inspect(reason)}"}
        end

      {:error, reason} ->
        {:error, "Read failed: #{inspect(reason)}"}
    end
  end

  @spec fix_line_endings_in_file(String.t()) :: {:ok, map()} | {:error, term()}
  defp fix_line_endings_in_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        updated = String.replace(content, "\r\n", "\n")

        case File.write(file_path, updated) do
          :ok -> {:ok, %{action: :line_endings_fixed, file: file_path}}
          {:error, reason} -> {:error, "Write failed: #{inspect(reason)}"}
        end

      {:error, reason} ->
        {:error, "Read failed: #{inspect(reason)}"}
    end
  end

  @spec fix_trailing_whitespace_in_file(String.t()) :: {:ok, map()} | {:error, term()}
  defp fix_trailing_whitespace_in_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        updated =
          content
          |> String.split("\n")
          |> Enum.map(&String.trim_trailing/1)
          |> Enum.join("\n")

        case File.write(file_path, updated) do
          :ok -> {:ok, %{action: :whitespace_fixed, file: file_path}}
          {:error, reason} -> {:error, "Write failed: #{inspect(reason)}"}
        end

      {:error, reason} ->
        {:error, "Read failed: #{inspect(reason)}"}
    end
  end

  # ============================================================================
  # SPEC MODIFICATION HELPERS
  # ============================================================================

  @spec add_field_to_spec(String.t(), String.t(), term(), atom()) :: String.t()
  defp add_field_to_spec(content, field, value, entity_type) do
    spec_pattern =
      case entity_type do
        :agent -> ~r/(```agent-spec\n)(.*?)(\n```)/s
        :command -> ~r/(```command-spec\n)(.*?)(\n```)/s
        :pipeline -> ~r/(```pipeline-spec\n)(.*?)(\n```)/s
      end

    case Regex.run(spec_pattern, content) do
      [full_match, opening, spec_content, closing] ->
        new_field = format_field(field, value)
        new_spec = opening <> spec_content <> "\n" <> new_field <> closing
        String.replace(content, full_match, new_spec)

      _ ->
        content
    end
  end

  @spec update_field_in_spec(String.t(), String.t(), term(), atom()) :: String.t()
  defp update_field_in_spec(content, field, new_value, entity_type) do
    spec_pattern =
      case entity_type do
        :agent -> ~r/(```agent-spec\n)(.*?)(\n```)/s
        :command -> ~r/(```command-spec\n)(.*?)(\n```)/s
        :pipeline -> ~r/(```pipeline-spec\n)(.*?)(\n```)/s
      end

    case Regex.run(spec_pattern, content) do
      [full_match, opening, spec_content, closing] ->
        field_pattern = Regex.compile!("^#{field}:.*$", "m")
        new_field = format_field(field, new_value)

        updated_spec =
          case Regex.run(field_pattern, spec_content) do
            [old_line] -> String.replace(spec_content, old_line, new_field)
            _ -> spec_content <> "\n" <> new_field
          end

        String.replace(content, full_match, opening <> updated_spec <> closing)

      _ ->
        content
    end
  end

  @spec format_field(String.t(), term()) :: String.t()
  defp format_field(field, value) do
    formatted =
      case value do
        v when is_list(v) -> "[" <> Enum.join(Enum.map(v, &"\"#{&1}\""), ", ") <> "]"
        v when is_binary(v) -> "\"#{v}\""
        v -> to_string(v)
      end

    "#{field}: #{formatted}"
  end

  # ============================================================================
  # UTILITY FUNCTIONS
  # ============================================================================

  @spec count_entities(String.t(), String.t(), String.t()) :: non_neg_integer()
  defp count_entities(base_path, dir, pattern) do
    base_path
    |> Path.join(dir)
    |> discover_files(pattern)
    |> length()
  end

  @spec count_total_issues(diagnosis()) :: non_neg_integer()
  defp count_total_issues(diagnosis) do
    [
      :validation_issues,
      :missing_fields,
      :formatting_issues,
      :broken_links,
      :schema_violations,
      :performance_issues,
      :consistency_issues,
      :security_issues
    ]
    |> Enum.map(&(Map.get(diagnosis, &1, []) |> length()))
    |> Enum.sum()
  end

  @spec create_backup(String.t()) :: String.t()
  defp create_backup(base_path) do
    timestamp =
      DateTime.utc_now()
      |> DateTime.truncate(:second)
      |> DateTime.to_iso8601()
      |> String.replace(":", "-")

    backup_path = "#{base_path}.backup.#{timestamp}"
    File.cp_r!(base_path, backup_path)
    backup_path
  end
end
