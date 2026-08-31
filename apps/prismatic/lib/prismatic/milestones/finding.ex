defmodule Prismatic.Milestones.Finding do
  @moduledoc """
  A structured validation finding with a stable code.

  Codes are the contract between the validator and everything that consumes
  its output (CLI, skill, future executors). Each code carries a fixed
  severity: `:error` makes the specification invalid, `:warning` keeps it
  valid but may block autonomous execution, `:info` is advisory.
  """

  @typedoc "Severity of a finding."
  @type severity :: :error | :warning | :info

  @type t :: %__MODULE__{
          code: atom(),
          severity: severity(),
          path: String.t(),
          message: String.t(),
          data: map()
        }

  defstruct [:code, :severity, :path, :message, data: %{}]

  @codes %{
    invalid_field: {:error, "A field has a malformed or out-of-vocabulary value."},
    unsupported_schema_version:
      {:error, "The spec declares a schema version this build does not understand."},
    missing_key: {:error, "The milestone has no stable key."},
    missing_title: {:error, "The milestone has no title."},
    missing_intent:
      {:error, "The milestone does not state both the problem and the desired outcome."},
    missing_scope: {:warning, "The milestone lists nothing as explicitly in scope."},
    no_issues: {:error, "The milestone has no issues; nothing implements the outcome."},
    missing_final_validation:
      {:error, "Neither milestone acceptance criteria nor a validation issue define convergence."},
    duplicate_issue_key: {:error, "Two issues share a key."},
    issue_missing_key: {:error, "An issue has no key."},
    issue_missing_title: {:error, "An issue has no title."},
    issue_title_too_long: {:error, "GITL requires issue titles under 100 characters."},
    issue_missing_objective: {:error, "An issue does not state what must become true."},
    missing_acceptance_criteria: {:error, "An issue has no acceptance criteria."},
    unverifiable_acceptance_criterion:
      {:warning, "An acceptance criterion names no verification method."},
    missing_validation_command:
      {:warning, "An implementation issue lists no validation command."},
    missing_scope_label: {:warning, "GITL requires at least one scope/* label."},
    unknown_dependency: {:error, "An issue requires a key that does not exist in the spec."},
    self_dependency: {:error, "An issue requires itself."},
    dag_cycle: {:error, "The dependency graph contains a cycle."},
    unknown_decision_reference:
      {:error, "An issue references a decision id that is not in the spec."},
    unresolved_decision:
      {:warning,
       "A decision is still proposed; work depending on it is not autonomously executable."},
    unknown_pillar: {:error, "A doctrine name is not in the live pillar registry."},
    not_applicable_without_rationale: {:error, "A doctrine is waived without a rationale."},
    unclassified_pillar:
      {:warning, "A wired pillar is neither applicable nor waived for an issue."},
    universal_pillars_unresolved:
      {:warning, "The universal pillar set could not be derived and was not declared."},
    security_without_validation:
      {:error, "SEAL is applicable but no validation covers security."},
    perf_without_measurable_criterion:
      {:error, "PERF is applicable but no acceptance criterion is measurable."},
    autonomy_exceeds_policy:
      {:error, "An issue asks for more autonomy than the milestone policy allows."},
    unknown_capability: {:warning, "An execution capability is not in the known vocabulary."},
    superseded_dependency:
      {:info, "A requirement was redirected from a superseded issue to its successor."}
  }

  @doc """
  All codes with their severity and description.

      iex> Prismatic.Milestones.Finding.codes()[:dag_cycle] |> elem(0)
      :error
  """
  @spec codes() :: %{atom() => {severity(), String.t()}}
  def codes, do: @codes

  @doc """
  Builds a finding; the severity comes from the code registry.

  ## Examples

      iex> f = Prismatic.Milestones.Finding.new(:dag_cycle, "issues", "a -> b -> a", %{cycle: ["a", "b"]})
      iex> {f.severity, f.code, f.data.cycle}
      {:error, :dag_cycle, ["a", "b"]}

  """
  @spec new(atom(), String.t(), String.t(), map()) :: t()
  def new(code, path, message, data \\ %{}) when is_map_key(@codes, code) do
    {severity, _description} = Map.fetch!(@codes, code)
    %__MODULE__{code: code, severity: severity, path: path, message: message, data: data}
  end

  @doc """
  Findings with `:error` severity.

      iex> finding = Prismatic.Milestones.Finding.new(:dag_cycle, "issues", "cycle")
      iex> Prismatic.Milestones.Finding.errors([finding]) == [finding]
      true
  """
  @spec errors([t()]) :: [t()]
  def errors(findings), do: Enum.filter(findings, &(&1.severity == :error))

  @doc """
  Findings with `:warning` severity.

      iex> Prismatic.Milestones.Finding.warnings([Prismatic.Milestones.Finding.new(:dag_cycle, "issues", "cycle")])
      []
  """
  @spec warnings([t()]) :: [t()]
  def warnings(findings), do: Enum.filter(findings, &(&1.severity == :warning))

  @doc """
  Upper-case code label used in human output.

  ## Examples

      iex> Prismatic.Milestones.Finding.label(:dag_cycle)
      "DAG_CYCLE"

  """
  @spec label(atom()) :: String.t()
  def label(code), do: code |> Atom.to_string() |> String.upcase()

  @doc """
  Plain-map form for JSON output.

      iex> Prismatic.Milestones.Finding.new(:dag_cycle, "issues", "cycle") |> Prismatic.Milestones.Finding.to_map() |> Map.take([:code, :severity])
      %{code: "DAG_CYCLE", severity: :error}
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = finding) do
    %{
      code: label(finding.code),
      severity: finding.severity,
      path: finding.path,
      message: finding.message,
      data: finding.data
    }
  end
end
