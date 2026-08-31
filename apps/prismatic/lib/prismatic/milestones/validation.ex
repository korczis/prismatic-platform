defmodule Prismatic.Milestones.Validation do
  @moduledoc """
  The result of compiling a milestone specification: findings, the derived
  issue graph, per-issue doctrine applicability, ready/blocked work and the
  autonomy verdict.

  The verdict is derived from inspectable findings — there is no score that
  could hide them. `AUTONOMOUS EXECUTION: BLOCKED` always names its reasons.
  """

  alias Prismatic.Milestones.{Doctrine, Finding, Graph, Spec}

  @typedoc "Autonomy verdict with the findings that decided it."
  @type autonomy :: %{verdict: :allowed | :blocked, level: 0..3, reasons: [String.t()]}

  @type t :: %__MODULE__{
          spec: Spec.t(),
          findings: [Finding.t()],
          graph: Graph.t(),
          milestone_applicability: Doctrine.applicability(),
          applicability: %{String.t() => Doctrine.applicability()},
          ready: [String.t()],
          blocked: %{String.t() => [Graph.block_reason()]},
          done: [String.t()],
          autonomy: autonomy()
        }

  defstruct spec: nil,
            findings: [],
            graph: %Graph{},
            milestone_applicability: %{},
            applicability: %{},
            ready: [],
            blocked: %{},
            done: [],
            autonomy: %{verdict: :blocked, level: 0, reasons: []}

  @doc """
  True when no finding has `:error` severity.

      iex> Prismatic.Milestones.Validation.valid?(%Prismatic.Milestones.Validation{findings: []})
      true
  """
  @spec valid?(t()) :: boolean()
  def valid?(%__MODULE__{findings: findings}), do: Finding.errors(findings) == []

  @doc """
  Findings for one issue key (path prefix `issues.<key>`).

      iex> finding = Prismatic.Milestones.Finding.new(:issue_missing_title, "issues.a.title", "required")
      iex> Prismatic.Milestones.Validation.findings_for(%Prismatic.Milestones.Validation{findings: [finding]}, "a") == [finding]
      true
      iex> Prismatic.Milestones.Validation.findings_for(%Prismatic.Milestones.Validation{findings: [finding]}, "ab")
      []
  """
  @spec findings_for(t(), String.t()) :: [Finding.t()]
  def findings_for(%__MODULE__{findings: findings}, key) do
    prefix = "issues.#{key}"
    Enum.filter(findings, &(&1.path == prefix or String.starts_with?(&1.path, prefix <> ".")))
  end

  @doc """
  Summary counts.

  ## Examples

      iex> v = %Prismatic.Milestones.Validation{ready: ["a"], blocked: %{"b" => []}, done: [], spec: %Prismatic.Milestones.Spec{issues: [%Prismatic.Milestones.IssueSpec{key: "a"}, %Prismatic.Milestones.IssueSpec{key: "b"}]}}
      iex> Prismatic.Milestones.Validation.summary(v)
      %{errors: 0, warnings: 0, infos: 0, issues: 2, ready: 1, blocked: 1, done: 0}

  """
  @spec summary(t()) :: map()
  def summary(%__MODULE__{} = validation) do
    %{
      errors: length(Finding.errors(validation.findings)),
      warnings: length(Finding.warnings(validation.findings)),
      infos: Enum.count(validation.findings, &(&1.severity == :info)),
      issues: length(validation.spec.issues),
      ready: length(validation.ready),
      blocked: map_size(validation.blocked),
      done: length(validation.done)
    }
  end

  @doc """
  Plain-map form for JSON output.

      iex> {:ok, spec} = Prismatic.Milestones.Spec.new(%{"key" => "k", "title" => "t"})
      iex> Prismatic.Milestones.Validator.validate(spec) |> Prismatic.Milestones.Validation.to_map() |> Map.take([:key, :valid])
      %{key: "k", valid: false}
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = validation) do
    %{
      key: validation.spec.key,
      title: validation.spec.title,
      valid: valid?(validation),
      summary: summary(validation),
      autonomy: validation.autonomy,
      findings: Enum.map(validation.findings, &Finding.to_map/1),
      graph: %{
        order: validation.graph.order,
        levels: validation.graph.levels,
        cycles: validation.graph.cycles,
        critical_path: Graph.critical_path(validation.graph),
        edges:
          Enum.map(Graph.edges(validation.graph), fn {from, to} -> %{from: from, requires: to} end)
      },
      ready: validation.ready,
      blocked:
        Map.new(validation.blocked, fn {key, reasons} -> {key, Enum.map(reasons, &inspect/1)} end),
      done: validation.done,
      doctrine: %{
        milestone:
          Map.new(validation.milestone_applicability, fn {p, c} -> {p, Doctrine.describe(c)} end),
        issues:
          Map.new(validation.applicability, fn {key, app} ->
            {key, Map.new(app, fn {p, c} -> {p, Doctrine.describe(c)} end)}
          end)
      }
    }
  end
end
