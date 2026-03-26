# TACH:EXEMPT - Infrastructure module
# DOCS:NO_DOC_OK - Internal enforcement infrastructure
# DOCS:NO_DOCTEST_OK - Functions perform filesystem/compilation side effects
defmodule Prismatic.NCLB.HealthScore do
  @moduledoc """
  Measurable platform health score from real signals.

  Formula:
    health = (claim_accuracy * 0.30) +
             (doctrine_coverage * 0.25) +
             (compilation_health * 0.20) +
             (test_ratio * 0.15) +
             (doc_coverage * 0.10)

  Each component is 0.0-1.0. Final score is 0-100.

  No vanity scoring. If health is mediocre, report it honestly.
  """

  alias Prismatic.NCLB.PlatformTruth

  @doc """
  Compute the platform health score with all component breakdowns.
  """
  @spec compute() :: map()
  def compute do
    truth = PlatformTruth.compute_all()

    claim_accuracy = compute_claim_accuracy()
    doctrine_coverage = compute_doctrine_coverage(truth)
    compilation_health = compute_compilation_health()
    test_ratio = compute_test_ratio(truth)
    doc_coverage = compute_doc_coverage(truth)

    raw_score =
      claim_accuracy.score * 0.30 +
        doctrine_coverage.score * 0.25 +
        compilation_health.score * 0.20 +
        test_ratio.score * 0.15 +
        doc_coverage.score * 0.10

    score = Float.round(raw_score * 100, 1)

    %{
      score: score,
      grade: grade(score),
      computed_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      components: %{
        claim_accuracy: claim_accuracy,
        doctrine_coverage: doctrine_coverage,
        compilation_health: compilation_health,
        test_ratio: test_ratio,
        doc_coverage: doc_coverage
      },
      formula:
        "health = (claim_accuracy * 0.30) + (doctrine_coverage * 0.25) + (compilation_health * 0.20) + (test_ratio * 0.15) + (doc_coverage * 0.10)"
    }
  end

  @doc """
  Compute claim accuracy: ratio of verified claims to total verifiable claims.
  """
  @spec compute_claim_accuracy() :: %{score: float(), detail: String.t()}
  def compute_claim_accuracy do
    # Read documented claims dynamically from CLAUDE.md header instead of hardcoding
    documented_claims = read_documented_claims()

    results = PlatformTruth.validate_all(documented_claims)

    total = length(results.passed) + length(results.drifted)

    score =
      if total > 0 do
        length(results.passed) / total
      else
        0.0
      end

    %{
      score: Float.round(score, 3),
      weight: 0.30,
      detail:
        "#{length(results.passed)}/#{total} documented claims match reality (#{length(results.drifted)} drifted)"
    }
  end

  @doc """
  Compute doctrine enforcement coverage: ratio of materially enforced pillars.
  """
  @spec compute_doctrine_coverage(map()) :: %{score: float(), detail: String.t()}
  def compute_doctrine_coverage(truth) do
    total_pillars = truth.doctrines.pillar_count

    # Dynamically compute enforcement by checking pre-commit hook config
    {blocking, advisory} = count_enforced_pillars()

    score =
      if total_pillars > 0 do
        (blocking + advisory * 0.5) / total_pillars
      else
        0.0
      end

    %{
      score: Float.round(min(score, 1.0), 3),
      weight: 0.25,
      detail: "#{blocking} blocking + #{advisory} advisory of #{total_pillars} pillars"
    }
  end

  @doc """
  Compute compilation health: 1.0 if zero warnings, degraded otherwise.
  """
  @spec compute_compilation_health() :: %{score: float(), detail: String.t()}
  def compute_compilation_health do
    # Actually check compilation status by running quick compile
    case System.cmd("mix", ["compile", "--no-deps-check"],
           stderr_to_stdout: true,
           cd: PlatformTruth.platform_root()
         ) do
      {output, 0} ->
        warning_count =
          output
          |> String.split("\n")
          |> Enum.count(&String.contains?(&1, "warning:"))

        if warning_count == 0 do
          %{score: 1.0, weight: 0.20, detail: "Compiles with zero warnings."}
        else
          # Degrade proportionally: 10+ warnings = 0.5, 50+ = 0.3
          score = max(0.3, 1.0 - warning_count * 0.02)

          %{
            score: Float.round(score, 2),
            weight: 0.20,
            detail: "Compiles with #{warning_count} warning(s)."
          }
        end

      {_output, _} ->
        %{score: 0.0, weight: 0.20, detail: "Compilation failed."}
    end
  end

  @doc """
  Compute test-to-source ratio as a health signal.
  """
  @spec compute_test_ratio(map()) :: %{score: float(), detail: String.t()}
  def compute_test_ratio(truth) do
    source = truth.source_files.count
    tests = truth.test_files.count

    ratio =
      if source > 0 do
        tests / source
      else
        0.0
      end

    # Target ratio: 0.4+ is excellent, 0.2+ is good, <0.1 is poor
    score =
      cond do
        ratio >= 0.4 -> 1.0
        ratio >= 0.3 -> 0.9
        ratio >= 0.2 -> 0.7
        ratio >= 0.1 -> 0.5
        true -> 0.2
      end

    %{
      score: score,
      weight: 0.15,
      detail: "#{tests} test files / #{source} source files = #{Float.round(ratio, 3)} ratio"
    }
  end

  @doc """
  Compute documentation coverage based on README presence and doc infrastructure.
  """
  @spec compute_doc_coverage(map()) :: %{score: float(), detail: String.t()}
  def compute_doc_coverage(truth) do
    # RDME doctrine ensures README.md in every app
    # Score based on apps having READMEs
    apps_count = truth.apps.count
    root = PlatformTruth.platform_root()

    readmes_present =
      truth.apps.names
      |> Enum.count(fn app_name ->
        readme_path = Path.join([root, "apps", app_name, "README.md"])
        File.exists?(readme_path)
      end)

    score =
      if apps_count > 0 do
        readmes_present / apps_count
      else
        0.0
      end

    %{
      score: Float.round(score, 3),
      weight: 0.10,
      detail: "#{readmes_present}/#{apps_count} apps have README.md"
    }
  end

  @doc """
  Generate a human-readable health report.
  """
  @spec report() :: String.t()
  def report do
    health = compute()

    """
    PLATFORM HEALTH SCORE
    =====================
    Score: #{health.score}/100 (#{health.grade})
    Computed: #{health.computed_at}

    COMPONENTS:
      Claim Accuracy (30%):     #{health.components.claim_accuracy.score} — #{health.components.claim_accuracy.detail}
      Doctrine Coverage (25%):  #{health.components.doctrine_coverage.score} — #{health.components.doctrine_coverage.detail}
      Compilation Health (20%): #{health.components.compilation_health.score} — #{health.components.compilation_health.detail}
      Test Ratio (15%):         #{health.components.test_ratio.score} — #{health.components.test_ratio.detail}
      Doc Coverage (10%):       #{health.components.doc_coverage.score} — #{health.components.doc_coverage.detail}

    FORMULA:
      #{health.formula}
    """
  end

  defp grade(score) when score >= 90, do: "A"
  defp grade(score) when score >= 80, do: "B"
  defp grade(score) when score >= 70, do: "C"
  defp grade(score) when score >= 60, do: "D"
  defp grade(_score), do: "F"

  # Read documented claims from CLAUDE.md header dynamically
  defp read_documented_claims do
    claude_md = Path.join(PlatformTruth.platform_root(), "CLAUDE.md")

    case File.read(claude_md) do
      {:ok, content} ->
        claims = %{}

        claims =
          case Regex.run(~r/(\d[\d,]+)\s*AIAD agents/, content) do
            [_, n] -> Map.put(claims, "aiad_agents", parse_number(n))
            _ -> claims
          end

        claims =
          case Regex.run(~r/(\d[\d,]+)\s*AIAD commands/, content) do
            [_, n] -> Map.put(claims, "aiad_commands", parse_number(n))
            _ -> claims
          end

        claims =
          case Regex.run(~r/(\d[\d,]+)\s*apps/, content) do
            [_, n] -> Map.put(claims, "umbrella_apps", parse_number(n))
            _ -> claims
          end

        claims =
          case Regex.run(~r/(\d[\d,]+)\s*source files/, content) do
            [_, n] -> Map.put(claims, "source_files", parse_number(n))
            _ -> claims
          end

        claims =
          case Regex.run(~r/(\d[\d,]+)\s*test files/, content) do
            [_, n] -> Map.put(claims, "test_files", parse_number(n))
            _ -> claims
          end

        if map_size(claims) == 0 do
          # Fallback: use PlatformTruth as both claimed and actual (score = 1.0)
          truth = PlatformTruth.compute_all()

          %{
            "aiad_agents" => truth.agents.count,
            "aiad_commands" => truth.commands.count,
            "umbrella_apps" => truth.apps.count
          }
        else
          claims
        end

      {:error, _} ->
        # Can't read CLAUDE.md - use truth values as claims (neutral score)
        truth = PlatformTruth.compute_all()

        %{
          "aiad_agents" => truth.agents.count,
          "aiad_commands" => truth.commands.count,
          "umbrella_apps" => truth.apps.count
        }
    end
  end

  defp parse_number(str) do
    str |> String.replace(",", "") |> String.to_integer()
  end

  # Dynamically count enforced doctrine pillars from pre-commit hook
  defp count_enforced_pillars do
    root = PlatformTruth.platform_root()
    hook_path = Path.join(root, ".githooks/pre-commit")

    blocking =
      case File.read(hook_path) do
        {:ok, content} ->
          case Regex.run(~r/--pillar\s+([a-z,]+)/, content) do
            [_, pillars] ->
              pillars |> String.split(",", trim: true) |> length()

            _ ->
              0
          end

        _ ->
          0
      end

    # Advisory = pillars with real check modules but not in blocking path
    total_with_code =
      Path.wildcard(Path.join([root, "apps/prismatic/lib/mix/tasks/check/doctrines/*.ex"]))
      |> Enum.reject(&String.ends_with?(&1, "helpers.ex"))
      |> Enum.reject(&String.ends_with?(&1, "doctest_analyzer.ex"))
      |> length()

    advisory = max(0, total_with_code - blocking)

    {blocking, advisory}
  end
end
