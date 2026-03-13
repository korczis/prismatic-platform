defmodule Mix.Tasks.Stats.UpdateDocs do
  @moduledoc """
  Update platform documentation with current dynamic statistics.

  Eliminates hardcoded statistics by generating documentation from real-time data.

  ## NMND/NWB Compliance
  - Zero tolerance for manual metric updates
  - Permanent automation of documentation accuracy
  - Real-time platform state reflection

  ## Usage

      # Update all documentation with current statistics
      mix stats.update_docs

      # Update only specific files
      mix stats.update_docs --files CLAUDE.md,AGENTS.md

      # Dry run to see what would be updated
      mix stats.update_docs --dry-run

      # Force update even if statistics haven't changed
      mix stats.update_docs --force

  ## Templates

  Documentation is generated from EEx templates in .claude/templates/
  Templates use dynamic statistics from PrismaticStats.Registry.
  """

  use Mix.Task

  @shortdoc "Update documentation with current platform statistics"

  @template_dir ".claude/templates"
  @output_files %{
    "CLAUDE.md.eex" => "CLAUDE.md",
    "AGENTS.md.eex" => "AGENTS.md"
  }

  def run(args) do
    {opts, _, _} = OptionParser.parse(args,
      switches: [
        dry_run: :boolean,
        force: :boolean,
        files: :string,
        verbose: :boolean
      ]
    )

    Mix.Task.run("app.start")

    # Ensure stats application is started
    Application.ensure_all_started(:prismatic_stats)

    # Wait for registry to be available
    wait_for_registry()

    # Get current statistics
    stats = PrismaticStats.Registry.get_formatted_statistics()

    if opts[:verbose] do
      Mix.shell().info("Current platform statistics:")
      print_statistics_summary(stats)
    end

    # Determine which files to update
    files_to_update = case opts[:files] do
      nil -> @output_files
      files_str ->
        files_str
        |> String.split(",")
        |> Enum.map(&String.trim/1)
        |> Enum.reduce(%{}, fn file, acc ->
          template_file = file <> ".eex"
          Map.put(acc, template_file, file)
        end)
    end

    # Update each file
    Enum.each(files_to_update, fn {template_file, output_file} ->
      update_documentation_file(template_file, output_file, stats, opts)
    end)

    Mix.shell().info("✅ Documentation update complete")
  end

  defp wait_for_registry(retries \\ 10) do
    case Process.whereis(PrismaticStats.Registry) do
      pid when is_pid(pid) ->
        :ok
      nil when retries > 0 ->
        Process.sleep(100)
        wait_for_registry(retries - 1)
      nil ->
        Mix.shell().error("❌ PrismaticStats.Registry not available")
        System.halt(1)
    end
  end

  defp update_documentation_file(template_file, output_file, stats, opts) do
    template_path = Path.join(@template_dir, template_file)
    output_path = output_file

    cond do
      not File.exists?(template_path) ->
        if opts[:verbose] do
          Mix.shell().info("⚠️  Template #{template_path} not found, skipping")
        end

      opts[:dry_run] ->
        Mix.shell().info("📄 Would update #{output_path} from #{template_path}")

      should_update_file?(template_path, output_path, opts) ->
        try do
          # Read and render template
          template_content = File.read!(template_path)
          rendered_content = EEx.eval_string(template_content,
            assigns: [stats: stats],
            file: template_path
          )

          # Write output file
          File.write!(output_path, rendered_content)

          Mix.shell().info("📊 Updated #{output_path}")
        rescue
          error ->
            Mix.shell().error("❌ Failed to update #{output_path}: #{inspect(error)}")
        end

      true ->
        if opts[:verbose] do
          Mix.shell().info("⏭️  #{output_path} is up to date")
        end
    end
  end

  defp should_update_file?(template_path, output_path, opts) do
    cond do
      opts[:force] -> true
      not File.exists?(output_path) -> true
      true ->
        template_mtime = File.stat!(template_path).mtime
        output_mtime = File.stat!(output_path).mtime
        template_mtime > output_mtime
    end
  end

  defp print_statistics_summary(stats) do
    Mix.shell().info("")
    Mix.shell().info("Platform Statistics Summary:")
    Mix.shell().info("==========================")
    Mix.shell().info("AIAD Agents: #{stats["aiad_agents_total"]}")
    Mix.shell().info("AIAD Commands: #{stats["aiad_commands_total"]}")
    Mix.shell().info("Mix Tasks: #{stats["mix_tasks_count"]}")
    Mix.shell().info("Apps: #{stats["apps_count"]}")
    Mix.shell().info("Lines of Code: #{format_loc(stats["total_loc"])}")
    Mix.shell().info("Quality Score: #{stats["quality_score"]}/100")
    Mix.shell().info("Generation: #{stats["evolution_generation"]}")
    Mix.shell().info("Compilation Warnings: #{stats["compilation_warnings"]}")
    Mix.shell().info("Last Updated: #{stats["last_updated"]}")
    Mix.shell().info("")
  end

  defp format_loc(count) when is_integer(count) do
    cond do
      count >= 1_000_000 -> "#{Float.round(count / 1_000_000, 1)}M"
      count >= 1_000 -> "#{Float.round(count / 1_000, 0)}K"
      true -> to_string(count)
    end
  end
end