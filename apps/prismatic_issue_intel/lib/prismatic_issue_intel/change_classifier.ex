defmodule PrismaticIssueIntel.ChangeClassifier do
  @moduledoc """
  Detects change class from issue metadata and proposes AI execution hints.

  Inspired by `scripts/gitl-create-issue.sh` change-class detection. Maps
  issue_type + title patterns to one of the conventional commit prefixes,
  then derives sensible defaults for `autonomous_execution` constraints
  and `validation_commands`.

  ## Public API

    * `classify/1` — issue → `t()` with class + suggestions
    * `classes/0` — list of supported change classes

  Per fork-point #4: bash thin wrapper preserved forever; this Elixir
  classifier provides the same hints inside the umbrella for testability +
  programmatic access.

  ## Failure modes

  None — `classify/1` is total. When inputs are sparse, conservative
  defaults are returned (autonomous_execution forbidden, no validation
  commands).
  """

  alias PrismaticIssueIntel.Issue

  @typedoc "Result of classification."
  @type t :: %{
          class: change_class(),
          autonomous_execution: Issue.autonomous_execution_t(),
          validation_commands: [String.t()],
          rationale: String.t()
        }

  @typedoc "Conventional commit-style change classes."
  @type change_class ::
          :feat
          | :fix
          | :refactor
          | :perf
          | :build
          | :ci
          | :style
          | :test
          | :revert
          | :docs
          | :security
          | :chore

  @classes [
    :feat,
    :fix,
    :refactor,
    :perf,
    :build,
    :ci,
    :style,
    :test,
    :revert,
    :docs,
    :security,
    :chore
  ]

  @doc "Returns the supported change classes."
  @spec classes() :: [change_class()]
  def classes, do: @classes

  @doc """
  Classify an Issue and produce AI execution hints.

  Logic precedence:
    1. `issue_type: :doctrine_drift` → `:refactor`
    2. `issue_type: :incident` → `:fix`
    3. `issue_type: :feature` → `:feat`
    4. `issue_type: :refactor` → `:refactor`
    5. `issue_type: :infrastructure` → `:build`
    6. `issue_type: :bug` + title contains "security|CWE|OWASP" → `:security`
    7. `issue_type: :bug` + title contains "perf|latency|throughput" → `:perf`
    8. `issue_type: :bug` (default) → `:fix`
    9. fallback → `:chore`
  """
  @spec classify(Issue.t()) :: t()
  def classify(%Issue{} = issue) do
    class = detect_class(issue)
    title = issue.title || ""
    affected = issue.affected_modules || []

    %{
      class: class,
      autonomous_execution: autonomous_for(class, issue.severity, affected, title),
      validation_commands: commands_for(class, affected),
      rationale: rationale_for(class, issue)
    }
  end

  # ── Class detection ───────────────────────────────────────────────

  @spec detect_class(Issue.t()) :: change_class()
  defp detect_class(%Issue{issue_type: type, title: title}) when is_binary(title) do
    cond do
      type == :doctrine_drift -> :refactor
      type == :incident -> :fix
      type == :feature -> :feat
      type == :refactor -> :refactor
      type == :infrastructure -> :build
      type == :bug and security_title?(title) -> :security
      type == :bug and perf_title?(title) -> :perf
      type == :bug -> :fix
      true -> :chore
    end
  end

  defp detect_class(%Issue{issue_type: type}) do
    case type do
      :feature -> :feat
      :refactor -> :refactor
      :infrastructure -> :build
      :bug -> :fix
      :incident -> :fix
      :doctrine_drift -> :refactor
      _ -> :chore
    end
  end

  defp security_title?(title) do
    Regex.match?(~r/security|CWE|OWASP|auth\b|injection|XSS|CSRF/i, title)
  end

  defp perf_title?(title) do
    Regex.match?(~r/perf|latency|throughput|slow|memory leak|N\+1/i, title)
  end

  # ── autonomous_execution ──────────────────────────────────────────

  @spec autonomous_for(change_class(), Issue.severity_t() | nil, [map()], String.t()) ::
          Issue.autonomous_execution_t()
  defp autonomous_for(:security, _sev, _affected, _title) do
    %{
      safe_for_autonomous_implementation: false,
      requires_human_review: true,
      requires_production_validation: true,
      requires_migration_supervision: false
    }
  end

  defp autonomous_for(class, severity, affected, title) do
    big_change = length(affected) >= 5
    p0_or_p1 = severity in [:p0, :p1]
    migration_keywords = Regex.match?(~r/migration|schema|database|ecto/i, title)

    %{
      safe_for_autonomous_implementation:
        class in [:fix, :test, :docs, :style, :chore] and not p0_or_p1 and not big_change,
      requires_human_review: class != :docs,
      requires_production_validation: p0_or_p1 or class in [:perf, :build, :ci],
      requires_migration_supervision: migration_keywords or class in [:build]
    }
  end

  # ── validation_commands ──────────────────────────────────────────

  @spec commands_for(change_class(), [map()]) :: [String.t()]
  defp commands_for(class, affected_modules) do
    base = base_commands_for(class)
    targeted = targeted_commands(affected_modules)
    Enum.uniq(base ++ targeted)
  end

  defp base_commands_for(:fix),
    do: [
      "mix test --only regression",
      "mix credo --strict",
      "mix check.doctrines --pillar zero,seal,nmnd,tach --changed"
    ]

  defp base_commands_for(:security),
    do: [
      "mix test --only security",
      "mix check.doctrines --pillar seal,nmnd --changed",
      "mix sobelow"
    ]

  defp base_commands_for(:perf),
    do: [
      "mix test --only performance",
      "mix profile.cprof",
      "mix check.doctrines --pillar perf --changed"
    ]

  defp base_commands_for(:refactor),
    do: [
      "mix compile --warnings-as-errors",
      "mix credo --strict",
      "mix dialyzer"
    ]

  defp base_commands_for(:feat),
    do: [
      "mix test",
      "mix compile --warnings-as-errors",
      "mix credo --strict"
    ]

  defp base_commands_for(:build),
    do: [
      "mix deps.get",
      "mix compile --warnings-as-errors",
      "mix test"
    ]

  defp base_commands_for(:test),
    do: [
      "mix test",
      "mix coveralls --skip"
    ]

  defp base_commands_for(:docs),
    do: [
      "mix docs",
      "mix check.doctrines --pillar docs,know,nllb --changed"
    ]

  defp base_commands_for(_), do: ["mix compile --warnings-as-errors", "mix test"]

  defp targeted_commands(affected_modules) when is_list(affected_modules) do
    affected_modules
    |> Enum.map(fn m -> file_to_app(m.file) end)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
    |> Enum.flat_map(fn app ->
      [
        "mix test apps/#{app}/test",
        "mix git_trees find \"#{app}\""
      ]
    end)
  end

  defp targeted_commands(_), do: []

  defp file_to_app(file) when is_binary(file) do
    case Regex.run(~r{^apps/([^/]+)/}, file) do
      [_, app] -> app
      _ -> nil
    end
  end

  defp file_to_app(_), do: nil

  # ── Rationale ─────────────────────────────────────────────────────

  @spec rationale_for(change_class(), Issue.t()) :: String.t()
  defp rationale_for(class, %Issue{issue_type: type, severity: severity}) do
    "Classified as `:#{class}` from issue_type=:#{type} severity=#{severity}; " <>
      "autonomous-execution constraints derived per change-class default policy " <>
      "(see ChangeClassifier @moduledoc precedence)."
  end
end
