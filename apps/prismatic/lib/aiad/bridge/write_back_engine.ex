defmodule AIAD.Bridge.WriteBackEngine do
  @moduledoc """
  Write-back engine for AGENT_REGISTRY.md → .agent.md bidirectional sync.

  Handles updating AIAD source files (.agent.md) based on changes detected in
  AGENT_REGISTRY.md, enabling true bidirectional synchronization.

  ## Features

  - Update .agent.md files with registry changes
  - Preserve existing file structure and comments
  - Maintain agent-spec YAML frontmatter
  - Handle concurrent modifications gracefully
  - Support selective field updates
  - Rollback capability for failed write-backs

  ## Workflow

  1. Detect registry changes via RegistryParser
  2. Load existing .agent.md file
  3. Update specific fields while preserving structure
  4. Validate updated content
  5. Write back with backup
  6. Log changes for audit trail

  ## Examples

      # Write back single agent change
      {:ok, result} = AIAD.Bridge.WriteBackEngine.write_back_agent(
        registry_agent,
        aiad_path: ".aiad/agents/estimator.agent.md",
        backup: true
      )

      # Write back multiple agents
      {:ok, results} = AIAD.Bridge.WriteBackEngine.write_back_changes(
        registry_changes,
        base_path: ".aiad"
      )

      # Rollback failed write-back
      {:ok, :restored} = AIAD.Bridge.WriteBackEngine.rollback(
        ".aiad/agents/estimator.agent.md"
      )
  """

  require Logger
  alias AIAD.Bridge.RegistryParser

  @backup_dir ".aiad/.sync/write_back_backups"

  @doc """
  Write back registry changes to AIAD .agent.md files.

  Processes all modified agents from registry and updates corresponding
  .agent.md files with changes.

  ## Options

  - `:base_path` - AIAD base directory (default: ".aiad")
  - `:backup` - Create backups before writing (default: true)
  - `:validate` - Validate after write-back (default: true)
  - `:dry_run` - Preview without writing (default: false)

  ## Returns

  - `{:ok, results}` - Write-back successful with list of updated files
  - `{:error, reason}` - Write-back failed
  """
  @spec write_back_changes(map(), keyword()) :: {:ok, list(map())} | {:error, term()}
  def write_back_changes(registry_changes, opts \\ []) do
    base_path = Keyword.get(opts, :base_path, ".aiad")
    backup = Keyword.get(opts, :backup, true)
    validate = Keyword.get(opts, :validate, true)
    dry_run = Keyword.get(opts, :dry_run, false)

    modified = Map.get(registry_changes, :modified, [])

    if Enum.empty?(modified) do
      {:ok, []}
    else
      # Ensure backup directory exists
      if backup && not dry_run do
        File.mkdir_p!(@backup_dir)
      end

      # Process each modified agent
      results =
        Enum.map(modified, fn change ->
          agent_id = change.agent_id
          agent_path = resolve_agent_path(agent_id, base_path)

          write_back_agent_change(
            change,
            agent_path,
            backup: backup,
            validate: validate,
            dry_run: dry_run
          )
        end)

      # Check for failures
      failures =
        Enum.filter(results, fn
          {:error, _} -> true
          _ -> false
        end)

      if Enum.empty?(failures) do
        success_results = Enum.map(results, fn {:ok, result} -> result end)
        {:ok, success_results}
      else
        {:error, {:partial_failure, failures}}
      end
    end
  end

  @doc """
  Write back single agent change to .agent.md file.

  Updates specific fields in agent file while preserving:
  - YAML frontmatter structure
  - Existing comments
  - File organization
  - Metadata not present in registry

  ## Options

  - `:agent_path` - Full path to .agent.md file (required if not inferred)
  - `:backup` - Create backup before writing (default: true)
  - `:validate` - Validate after write-back (default: true)
  - `:dry_run` - Preview without writing (default: false)

  ## Returns

  - `{:ok, result}` - Write-back successful
  - `{:error, reason}` - Write-back failed
  """
  @spec write_back_agent(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def write_back_agent(registry_agent, opts \\ []) do
    agent_path =
      Keyword.get(opts, :agent_path) ||
        resolve_agent_path(registry_agent.id, Keyword.get(opts, :base_path, ".aiad"))

    backup = Keyword.get(opts, :backup, true)
    validate = Keyword.get(opts, :validate, true)
    dry_run = Keyword.get(opts, :dry_run, false)

    change = %{
      agent_id: registry_agent.id,
      timestamp: DateTime.utc_now(),
      source: :registry,
      changes: build_full_change_map(registry_agent)
    }

    write_back_agent_change(change, agent_path,
      backup: backup,
      validate: validate,
      dry_run: dry_run
    )
  end

  @doc """
  Rollback write-back operation by restoring from backup.

  ## Returns

  - `{:ok, :restored}` - Successfully restored from backup
  - `{:error, reason}` - Rollback failed
  """
  @spec rollback(String.t()) :: {:ok, :restored} | {:error, term()}
  def rollback(agent_path) do
    backup_path = get_latest_backup(agent_path)

    case backup_path do
      nil ->
        {:error, :no_backup_found}

      path ->
        case File.copy(path, agent_path) do
          {:ok, _} ->
            Logger.info("Rolled back #{agent_path} from backup #{path}")
            {:ok, :restored}

          {:error, reason} ->
            {:error, {:rollback_failed, reason}}
        end
    end
  end

  @doc """
  Validate write-back integrity by comparing roundtrip.

  Ensures that changes written back can be read back correctly.

  ## Returns

  - `:ok` - Validation passed
  - `{:error, reason}` - Validation failed
  """
  @spec validate_write_back(String.t(), map()) :: :ok | {:error, term()}
  def validate_write_back(agent_path, expected_changes) do
    case File.read(agent_path) do
      {:ok, content} ->
        # Parse updated content
        case parse_agent_file(content) do
          {:ok, parsed} ->
            # Verify each expected change is present
            verification_results =
              Enum.map(expected_changes, fn {field, new_value} ->
                actual_value = Map.get(parsed, field)
                normalize_value(actual_value) == normalize_value(new_value)
              end)

            if Enum.all?(verification_results) do
              :ok
            else
              {:error, :validation_mismatch}
            end

          {:error, reason} ->
            {:error, {:parse_failed, reason}}
        end

      {:error, reason} ->
        {:error, {:read_failed, reason}}
    end
  end

  # Private functions

  defp write_back_agent_change(change, agent_path, opts) do
    backup = Keyword.get(opts, :backup, true)
    validate = Keyword.get(opts, :validate, true)
    dry_run = Keyword.get(opts, :dry_run, false)

    try do
      # Load existing agent file
      case File.read(agent_path) do
        {:ok, existing_content} ->
          # Create backup if enabled
          if backup && not dry_run do
            create_backup(agent_path, existing_content)
          end

          # Apply changes to content
          {:ok, updated_content} =
            apply_changes_to_content(
              existing_content,
              change.changes
            )

          if dry_run do
            {:ok,
             %{
               agent_id: change.agent_id,
               agent_path: agent_path,
               dry_run: true,
               changes_applied: map_size(change.changes),
               preview: String.slice(updated_content, 0, 300) <> "..."
             }}
          else
            # Write updated content
            case File.write(agent_path, updated_content) do
              :ok ->
                # Validate if enabled
                if validate do
                  case validate_write_back(agent_path, change.changes) do
                    :ok ->
                      {:ok,
                       %{
                         agent_id: change.agent_id,
                         agent_path: agent_path,
                         changes_applied: map_size(change.changes),
                         backup_created: backup,
                         validated: true,
                         timestamp: DateTime.utc_now()
                       }}

                    {:error, reason} ->
                      # Rollback on validation failure
                      if backup do
                        rollback(agent_path)
                      end

                      {:error, {:validation_failed, reason}}
                  end
                else
                  {:ok,
                   %{
                     agent_id: change.agent_id,
                     agent_path: agent_path,
                     changes_applied: map_size(change.changes),
                     backup_created: backup,
                     validated: false,
                     timestamp: DateTime.utc_now()
                   }}
                end

              {:error, reason} ->
                {:error, {:write_failed, reason}}
            end
          end

        {:error, :enoent} ->
          {:error, {:agent_file_not_found, agent_path}}

        {:error, reason} ->
          {:error, {:read_failed, reason}}
      end
    rescue
      e ->
        Logger.error("Write-back failed for #{change.agent_id}: #{Exception.message(e)}")
        {:error, Exception.message(e)}
    end
  end

  defp apply_changes_to_content(content, changes) do
    # Parse existing agent file to extract structure
    {:ok, parsed} = parse_agent_file(content)

    # Update YAML frontmatter with changes
    updated_yaml = update_yaml_frontmatter(parsed.yaml_section, changes)

    # Update markdown sections with changes
    updated_markdown = update_markdown_sections(parsed.markdown_sections, changes)

    # Reconstruct file
    updated_content = reconstruct_agent_file(updated_yaml, updated_markdown)

    {:ok, updated_content}
  end

  defp parse_agent_file(content) do
    # Extract YAML frontmatter (agent-spec block)
    case Regex.run(~r/```agent-spec yaml\n(.+?)\n```/s, content) do
      [_, yaml_content] ->
        # Extract markdown sections (everything after YAML)
        markdown_sections =
          content
          |> String.split(~r/```agent-spec yaml\n.+?\n```/s)
          |> List.last()
          |> String.trim()

        {:ok,
         %{
           yaml_section: yaml_content,
           markdown_sections: markdown_sections,
           full_content: content
         }}

      nil ->
        # No YAML frontmatter found - treat as plain markdown
        {:ok,
         %{
           yaml_section: nil,
           markdown_sections: content,
           full_content: content
         }}
    end
  end

  defp update_yaml_frontmatter(nil, _changes), do: nil

  defp update_yaml_frontmatter(yaml_content, changes) do
    # Parse YAML to update specific fields
    updated_yaml =
      Enum.reduce(changes, yaml_content, fn {field, %{new: new_value}}, acc ->
        update_yaml_field(acc, field, new_value)
      end)

    updated_yaml
  end

  defp update_yaml_field(yaml_content, field, new_value) do
    field_name = to_string(field)

    case field do
      :description ->
        # Update description field in YAML
        Regex.replace(
          ~r/description:\s*.+$/m,
          yaml_content,
          "description: #{new_value}"
        )

      :capabilities ->
        # Update capabilities list
        capabilities_yaml = format_yaml_list(new_value, "    ")

        Regex.replace(
          ~r/capabilities:\n(?:    - .+\n)+/,
          yaml_content,
          "capabilities:\n#{capabilities_yaml}"
        )

      :responsibilities ->
        # Update responsibilities list
        responsibilities_yaml = format_yaml_list(new_value, "    ")

        Regex.replace(
          ~r/responsibilities:\n(?:    - .+\n)+/,
          yaml_content,
          "responsibilities:\n#{responsibilities_yaml}"
        )

      :tools ->
        # Update tools list
        tools_yaml = format_yaml_list(new_value, "    ")

        Regex.replace(
          ~r/tools:\n(?:    - .+\n)+/,
          yaml_content,
          "tools:\n#{tools_yaml}"
        )

      _ ->
        # Generic field update
        Regex.replace(
          ~r/#{field_name}:\s*.+$/m,
          yaml_content,
          "#{field_name}: #{new_value}"
        )
    end
  end

  defp format_yaml_list(items, indent) when is_list(items) do
    items
    |> Enum.map(fn item -> "#{indent}- #{item}\n" end)
    |> Enum.join("")
  end

  defp format_yaml_list(value, indent), do: "#{indent}- #{value}\n"

  defp update_markdown_sections(markdown, changes) do
    # Update markdown sections for fields that appear outside YAML
    Enum.reduce(changes, markdown, fn {field, %{new: new_value}}, acc ->
      update_markdown_field(acc, field, new_value)
    end)
  end

  defp update_markdown_field(markdown, :description, new_value) do
    # Update ## Overview section if it exists
    case Regex.run(~r/## Overview\n\n(.+?)(?=\n##|\z)/s, markdown) do
      [full_match, _old_description] ->
        String.replace(markdown, full_match, "## Overview\n\n#{new_value}\n")

      nil ->
        markdown
    end
  end

  defp update_markdown_field(markdown, _field, _new_value) do
    # For other fields, rely on YAML updates
    markdown
  end

  defp reconstruct_agent_file(nil, markdown_sections) do
    # No YAML frontmatter - return markdown as-is
    markdown_sections
  end

  defp reconstruct_agent_file(yaml_section, markdown_sections) do
    """
    ```agent-spec yaml
    #{yaml_section}
    ```

    #{markdown_sections}
    """
    |> String.trim_trailing()
    |> Kernel.<>("\n")
  end

  defp create_backup(agent_path, content) do
    timestamp =
      DateTime.utc_now()
      |> DateTime.to_iso8601()
      |> String.replace(":", "-")

    filename = Path.basename(agent_path)
    backup_path = Path.join(@backup_dir, "#{filename}.#{timestamp}.bak")

    File.write!(backup_path, content)
    Logger.info("Created backup: #{backup_path}")

    backup_path
  end

  defp get_latest_backup(agent_path) do
    filename = Path.basename(agent_path)

    case File.ls(@backup_dir) do
      {:ok, files} ->
        matching_backups =
          files
          |> Enum.filter(&String.starts_with?(&1, filename))
          |> Enum.sort(:desc)

        case matching_backups do
          [latest | _] -> Path.join(@backup_dir, latest)
          [] -> nil
        end

      {:error, _} ->
        nil
    end
  end

  defp resolve_agent_path(agent_id, base_path) do
    # Try common patterns
    candidates = [
      "#{base_path}/agents/#{agent_id}.agent.md",
      "#{base_path}/agents/#{agent_id}.md",
      "#{base_path}/agents/#{String.replace(agent_id, ".", "/")}.agent.md"
    ]

    Enum.find(candidates, fn path -> File.exists?(path) end) ||
      "#{base_path}/agents/#{agent_id}.agent.md"
  end

  defp build_full_change_map(registry_agent) do
    # Build change map from full registry agent data
    %{
      description: %{old: nil, new: registry_agent[:description]},
      capabilities: %{old: nil, new: registry_agent[:capabilities]},
      responsibilities: %{old: nil, new: registry_agent[:responsibilities]},
      tools: %{old: nil, new: registry_agent[:tools]}
    }
    |> Enum.reject(fn {_k, %{new: v}} -> is_nil(v) end)
    |> Map.new()
  end

  defp normalize_value(nil), do: nil

  defp normalize_value(value) when is_list(value) do
    Enum.map(value, &String.trim/1) |> Enum.sort()
  end

  defp normalize_value(value) when is_binary(value) do
    String.trim(value)
  end

  defp normalize_value(value), do: value
end
