defmodule Prismatic.Milestones.IssueSpec do
  @moduledoc """
  The executable contract for one issue inside a milestone specification.

  An issue spec is a planning-plane artifact: it says what must become true,
  why, within which boundaries, what it depends on, how completion is proven
  and which doctrines apply. It is projected to a GitLab issue (the system of
  record) by `Prismatic.Milestones.GitLab.Projection`; it never replaces the
  GitLab issue. Sections are proportional — empty optional sections are
  simply absent when rendered — but the validator refuses to mark work as
  autonomously executable when the mandatory contract is missing.

  ## Fields

    * `key` — stable, spec-local identifier used for dependencies and for the
      correlation marker written into the GitLab description
    * `requires` — keys of issues that must be `done` before this one is ready
    * `relates` / `supersedes` / `discovered_from` — soft relations
    * `decisions` — ids of `Prismatic.AIBridge.Decision` records this issue
      depends on; an unresolved (`:proposed`) decision blocks readiness
    * `acceptance` — `AIAD.ExecutionPlan.AcceptanceCriteria` structs
    * `doctrine` — per-issue doctrine applicability overrides
      (see `Prismatic.Milestones.Doctrine`)
    * `execution` — required executor capabilities and the autonomy level the
      issue may be executed at
    * `problems` — structural problems recorded while building the struct;
      the validator turns them into findings
  """

  alias AIAD.ExecutionPlan.AcceptanceCriteria
  alias Prismatic.Milestones.{Attrs, Doctrine}

  @kinds [
    :implementation,
    :investigation,
    :documentation,
    :validation,
    :decision,
    :infrastructure
  ]
  @types ~w(feat fix refactor docs test chore perf security doctrine)
  @priorities ~w(P0 P1 P2 P3)
  @priority_atoms [:must, :should, :could]

  @typedoc "What kind of work the issue represents."
  @type kind ::
          :implementation
          | :investigation
          | :documentation
          | :validation
          | :decision
          | :infrastructure

  @typedoc "Scope statement — what is explicitly in and out."
  @type scope :: %{included: [String.t()], excluded: [String.t()]}

  @typedoc "Execution requirement hints consumed by `Prismatic.Milestones.Execution`."
  @type execution :: %{capabilities: [String.t()], autonomy: 0..3 | nil}

  @type t :: %__MODULE__{
          key: String.t() | nil,
          title: String.t() | nil,
          kind: kind(),
          type: String.t(),
          scope_label: String.t() | nil,
          priority: String.t(),
          objective: String.t() | nil,
          context: String.t() | nil,
          current_state: String.t() | nil,
          desired_state: String.t() | nil,
          scope: scope(),
          requires: [String.t()],
          relates: [String.t()],
          supersedes: [String.t()],
          discovered_from: String.t() | nil,
          decisions: [String.t()],
          constraints: [String.t()],
          acceptance: [AcceptanceCriteria.t()],
          validation: [String.t()],
          regression: [String.t()],
          evidence: [String.t()],
          risks: [String.t()],
          doctrine: Doctrine.declaration() | nil,
          unknown_pillars: [String.t()],
          execution: execution(),
          estimate_minutes: pos_integer() | nil,
          labels: [String.t()],
          problems: [String.t()]
        }

  defstruct key: nil,
            title: nil,
            kind: :implementation,
            type: "feat",
            scope_label: nil,
            priority: "P2",
            objective: nil,
            context: nil,
            current_state: nil,
            desired_state: nil,
            scope: %{included: [], excluded: []},
            requires: [],
            relates: [],
            supersedes: [],
            discovered_from: nil,
            decisions: [],
            constraints: [],
            acceptance: [],
            validation: [],
            regression: [],
            evidence: [],
            risks: [],
            doctrine: nil,
            unknown_pillars: [],
            execution: %{capabilities: [], autonomy: nil},
            estimate_minutes: nil,
            labels: [],
            problems: []

  @doc """
  Issue kinds the planning plane understands.

      iex> :implementation in Prismatic.Milestones.IssueSpec.kinds()
      true
  """
  @spec kinds() :: [kind()]
  def kinds, do: @kinds

  @doc """
  GITL `type/<x>` label values accepted by the policy.

      iex> "feat" in Prismatic.Milestones.IssueSpec.types()
      true
  """
  @spec types() :: [String.t()]
  def types, do: @types

  @doc """
  GITL `priority/<x>` label values.

      iex> Prismatic.Milestones.IssueSpec.priorities()
      ["P0", "P1", "P2", "P3"]
  """
  @spec priorities() :: [String.t()]
  def priorities, do: @priorities

  @doc """
  Builds an issue spec from a string- or atom-keyed map.

  Structural problems (unknown enumeration values, malformed lists) are
  recorded in `problems` with a `path` prefix so the validator can report
  them; the struct is still returned.

  ## Examples

      iex> issue = Prismatic.Milestones.IssueSpec.new(%{"key" => "a", "title" => "feat(core): add a"}, "issues[0]")
      iex> {issue.key, issue.kind, issue.priority, issue.problems}
      {"a", :implementation, "P2", []}

      iex> issue = Prismatic.Milestones.IssueSpec.new(%{key: "b", kind: "party"}, "issues[1]")
      iex> issue.problems
      ["issues[1].kind: unknown value \\"party\\""]

  """
  @spec new(map(), String.t()) :: t()
  def new(attrs, path \\ "issue") when is_map(attrs) do
    {kind, p1} = enum_field(attrs, :kind, @kinds, :implementation, path, [])
    {type, p2} = string_enum_field(attrs, :type, @types, "feat", path, p1)
    {priority, p3} = priority_field(attrs, path, p2)
    {estimate, p4} = integer_field(attrs, :estimate_minutes, path, p3)
    {doctrine, unknown_pillars, p5} = doctrine_field(attrs, path, p4)
    {execution, p6} = execution_field(attrs, path, p5)
    {acceptance, p7} = acceptance_field(attrs, path, p6)

    %__MODULE__{
      key: Attrs.string(Attrs.get(attrs, :key), nil),
      title: Attrs.string(Attrs.get(attrs, :title), nil),
      kind: kind,
      type: type,
      scope_label: Attrs.string(Attrs.get(attrs, :scope_label), nil),
      priority: priority,
      objective: Attrs.string(Attrs.get(attrs, :objective), nil),
      context: Attrs.string(Attrs.get(attrs, :context), nil),
      current_state: Attrs.string(Attrs.get(attrs, :current_state), nil),
      desired_state: Attrs.string(Attrs.get(attrs, :desired_state), nil),
      scope: scope_field(Attrs.get(attrs, :scope)),
      requires: Attrs.string_list(Attrs.get(attrs, :requires)),
      relates: Attrs.string_list(Attrs.get(attrs, :relates)),
      supersedes: Attrs.string_list(Attrs.get(attrs, :supersedes)),
      discovered_from: Attrs.string(Attrs.get(attrs, :discovered_from), nil),
      decisions: Attrs.string_list(Attrs.get(attrs, :decisions)),
      constraints: Attrs.string_list(Attrs.get(attrs, :constraints)),
      acceptance: acceptance,
      validation: Attrs.string_list(Attrs.get(attrs, :validation)),
      regression: Attrs.string_list(Attrs.get(attrs, :regression)),
      evidence: Attrs.string_list(Attrs.get(attrs, :evidence)),
      risks: Attrs.string_list(Attrs.get(attrs, :risks)),
      doctrine: doctrine,
      unknown_pillars: unknown_pillars,
      execution: execution,
      estimate_minutes: estimate,
      labels: Attrs.string_list(Attrs.get(attrs, :labels)),
      problems: Enum.reverse(p7)
    }
  end

  @doc """
  Returns the GitLab labels the issue projects to: `type/<type>`,
  `scope/<scope_label>` (when set), `priority/<priority>` and any extra labels.

  ## Examples

      iex> Prismatic.Milestones.IssueSpec.gitlab_labels(%Prismatic.Milestones.IssueSpec{type: "fix", scope_label: "core", priority: "P1"})
      ["type/fix", "scope/core", "priority/P1"]

  """
  @spec gitlab_labels(t()) :: [String.t()]
  def gitlab_labels(%__MODULE__{} = issue) do
    scope = if issue.scope_label, do: ["scope/#{issue.scope_label}"], else: []
    ["type/#{issue.type}"] ++ scope ++ ["priority/#{issue.priority}"] ++ issue.labels
  end

  @doc """
  Converts the struct back into a plain, JSON-friendly map.

      iex> Prismatic.Milestones.IssueSpec.new(%{"key" => "a", "title" => "A", "priority" => "P2"}) |> Prismatic.Milestones.IssueSpec.to_map() |> Map.take([:key, :priority])
      %{key: "a", priority: "P2"}
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = issue) do
    %{
      key: issue.key,
      title: issue.title,
      kind: issue.kind,
      type: issue.type,
      scope_label: issue.scope_label,
      priority: issue.priority,
      objective: issue.objective,
      context: issue.context,
      current_state: issue.current_state,
      desired_state: issue.desired_state,
      scope: issue.scope,
      requires: issue.requires,
      relates: issue.relates,
      supersedes: issue.supersedes,
      discovered_from: issue.discovered_from,
      decisions: issue.decisions,
      constraints: issue.constraints,
      acceptance: Enum.map(issue.acceptance, &acceptance_to_map/1),
      validation: issue.validation,
      regression: issue.regression,
      evidence: issue.evidence,
      risks: issue.risks,
      doctrine: issue.doctrine,
      execution: issue.execution,
      estimate_minutes: issue.estimate_minutes,
      labels: gitlab_labels(issue),
      problems: issue.problems
    }
  end

  @doc """
  Builds acceptance criteria structs from raw entries. A bare string becomes a
  `:must` criterion without a verification method (the validator flags it).

      iex> {[criterion], []} = Prismatic.Milestones.IssueSpec.acceptance_criteria(["it works"], "issues.a")
      iex> {criterion.priority, criterion.description}
      {:must, "it works"}
  """
  @spec acceptance_criteria(term(), String.t()) :: {[AcceptanceCriteria.t()], [String.t()]}
  def acceptance_criteria(raw, path) do
    raw
    |> Attrs.list()
    |> Enum.with_index()
    |> Enum.reduce({[], []}, fn {entry, index}, {acc, problems} ->
      entry_path = "#{path}.acceptance[#{index}]"

      case build_criterion(entry, entry_path) do
        {:ok, criterion} -> {[criterion | acc], problems}
        {:error, problem} -> {acc, [problem | problems]}
      end
    end)
    |> then(fn {criteria, problems} -> {Enum.reverse(criteria), problems} end)
  end

  @doc """
  Serialises an acceptance criterion.

  ## Examples

      iex> Prismatic.Milestones.IssueSpec.acceptance_to_map(%AIAD.ExecutionPlan.AcceptanceCriteria{priority: :must, description: "d", verification_method: "mix test", success_criteria: %{}})
      %{priority: :must, description: "d", verification: "mix test"}

  """
  @spec acceptance_to_map(AcceptanceCriteria.t()) :: map()
  def acceptance_to_map(%AcceptanceCriteria{} = criterion) do
    %{
      priority: criterion.priority,
      description: criterion.description,
      verification: criterion.verification_method
    }
  end

  # -- private field builders --------------------------------------------------

  defp build_criterion(entry, _path) when is_binary(entry) do
    {:ok,
     %AcceptanceCriteria{
       priority: :must,
       description: String.trim(entry),
       verification_method: nil
     }}
  end

  defp build_criterion(entry, path) when is_map(entry) do
    case Attrs.enum(Attrs.get(entry, :priority), @priority_atoms, :must) do
      {:ok, priority} ->
        verification =
          Attrs.string(
            Attrs.get(entry, :verification) || Attrs.get(entry, :verification_method),
            nil
          )

        {:ok,
         %AcceptanceCriteria{
           priority: priority,
           description: Attrs.string(Attrs.get(entry, :description), ""),
           verification_method: verification,
           success_criteria: Attrs.map(Attrs.get(entry, :success_criteria))
         }}

      {:error, value} ->
        {:error, "#{path}.priority: unknown value #{inspect(value)}"}
    end
  end

  defp build_criterion(entry, path),
    do: {:error, "#{path}: expected a string or a map, got #{inspect(entry)}"}

  defp acceptance_field(attrs, path, problems) do
    {criteria, new_problems} = acceptance_criteria(Attrs.get(attrs, :acceptance), path)
    {criteria, Enum.reverse(new_problems) ++ problems}
  end

  defp enum_field(attrs, key, allowed, default, path, problems) do
    case Attrs.enum(Attrs.get(attrs, key), allowed, default) do
      {:ok, value} -> {value, problems}
      {:error, value} -> {default, ["#{path}.#{key}: unknown value #{inspect(value)}" | problems]}
    end
  end

  defp string_enum_field(attrs, key, allowed, default, path, problems) do
    value = Attrs.string(Attrs.get(attrs, key), default)

    if value in allowed do
      {value, problems}
    else
      {default, ["#{path}.#{key}: unknown value #{inspect(value)}" | problems]}
    end
  end

  defp priority_field(attrs, path, problems) do
    raw = Attrs.string(Attrs.get(attrs, :priority), "P2")
    normalized = String.upcase(raw)

    if normalized in @priorities do
      {normalized, problems}
    else
      {"P2", ["#{path}.priority: unknown value #{inspect(raw)}" | problems]}
    end
  end

  defp integer_field(attrs, key, path, problems) do
    case Attrs.integer(Attrs.get(attrs, key), nil) do
      {:ok, value} when is_nil(value) or value > 0 -> {value, problems}
      {:ok, value} -> {nil, ["#{path}.#{key}: must be positive, got #{value}" | problems]}
      {:error, value} -> {nil, ["#{path}.#{key}: not an integer #{inspect(value)}" | problems]}
    end
  end

  defp doctrine_field(attrs, _path, problems) do
    case Attrs.get(attrs, :doctrine) do
      nil ->
        {nil, [], problems}

      raw ->
        Doctrine.parse(raw)
        |> then(fn {declaration, unknown} -> {declaration, unknown, problems} end)
    end
  end

  defp execution_field(attrs, path, problems) do
    raw = Attrs.map(Attrs.get(attrs, :execution))

    case Attrs.integer(Attrs.get(raw, :autonomy), nil) do
      {:ok, autonomy} when is_nil(autonomy) or autonomy in 0..3 ->
        {%{capabilities: Attrs.string_list(Attrs.get(raw, :capabilities)), autonomy: autonomy},
         problems}

      {:ok, autonomy} ->
        {%{capabilities: Attrs.string_list(Attrs.get(raw, :capabilities)), autonomy: nil},
         ["#{path}.execution.autonomy: must be 0..3, got #{autonomy}" | problems]}

      {:error, value} ->
        {%{capabilities: Attrs.string_list(Attrs.get(raw, :capabilities)), autonomy: nil},
         ["#{path}.execution.autonomy: not an integer #{inspect(value)}" | problems]}
    end
  end

  defp scope_field(raw) do
    raw = Attrs.map(raw)

    %{
      included: Attrs.string_list(Attrs.get(raw, :included)),
      excluded: Attrs.string_list(Attrs.get(raw, :excluded))
    }
  end
end
