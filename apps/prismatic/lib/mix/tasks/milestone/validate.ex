# DOCS:NO_DOCTEST_OK - Mix task with shell output; covered by test/mix/tasks/milestone/validate_test.exs
defmodule Mix.Tasks.Milestone.Validate do
  @shortdoc "Compile a milestone spec: findings, issue DAG, ready work, autonomy verdict"

  @moduledoc """
  Compiles a milestone specification and reports what is wrong, what is
  ready and whether autonomous execution is allowed.

      mix milestone.validate <key-or-path>
      mix milestone.validate ares-rate-limiting --format json
      mix milestone.validate .aiad/milestones/x.milestone.yaml --strict

  Specs are resolved from `.aiad/milestones/<key>.milestone.yaml` unless a
  path is given. Nothing is sent to GitLab.

  ## Options

    * `--format text|json` — output format (default `text`)
    * `--strict` — also fail when autonomous execution is blocked
    * `--doctrine` — print the resolved doctrine applicability

  ## Exit status

    * `0` — valid (and, with `--strict`, autonomously executable)
    * `1` — findings with `:error` severity (or blocked autonomy with `--strict`)
  """

  use Mix.Task

  alias Mix.Tasks.Milestone.Shared
  alias Prismatic.Milestones.Validation

  @switches [format: :string, strict: :boolean, doctrine: :boolean]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    {opts, positional, invalid} = OptionParser.parse(args, strict: @switches)
    Shared.check_switches!(invalid)
    Shared.bootstrap()
    {spec, _path} = Shared.load!(List.first(positional))
    validation = Prismatic.Milestones.validate(spec)

    case Shared.format!(opts) do
      "json" ->
        Shared.print_json(Validation.to_map(validation))

      _text ->
        Shared.print_validation(validation)

        if Keyword.get(opts, :doctrine, false),
          do: Shared.print_doctrine(validation.milestone_applicability)
    end

    cond do
      not Validation.valid?(validation) ->
        Shared.fail("milestone spec is invalid")

      Keyword.get(opts, :strict, false) and validation.autonomy.verdict == :blocked ->
        Shared.fail("autonomous execution is blocked")

      true ->
        :ok
    end
  end
end
