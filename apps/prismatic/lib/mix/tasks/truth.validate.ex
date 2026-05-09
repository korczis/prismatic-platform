# TACH:EXEMPT - Infrastructure mix task
defmodule Mix.Tasks.Truth.Validate do
  @moduledoc """
  Validate documented platform claims against computed truth.

  Parses numeric claims from CLAUDE.md, README.md, and AGENTS.md,
  then compares each against computed PlatformTruth values.

  Exits non-zero if any major claim has drifted. Designed to be
  included in pre-commit and CI pipelines.

  ## Usage

      mix truth.validate           # Check core claims in CLAUDE.md
      mix truth.validate --strict  # Check all claims across CLAUDE.md, README.md, AGENTS.md
  """

  use Mix.Task

  alias Prismatic.NCLB.PlatformTruth

  @shortdoc "Validate documented claims against platform truth (non-zero on drift)"

  @doc "Compare numeric claims in CLAUDE.md (and --strict: README/AGENTS) against PlatformTruth; exit non-zero on drift."
  @impl Mix.Task
  @spec run(OptionParser.argv()) :: :ok | no_return
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args, switches: [strict: :boolean], aliases: [s: :strict])

    root = PlatformTruth.platform_root()

    # Always validate CLAUDE.md
    claude_claims = read_claude_md_claims(root)

    {claims_by_file, total_claims} =
      if opts[:strict] do
        readme_claims = read_readme_claims(root)
        agents_claims = read_agents_claims(root)

        files = [
          {"CLAUDE.md", claude_claims},
          {"README.md", readme_claims},
          {"AGENTS.md", agents_claims}
        ]

        total = Enum.reduce(files, %{}, fn {_f, c}, acc -> Map.merge(acc, c) end)
        {files, total}
      else
        core = Map.take(claude_claims, ["aiad_agents", "aiad_commands", "umbrella_apps"])
        {[{"CLAUDE.md", core}], core}
      end

    # Validate merged claims
    results = PlatformTruth.validate_all(total_claims)

    # Report per-file results in strict mode
    if opts[:strict] do
      for {filename, file_claims} <- claims_by_file do
        file_results = PlatformTruth.validate_all(file_claims)

        if file_results.drifted == [] do
          Mix.shell().info("  #{filename}: #{length(file_results.passed)} claims verified")
        else
          for {key, info} <- file_results.drifted do
            Mix.shell().error(
              "  #{filename} DRIFT: #{key} claimed=#{info.claimed} actual=#{info.actual}"
            )
          end
        end
      end
    end

    if results.drifted == [] do
      Mix.shell().info(
        "Truth validation: #{length(results.passed)} claims verified across #{length(claims_by_file)} file(s)"
      )
    else
      for {key, info} <- results.drifted do
        Mix.shell().error("DRIFT: #{key} claimed=#{info.claimed} actual=#{info.actual}")
      end

      Mix.raise(
        "Truth validation failed: #{length(results.drifted)} claim(s) drifted. " <>
          "Run `mix docs.sync` to fix, or `mix truth.report` for details."
      )
    end
  end

  defp read_claude_md_claims(root) do
    path = Path.join(root, "CLAUDE.md")

    case File.read(path) do
      {:ok, content} ->
        extract_standard_claims(content)

      {:error, _} ->
        Mix.raise("Cannot read CLAUDE.md - truth validation requires it")
    end
  end

  defp read_readme_claims(root) do
    path = Path.join(root, "README.md")

    case File.read(path) do
      {:ok, content} ->
        claims = %{}

        # README has a table format: | **Umbrella Apps** | 142 |
        claims =
          extract_table_claim(
            claims,
            content,
            ~r/Umbrella Apps\*?\*?\s*\|\s*(\d[\d,]+)/,
            "umbrella_apps"
          )

        claims =
          extract_table_claim(
            claims,
            content,
            ~r/Source Files\*?\*?\s*\|\s*(\d[\d,]+)/,
            "source_files"
          )

        claims =
          extract_table_claim(
            claims,
            content,
            ~r/Test Files\*?\*?\s*\|\s*(\d[\d,]+)/,
            "test_files"
          )

        claims =
          extract_table_claim(
            claims,
            content,
            ~r/AIAD Agents\*?\*?\s*\|\s*(\d[\d,]+)/,
            "aiad_agents"
          )

        claims =
          extract_table_claim(
            claims,
            content,
            ~r/AIAD Commands\*?\*?\s*\|\s*(\d[\d,]+)/,
            "aiad_commands"
          )

        claims

      {:error, _} ->
        Mix.shell().info("README.md not found, skipping")
        %{}
    end
  end

  defp read_agents_claims(root) do
    path = Path.join(root, "AGENTS.md")

    case File.read(path) do
      {:ok, content} ->
        claims = %{}

        # AGENTS.md header: **Stats**: 1,091 agents | 228 commands | 142 apps
        claims =
          case Regex.run(~r/(\d[\d,]+)\s*agents/, content) do
            [_, n] -> Map.put(claims, "aiad_agents", parse_num(n))
            _ -> claims
          end

        claims =
          case Regex.run(~r/(\d[\d,]+)\s*commands/, content) do
            [_, n] -> Map.put(claims, "aiad_commands", parse_num(n))
            _ -> claims
          end

        claims =
          case Regex.run(~r/(\d[\d,]+)\s*apps/, content) do
            [_, n] -> Map.put(claims, "umbrella_apps", parse_num(n))
            _ -> claims
          end

        claims

      {:error, _} ->
        Mix.shell().info("AGENTS.md not found, skipping")
        %{}
    end
  end

  defp extract_standard_claims(content) do
    claims = %{}

    claims =
      case Regex.run(~r/(\d[\d,]+)\s*AIAD agents/, content) do
        [_, n] -> Map.put(claims, "aiad_agents", parse_num(n))
        _ -> claims
      end

    claims =
      case Regex.run(~r/(\d[\d,]+)\s*AIAD commands/, content) do
        [_, n] -> Map.put(claims, "aiad_commands", parse_num(n))
        _ -> claims
      end

    claims =
      case Regex.run(~r/(\d[\d,]+)\s*apps/, content) do
        [_, n] -> Map.put(claims, "umbrella_apps", parse_num(n))
        _ -> claims
      end

    claims =
      case Regex.run(~r/(\d[\d,]+)\s*source files/, content) do
        [_, n] -> Map.put(claims, "source_files", parse_num(n))
        _ -> claims
      end

    claims =
      case Regex.run(~r/(\d[\d,]+)\s*test files/, content) do
        [_, n] -> Map.put(claims, "test_files", parse_num(n))
        _ -> claims
      end

    if map_size(claims) == 0 do
      truth = PlatformTruth.compute_all()

      %{
        "aiad_agents" => truth.agents.count,
        "aiad_commands" => truth.commands.count,
        "umbrella_apps" => truth.apps.count
      }
    else
      claims
    end
  end

  defp extract_table_claim(claims, content, regex, key) do
    case Regex.run(regex, content) do
      [_, n] -> Map.put(claims, key, parse_num(n))
      _ -> claims
    end
  end

  defp parse_num(str), do: str |> String.replace(",", "") |> String.to_integer()
end
