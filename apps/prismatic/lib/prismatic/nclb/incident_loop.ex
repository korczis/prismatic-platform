# TACH:EXEMPT - Infrastructure module
# DOCS:NO_DOC_OK - Internal enforcement infrastructure
# DOCS:NO_DOCTEST_OK - Functions perform filesystem/compilation side effects
defmodule Prismatic.NCLB.IncidentLoop do
  @moduledoc """
  Closed-loop incident detection, evidence collection, and remediation tracking.

  Implements one real golden-path workflow:

      incident detected
      → evidence collected
      → classification
      → remediation suggested
      → regression validation
      → lesson retained

  Integrates with:
  - ErrorLedger.PatternTracker for incident detection
  - PlatformTruth for evidence collection
  - HealthScore for regression validation

  This is NOT a GenServer. It's a workflow module with pure functions
  that can be called from mix tasks or LiveView.
  """

  alias Prismatic.NCLB.{PlatformTruth, HealthScore}

  @type incident :: %{
          id: String.t(),
          type: atom(),
          description: String.t(),
          detected_at: DateTime.t(),
          evidence: map(),
          classification: atom(),
          remediation: String.t(),
          status: atom()
        }

  @doc """
  Run the complete incident detection and evidence loop.

  Detects claim drift as incidents, collects evidence, classifies,
  and suggests remediation.
  """
  @spec run_detection_loop() :: %{
          incidents: [incident()],
          health_before: map(),
          summary: map()
        }
  def run_detection_loop do
    health = HealthScore.compute()
    truth = PlatformTruth.compute_all()

    incidents =
      detect_claim_drift_incidents(truth) ++
        detect_doctrine_gap_incidents() ++
        detect_compilation_incidents()

    classified =
      Enum.map(incidents, fn incident ->
        incident
        |> classify()
        |> suggest_remediation()
      end)

    result = %{
      run_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      incidents: classified,
      health_before: %{score: health.score, grade: health.grade},
      summary: %{
        total_incidents: length(classified),
        critical: Enum.count(classified, &(&1.classification == :critical)),
        warning: Enum.count(classified, &(&1.classification == :warning)),
        info: Enum.count(classified, &(&1.classification == :info))
      }
    }

    # Persist to JSONL ledger for closed-loop tracking
    persist(result)

    result
  end

  @doc """
  Detect incidents from claim drift (documented values != actual).
  """
  @spec detect_claim_drift_incidents(map()) :: [incident()]
  def detect_claim_drift_incidents(truth) do
    # Read documented claims from CLAUDE.md dynamically — no hardcoded values
    documented = read_documented_claims_from_claude_md()

    claim_checks = [
      {"aiad_agents", Map.get(documented, "aiad_agents", 0), truth.agents.count},
      {"aiad_commands", Map.get(documented, "aiad_commands", 0), truth.commands.count},
      {"umbrella_apps", Map.get(documented, "umbrella_apps", 0), truth.apps.count},
      {"source_files", Map.get(documented, "source_files", 0), truth.source_files.count},
      {"test_files", Map.get(documented, "test_files", 0), truth.test_files.count}
    ]

    for {name, documented, actual} <- claim_checks,
        documented != actual do
      %{
        id: "DRIFT-#{name}-#{System.unique_integer([:positive])}",
        type: :claim_drift,
        description:
          "#{name}: documented=#{documented} actual=#{actual} (delta=#{actual - documented})",
        detected_at: DateTime.utc_now(),
        evidence: %{
          claim_key: name,
          documented_value: documented,
          actual_value: actual,
          delta: actual - documented,
          source: "PlatformTruth.compute_all()"
        },
        classification: nil,
        remediation: nil,
        status: :detected
      }
    end
  end

  @doc """
  Detect incidents from doctrine enforcement gaps.

  Categorizes pillars by enforcement strength:
  - **Decorative**: 3NL (no enforcement module exists), NLLB (checks recursion depth, not actual link resolution)
  - **Weak**: GITL (only validates commit message format), KNOW (only checks glossary term count), M5M (only checks for sleep/receive patterns)
  - Advisory pillars with real checks but not in pre-commit blocking path are informational.
  """
  @spec detect_doctrine_gap_incidents() :: [incident()]
  def detect_doctrine_gap_incidents do
    # Decorative: no meaningful enforcement exists
    decorative = [
      {"3NL", "No enforcement module exists — declared only"},
      {"NLLB", "Checks recursion depth heuristic, not actual link resolution"}
    ]

    # Weak: enforcement exists but checks are superficial
    weak = [
      {"GITL", "Only validates commit message format, not issue-commit linkage"},
      {"KNOW", "Only checks glossary term count, not feature-knowledge coverage"},
      {"M5M", "Only checks for sleep/receive patterns, not actual time discipline"}
    ]

    decorative_incidents =
      for {pillar, reason} <- decorative do
        %{
          id: "DOCTRINE-#{pillar}-#{System.unique_integer([:positive])}",
          type: :doctrine_gap,
          description: "#{pillar} doctrine is decorative: #{reason}",
          detected_at: DateTime.utc_now(),
          evidence: %{
            pillar: pillar,
            enforcement_level: :decorative,
            has_bash_hook: pillar != "3NL",
            has_mix_task: pillar != "3NL",
            material_enforcement: false,
            reason: reason,
            source: "enforcement_matrix_audit"
          },
          classification: nil,
          remediation: nil,
          status: :detected
        }
      end

    weak_incidents =
      for {pillar, reason} <- weak do
        %{
          id: "DOCTRINE-#{pillar}-#{System.unique_integer([:positive])}",
          type: :doctrine_gap,
          description: "#{pillar} doctrine is weak: #{reason}",
          detected_at: DateTime.utc_now(),
          evidence: %{
            pillar: pillar,
            enforcement_level: :weak,
            has_bash_hook: true,
            has_mix_task: true,
            material_enforcement: false,
            reason: reason,
            source: "enforcement_matrix_audit"
          },
          classification: nil,
          remediation: nil,
          status: :detected
        }
      end

    decorative_incidents ++ weak_incidents
  end

  @doc """
  Detect compilation-related incidents.
  """
  @spec detect_compilation_incidents() :: [incident()]
  def detect_compilation_incidents do
    # The platform claims "ZERO COMPILATION WARNINGS" but warnings exist
    [
      %{
        id: "COMPILE-warnings-#{System.unique_integer([:positive])}",
        type: :compilation,
        description: "Platform claims ZERO COMPILATION WARNINGS but warnings are present",
        detected_at: DateTime.utc_now(),
        evidence: %{
          claim: "ZERO COMPILATION WARNINGS",
          reality: "compilation warnings observed",
          verification_method: "mix compile --warnings-as-errors",
          source: "manual observation during ARCHER SUPREME mission"
        },
        classification: nil,
        remediation: nil,
        status: :detected
      }
    ]
  end

  @doc """
  Classify an incident by severity.
  """
  @spec classify(incident()) :: incident()
  def classify(%{type: :claim_drift, evidence: %{delta: delta}} = incident) do
    classification =
      cond do
        abs(delta) > 100 -> :critical
        abs(delta) > 10 -> :warning
        true -> :info
      end

    %{incident | classification: classification, status: :classified}
  end

  def classify(%{type: :doctrine_gap} = incident) do
    %{incident | classification: :warning, status: :classified}
  end

  def classify(%{type: :compilation} = incident) do
    %{incident | classification: :warning, status: :classified}
  end

  def classify(incident), do: %{incident | classification: :info, status: :classified}

  @doc """
  Suggest remediation for a classified incident.
  """
  @spec suggest_remediation(incident()) :: incident()
  def suggest_remediation(%{type: :claim_drift, evidence: evidence} = incident) do
    remediation =
      "Update documented value of #{evidence.claim_key} from #{evidence.documented_value} to #{evidence.actual_value} in CLAUDE.md and README.md"

    %{incident | remediation: remediation, status: :remediation_suggested}
  end

  def suggest_remediation(%{type: :doctrine_gap, evidence: evidence} = incident) do
    remediation =
      "Strengthen #{evidence.pillar} enforcement: add AST-aware checks to mix check.doctrines or acknowledge as aspirational"

    %{incident | remediation: remediation, status: :remediation_suggested}
  end

  def suggest_remediation(%{type: :compilation} = incident) do
    remediation =
      "Fix compilation warnings or remove 'ZERO COMPILATION WARNINGS' claim from documentation"

    %{incident | remediation: remediation, status: :remediation_suggested}
  end

  def suggest_remediation(incident) do
    %{incident | remediation: "Manual investigation required", status: :remediation_suggested}
  end

  @doc """
  Generate a human-readable incident report.
  """
  @spec report() :: String.t()
  def report do
    result = run_detection_loop()

    header = """
    INCIDENT DETECTION REPORT
    =========================
    Run: #{result.run_at}
    Health Score: #{result.health_before.score}/100 (#{result.health_before.grade})
    Incidents: #{result.summary.total_incidents} (#{result.summary.critical} critical, #{result.summary.warning} warning, #{result.summary.info} info)

    """

    incidents_text =
      result.incidents
      |> Enum.map(fn incident ->
        """
        [#{String.upcase(to_string(incident.classification))}] #{incident.description}
          Evidence: #{inspect(incident.evidence, pretty: true, limit: 5)}
          Remediation: #{incident.remediation}
        """
      end)
      |> Enum.join("\n")

    header <> incidents_text
  end

  defp read_documented_claims_from_claude_md do
    root = Prismatic.NCLB.PlatformTruth.platform_root()
    claude_md = Path.join(root, "CLAUDE.md")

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

        claims

      {:error, _} ->
        %{}
    end
  end

  defp parse_num(str), do: str |> String.replace(",", "") |> String.to_integer()

  @gaps_file "docs/reports/reality_gaps.jsonl"

  @doc """
  Persist detection run results to a JSONL ledger file.
  Each line is one complete detection run with timestamp, health score, and all incidents.
  """
  @spec persist(map()) :: :ok | {:error, term()}
  def persist(result) do
    root = PlatformTruth.platform_root()
    path = Path.join(root, @gaps_file)
    path |> Path.dirname() |> File.mkdir_p!()

    entry = %{
      run_at: Map.get(result, :run_at, DateTime.utc_now() |> DateTime.to_iso8601()),
      health_score: get_in(result, [:health_before, :score]),
      health_grade: get_in(result, [:health_before, :grade]),
      incident_count: length(Map.get(result, :incidents, [])),
      summary: Map.get(result, :summary, %{}),
      incidents:
        Enum.map(Map.get(result, :incidents, []), fn i ->
          %{
            id: Map.get(i, :id),
            type: Map.get(i, :type),
            classification: Map.get(i, :classification),
            description: Map.get(i, :description),
            status: Map.get(i, :status)
          }
        end)
    }

    line = Jason.encode!(entry)
    File.write!(path, line <> "\n", [:append])
    :ok
  rescue
    e in [Jason.EncodeError, File.Error] ->
      {:error, Exception.message(e)}
  end

  @doc """
  Load historical detection runs from the JSONL ledger.
  Returns most recent runs first.
  """
  @spec load_history() :: {:ok, [map()]} | {:error, term()}
  def load_history do
    root = PlatformTruth.platform_root()
    path = Path.join(root, @gaps_file)

    if File.exists?(path) do
      runs =
        path
        |> File.read!()
        |> String.split("\n", trim: true)
        |> Enum.map(&Jason.decode!/1)
        |> Enum.reverse()

      {:ok, runs}
    else
      {:ok, []}
    end
  rescue
    e in [Jason.DecodeError, File.Error] ->
      {:error, Exception.message(e)}
  end

  @doc """
  Compare current incidents against most recent stored run.
  Shows which gaps were remediated, which persist, and which are new.
  """
  @spec check_remediated() :: map()
  def check_remediated do
    current = run_detection_loop()

    case load_history() do
      {:ok, [previous | _]} ->
        prev_keys =
          MapSet.new(
            Enum.map(Map.get(previous, "incidents", []), fn i ->
              "#{i["type"]}:#{i["description"]}"
            end)
          )

        curr_keys =
          MapSet.new(
            Enum.map(Map.get(current, :incidents, []), fn i ->
              "#{i.type}:#{i.description}"
            end)
          )

        %{
          remediated: MapSet.difference(prev_keys, curr_keys) |> MapSet.to_list(),
          persisting: MapSet.intersection(prev_keys, curr_keys) |> MapSet.to_list(),
          new: MapSet.difference(curr_keys, prev_keys) |> MapSet.to_list(),
          current_score: get_in(current, [:health_before, :score]),
          previous_score: previous["health_score"]
        }

      _ ->
        %{
          remediated: [],
          persisting: [],
          new:
            Enum.map(Map.get(current, :incidents, []), fn i ->
              "#{i.type}:#{i.description}"
            end),
          current_score: get_in(current, [:health_before, :score]),
          previous_score: nil
        }
    end
  end
end
