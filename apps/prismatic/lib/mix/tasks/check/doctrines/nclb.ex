# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Nclb do
  @moduledoc """
  NCLB (No Claim Left Behind) evidence-based validation enforcement.

  Validates that platform statistics in documentation match filesystem reality.
  Delegates to existing mix prismatic.stats.validate for deep checks.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    # NCLB is a full-scan concern — skip in pre-commit mode
    # Stats drift is caught by CI, not by individual commits
    if opts[:changed] == true do
      :ok
    else
      # Only run when documentation files are present or full scan
      doc_files =
        Enum.filter(files, fn f ->
          String.ends_with?(f, ".md") and
            (String.contains?(f, "CLAUDE") or
               String.contains?(f, "README") or
               String.contains?(f, "AGENTS"))
        end)

      if doc_files == [] and files != [] do
        :ok
      else
        check_stats_accuracy()
      end
    end
  end

  defp check_stats_accuracy do
    violations = []

    # Check app count
    actual_apps = length(Path.wildcard("apps/*/mix.exs"))
    violations = violations ++ check_claim("CLAUDE.md", "umbrella_apps", actual_apps)

    # Check agent count
    actual_agents = length(Path.wildcard(".aiad/agents/**/*.agent.md"))
    violations = violations ++ check_claim("CLAUDE.md", "aiad_agents", actual_agents)

    # Check source file count
    actual_sources = length(Path.wildcard("apps/*/lib/**/*.ex"))
    violations = violations ++ check_claim("CLAUDE.md", "source_files", actual_sources)

    # Check test file count
    actual_tests = length(Path.wildcard("apps/*/test/**/*_test.exs"))
    violations = violations ++ check_claim("CLAUDE.md", "test_files", actual_tests)

    # Check doctrine pillar count consistency
    violations = violations ++ check_pillar_count_consistency()

    # Check pre-commit pillar count consistency
    violations = violations ++ check_precommit_pillar_count()

    Helpers.to_result(violations)
  end

  defp check_claim(doc_file, metric, actual) do
    case File.read(doc_file) do
      {:ok, content} ->
        # Extract claimed numbers from documentation
        claimed = extract_claimed_value(content, metric)

        if claimed && abs(claimed - actual) > div(actual, 10) do
          [
            Helpers.violation(
              doc_file,
              "STALE_CLAIM",
              "#{metric}: claimed #{claimed}, actual #{actual} (>10% drift).",
              :nclb
            )
          ]
        else
          []
        end

      _ ->
        []
    end
  end

  defp check_pillar_count_consistency do
    canonical_count = length(Mix.Tasks.Check.Doctrines.all_pillars())

    case File.read("CLAUDE.md") do
      {:ok, content} ->
        # CLAUDE.md declares "18 pillars" (17 implemented + 3NL)
        case Regex.run(~r/(\d+)\s*(?:pillar|PILLAR)/i, content) do
          [_, claimed_str] ->
            claimed = String.to_integer(claimed_str)
            # Declared count = implemented + 1 (3NL has no module)
            expected_declared = canonical_count + 1

            if claimed != expected_declared do
              [
                Helpers.violation(
                  "CLAUDE.md",
                  "PILLAR_COUNT_DRIFT",
                  "Claimed #{claimed} pillars, canonical: #{expected_declared} (#{canonical_count} implemented + 3NL).",
                  :nclb
                )
              ]
            else
              []
            end

          _ ->
            []
        end

      _ ->
        []
    end
  end

  defp check_precommit_pillar_count do
    case File.read("mix.exs") do
      {:ok, content} ->
        # Extract pre-commit pillar list from check.precommit alias
        case Regex.run(~r/check\.doctrines --changed --pillar ([a-z,]+)/, content) do
          [_, pillars_str] ->
            actual_count = pillars_str |> String.split(",") |> length()

            case File.read("CLAUDE.md") do
              {:ok, claude_content} ->
                # Check for "N blocking pillars" claims
                case Regex.run(~r/(\d+)\s*blocking pillar/i, claude_content) do
                  [_, claimed_str] ->
                    claimed = String.to_integer(claimed_str)

                    if claimed != actual_count do
                      [
                        Helpers.violation(
                          "CLAUDE.md",
                          "PRECOMMIT_PILLAR_DRIFT",
                          "Claims #{claimed} blocking pillars, mix.exs has #{actual_count}.",
                          :nclb
                        )
                      ]
                    else
                      []
                    end

                  _ ->
                    []
                end

              _ ->
                []
            end

          _ ->
            []
        end

      _ ->
        []
    end
  end

  defp extract_claimed_value(content, metric) do
    pattern =
      case metric do
        "umbrella_apps" -> ~r/(\d+)\s*(?:apps|umbrella)/i
        "aiad_agents" -> ~r/(\d[\d,]*)\s*(?:agents|AIAD agents)/i
        "source_files" -> ~r/([\d,]+)\s*source files/i
        "test_files" -> ~r/([\d,]+)\s*test files/i
        _ -> nil
      end

    if pattern do
      case Regex.run(pattern, content) do
        [_, num_str] ->
          num_str
          |> String.replace(",", "")
          |> String.to_integer()

        _ ->
          nil
      end
    end
  end
end
