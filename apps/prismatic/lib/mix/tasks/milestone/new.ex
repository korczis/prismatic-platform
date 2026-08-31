# DOCS:NO_DOCTEST_OK - Mix task writing files; covered by test/mix/tasks/milestone/new_test.exs
defmodule Mix.Tasks.Milestone.New do
  @shortdoc "Scaffold a milestone spec skeleton in .aiad/milestones"

  @moduledoc """
  Writes a commented milestone specification skeleton so a brainstorm
  synthesis can be turned into an executable spec section by section.

      mix milestone.new my-feature --title "My feature"
      mix milestone.new my-feature --title "My feature" --dir tmp/specs

  Refuses to overwrite an existing file. Fill the skeleton in, then run
  `mix milestone.validate my-feature`.
  """

  use Mix.Task

  alias Mix.Tasks.Milestone.Shared
  alias Prismatic.Milestones.Spec.Loader

  @switches [title: :string, dir: :string]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    {opts, positional, invalid} = OptionParser.parse(args, strict: @switches)
    Shared.check_switches!(invalid)
    Shared.bootstrap()

    key =
      case positional do
        [key | _] when byte_size(key) > 0 -> key
        _other -> Mix.raise("usage: mix milestone.new <key> [--title TITLE] [--dir DIR]")
      end

    unless Regex.match?(~r/^[a-z0-9][a-z0-9-]*$/, key) do
      Mix.raise("key must be a lowercase slug (a-z, 0-9, -): #{inspect(key)}")
    end

    dir = Keyword.get(opts, :dir, Loader.spec_dir())
    path = Path.join(dir, key <> ".milestone.yaml")

    if File.exists?(path), do: Mix.raise("refusing to overwrite existing spec: #{path}")

    File.mkdir_p!(dir)
    File.write!(path, skeleton(key, Keyword.get(opts, :title, key)))
    Shared.shell("created #{path}")
    Shared.shell("next: edit it, then `mix milestone.validate #{key}`")
    :ok
  end

  @doc "The skeleton text written by the task."
  @spec skeleton(String.t(), String.t()) :: String.t()
  def skeleton(key, title) do
    """
    # Milestone specification — see docs/architecture/milestones/README.md
    schema_version: 1
    key: #{key}
    title: "#{title}"
    # due_date: 2026-12-31
    intent:
      problem: >
        What is wrong or missing today, in one or two sentences.
      outcome: >
        What must be true when this milestone is done.
    scope:
      included:
        - "Component or capability that is in scope"
      excluded:
        - "What is explicitly out of scope"
    decisions:
      - id: D-001
        question: "The architectural question that had to be answered"
        decision: "What was decided"
        rationale: "Why"
        alternatives:
          - "Rejected alternative and why not"
        status: accepted        # proposed = unresolved, blocks autonomous execution
    assumptions:
      - "Assumption that, if false, changes the plan"
    risks:
      - id: R-001
        description: "What could go wrong"
        mitigation: "How it is contained"
        severity: medium        # low | medium | high
    acceptance:                 # milestone exit criteria — the convergence audit
      - priority: must
        description: "Observable statement that must hold"
        verification: "mix test path/to/test.exs"
    evidence:
      - kind: test_run          # test_run | command_output | gitlab_link | document | benchmark | screenshot | review
        description: "What proves completion"
    doctrine:
      # universal: derived from the pre-commit alias unless declared here
      applicable: []            # e.g. [docs, otel]
      not_applicable: {}        # pillar: "rationale" — every waiver needs a reason
    execution:
      autonomy: 1               # 0 bookkeeping · 1 tactical replanning · 2 scope change (escalate) · 3 intent change (human)
      max_parallelism: 1
      escalate_on:
        - "new production dependency"
    issues:
      - key: first-step
        title: "feat(scope): what this issue delivers"
        kind: implementation    # implementation | investigation | documentation | validation | decision | infrastructure
        type: feat              # GITL type/<type>
        scope_label: core       # GITL scope/<label>
        priority: P2
        objective: "What must become true when this issue is closed"
        context: "Why it exists"
        requires: []            # keys of issues that must be done first
        acceptance:
          - description: "Observable criterion"
            verification: "mix test path/to/test.exs"
        validation:
          - "mix test path/to/test.exs"
        evidence:
          - "Test output"
        execution:
          capabilities: [implement, modify_repository]
      - key: converge
        title: "test(scope): final validation of the milestone"
        kind: validation
        type: test
        scope_label: core
        priority: P1
        objective: "All milestone acceptance criteria hold and evidence is attached"
        requires: [first-step]
        acceptance:
          - description: "Every milestone acceptance criterion verified"
            verification: "mix milestone.inspect #{key} --remote"
    metadata:
      source: "brainstorm synthesis or session-context file"
      revision: 1
      authors: []
    """
  end
end
