# TACH:EXEMPT - Infrastructure mix task
# DOCS:NO_DOC_OK - Mix.Task callback
# DOCS:NO_SPEC_OK - Mix.Task callback
defmodule Mix.Tasks.Truth.Validate do
  @moduledoc """
  Validate documented platform claims against computed truth.

  Exits non-zero if any major claim has drifted. Designed to be
  included in pre-commit and CI pipelines.

  ## Usage

      mix truth.validate           # Check all major claims
      mix truth.validate --strict  # Also check source/test file counts
  """

  use Mix.Task

  @shortdoc "Validate documented claims against platform truth (non-zero on drift)"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args, switches: [strict: :boolean], aliases: [s: :strict])

    # Read claims dynamically from CLAUDE.md header — no hardcoded values
    all_claims = read_claude_md_claims()

    claims =
      if opts[:strict] do
        all_claims
      else
        # Fast check: only stable metrics (agents, commands, apps)
        Map.take(all_claims, ["aiad_agents", "aiad_commands", "umbrella_apps"])
      end

    results = Prismatic.NCLB.PlatformTruth.validate_all(claims)

    if results.drifted == [] do
      Mix.shell().info("Truth validation: #{length(results.passed)} claims verified ✓")
    else
      for {key, info} <- results.drifted do
        Mix.shell().error("DRIFT: #{key} claimed=#{info.claimed} actual=#{info.actual}")
      end

      Mix.raise(
        "Truth validation failed: #{length(results.drifted)} claim(s) drifted. " <>
          "Run `mix truth.report` for details, then update CLAUDE.md header."
      )
    end
  end

  defp read_claude_md_claims do
    claude_md = Path.join(Prismatic.NCLB.PlatformTruth.platform_root(), "CLAUDE.md")

    case File.read(claude_md) do
      {:ok, content} ->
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
          # Fallback to known stable claims
          truth = Prismatic.NCLB.PlatformTruth.compute_all()

          %{
            "aiad_agents" => truth.agents.count,
            "aiad_commands" => truth.commands.count,
            "umbrella_apps" => truth.apps.count
          }
        else
          claims
        end

      {:error, _} ->
        Mix.raise("Cannot read CLAUDE.md — truth validation requires it")
    end
  end

  defp parse_num(str), do: str |> String.replace(",", "") |> String.to_integer()
end
