# DOCS:NO_DOCTEST_OK - Scans loaded provider modules and application config; covered by test/prismatic/milestones/execution_test.exs
defmodule Prismatic.Milestones.Execution do
  @moduledoc """
  The execution seam: derives what an issue requires from an executor and
  which configured executors are eligible.

  This module deliberately stops at the boundary. It does not run anything.
  It reuses the collaboration-bus port `Prismatic.AIBridge.Provider`
  (`capabilities/0`, `execute/2`) as the executor contract, so a real Claude
  Code, Codex or local-model adapter plugs in without touching the planning
  plane. The capability vocabulary is the union of
  `Prismatic.LLM.Capabilities` (model-level allow-list, mirrored here because that module
  only defines a type) and the canonical bus vocabulary (`Prismatic.AIBridge.Handoff.intents/0`
  and `Prismatic.AIBridge.Participant.capabilities/0`) already used
  by the AIBridge providers (`:implement`, `:review`, ...). Routing inputs
  the platform cannot measure today (cost, quota, historical performance)
  are not invented: candidates are simply eligible or not, with the missing
  capabilities named.

  Executors are configured, never auto-discovered:

      config :prismatic, Prismatic.Milestones, executors: [MyApp.ClaudeCodeProvider]
  """

  alias Prismatic.AIBridge.Provider
  alias Prismatic.Milestones.{IssueSpec, Spec}
  alias Prismatic.Milestones.Execution.Specification

  # Bus-side vocabulary is derived from the canonical AIBridge lists, never
  # re-typed here: handoff intents plus participant capabilities.
  @bus_capabilities Enum.uniq(
                      Prismatic.AIBridge.Handoff.intents() ++
                        Prismatic.AIBridge.Participant.capabilities()
                    )
  @model_capabilities [
    :chat_completion,
    :structured_output,
    :tool_use,
    :streaming,
    :embeddings,
    :vision,
    :json_mode,
    :fast_draft,
    :high_reasoning,
    :code_review,
    :long_context,
    :local,
    :remote
  ]

  @defaults_by_kind %{
    implementation: [:implement, :modify_repository],
    infrastructure: [:implement, :modify_repository, :execute_tools],
    documentation: [:implement, :modify_repository],
    investigation: [:analyze],
    validation: [:verify, :execute_tools],
    decision: []
  }

  defmodule Requirement do
    @moduledoc "What an issue requires from an executor."

    @type t :: %__MODULE__{
            issue_key: String.t(),
            kind: IssueSpec.kind(),
            capabilities: [atom()],
            unknown_capabilities: [String.t()],
            autonomy: 0..3,
            human_required: boolean(),
            validation: [String.t()]
          }

    defstruct issue_key: nil,
              kind: :implementation,
              capabilities: [],
              unknown_capabilities: [],
              autonomy: 0,
              human_required: false,
              validation: []
  end

  defmodule Candidate do
    @moduledoc "An executor considered for a requirement."

    @type t :: %__MODULE__{
            provider: atom(),
            module: module(),
            capabilities: [atom()],
            missing: [atom()],
            eligible?: boolean()
          }

    defstruct provider: nil, module: nil, capabilities: [], missing: [], eligible?: false
  end

  @doc "The capability vocabulary accepted in specs."
  @spec known_capabilities() :: [atom()]
  def known_capabilities, do: Enum.sort(@bus_capabilities ++ @model_capabilities)

  @doc """
  Capabilities from a spec that are not in the vocabulary (kept as strings).

  ## Examples

      iex> Prismatic.Milestones.Execution.unknown_capabilities(["implement", "telepathy"])
      ["telepathy"]

  """
  @spec unknown_capabilities([String.t()]) :: [String.t()]
  def unknown_capabilities(names) do
    Enum.reject(names, &match?({:ok, _}, lookup(&1)))
  end

  @doc """
  Derives the execution requirement of an issue. Declared capabilities win;
  otherwise defaults by kind apply. The autonomy level is the issue's own or
  the milestone policy's.

  ## Examples

      iex> spec = %Prismatic.Milestones.Spec{execution: %{autonomy: 1, max_parallelism: 1, escalate_on: []}}
      iex> issue = %Prismatic.Milestones.IssueSpec{key: "a", kind: :implementation, execution: %{capabilities: [], autonomy: nil}}
      iex> req = Prismatic.Milestones.Execution.requirement(spec, issue)
      iex> {req.capabilities, req.autonomy, req.human_required}
      {[:implement, :modify_repository], 1, false}

  """
  @spec requirement(Spec.t(), IssueSpec.t()) :: Requirement.t()
  def requirement(%Spec{} = spec, %IssueSpec{} = issue) do
    declared =
      issue.execution.capabilities
      |> Enum.map(&lookup/1)
      |> Enum.flat_map(fn
        {:ok, atom} -> [atom]
        :error -> []
      end)

    capabilities =
      if declared == [], do: Map.fetch!(@defaults_by_kind, issue.kind), else: declared

    %Requirement{
      issue_key: issue.key,
      kind: issue.kind,
      capabilities: capabilities,
      unknown_capabilities: unknown_capabilities(issue.execution.capabilities),
      autonomy: issue.execution.autonomy || spec.execution.autonomy,
      human_required: issue.kind == :decision,
      validation: issue.validation
    }
  end

  @doc """
  Evaluates executors against a requirement. Executors are modules
  implementing `Prismatic.AIBridge.Provider`; anything else is skipped.

  ## Examples

      iex> req = %Prismatic.Milestones.Execution.Requirement{capabilities: [:implement]}
      iex> [c] = Prismatic.Milestones.Execution.candidates(req, [Prismatic.AIBridge.Provider.MockClaude])
      iex> {c.provider, c.eligible?, c.missing}
      {:claude_code, true, []}

  """
  @spec candidates(Requirement.t(), [module()]) :: [Candidate.t()]
  def candidates(%Requirement{} = requirement, executors \\ configured_executors()) do
    executors
    |> Enum.filter(&provider?/1)
    |> Enum.map(fn module ->
      capabilities = module.capabilities()
      missing = Enum.reject(requirement.capabilities, &(&1 in capabilities))

      %Candidate{
        provider: module.provider_name(),
        module: module,
        capabilities: capabilities,
        missing: missing,
        eligible?: missing == []
      }
    end)
    |> Enum.sort_by(&{not &1.eligible?, length(&1.missing), Atom.to_string(&1.provider)})
  end

  @doc """
  Builds the execution plan for a set of issue keys: requirement, candidates,
  the provider-neutral `Prismatic.Milestones.Execution.Specification` and a
  verdict per issue (`:eligible`, `:no_executor`, `:human_required`,
  `:invalid_capabilities`).

  `:invalid_capabilities` wins over executor matching: an issue that names a
  capability the registry does not know is never dispatched, because the
  unknown name is dropped before matching and the issue would otherwise run
  under its kind's default capabilities instead of the declared ones.
  """
  @spec plan(Spec.t(), [String.t()], [module()]) :: %{String.t() => map()}
  def plan(%Spec{} = spec, keys, executors \\ configured_executors()) do
    Map.new(keys, fn key ->
      issue = Spec.issue(spec, key)
      requirement = requirement(spec, issue)
      candidates = candidates(requirement, executors)

      verdict =
        cond do
          requirement.human_required ->
            :human_required

          # A capability the registry does not know is dropped when the
          # requirement is built, so the issue silently falls back to its
          # kind's defaults. Dispatching on defaults the author never declared
          # is permission widening by typo: fail closed and make it visible.
          requirement.unknown_capabilities != [] ->
            :invalid_capabilities

          Enum.any?(candidates, & &1.eligible?) ->
            :eligible

          true ->
            :no_executor
        end

      specification = Specification.build(spec, issue, requirement: requirement)

      {key,
       %{
         requirement: requirement,
         candidates: candidates,
         specification: specification,
         verdict: verdict
       }}
    end)
  end

  @doc "Executor modules from application config (default none)."
  @spec configured_executors() :: [module()]
  def configured_executors do
    :prismatic
    |> Application.get_env(Prismatic.Milestones, [])
    |> Keyword.get(:executors, [])
  end

  @doc """
  True when `module` declares and fully implements the
  `Prismatic.AIBridge.Provider` behaviour. The callback check is the bus
  port's own (`Provider.implemented_by?/1`), so a half-implemented provider
  is rejected here exactly as the orchestrator rejects it.
  """
  @spec provider?(module()) :: boolean()
  def provider?(module) when is_atom(module) do
    Provider.implemented_by?(module) and
      Provider in (module.module_info(:attributes)
                   |> Keyword.get_values(:behaviour)
                   |> List.flatten())
  end

  def provider?(_other), do: false

  # -- private ------------------------------------------------------------------

  defp lookup(name) when is_atom(name),
    do: if(name in known_capabilities(), do: {:ok, name}, else: :error)

  defp lookup(name) when is_binary(name) do
    normalized = name |> String.trim() |> String.downcase()

    case Enum.find(known_capabilities(), &(Atom.to_string(&1) == normalized)) do
      nil -> :error
      atom -> {:ok, atom}
    end
  end

  defp lookup(_other), do: :error
end
