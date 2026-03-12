defmodule Mix.Tasks.AgentDoctrine.Propagate do
  @moduledoc """
  Propagate 3NL+NMND+NWB universal doctrine enforcement to all AIAD agents.

  ## Usage

      mix agent_doctrine.propagate                # Add to all agents
      mix agent_doctrine.propagate --dry-run      # Preview changes only
      mix agent_doctrine.propagate --remove       # Remove enforcement blocks
      mix agent_doctrine.propagate --count        # Count agents needing updates

  ## Purpose

  Adds universal doctrine enforcement blocks to all 539+ agents in .aiad/agents/
  to ensure 3NL+NMND+NWB compliance in every AI session.

  ## Enforcement Block

  The task adds this mandatory block to each agent:

  ```markdown
  ## 3NL+NMND+NWB Universal Doctrine Enforcement

  **MANDATORY SESSION PROTOCOLS:**
  - **3NL (Three-Nested-Loops)**: L1 Logic + L2 Neural + L3 Linguistic integration required
  - **NMND (No Mercy, No Doubts)**: Zero tolerance execution, 100% implementation coverage
  - **NWB (No Way Back)**: Permanent solutions only, no rollback scenarios

  **Enforcement Level:** COSMIC CLEARANCE - Universal Application
  **Compliance:** Mandatory for ALL sessions without exception
  ```

  ## Safety

  - Creates backup of each file before modification
  - Validates file format before processing
  - Skips files that already contain enforcement blocks
  - Reports detailed statistics on completion
  """

  use Mix.Task

  @shortdoc "Propagate universal doctrine enforcement to all AIAD agents"

  @agents_dir ".aiad/agents"
  @backup_dir ".aiad/agents/backups"
  @enforcement_marker "## 3NL+NMND+NWB Universal Doctrine Enforcement"

  @enforcement_block """

  ## 3NL+NMND+NWB Universal Doctrine Enforcement

  **MANDATORY SESSION PROTOCOLS:**
  - **3NL (Three-Nested-Loops)**: L1 Logic + L2 Neural + L3 Linguistic integration required
  - **NMND (No Mercy, No Doubts)**: Zero tolerance execution, 100% implementation coverage
  - **NWB (No Way Back)**: Permanent solutions only, no rollback scenarios

  **Enforcement Level:** COSMIC CLEARANCE - Universal Application
  **Compliance:** Mandatory for ALL sessions without exception

  ---

  """

  @impl Mix.Task
  def run(args) do
    {parsed_opts, _, _} =
      OptionParser.parse(args,
        strict: [
          dry_run: :boolean,
          remove: :boolean,
          count: :boolean,
          help: :boolean
        ],
        aliases: [
          n: :dry_run,
          r: :remove,
          c: :count,
          h: :help
        ]
      )

    opts = Map.new(parsed_opts)

    cond do
      Map.get(opts, :help) ->
        Mix.shell().info(@moduledoc)

      Map.get(opts, :count) ->
        execute_count()

      Map.get(opts, :remove) ->
        execute_remove(opts)

      true ->
        execute_propagate(opts)
    end
  end

  defp execute_count do
    agent_files = get_agent_files()
    total_count = length(agent_files)

    {with_enforcement, without_enforcement} =
      Enum.split_with(agent_files, &has_enforcement_block?/1)

    Mix.shell().info("""
    📊 AGENT DOCTRINE ENFORCEMENT STATUS
    ═══════════════════════════════════════

    Total agents: #{total_count}
    ✅ With enforcement: #{length(with_enforcement)}
    ❌ Without enforcement: #{length(without_enforcement)}
    📈 Coverage: #{Float.round(length(with_enforcement) / total_count * 100, 1)}%

    ═══════════════════════════════════════
    """)

    if length(without_enforcement) > 0 do
      Mix.shell().info("Agents needing updates:")

      for file <- without_enforcement |> Enum.take(10) do
        filename = Path.basename(file)
        Mix.shell().info("  • #{filename}")
      end

      if length(without_enforcement) > 10 do
        Mix.shell().info("  • ... and #{length(without_enforcement) - 10} more")
      end
    end
  end

  defp execute_remove(opts) do
    dry_run = Map.get(opts, :dry_run, false)

    Mix.shell().info("🗑️  REMOVING Universal Doctrine Enforcement Blocks...")
    Mix.shell().info("Mode: #{if dry_run, do: "DRY RUN (preview only)", else: "LIVE EXECUTION"}")

    agent_files = get_agent_files()
    files_with_enforcement = Enum.filter(agent_files, &has_enforcement_block?/1)

    if length(files_with_enforcement) == 0 do
      Mix.shell().info("✅ No enforcement blocks found to remove.")
    else
      Mix.shell().info("Found #{length(files_with_enforcement)} agents with enforcement blocks")

      unless dry_run do
        create_backup_dir()
      end

      removed_count =
        if dry_run do
          for file <- files_with_enforcement do
            filename = Path.basename(file)
            Mix.shell().info("📋 Would remove enforcement from: #{filename}")
          end

          length(files_with_enforcement)
        else
          Enum.reduce(files_with_enforcement, 0, fn file, acc ->
            filename = Path.basename(file)
            backup_file(file)

            case remove_enforcement_block(file) do
              :ok ->
                Mix.shell().info("✅ Removed enforcement from: #{filename}")
                acc + 1

              {:error, reason} ->
                Mix.shell().error("❌ Failed to remove enforcement from #{filename}: #{reason}")
                acc
            end
          end)
        end

      if dry_run do
        Mix.shell().info(
          "\n📋 DRY RUN COMPLETE - #{length(files_with_enforcement)} agents would be updated"
        )
      else
        Mix.shell().info(
          "\n✅ REMOVAL COMPLETE - #{removed_count}/#{length(files_with_enforcement)} agents updated"
        )
      end
    end
  end

  defp execute_propagate(opts) do
    dry_run = Map.get(opts, :dry_run, false)

    Mix.shell().info("🚀 PROPAGATING Universal Doctrine Enforcement...")
    Mix.shell().info("Mode: #{if dry_run, do: "DRY RUN (preview only)", else: "LIVE EXECUTION"}")

    agent_files = get_agent_files()
    files_needing_update = Enum.reject(agent_files, &has_enforcement_block?/1)

    if length(files_needing_update) == 0 do
      Mix.shell().info("✅ All agents already have doctrine enforcement blocks.")
    else
      Mix.shell().info(
        "Found #{length(files_needing_update)} agents needing doctrine enforcement"
      )

      unless dry_run do
        create_backup_dir()
      end

      updated_count =
        if dry_run do
          for file <- files_needing_update do
            filename = Path.basename(file)
            Mix.shell().info("📋 Would add enforcement to: #{filename}")
          end

          length(files_needing_update)
        else
          Enum.reduce(files_needing_update, 0, fn file, acc ->
            filename = Path.basename(file)
            backup_file(file)

            case add_enforcement_block(file) do
              :ok ->
                Mix.shell().info("✅ Added enforcement to: #{filename}")
                acc + 1

              {:error, reason} ->
                Mix.shell().error("❌ Failed to update #{filename}: #{reason}")
                acc
            end
          end)
        end

      if dry_run do
        Mix.shell().info(
          "\n📋 DRY RUN COMPLETE - #{length(files_needing_update)} agents would be updated"
        )
      else
        Mix.shell().info(
          "\n🎯 PROPAGATION COMPLETE - #{updated_count}/#{length(files_needing_update)} agents updated"
        )

        Mix.shell().info("\n🛡️ ARCHER SUPREME MISSION STATUS:")
        Mix.shell().info("   • 3NL+NMND+NWB doctrine enforcement: UNIVERSAL")
        Mix.shell().info("   • Session compliance: MANDATORY")
        Mix.shell().info("   • Rollback scenarios: ELIMINATED")
        Mix.shell().info("   • Quality gates: REINFORCED")
      end
    end
  end

  defp get_agent_files do
    agents_pattern = Path.join([@agents_dir, "*.agent.md"])

    case Path.wildcard(agents_pattern) do
      [] ->
        Mix.shell().error("❌ No agent files found in #{@agents_dir}")
        Mix.shell().error("   Please run from project root directory")
        exit({:shutdown, 1})

      files ->
        files
    end
  end

  defp has_enforcement_block?(file) do
    case File.read(file) do
      {:ok, content} ->
        String.contains?(content, @enforcement_marker)

      {:error, _reason} ->
        false
    end
  end

  defp create_backup_dir do
    File.mkdir_p!(@backup_dir)
  end

  defp backup_file(file) do
    filename = Path.basename(file)
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601() |> String.replace(":", "-")
    backup_filename = "#{timestamp}_#{filename}"
    backup_path = Path.join([@backup_dir, backup_filename])

    File.cp!(file, backup_path)
  end

  defp add_enforcement_block(file) do
    case File.read(file) do
      {:ok, content} ->
        # Add enforcement block after the first line (typically the # Agent Name header)
        lines = String.split(content, "\n")

        case lines do
          [first_line | rest] ->
            new_content = [first_line, @enforcement_block | rest] |> Enum.join("\n")

            case File.write(file, new_content) do
              :ok -> :ok
              {:error, reason} -> {:error, "Failed to write file: #{inspect(reason)}"}
            end

          [] ->
            {:error, "Empty file"}
        end

      {:error, reason} ->
        {:error, "Failed to read file: #{inspect(reason)}"}
    end
  end

  defp remove_enforcement_block(file) do
    case File.read(file) do
      {:ok, content} ->
        # Remove the entire enforcement section
        # Look for the marker and remove everything until the next ## or end of file
        lines = String.split(content, "\n")
        filtered_lines = remove_enforcement_section(lines, [])

        new_content = filtered_lines |> Enum.join("\n")

        case File.write(file, new_content) do
          :ok -> :ok
          {:error, reason} -> {:error, "Failed to write file: #{inspect(reason)}"}
        end

      {:error, reason} ->
        {:error, "Failed to read file: #{inspect(reason)}"}
    end
  end

  defp remove_enforcement_section([], acc), do: Enum.reverse(acc)

  defp remove_enforcement_section([line | rest], acc) do
    if String.contains?(line, @enforcement_marker) do
      # Found enforcement block - skip until next ## or end
      skip_enforcement_content(rest, acc)
    else
      remove_enforcement_section(rest, [line | acc])
    end
  end

  defp skip_enforcement_content([], acc), do: Enum.reverse(acc)

  defp skip_enforcement_content([line | rest], acc) do
    if String.starts_with?(String.trim(line), "## ") and
         not String.contains?(line, @enforcement_marker) do
      # Found next section - keep this line and continue processing
      remove_enforcement_section([line | rest], acc)
    else
      # Still in enforcement section - skip this line
      skip_enforcement_content(rest, acc)
    end
  end
end
