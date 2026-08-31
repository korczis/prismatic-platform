defmodule Prismatic.Milestones.Execution.Specification do
  @moduledoc """
  The provider-neutral execution specification for one issue.

  Everything an executor — Claude Code, Codex, Gemini, a local model or a
  human — needs to work on an issue without the conversation that produced
  it: goal, context, scope, constraints, dependencies, acceptance criteria,
  validation, evidence requirements, doctrine applicability, required
  capabilities, autonomy level, done condition and provenance.

  It is **derived**, never stored: `build/3` composes it from the canonical
  milestone spec and the issue's `Prismatic.Milestones.Execution.Requirement`
  at hand-off time. Every field is a plain JSON value. The only place a
  runtime may put its own data is `extensions.provider_specific`, which the
  planning plane never reads; nothing else in the contract names a provider,
  a model or a vendor tool.

  `to_handoff_request/2` embeds the specification in an AIBridge handoff
  request (`Prismatic.AIBridge.Schemas.handoff_request/0`), so every
  `Prismatic.AIBridge.Provider` receives the same contract. The fixture
  `apps/prismatic/test/fixtures/milestones/execution_specification.json`
  pins the shape; `test/prismatic/milestones/execution/specification_test.exs`
  is the polyglot contract test.
  """

  alias Prismatic.AIBridge.{ID, Schemas}
  alias Prismatic.Milestones.{Doctrine, Execution, IssueSpec, Spec}

  @schema_version 1

  # Handoff intent per issue kind. Decisions never become a handoff.
  @intent_by_kind %{
    implementation: :implement,
    infrastructure: :implement,
    documentation: :implement,
    investigation: :analyze,
    validation: :verify
  }

  @done_condition [
    "Every `must` acceptance criterion is verified by its stated method",
    "Every validation command exits 0 on the final revision",
    "Evidence is recorded in the GitLab issue's Completion Report",
    "The GitLab issue is closed by a reviewer, not by the executor"
  ]

  @type t :: %__MODULE__{
          schema_version: pos_integer(),
          milestone: %{key: String.t() | nil, title: String.t() | nil, revision: pos_integer()},
          issue: map(),
          goal: String.t() | nil,
          context: %{
            summary: String.t() | nil,
            current_state: String.t() | nil,
            desired_state: String.t() | nil
          },
          scope: IssueSpec.scope(),
          constraints: [String.t()],
          dependencies: %{
            requires: [String.t()],
            decisions: [map()],
            discovered_from: String.t() | nil
          },
          acceptance_criteria: [map()],
          validation: [String.t()],
          regression: [String.t()],
          evidence_requirements: [String.t()],
          doctrine: map(),
          capabilities: [atom()],
          unknown_capabilities: [String.t()],
          autonomy: 0..3,
          human_required: boolean(),
          done_condition: [String.t()],
          provenance: map(),
          extensions: %{provider_specific: map()}
        }

  defstruct schema_version: @schema_version,
            milestone: %{key: nil, title: nil, revision: 1},
            issue: %{},
            goal: nil,
            context: %{summary: nil, current_state: nil, desired_state: nil},
            scope: %{included: [], excluded: []},
            constraints: [],
            dependencies: %{requires: [], decisions: [], discovered_from: nil},
            acceptance_criteria: [],
            validation: [],
            regression: [],
            evidence_requirements: [],
            doctrine: %{universal: [], applicable: [], not_applicable: %{}, unclassified: []},
            capabilities: [],
            unknown_capabilities: [],
            autonomy: 0,
            human_required: false,
            done_condition: @done_condition,
            provenance: %{},
            extensions: %{provider_specific: %{}}

  @doc """
  The specification schema version.

      iex> Prismatic.Milestones.Execution.Specification.schema_version()
      1
  """
  @spec schema_version() :: pos_integer()
  def schema_version, do: @schema_version

  @doc """
  Builds the specification for `issue` inside `spec`. The requirement is
  derived with `Prismatic.Milestones.Execution.requirement/2` unless given.
  Options: `:provider_specific` — an opaque map stored under
  `extensions.provider_specific`, never read by the planning plane.

  ## Examples

      iex> spec = %Prismatic.Milestones.Spec{key: "m", title: "M", doctrine: %{universal: [:zero], applicable: [], not_applicable: %{}}}
      iex> issue = %Prismatic.Milestones.IssueSpec{key: "a", title: "A", objective: "do a", requires: ["b"]}
      iex> es = Prismatic.Milestones.Execution.Specification.build(spec, issue)
      iex> {es.goal, es.dependencies.requires, es.capabilities, es.autonomy, es.milestone.key}
      {"do a", ["b"], [:implement, :modify_repository], 1, "m"}

  """
  @spec build(Spec.t(), IssueSpec.t(), keyword()) :: t()
  def build(%Spec{} = spec, %IssueSpec{} = issue, opts \\ []) do
    requirement =
      Keyword.get_lazy(opts, :requirement, fn -> Execution.requirement(spec, issue) end)

    applicability = Doctrine.resolve(spec.doctrine, issue.doctrine)

    %__MODULE__{
      milestone: %{key: spec.key, title: spec.title, revision: Spec.revision(spec)},
      issue: %{
        key: issue.key,
        title: issue.title,
        kind: issue.kind,
        type: issue.type,
        priority: issue.priority,
        estimate_minutes: issue.estimate_minutes
      },
      goal: issue.objective,
      context: %{
        summary: issue.context,
        current_state: issue.current_state,
        desired_state: issue.desired_state
      },
      scope: issue.scope,
      constraints: issue.constraints,
      dependencies: %{
        requires: issue.requires,
        decisions: Enum.map(issue.decisions, &decision_entry(spec, &1)),
        discovered_from: issue.discovered_from
      },
      acceptance_criteria: Enum.map(issue.acceptance, &IssueSpec.acceptance_to_map/1),
      validation: validation_commands(issue, applicability),
      regression: issue.regression,
      evidence_requirements: issue.evidence,
      doctrine: doctrine_entry(applicability),
      capabilities: requirement.capabilities,
      unknown_capabilities: requirement.unknown_capabilities,
      autonomy: requirement.autonomy,
      human_required: requirement.human_required,
      done_condition: @done_condition,
      provenance: %{
        spec_key: spec.key,
        spec_revision: Spec.revision(spec),
        spec_source: spec.metadata[:source],
        issue_key: issue.key,
        discovered_from: issue.discovered_from
      },
      extensions: %{provider_specific: Keyword.get(opts, :provider_specific, %{})}
    }
  end

  @doc """
  The handoff intent for the specification, or `:error` for work that needs
  a human (decisions).

  ## Examples

      iex> Prismatic.Milestones.Execution.Specification.intent(%Prismatic.Milestones.Execution.Specification{issue: %{kind: :validation}})
      {:ok, :verify}
      iex> Prismatic.Milestones.Execution.Specification.intent(%Prismatic.Milestones.Execution.Specification{issue: %{kind: :decision}, human_required: true})
      :error

  """
  @spec intent(t()) :: {:ok, Prismatic.AIBridge.Handoff.intent()} | :error
  def intent(%__MODULE__{human_required: true}), do: :error

  def intent(%__MODULE__{issue: %{kind: kind}}) do
    case Map.fetch(@intent_by_kind, kind) do
      {:ok, intent} -> {:ok, intent}
      :error -> :error
    end
  end

  @doc """
  The specification as a plain map with atom keys (what `--format json`
  prints).

  ## Examples

      iex> es = %Prismatic.Milestones.Execution.Specification{goal: "g"}
      iex> Prismatic.Milestones.Execution.Specification.to_map(es) |> Map.take([:goal, :schema_version])
      %{goal: "g", schema_version: 1}

  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = specification), do: Map.from_struct(specification)

  @doc """
  The specification as a JSON-ready, string-keyed payload — the form that
  crosses the provider boundary.

  ## Examples

      iex> es = %Prismatic.Milestones.Execution.Specification{goal: "g", capabilities: [:implement]}
      iex> payload = Prismatic.Milestones.Execution.Specification.to_payload(es)
      iex> {payload["goal"], payload["capabilities"], payload["extensions"]}
      {"g", ["implement"], %{"provider_specific" => %{}}}

  """
  @spec to_payload(t()) :: Prismatic.AIBridge.Provider.payload()
  def to_payload(%__MODULE__{} = specification) do
    specification |> to_map() |> Jason.encode!() |> Jason.decode!()
  end

  @doc """
  Wraps the specification in an AIBridge handoff request that validates
  against `Prismatic.AIBridge.Schemas.handoff_request/0` and carries no
  provider identity beyond the addressed participant. Options: `:to`
  (participant id, default `"executor"`), `:handoff_id`, `:mission_id`
  (default `"milestone:<key>"`), `:correlation_id`, `:attempt`.

  Returns `{:error, :human_required}` for a decision issue: it is never
  handed to an executor.

  ## Examples

      iex> es = %Prismatic.Milestones.Execution.Specification{milestone: %{key: "m", title: "M", revision: 2}, issue: %{kind: :investigation}}
      iex> {:ok, request} = Prismatic.Milestones.Execution.Specification.to_handoff_request(es, handoff_id: "h1", correlation_id: "c1")
      iex> {request["intent"], request["mission_id"], request["to"], request["specification"]["milestone"]}
      {"analyze", "milestone:m", %{"participant_id" => "executor", "type" => "executor"}, %{"key" => "m", "title" => "M", "revision" => 2}}

      iex> es = %Prismatic.Milestones.Execution.Specification{issue: %{kind: :decision}, human_required: true}
      iex> Prismatic.Milestones.Execution.Specification.to_handoff_request(es)
      {:error, :human_required}

  """
  @spec to_handoff_request(t(), keyword()) ::
          {:ok, Prismatic.AIBridge.Provider.payload()} | {:error, :human_required}
  def to_handoff_request(%__MODULE__{} = specification, opts \\ []) do
    case intent(specification) do
      :error ->
        {:error, :human_required}

      {:ok, intent} ->
        {:ok,
         %{
           "schema_version" => Schemas.version(),
           "handoff_id" => Keyword.get_lazy(opts, :handoff_id, &ID.generate/0),
           "mission_id" =>
             Keyword.get(opts, :mission_id, "milestone:#{specification.milestone.key}"),
           "intent" => Atom.to_string(intent),
           "attempt" => Keyword.get(opts, :attempt, 1),
           "from" => %{"participant_id" => "prismatic-milestones", "type" => "orchestrator"},
           "to" => %{
             "participant_id" => to_string(Keyword.get(opts, :to, "executor")),
             "type" => "executor"
           },
           "correlation" => %{
             "correlation_id" => Keyword.get_lazy(opts, :correlation_id, &ID.generate/0),
             "causation_id" => nil
           },
           "specification" => to_payload(specification)
         }}
    end
  end

  # -- private ------------------------------------------------------------------

  defp decision_entry(spec, id) do
    case Spec.decision(spec, id) do
      nil -> %{id: id, status: :unknown, decision: nil}
      decision -> %{id: id, status: decision.status, decision: decision.decision}
    end
  end

  defp validation_commands(issue, applicability) do
    doctrine = Enum.map(Doctrine.validation_commands(applicability), &elem(&1, 1))
    Enum.uniq(issue.validation ++ doctrine)
  end

  defp doctrine_entry(applicability) do
    %{
      universal: pillars_with(applicability, :universal),
      applicable: pillars_with(applicability, :applicable),
      not_applicable:
        applicability
        |> Enum.flat_map(fn
          {pillar, {:not_applicable, rationale}} -> [{pillar, rationale}]
          _other -> []
        end)
        |> Map.new(),
      unclassified: Doctrine.unclassified(applicability)
    }
  end

  defp pillars_with(applicability, class) do
    applicability
    |> Enum.filter(fn {_pillar, value} -> value == class end)
    |> Enum.map(&elem(&1, 0))
    |> Enum.sort()
  end
end
