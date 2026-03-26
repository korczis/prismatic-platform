# TACH:EXEMPT - Infrastructure mix task
# DOCS:NO_DOC_OK - Mix.Task callback
# DOCS:NO_SPEC_OK - Mix.Task callback
defmodule Mix.Tasks.Docs.Sync do
  @moduledoc """
  Synchronize platform statistics across documentation files.

  Reads live metrics from PlatformTruth and updates numeric claims in
  CLAUDE.md, README.md, and AGENTS.md to match reality.

  Exits 0 if no changes were needed, exits 1 if any file was updated
  (so CI can detect drift via `mix truth.validate --strict` instead).

  ## Usage

      mix docs.sync          # Update all docs with current metrics
      mix docs.sync --dry    # Show what would change without writing
  """

  use Mix.Task

  alias Prismatic.NCLB.PlatformTruth

  @shortdoc "Sync platform statistics into CLAUDE.md, README.md, AGENTS.md"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args, switches: [dry: :boolean], aliases: [d: :dry])

    truth = PlatformTruth.compute_all()
    root = PlatformTruth.platform_root()
    dry_run = opts[:dry] || false

    results =
      [
        sync_claude_md(root, truth, dry_run),
        sync_readme_md(root, truth, dry_run),
        sync_agents_md(root, truth, dry_run)
      ]
      |> List.flatten()

    changes = Enum.filter(results, fn {_file, status} -> status == :changed end)
    unchanged = Enum.filter(results, fn {_file, status} -> status == :unchanged end)

    for {file, :changed} <- changes do
      Mix.shell().info("Updated: #{file}")
    end

    for {file, :unchanged} <- unchanged do
      Mix.shell().info("OK: #{file} (no drift)")
    end

    if changes != [] do
      Mix.shell().info(
        "\n#{length(changes)} file(s) #{if dry_run, do: "would be", else: "were"} updated. " <>
          "#{length(unchanged)} file(s) already current."
      )

      unless dry_run do
        Mix.raise(
          "Documentation drift detected and fixed in #{length(changes)} file(s). " <>
            "Please review changes and commit them."
        )
      end
    else
      Mix.shell().info("\nAll #{length(unchanged)} documentation files are in sync.")
    end
  end

  defp sync_claude_md(root, truth, dry_run) do
    path = Path.join(root, "CLAUDE.md")

    case File.read(path) do
      {:ok, content} ->
        updated =
          content
          |> replace_claim(~r/(\d[\d,]+)(\s*AIAD agents)/, format_num(truth.agents.count))
          |> replace_claim(~r/(\d[\d,]+)(\s*AIAD commands)/, format_num(truth.commands.count))
          |> replace_claim(~r/(\d[\d,]+)(\s*apps)/, format_num(truth.apps.count))
          |> replace_claim(~r/(\d[\d,]+)(\s*source files)/, format_num(truth.source_files.count))
          |> replace_claim(~r/(\d[\d,]+)(\s*test files)/, format_num(truth.test_files.count))

        if updated == content do
          [{"CLAUDE.md", :unchanged}]
        else
          unless dry_run, do: File.write!(path, updated)
          [{"CLAUDE.md", :changed}]
        end

      {:error, reason} ->
        Mix.shell().error("Cannot read CLAUDE.md: #{reason}")
        []
    end
  end

  defp sync_readme_md(root, truth, dry_run) do
    path = Path.join(root, "README.md")

    case File.read(path) do
      {:ok, content} ->
        updated =
          content
          |> replace_table_value("Umbrella Apps", Integer.to_string(truth.apps.count))
          |> replace_table_value(
            "Source Files",
            "#{format_num(truth.source_files.count)} `.ex`/`.exs` files"
          )
          |> replace_table_value("Test Files", format_num(truth.test_files.count))
          |> replace_table_value("AIAD Agents", format_num(truth.agents.count))
          |> replace_table_value("AIAD Commands", format_num(truth.commands.count))

        if updated == content do
          [{"README.md", :unchanged}]
        else
          unless dry_run, do: File.write!(path, updated)
          [{"README.md", :changed}]
        end

      {:error, _} ->
        Mix.shell().info("README.md not found, skipping")
        []
    end
  end

  defp sync_agents_md(root, truth, dry_run) do
    path = Path.join(root, "AGENTS.md")

    case File.read(path) do
      {:ok, content} ->
        # Replace the stats header line: **Stats**: 1,091 agents | 228 commands | 142 apps | 21 pre-commit hooks
        updated =
          Regex.replace(
            ~r/(\*\*Stats\*\*:\s*)[\d,]+\s*agents\s*\|\s*[\d,]+\s*commands\s*\|\s*[\d,]+\s*apps\s*\|\s*[\d,]+\s*pre-commit hooks/,
            content,
            "\\1#{format_num(truth.agents.count)} agents | #{format_num(truth.commands.count)} commands | #{truth.apps.count} apps | #{truth.hooks.pre_commit_count} pre-commit hooks"
          )

        if updated == content do
          [{"AGENTS.md", :unchanged}]
        else
          unless dry_run, do: File.write!(path, updated)
          [{"AGENTS.md", :changed}]
        end

      {:error, _} ->
        Mix.shell().info("AGENTS.md not found, skipping")
        []
    end
  end

  defp replace_claim(content, regex, new_value) do
    Regex.replace(regex, content, "#{new_value}\\2", global: false)
  end

  defp replace_table_value(content, label, new_value) do
    # Match: | **Label** | old value |  (with optional bold markers)
    regex = ~r/(\|\s*\*?\*?#{Regex.escape(label)}\*?\*?\s*\|\s*).+?(\s*\|)/
    Regex.replace(regex, content, "\\1#{new_value}\\2", global: false)
  end

  defp format_num(n) when n >= 1000 do
    n
    |> Integer.to_string()
    |> String.graphemes()
    |> Enum.reverse()
    |> Enum.chunk_every(3)
    |> Enum.map(&Enum.join/1)
    |> Enum.join(",")
    |> String.reverse()
  end

  defp format_num(n), do: Integer.to_string(n)
end
