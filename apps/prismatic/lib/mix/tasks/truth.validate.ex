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

    # Core claims that MUST match (from CLAUDE.md header)
    # These are updated to match current CLAUDE.md values
    claims =
      if opts[:strict] do
        %{
          "aiad_agents" => 1091,
          "aiad_commands" => 228,
          "umbrella_apps" => 142,
          "source_files" => 17_613,
          "test_files" => 6337
        }
      else
        # Fast check: only stable metrics (agents, commands, apps)
        %{
          "aiad_agents" => 1091,
          "aiad_commands" => 228,
          "umbrella_apps" => 142
        }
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
end
