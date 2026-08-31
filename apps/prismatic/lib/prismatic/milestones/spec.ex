defmodule Prismatic.Milestones.Spec do
  @moduledoc """
  A milestone as an executable specification.

  The spec is the planning-plane artifact that a GitLab milestone and its
  issues are projected from. GitLab remains the system of record for work
  state; this struct records intent, scope, decisions, assumptions, risks,
  acceptance, evidence requirements, doctrine applicability, the execution
  policy and the issue DAG — the things a milestone description alone cannot
  express in a machine-checkable way.

  Decisions reuse `Prismatic.AIBridge.Decision` (a `:proposed` decision is an
  unresolved one and blocks autonomous execution of the issues that depend on
  it). Acceptance criteria reuse `AIAD.ExecutionPlan.AcceptanceCriteria`.

  `new/1` only guarantees shape; semantic validation (dependency integrity,
  acceptance quality, doctrine coverage, autonomy readiness) is the job of
  `Prismatic.Milestones.Validator`.
  """

  alias AIAD.ExecutionPlan.AcceptanceCriteria
  alias Prismatic.AIBridge.Decision
  alias Prismatic.Milestones.{Attrs, Doctrine, IssueSpec}

  @schema_version 1
  @decision_statuses [:proposed, :accepted, :superseded, :rejected]
  @risk_severities [:low, :medium, :high]
  @evidence_kinds [
    :test_run,
    :command_output,
    :gitlab_link,
    :document,
    :benchmark,
    :screenshot,
    :review
  ]

  @typedoc "Problem statement and desired outcome."
  @type intent :: %{problem: String.t() | nil, outcome: String.t() | nil}

  @typedoc "A risk with its mitigation."
  @type risk :: %{
          id: String.t(),
          description: String.t(),
          mitigation: String.t() | nil,
          severity: :low | :medium | :high
        }

  @typedoc "Evidence the milestone must produce before it can close."
  @type evidence_requirement :: %{kind: atom(), description: String.t()}

  @typedoc "Autonomy boundaries for executing this milestone."
  @type execution_policy :: %{
          autonomy: 0..3,
          max_parallelism: pos_integer(),
          escalate_on: [String.t()]
        }

  @type t :: %__MODULE__{
          schema_version: pos_integer(),
          key: String.t() | nil,
          title: String.t() | nil,
          due_date: Date.t() | nil,
          intent: intent(),
          scope: IssueSpec.scope(),
          decisions: [Decision.t()],
          assumptions: [String.t()],
          risks: [risk()],
          acceptance: [AcceptanceCriteria.t()],
          evidence: [evidence_requirement()],
          doctrine: Doctrine.declaration(),
          unknown_pillars: [String.t()],
          execution: execution_policy(),
          issues: [IssueSpec.t()],
          metadata: map(),
          problems: [String.t()]
        }

  defstruct schema_version: @schema_version,
            key: nil,
            title: nil,
            due_date: nil,
            intent: %{problem: nil, outcome: nil},
            scope: %{included: [], excluded: []},
            decisions: [],
            assumptions: [],
            risks: [],
            acceptance: [],
            evidence: [],
            doctrine: %{universal: nil, applicable: [], not_applicable: %{}},
            unknown_pillars: [],
            execution: %{autonomy: 1, max_parallelism: 1, escalate_on: []},
            issues: [],
            metadata: %{source: nil, revision: 1, authors: []},
            problems: []

  @doc """
  The schema version this struct definition targets.

      iex> Prismatic.Milestones.Spec.schema_version()
      1
  """
  @spec schema_version() :: pos_integer()
  def schema_version, do: @schema_version

  @doc """
  Builds a spec from a string- or atom-keyed map (the decoded YAML/JSON).

  Returns `{:error, reason}` only when the input is not a map; every other
  structural problem is recorded in `problems` so the validator can report all
  of them at once.

  ## Examples

      iex> {:ok, spec} = Prismatic.Milestones.Spec.new(%{"key" => "demo", "title" => "Demo", "issues" => [%{"key" => "a", "title" => "A"}]})
      iex> {spec.key, length(spec.issues), spec.execution.autonomy, spec.problems}
      {"demo", 1, 1, []}

      iex> Prismatic.Milestones.Spec.new("not a map")
      {:error, :not_a_map}

  """
  @spec new(term()) :: {:ok, t()} | {:error, :not_a_map}
  def new(attrs) when is_map(attrs) do
    {due_date, p1} = date_field(attrs, [])
    {decisions, p2} = decisions_field(attrs, p1)
    {risks, p3} = risks_field(attrs, p2)
    {evidence, p4} = evidence_field(attrs, p3)
    {doctrine, unknown_pillars, p5} = doctrine_field(attrs, p4)
    {execution, p6} = execution_field(attrs, p5)
    {acceptance, p7} = acceptance_field(attrs, p6)
    {issues, p8} = issues_field(attrs, p7)
    {schema_version, p9} = schema_version_field(attrs, p8)

    spec = %__MODULE__{
      schema_version: schema_version,
      key: Attrs.string(Attrs.get(attrs, :key), nil),
      title: Attrs.string(Attrs.get(attrs, :title), nil),
      due_date: due_date,
      intent: intent_field(Attrs.get(attrs, :intent)),
      scope: scope_field(Attrs.get(attrs, :scope)),
      decisions: decisions,
      assumptions: Attrs.string_list(Attrs.get(attrs, :assumptions)),
      risks: risks,
      acceptance: acceptance,
      evidence: evidence,
      doctrine: doctrine,
      unknown_pillars: unknown_pillars,
      execution: execution,
      issues: issues,
      metadata: metadata_field(Attrs.get(attrs, :metadata)),
      problems: Enum.reverse(p9)
    }

    {:ok, spec}
  end

  def new(_not_a_map), do: {:error, :not_a_map}

  @doc """
  Finds an issue by key.

  ## Examples

      iex> {:ok, spec} = Prismatic.Milestones.Spec.new(%{issues: [%{key: "a", title: "A"}]})
      iex> Prismatic.Milestones.Spec.issue(spec, "a").title
      "A"
      iex> Prismatic.Milestones.Spec.issue(spec, "zzz")
      nil

  """
  @spec issue(t(), String.t()) :: IssueSpec.t() | nil
  def issue(%__MODULE__{issues: issues}, key), do: Enum.find(issues, &(&1.key == key))

  @doc """
  Finds a decision by id.

      iex> {:ok, spec} = Prismatic.Milestones.Spec.new(%{"decisions" => [%{"id" => "D-1", "question" => "q", "decision" => "d", "status" => "accepted"}]})
      iex> Prismatic.Milestones.Spec.decision(spec, "D-1").status
      :accepted
      iex> Prismatic.Milestones.Spec.decision(spec, "D-9")
      nil
  """
  @spec decision(t(), String.t()) :: Decision.t() | nil
  def decision(%__MODULE__{decisions: decisions}, id), do: Enum.find(decisions, &(&1.id == id))

  @doc """
  Decisions still `:proposed` — unresolved. A decision without a stated
  status is proposed.

      iex> {:ok, spec} = Prismatic.Milestones.Spec.new(%{"decisions" => [%{"question" => "q", "decision" => "d"}]})
      iex> Enum.map(Prismatic.Milestones.Spec.unresolved_decisions(spec), & &1.id)
      ["D-1"]
  """
  @spec unresolved_decisions(t()) :: [Decision.t()]
  def unresolved_decisions(%__MODULE__{decisions: decisions}) do
    Enum.filter(decisions, &(&1.status == :proposed))
  end

  @doc """
  The revision recorded in `metadata` (defaults to 1).

      iex> {:ok, spec} = Prismatic.Milestones.Spec.new(%{"metadata" => %{"revision" => 3}})
      iex> Prismatic.Milestones.Spec.revision(spec)
      3
      iex> Prismatic.Milestones.Spec.revision(%Prismatic.Milestones.Spec{})
      1
  """
  @spec revision(t()) :: pos_integer()
  def revision(%__MODULE__{metadata: metadata}) do
    case Attrs.integer(Attrs.get(metadata, :revision), 1) do
      {:ok, revision} when is_integer(revision) and revision > 0 -> revision
      _other -> 1
    end
  end

  @doc """
  Converts the spec into a plain, JSON-friendly map (dates as ISO strings).

      iex> {:ok, spec} = Prismatic.Milestones.Spec.new(%{"key" => "k", "due_date" => "2026-10-15"})
      iex> Prismatic.Milestones.Spec.to_map(spec) |> Map.take([:key, :due_date])
      %{key: "k", due_date: "2026-10-15"}
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = spec) do
    %{
      schema_version: spec.schema_version,
      key: spec.key,
      title: spec.title,
      due_date: spec.due_date && Date.to_iso8601(spec.due_date),
      intent: spec.intent,
      scope: spec.scope,
      decisions: Enum.map(spec.decisions, &decision_to_map/1),
      assumptions: spec.assumptions,
      risks: spec.risks,
      acceptance: Enum.map(spec.acceptance, &IssueSpec.acceptance_to_map/1),
      evidence: spec.evidence,
      doctrine: spec.doctrine,
      execution: spec.execution,
      issues: Enum.map(spec.issues, &IssueSpec.to_map/1),
      metadata: spec.metadata,
      problems: spec.problems
    }
  end

  @doc """
  Serialises a decision.

  ## Examples

      iex> d = Prismatic.AIBridge.Decision.new("Where?", "here", id: "D-1", alternatives: ["there"])
      iex> Prismatic.Milestones.Spec.decision_to_map(d)
      %{id: "D-1", question: "Where?", decision: "here", rationale: "", alternatives: ["there"], evidence: [], status: :accepted, supersedes: nil}

  """
  @spec decision_to_map(Decision.t()) :: map()
  def decision_to_map(%Decision{} = decision) do
    %{
      id: decision.id,
      question: decision.question,
      decision: decision.decision,
      rationale: decision.rationale,
      alternatives: decision.alternatives,
      evidence: decision.evidence,
      status: decision.status,
      supersedes: decision.supersedes_decision_id
    }
  end

  # -- private field builders --------------------------------------------------

  defp schema_version_field(attrs, problems) do
    case Attrs.integer(Attrs.get(attrs, :schema_version), @schema_version) do
      {:ok, @schema_version} ->
        {@schema_version, problems}

      {:ok, other} ->
        {other,
         [
           "schema_version: unsupported version #{inspect(other)} (supported: #{@schema_version})"
           | problems
         ]}

      {:error, value} ->
        {@schema_version, ["schema_version: not an integer #{inspect(value)}" | problems]}
    end
  end

  defp date_field(attrs, problems) do
    case Attrs.date(Attrs.get(attrs, :due_date)) do
      {:ok, date} -> {date, problems}
      {:error, value} -> {nil, ["due_date: not an ISO-8601 date #{inspect(value)}" | problems]}
    end
  end

  defp intent_field(raw) do
    raw = Attrs.map(raw)

    %{
      problem: Attrs.string(Attrs.get(raw, :problem), nil),
      outcome: Attrs.string(Attrs.get(raw, :outcome), nil)
    }
  end

  defp scope_field(raw) do
    raw = Attrs.map(raw)

    %{
      included: Attrs.string_list(Attrs.get(raw, :included)),
      excluded: Attrs.string_list(Attrs.get(raw, :excluded))
    }
  end

  defp metadata_field(raw) do
    raw = Attrs.map(raw)

    %{
      source: Attrs.string(Attrs.get(raw, :source), nil),
      revision:
        case Attrs.integer(Attrs.get(raw, :revision), 1) do
          {:ok, revision} when is_integer(revision) and revision > 0 -> revision
          _other -> 1
        end,
      authors: Attrs.string_list(Attrs.get(raw, :authors))
    }
  end

  defp decisions_field(attrs, problems) do
    Attrs.get(attrs, :decisions)
    |> Attrs.list()
    |> Enum.with_index()
    |> Enum.reduce({[], problems}, fn {entry, index}, {acc, probs} ->
      path = "decisions[#{index}]"

      case build_decision(Attrs.map(entry), index, path) do
        {:ok, decision} -> {[decision | acc], probs}
        {:error, problem} -> {acc, [problem | probs]}
      end
    end)
    |> then(fn {decisions, probs} -> {Enum.reverse(decisions), probs} end)
  end

  defp build_decision(entry, index, path) do
    # Fail closed: a decision whose status is not stated is still open. The
    # AIBridge default (`:accepted`) is for decisions recorded after the fact.
    with {:ok, status} <- Attrs.enum(Attrs.get(entry, :status), @decision_statuses, :proposed) do
      question = Attrs.string(Attrs.get(entry, :question), nil)
      decision = Attrs.string(Attrs.get(entry, :decision), nil)

      if is_nil(question) or is_nil(decision) do
        {:error, "#{path}: question and decision are required"}
      else
        {:ok,
         Decision.new(question, decision,
           id: Attrs.string(Attrs.get(entry, :id), "D-#{index + 1}"),
           rationale: Attrs.string(Attrs.get(entry, :rationale), ""),
           alternatives: Attrs.string_list(Attrs.get(entry, :alternatives)),
           evidence: Attrs.string_list(Attrs.get(entry, :evidence)),
           status: status,
           supersedes_decision_id: Attrs.string(Attrs.get(entry, :supersedes), nil)
         )}
      end
    else
      {:error, value} -> {:error, "#{path}.status: unknown value #{inspect(value)}"}
    end
  end

  defp risks_field(attrs, problems) do
    Attrs.get(attrs, :risks)
    |> Attrs.list()
    |> Enum.with_index()
    |> Enum.reduce({[], problems}, fn {entry, index}, {acc, probs} ->
      path = "risks[#{index}]"

      case build_risk(entry, index) do
        {:ok, risk} -> {[risk | acc], probs}
        {:error, value} -> {acc, ["#{path}.severity: unknown value #{inspect(value)}" | probs]}
      end
    end)
    |> then(fn {risks, probs} -> {Enum.reverse(risks), probs} end)
  end

  defp build_risk(entry, index) when is_binary(entry) do
    {:ok,
     %{id: "R-#{index + 1}", description: String.trim(entry), mitigation: nil, severity: :medium}}
  end

  defp build_risk(entry, index) do
    entry = Attrs.map(entry)

    with {:ok, severity} <- Attrs.enum(Attrs.get(entry, :severity), @risk_severities, :medium) do
      {:ok,
       %{
         id: Attrs.string(Attrs.get(entry, :id), "R-#{index + 1}"),
         description: Attrs.string(Attrs.get(entry, :description), ""),
         mitigation: Attrs.string(Attrs.get(entry, :mitigation), nil),
         severity: severity
       }}
    end
  end

  defp evidence_field(attrs, problems) do
    Attrs.get(attrs, :evidence)
    |> Attrs.list()
    |> Enum.with_index()
    |> Enum.reduce({[], problems}, fn {entry, index}, {acc, probs} ->
      case build_evidence(entry) do
        {:ok, requirement} ->
          {[requirement | acc], probs}

        {:error, value} ->
          {acc, ["evidence[#{index}].kind: unknown value #{inspect(value)}" | probs]}
      end
    end)
    |> then(fn {evidence, probs} -> {Enum.reverse(evidence), probs} end)
  end

  defp build_evidence(entry) when is_binary(entry),
    do: {:ok, %{kind: :document, description: String.trim(entry)}}

  defp build_evidence(entry) do
    entry = Attrs.map(entry)

    with {:ok, kind} <- Attrs.enum(Attrs.get(entry, :kind), @evidence_kinds, :document) do
      {:ok, %{kind: kind, description: Attrs.string(Attrs.get(entry, :description), "")}}
    end
  end

  defp doctrine_field(attrs, problems) do
    {declaration, unknown} = Doctrine.parse(Attrs.get(attrs, :doctrine))
    {declaration, unknown, problems}
  end

  defp execution_field(attrs, problems) do
    raw = Attrs.map(Attrs.get(attrs, :execution))

    {autonomy, p1} =
      bounded_integer(Attrs.get(raw, :autonomy), 1, 0..3, "execution.autonomy", problems)

    {parallelism, p2} =
      bounded_integer(Attrs.get(raw, :max_parallelism), 1, 1..64, "execution.max_parallelism", p1)

    {%{
       autonomy: autonomy,
       max_parallelism: parallelism,
       escalate_on: Attrs.string_list(Attrs.get(raw, :escalate_on))
     }, p2}
  end

  defp bounded_integer(raw, default, range, path, problems) do
    case Attrs.integer(raw, default) do
      {:ok, value} ->
        if value in range do
          {value, problems}
        else
          {default,
           ["#{path}: must be within #{inspect(range)}, got #{inspect(value)}" | problems]}
        end

      {:error, value} ->
        {default, ["#{path}: not an integer #{inspect(value)}" | problems]}
    end
  end

  defp acceptance_field(attrs, problems) do
    {criteria, new_problems} =
      IssueSpec.acceptance_criteria(Attrs.get(attrs, :acceptance), "milestone")

    {criteria, Enum.reverse(new_problems) ++ problems}
  end

  defp issues_field(attrs, problems) do
    case Attrs.get(attrs, :issues) do
      nil ->
        {[], problems}

      list when is_list(list) ->
        issues =
          list
          |> Enum.with_index()
          |> Enum.map(fn {entry, index} ->
            IssueSpec.new(Attrs.map(entry), "issues[#{index}]")
          end)

        {issues, problems}

      other ->
        {[], ["issues: expected a list, got #{inspect(other)}" | problems]}
    end
  end
end
