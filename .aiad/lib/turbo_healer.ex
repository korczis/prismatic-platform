defmodule AIAD.TurboHealer do
  @moduledoc """
  Advanced auto-healing module for AIAD validation issues.

  This module provides intelligent healing capabilities for common AIAD issues:
  - Missing required fields in agent specifications
  - Formatting inconsistencies
  - Broken cross-references
  - Version mismatches
  - Schema validation failures

  The "steroids" approach means it doesn't just identify issues - it fixes them
  automatically with intelligent defaults and context-aware recommendations.
  """

  defstruct [
    :base_path,
    :healing_plan,
    :fixed_issues,
    :remaining_issues,
    :auto_fixable,
    :manual_required
  ]

  @required_agent_fields %{
    "roles" => %{
      default: ["specialist"],
      validator: &is_list/1,
      description: "Agent roles (e.g., specialist, coordinator, commander)"
    },
    "version" => %{
      default: "1.0.0",
      validator: fn v -> is_binary(v) and v =~ ~r/\d+\.\d+\.\d+/ end,
      description: "Semantic version"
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

  @required_command_fields %{
    "version" => %{
      default: "1.0.0",
      validator: fn v -> is_binary(v) and v =~ ~r/\d+\.\d+\.\d+/ end,
      description: "Semantic version"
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

  @required_pipeline_fields %{
    "version" => %{
      default: "1.0.0",
      validator: fn v -> is_binary(v) and v =~ ~r/\d+\.\d+\.\d+/ end,
      description: "Semantic version"
    },
    "steps" => %{
      default: [],
      validator: &is_list/1,
      description: "Pipeline execution steps"
    }
  }

  def diagnose_ecosystem(base_path \\ ".aiad") do
    %{
      validation_issues: scan_validation_issues(base_path),
      missing_fields: scan_missing_fields(base_path),
      formatting_issues: scan_formatting_issues(base_path),
      broken_links: scan_broken_references(base_path),
      schema_violations: scan_schema_violations(base_path),
      performance_issues: scan_performance_issues(base_path)
    }
  end

  def generate_healing_plan(diagnosis, options \\ []) do
    auto_fixes = []
    manual_fixes = []

    # Process each category of issues
    {auto_val, manual_val} = categorize_validation_fixes(diagnosis.validation_issues)
    auto_fixes = auto_fixes ++ auto_val
    manual_fixes = manual_fixes ++ manual_val

    {auto_field, manual_field} = categorize_missing_field_fixes(diagnosis.missing_fields)
    auto_fixes = auto_fixes ++ auto_field
    manual_fixes = manual_fixes ++ manual_field

    {auto_format, manual_format} = categorize_formatting_fixes(diagnosis.formatting_issues)
    auto_fixes = auto_fixes ++ auto_format
    manual_fixes = manual_fixes ++ manual_format

    {auto_links, manual_links} = categorize_link_fixes(diagnosis.broken_links)
    auto_fixes = auto_fixes ++ auto_links
    manual_fixes = manual_fixes ++ manual_links

    %__MODULE__{
      base_path: Keyword.get(options, :base_path, ".aiad"),
      healing_plan: %{
        auto_fixes: auto_fixes,
        manual_fixes: manual_fixes,
        estimated_time: estimate_healing_time(auto_fixes, manual_fixes),
        risk_level: assess_healing_risk(auto_fixes),
        backup_required: requires_backup?(auto_fixes)
      },
      auto_fixable: length(auto_fixes),
      manual_required: length(manual_fixes)
    }
  end

  def apply_auto_fixes(%__MODULE__{} = healer, options \\ []) do
    force = Keyword.get(options, :force, false)
    backup = Keyword.get(options, :backup, true)
    dry_run = Keyword.get(options, :dry_run, false)

    if backup and not dry_run do
      create_backup(healer.base_path)
    end

    fixed_issues = []
    failed_fixes = []

    for fix <- healer.healing_plan.auto_fixes do
      case apply_single_fix(fix, dry_run, force) do
        {:ok, result} ->
          fixed_issues = [result | fixed_issues]

        {:error, reason} ->
          failed_fixes = [%{fix: fix, reason: reason} | failed_fixes]
      end
    end

    %{
      healer
      | fixed_issues: Enum.reverse(fixed_issues),
        remaining_issues: failed_fixes ++ healer.healing_plan.manual_fixes
    }
  end

  def verify_healing(%__MODULE__{} = healer) do
    # Re-run diagnosis to see what's left
    new_diagnosis = diagnose_ecosystem(healer.base_path)

    total_before = count_total_issues(healer.healing_plan)
    total_after = count_total_issues_from_diagnosis(new_diagnosis)

    improvement = total_before - total_after
    success_rate = if total_before > 0, do: improvement / total_before * 100, else: 100

    %{
      success: success_rate > 0,
      improvement: improvement,
      success_rate: success_rate,
      issues_before: total_before,
      issues_after: total_after,
      remaining_issues: new_diagnosis
    }
  end

  # ============================================================================
  # VALIDATION SCANNING
  # ============================================================================

  defp scan_validation_issues(base_path) do
    agents_path = Path.join(base_path, "agents")
    commands_path = Path.join(base_path, "commands")
    pipelines_path = Path.join(base_path, "pipelines")

    agent_issues = scan_agent_validation_issues(agents_path)
    command_issues = scan_command_validation_issues(commands_path)
    pipeline_issues = scan_pipeline_validation_issues(pipelines_path)

    agent_issues ++ command_issues ++ pipeline_issues
  end

  defp scan_agent_validation_issues(agents_path) do
    if File.exists?(agents_path) do
      agents_path
      |> Path.join("*.agent.md")
      |> Path.wildcard()
      |> Enum.flat_map(&validate_agent_file/1)
    else
      []
    end
  end

  defp scan_command_validation_issues(commands_path) do
    if File.exists?(commands_path) do
      commands_path
      |> Path.join("*.cmd.md")
      |> Path.wildcard()
      |> Enum.flat_map(&validate_command_file/1)
    else
      []
    end
  end

  defp scan_pipeline_validation_issues(pipelines_path) do
    if File.exists?(pipelines_path) do
      pipelines_path
      |> Path.join("*.pipe.md")
      |> Path.wildcard()
      |> Enum.flat_map(&validate_pipeline_file/1)
    else
      []
    end
  end

  defp validate_agent_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        case parse_agent_spec(content) do
          {:ok, spec} ->
            validate_agent_spec(spec, file_path)

          {:error, reason} ->
            [
              %{
                type: :parse_error,
                file: file_path,
                issue: "Failed to parse agent spec",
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

  defp validate_command_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        case parse_command_spec(content) do
          {:ok, spec} ->
            validate_command_spec(spec, file_path)

          {:error, reason} ->
            [
              %{
                type: :parse_error,
                file: file_path,
                issue: "Failed to parse command spec",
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

  defp validate_pipeline_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        case parse_pipeline_spec(content) do
          {:ok, spec} ->
            validate_pipeline_spec(spec, file_path)

          {:error, reason} ->
            [
              %{
                type: :parse_error,
                file: file_path,
                issue: "Failed to parse pipeline spec",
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

  # ============================================================================
  # SPEC VALIDATION
  # ============================================================================

  defp validate_agent_spec(spec, file_path) do
    issues = []

    # Check required fields
    issues = check_required_fields(spec, @required_agent_fields, file_path, :agent, issues)

    # Check logical consistency
    issues = validate_agent_logic(spec, file_path, issues)

    issues
  end

  defp validate_command_spec(spec, file_path) do
    issues = []

    # Check required fields
    issues = check_required_fields(spec, @required_command_fields, file_path, :command, issues)

    # Check command-specific logic
    issues = validate_command_logic(spec, file_path, issues)

    issues
  end

  defp validate_pipeline_spec(spec, file_path) do
    issues = []

    # Check required fields
    issues = check_required_fields(spec, @required_pipeline_fields, file_path, :pipeline, issues)

    # Check pipeline-specific logic
    issues = validate_pipeline_logic(spec, file_path, issues)

    issues
  end

  defp check_required_fields(spec, required_fields, file_path, type, issues) do
    Enum.reduce(required_fields, issues, fn {field, config}, acc ->
      case Map.get(spec, field) do
        nil ->
          [
            %{
              type: :missing_field,
              file: file_path,
              entity_type: type,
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
                entity_type: type,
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
  # MISSING FIELD SCANNING
  # ============================================================================

  defp scan_missing_fields(base_path) do
    # This is handled as part of validation scanning
    []
  end

  # ============================================================================
  # FORMATTING SCANNING
  # ============================================================================

  defp scan_formatting_issues(base_path) do
    markdown_files = find_markdown_files(base_path)

    Enum.flat_map(markdown_files, fn file ->
      scan_file_formatting(file)
    end)
  end

  defp scan_file_formatting(file_path) do
    issues = []

    case File.read(file_path) do
      {:ok, content} ->
        # Check for common formatting issues
        issues = check_markdown_headers(content, file_path, issues)
        issues = check_code_blocks(content, file_path, issues)
        issues = check_line_endings(content, file_path, issues)
        issues = check_trailing_whitespace(content, file_path, issues)
        issues

      {:error, _} ->
        issues
    end
  end

  defp check_markdown_headers(content, file_path, issues) do
    lines = String.split(content, "\n")

    lines
    |> Enum.with_index(1)
    |> Enum.reduce(issues, fn {line, line_no}, acc ->
      cond do
        # Check for headers without space after #
        String.match?(line, ~r/^#+[^#\s]/) ->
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

        true ->
          acc
      end
    end)
  end

  defp check_code_blocks(content, file_path, issues) do
    # Look for malformed code blocks
    if String.contains?(content, "```") do
      code_blocks = Regex.scan(~r/```[\s\S]*?```/, content)

      if length(code_blocks) * 2 != length(Regex.scan(~r/```/, content)) do
        [
          %{
            type: :formatting,
            subtype: :code_block,
            file: file_path,
            issue: "Mismatched code block markers",
            auto_fixable: false
          }
          | issues
        ]
      else
        issues
      end
    else
      issues
    end
  end

  defp check_line_endings(content, file_path, issues) do
    if String.contains?(content, "\r\n") do
      [
        %{
          type: :formatting,
          subtype: :line_endings,
          file: file_path,
          issue: "CRLF line endings detected, should use LF",
          auto_fixable: true
        }
        | issues
      ]
    else
      issues
    end
  end

  defp check_trailing_whitespace(content, file_path, issues) do
    lines = String.split(content, "\n")

    trailing_lines =
      lines
      |> Enum.with_index(1)
      |> Enum.filter(fn {line, _} -> String.match?(line, ~r/\s+$/) end)

    if length(trailing_lines) > 0 do
      [
        %{
          type: :formatting,
          subtype: :trailing_whitespace,
          file: file_path,
          issue: "#{length(trailing_lines)} lines with trailing whitespace",
          lines: Enum.map(trailing_lines, fn {_, line_no} -> line_no end),
          auto_fixable: true
        }
        | issues
      ]
    else
      issues
    end
  end

  # ============================================================================
  # BROKEN REFERENCE SCANNING
  # ============================================================================

  defp scan_broken_references(base_path) do
    markdown_files = find_markdown_files(base_path)

    Enum.flat_map(markdown_files, fn file ->
      scan_file_references(file, base_path)
    end)
  end

  defp scan_file_references(file_path, base_path) do
    case File.read(file_path) do
      {:ok, content} ->
        # Look for internal links and references
        links = Regex.scan(~r/\[.*?\]\((.*?)\)/, content, capture: :all_but_first)
        references = Regex.scan(~r/\{\{(.+?)\}\}/, content, capture: :all_but_first)

        broken_links = check_links(links, file_path, base_path)
        broken_refs = check_references(references, file_path, base_path)

        broken_links ++ broken_refs

      {:error, _} ->
        []
    end
  end

  defp check_links(links, file_path, base_path) do
    Enum.reduce(links, [], fn [link], acc ->
      # Only check relative links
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
  end

  defp check_references(references, file_path, base_path) do
    Enum.reduce(references, [], fn [ref], acc ->
      # Check if reference exists in registry or elsewhere
      if not reference_exists?(ref, base_path) do
        [
          %{
            type: :broken_reference,
            file: file_path,
            reference: ref,
            issue: "Broken cross-reference",
            auto_fixable: false
          }
          | acc
        ]
      else
        acc
      end
    end)
  end

  # ============================================================================
  # SCHEMA VIOLATION SCANNING
  # ============================================================================

  defp scan_schema_violations(base_path) do
    # Would integrate with JSON Schema validation here
    # For now, return empty list
    []
  end

  # ============================================================================
  # PERFORMANCE ISSUE SCANNING
  # ============================================================================

  defp scan_performance_issues(base_path) do
    issues = []

    # Check for oversized files
    oversized_files = find_oversized_files(base_path)

    issues =
      if length(oversized_files) > 0 do
        [
          %{
            type: :performance,
            subtype: :oversized_files,
            files: oversized_files,
            issue: "#{length(oversized_files)} files exceed recommended size",
            auto_fixable: false
          }
          | issues
        ]
      else
        issues
      end

    # Check for too many entities
    entity_count = count_total_entities(base_path)

    if entity_count > 1000 do
      [
        %{
          type: :performance,
          subtype: :entity_count,
          count: entity_count,
          issue: "High entity count may impact indexing performance",
          auto_fixable: false
        }
        | issues
      ]
    else
      issues
    end
  end

  # ============================================================================
  # FIX CATEGORIZATION
  # ============================================================================

  defp categorize_validation_fixes(issues) do
    Enum.split_with(issues, fn issue -> issue.auto_fixable end)
  end

  defp categorize_missing_field_fixes(issues) do
    Enum.split_with(issues, fn issue -> issue.auto_fixable end)
  end

  defp categorize_formatting_fixes(issues) do
    Enum.split_with(issues, fn issue -> issue.auto_fixable end)
  end

  defp categorize_link_fixes(issues) do
    Enum.split_with(issues, fn issue -> issue.auto_fixable end)
  end

  # ============================================================================
  # FIX APPLICATION
  # ============================================================================

  defp apply_single_fix(fix, dry_run, force) do
    case fix.type do
      :missing_field ->
        apply_missing_field_fix(fix, dry_run, force)

      :invalid_field ->
        apply_invalid_field_fix(fix, dry_run, force)

      :formatting ->
        apply_formatting_fix(fix, dry_run, force)

      _ ->
        {:error, "Unknown fix type: #{fix.type}"}
    end
  end

  defp apply_missing_field_fix(fix, dry_run, _force) do
    if dry_run do
      {:ok,
       %{
         type: :missing_field,
         action: :add_field,
         file: fix.file,
         field: fix.field,
         value: fix.suggested_value
       }}
    else
      # Actually add the field to the file
      add_field_to_file(fix.file, fix.field, fix.suggested_value, fix.entity_type)
    end
  end

  defp apply_invalid_field_fix(fix, dry_run, _force) do
    if dry_run do
      {:ok,
       %{
         type: :invalid_field,
         action: :update_field,
         file: fix.file,
         field: fix.field,
         old_value: fix.current_value,
         new_value: fix.suggested_value
       }}
    else
      # Actually update the field in the file
      update_field_in_file(fix.file, fix.field, fix.suggested_value, fix.entity_type)
    end
  end

  defp apply_formatting_fix(fix, dry_run, _force) do
    case fix.subtype do
      :header_spacing ->
        apply_header_spacing_fix(fix, dry_run)

      :line_endings ->
        apply_line_endings_fix(fix, dry_run)

      :trailing_whitespace ->
        apply_trailing_whitespace_fix(fix, dry_run)

      _ ->
        {:error, "Unknown formatting fix: #{fix.subtype}"}
    end
  end

  defp apply_header_spacing_fix(fix, dry_run) do
    if dry_run do
      {:ok, %{type: :formatting, action: :fix_headers, file: fix.file}}
    else
      fix_header_spacing_in_file(fix.file)
    end
  end

  defp apply_line_endings_fix(fix, dry_run) do
    if dry_run do
      {:ok, %{type: :formatting, action: :fix_line_endings, file: fix.file}}
    else
      fix_line_endings_in_file(fix.file)
    end
  end

  defp apply_trailing_whitespace_fix(fix, dry_run) do
    if dry_run do
      {:ok, %{type: :formatting, action: :fix_whitespace, file: fix.file}}
    else
      fix_trailing_whitespace_in_file(fix.file)
    end
  end

  # ============================================================================
  # FILE MODIFICATION HELPERS
  # ============================================================================

  defp add_field_to_file(file_path, field, value, entity_type) do
    case File.read(file_path) do
      {:ok, content} ->
        updated_content = add_field_to_spec_content(content, field, value, entity_type)

        case File.write(file_path, updated_content) do
          :ok ->
            {:ok, %{action: :field_added, file: file_path, field: field, value: value}}

          {:error, reason} ->
            {:error, "Failed to write file: #{reason}"}
        end

      {:error, reason} ->
        {:error, "Failed to read file: #{reason}"}
    end
  end

  defp update_field_in_file(file_path, field, new_value, entity_type) do
    case File.read(file_path) do
      {:ok, content} ->
        updated_content = update_field_in_spec_content(content, field, new_value, entity_type)

        case File.write(file_path, updated_content) do
          :ok ->
            {:ok, %{action: :field_updated, file: file_path, field: field, new_value: new_value}}

          {:error, reason} ->
            {:error, "Failed to write file: #{reason}"}
        end

      {:error, reason} ->
        {:error, "Failed to read file: #{reason}"}
    end
  end

  defp fix_header_spacing_in_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        updated_content =
          content
          |> String.split("\n")
          |> Enum.map(&fix_header_spacing/1)
          |> Enum.join("\n")

        case File.write(file_path, updated_content) do
          :ok ->
            {:ok, %{action: :headers_fixed, file: file_path}}

          {:error, reason} ->
            {:error, "Failed to write file: #{reason}"}
        end

      {:error, reason} ->
        {:error, "Failed to read file: #{reason}"}
    end
  end

  defp fix_line_endings_in_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        updated_content = String.replace(content, "\r\n", "\n")

        case File.write(file_path, updated_content) do
          :ok ->
            {:ok, %{action: :line_endings_fixed, file: file_path}}

          {:error, reason} ->
            {:error, "Failed to write file: #{reason}"}
        end

      {:error, reason} ->
        {:error, "Failed to read file: #{reason}"}
    end
  end

  defp fix_trailing_whitespace_in_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        updated_content =
          content
          |> String.split("\n")
          |> Enum.map(&String.trim_trailing/1)
          |> Enum.join("\n")

        case File.write(file_path, updated_content) do
          :ok ->
            {:ok, %{action: :whitespace_fixed, file: file_path}}

          {:error, reason} ->
            {:error, "Failed to write file: #{reason}"}
        end

      {:error, reason} ->
        {:error, "Failed to read file: #{reason}"}
    end
  end

  # ============================================================================
  # CONTENT PARSING AND MANIPULATION
  # ============================================================================

  defp parse_agent_spec(content) do
    # Look for agent-spec block
    case Regex.run(~r/```agent-spec\n(.*?)\n```/s, content) do
      [_, spec_content] ->
        parse_yaml_like_content(spec_content)

      _ ->
        {:error, "No agent-spec block found"}
    end
  end

  defp parse_command_spec(content) do
    # Look for command-spec block
    case Regex.run(~r/```command-spec\n(.*?)\n```/s, content) do
      [_, spec_content] ->
        parse_yaml_like_content(spec_content)

      _ ->
        {:error, "No command-spec block found"}
    end
  end

  defp parse_pipeline_spec(content) do
    # Look for pipeline-spec block
    case Regex.run(~r/```pipeline-spec\n(.*?)\n```/s, content) do
      [_, spec_content] ->
        parse_yaml_like_content(spec_content)

      _ ->
        {:error, "No pipeline-spec block found"}
    end
  end

  defp parse_yaml_like_content(content) do
    # Simple YAML-like parser
    lines = String.split(content, "\n")

    spec =
      lines
      |> Enum.reduce(%{}, fn line, acc ->
        case String.split(line, ":", parts: 2) do
          [key, value] ->
            key = String.trim(key)
            value = String.trim(value)
            value = parse_value(value)
            Map.put(acc, key, value)

          _ ->
            acc
        end
      end)

    {:ok, spec}
  end

  defp parse_value(value) do
    cond do
      String.starts_with?(value, "[") and String.ends_with?(value, "]") ->
        # Parse array
        value
        |> String.slice(1..-2)
        |> String.split(",")
        |> Enum.map(&String.trim/1)
        |> Enum.map(&String.trim(&1, "\""))

      value in ["true", "false"] ->
        value == "true"

      String.match?(value, ~r/^\d+$/) ->
        String.to_integer(value)

      String.match?(value, ~r/^\d+\.\d+$/) ->
        String.to_float(value)

      String.starts_with?(value, "\"") and String.ends_with?(value, "\"") ->
        String.slice(value, 1..-2)

      true ->
        value
    end
  end

  defp add_field_to_spec_content(content, field, value, entity_type) do
    # Find the spec block and add the field
    spec_pattern =
      case entity_type do
        :agent -> ~r/(```agent-spec\n)(.*?)(\n```)/s
        :command -> ~r/(```command-spec\n)(.*?)(\n```)/s
        :pipeline -> ~r/(```pipeline-spec\n)(.*?)(\n```)/s
      end

    case Regex.run(spec_pattern, content) do
      [full_match, opening, spec_content, closing] ->
        new_field_line = format_spec_field(field, value)
        new_spec_content = spec_content <> "\n" <> new_field_line
        new_spec_block = opening <> new_spec_content <> closing
        String.replace(content, full_match, new_spec_block)

      _ ->
        # If no spec block found, create one
        create_spec_block(content, field, value, entity_type)
    end
  end

  defp update_field_in_spec_content(content, field, new_value, entity_type) do
    # Find and update the specific field
    spec_pattern =
      case entity_type do
        :agent -> ~r/(```agent-spec\n)(.*?)(\n```)/s
        :command -> ~r/(```command-spec\n)(.*?)(\n```)/s
        :pipeline -> ~r/(```pipeline-spec\n)(.*?)(\n```)/s
      end

    case Regex.run(spec_pattern, content) do
      [full_match, opening, spec_content, closing] ->
        field_pattern = Regex.compile!("^#{field}:.*$", "m")

        updated_spec_content =
          case Regex.run(field_pattern, spec_content) do
            [field_line] ->
              new_field_line = format_spec_field(field, new_value)
              String.replace(spec_content, field_line, new_field_line)

            _ ->
              # Field doesn't exist, add it
              new_field_line = format_spec_field(field, new_value)
              spec_content <> "\n" <> new_field_line
          end

        new_spec_block = opening <> updated_spec_content <> closing
        String.replace(content, full_match, new_spec_block)

      _ ->
        # If no spec block found, create one
        create_spec_block(content, field, new_value, entity_type)
    end
  end

  defp format_spec_field(field, value) do
    formatted_value =
      case value do
        v when is_list(v) ->
          "[" <> Enum.join(Enum.map(v, &"\"#{&1}\""), ", ") <> "]"

        v when is_binary(v) ->
          "\"#{v}\""

        v ->
          to_string(v)
      end

    "#{field}: #{formatted_value}"
  end

  defp create_spec_block(content, field, value, entity_type) do
    spec_type =
      case entity_type do
        :agent -> "agent-spec"
        :command -> "command-spec"
        :pipeline -> "pipeline-spec"
      end

    field_line = format_spec_field(field, value)

    spec_block = """
    ```#{spec_type}
    #{field_line}
    ```
    """

    content <> "\n\n" <> spec_block
  end

  defp fix_header_spacing(line) do
    case Regex.run(~r/^(#+)([^#\s].*)$/, line) do
      [_, markers, text] ->
        markers <> " " <> text

      _ ->
        line
    end
  end

  # ============================================================================
  # VALIDATION LOGIC HELPERS
  # ============================================================================

  defp validate_agent_logic(spec, file_path, issues) do
    # Add agent-specific validation logic here
    issues
  end

  defp validate_command_logic(spec, file_path, issues) do
    # Add command-specific validation logic here
    issues
  end

  defp validate_pipeline_logic(spec, file_path, issues) do
    # Add pipeline-specific validation logic here
    issues
  end

  # ============================================================================
  # UTILITY HELPERS
  # ============================================================================

  defp find_markdown_files(base_path) do
    base_path
    |> Path.join("**/*.md")
    |> Path.wildcard()
  end

  defp resolve_link_path(link, file_path, base_path) do
    file_dir = Path.dirname(file_path)

    if String.starts_with?(link, "/") do
      # Absolute path from base
      Path.join(base_path, String.slice(link, 1..-1))
    else
      # Relative path from file
      Path.join(file_dir, link)
    end
  end

  defp reference_exists?(ref, base_path) do
    # Check if reference exists in any registry or index files
    # This would be project-specific logic
    false
  end

  defp find_oversized_files(base_path, max_size \\ 100_000) do
    base_path
    |> Path.join("**/*.md")
    |> Path.wildcard()
    |> Enum.filter(fn file ->
      case File.stat(file) do
        {:ok, %{size: size}} -> size > max_size
        _ -> false
      end
    end)
  end

  defp count_total_entities(base_path) do
    agents = length(Path.wildcard(Path.join([base_path, "agents", "*.agent.md"])))
    commands = length(Path.wildcard(Path.join([base_path, "commands", "*.cmd.md"])))
    pipelines = length(Path.wildcard(Path.join([base_path, "pipelines", "*.pipe.md"])))
    agents + commands + pipelines
  end

  defp create_backup(base_path) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601() |> String.replace(":", "-")
    backup_path = "#{base_path}.backup.#{timestamp}"
    File.cp_r!(base_path, backup_path)
    backup_path
  end

  defp estimate_healing_time(auto_fixes, manual_fixes) do
    auto_time = length(auto_fixes) * 0.1  # 0.1 minutes per auto fix
    manual_time = length(manual_fixes) * 2  # 2 minutes per manual fix
    total_minutes = auto_time + manual_time

    cond do
      total_minutes < 1 -> "< 1 minute"
      total_minutes < 60 -> "#{round(total_minutes)} minutes"
      true -> "#{round(total_minutes / 60)} hours"
    end
  end

  defp assess_healing_risk(auto_fixes) do
    file_modifications = length(auto_fixes)

    cond do
      file_modifications == 0 -> :none
      file_modifications < 10 -> :low
      file_modifications < 50 -> :medium
      true -> :high
    end
  end

  defp requires_backup?(auto_fixes) do
    length(auto_fixes) > 0
  end

  defp count_total_issues(healing_plan) do
    length(healing_plan.auto_fixes) + length(healing_plan.manual_fixes)
  end

  defp count_total_issues_from_diagnosis(diagnosis) do
    diagnosis
    |> Map.values()
    |> Enum.map(&length/1)
    |> Enum.sum()
  end
end