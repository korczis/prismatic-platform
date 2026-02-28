defmodule Prismatic.GitLab.CommitAnalyzer do
  @moduledoc """
  Stateless commit message analysis for GitLab integration.

  Parses conventional commit messages, extracts issue references,
  classifies commit types, and estimates time spent using a
  three-signal model.

  ## Usage

      iex> CommitAnalyzer.analyze("fix(auth): resolve token refresh #123")
      %{
        type: :fix,
        scope: "auth",
        issue_refs: [%{iid: 123, action: :references, raw: "#123"}],
        breaking: false
      }

      iex> CommitAnalyzer.estimate_minutes(45, :fix, 120)
      45

      iex> CommitAnalyzer.format_duration(150)
      "2h30m"
  """

  @type commit_type ::
          :feat | :fix | :refactor | :test | :docs | :perf | :chore | :ci | :style | :other

  @type issue_reference :: %{
          iid: pos_integer(),
          action: :references | :fixes | :closes | :implements | :relates_to,
          raw: String.t()
        }

  @type analysis :: %{
          type: commit_type(),
          scope: String.t() | nil,
          issue_refs: [issue_reference()],
          breaking: boolean()
        }

  @commit_type_patterns [
    {:feat, ~r/^feat(\(.+?\))?[!]?:/},
    {:fix, ~r/^fix(\(.+?\))?[!]?:/},
    {:refactor, ~r/^refactor(\(.+?\))?[!]?:/},
    {:test, ~r/^test(\(.+?\))?[!]?:/},
    {:docs, ~r/^docs(\(.+?\))?[!]?:/},
    {:perf, ~r/^perf(\(.+?\))?[!]?:/},
    {:chore, ~r/^chore(\(.+?\))?[!]?:/},
    {:ci, ~r/^ci(\(.+?\))?[!]?:/},
    {:style, ~r/^style(\(.+?\))?[!]?:/}
  ]

  @scope_pattern ~r/^\w+\(([^)]+)\)/

  @issue_patterns [
    {~r/(?:fixes|fix|fixed)\s+#(\d+)/i, :fixes},
    {~r/(?:closes|close|closed)\s+#(\d+)/i, :closes},
    {~r/(?:implements|implement|implemented)\s+#(\d+)/i, :implements},
    {~r/(?:resolves|resolve|resolved)\s+#(\d+)/i, :closes},
    {~r/(?:relates?\s+to|related\s+to)\s+#(\d+)/i, :relates_to},
    {~r/(?:re|ref|see)\s+#(\d+)/i, :references},
    {~r/(?:^|[\s,;(])#(\d+)(?:[\s,;).]|$)/, :references}
  ]

  @type_multipliers %{
    feat: 1.0,
    fix: 0.8,
    refactor: 1.2,
    test: 0.7,
    docs: 0.5,
    perf: 1.3,
    chore: 0.3,
    ci: 0.4,
    style: 0.3,
    other: 0.6
  }

  @action_priority [:closes, :fixes, :implements, :relates_to, :references]

  # --- Public API ---

  @doc """
  Analyze a commit message and extract structured metadata.
  """
  @spec analyze(String.t()) :: analysis()
  def analyze(message) when is_binary(message) do
    %{
      type: parse_type(message),
      scope: parse_scope(message),
      issue_refs: extract_issue_references(message),
      breaking: breaking_change?(message)
    }
  end

  @doc """
  Parse commit type from conventional commit message.
  """
  @spec parse_type(String.t()) :: commit_type()
  def parse_type(message) when is_binary(message) do
    trimmed = String.trim(message)

    Enum.find_value(@commit_type_patterns, :other, fn {type, pattern} ->
      if Regex.match?(pattern, trimmed), do: type
    end)
  end

  @doc """
  Parse scope from conventional commit message.
  """
  @spec parse_scope(String.t()) :: String.t() | nil
  def parse_scope(message) when is_binary(message) do
    case Regex.run(@scope_pattern, String.trim(message)) do
      [_, scope] -> scope
      _ -> nil
    end
  end

  @doc """
  Extract issue references from commit message.

  Supports patterns:
  - `fixes #123`, `fix #123`, `fixed #123`
  - `closes #123`, `close #123`, `closed #123`
  - `implements #123`
  - `resolves #123`
  - `relates to #123`, `related to #123`
  - `re #123`, `ref #123`, `see #123`
  - bare `#123`

  When the same issue is referenced multiple times, the strongest
  action is kept (closes > fixes > implements > relates_to > references).
  """
  @spec extract_issue_references(String.t()) :: [issue_reference()]
  def extract_issue_references(message) when is_binary(message) do
    @issue_patterns
    |> Enum.flat_map(fn {regex, action} ->
      Regex.scan(regex, message)
      |> Enum.map(fn match ->
        iid_str = List.last(match)
        raw = hd(match)

        %{
          iid: String.to_integer(iid_str),
          action: action,
          raw: String.trim(raw)
        }
      end)
    end)
    |> deduplicate_by_priority()
  end

  @doc """
  Check if commit message indicates a breaking change.
  """
  @spec breaking_change?(String.t()) :: boolean()
  def breaking_change?(message) when is_binary(message) do
    String.contains?(message, "BREAKING CHANGE") or
      Regex.match?(~r/^\w+(\(.+?\))?!:/, String.trim(message))
  end

  @doc """
  Estimate time in minutes using the three-signal model.

  Takes the maximum of session duration and diff-based estimate
  (adjusted by type multiplier), then rounds to nearest 15 minutes.

  ## Parameters

  - `session_minutes` - Wall clock session duration in minutes
  - `commit_type` - Commit type atom for multiplier lookup
  - `diff_lines` - Number of changed lines in the diff

  ## Returns

  Estimated minutes, always >= 15 and divisible by 15.
  """
  @spec estimate_minutes(non_neg_integer(), commit_type(), non_neg_integer()) ::
          pos_integer()
  def estimate_minutes(session_minutes, commit_type, diff_lines)
      when is_integer(session_minutes) and is_atom(commit_type) and is_integer(diff_lines) do
    diff_base = diff_to_base_minutes(diff_lines)
    multiplier = Map.get(@type_multipliers, commit_type, 0.6)
    diff_estimate = round(diff_base * multiplier)

    raw = max(session_minutes, diff_estimate)
    max(15, round_to_15(raw))
  end

  @doc """
  Estimate time for a single commit (no session context).

  Uses only diff size and type multiplier.
  """
  @spec estimate_commit_minutes(commit_type(), non_neg_integer()) :: pos_integer()
  def estimate_commit_minutes(commit_type, diff_lines) do
    estimate_minutes(0, commit_type, diff_lines)
  end

  @doc """
  Get the diff line count for a commit hash.

  Shells out to `git diff --shortstat` and parses the output.
  """
  @spec diff_line_count(String.t()) :: non_neg_integer()
  def diff_line_count(commit_hash) when is_binary(commit_hash) do
    case System.cmd("git", ["diff", "--shortstat", "#{commit_hash}~1..#{commit_hash}"],
           stderr_to_stdout: true
         ) do
      {output, 0} -> parse_shortstat(output)
      _ -> 0
    end
  end

  @doc """
  Format minutes as a GitLab-compatible duration string.

  ## Examples

      iex> CommitAnalyzer.format_duration(30)
      "30m"

      iex> CommitAnalyzer.format_duration(90)
      "1h30m"

      iex> CommitAnalyzer.format_duration(120)
      "2h"
  """
  @spec format_duration(non_neg_integer()) :: String.t()
  def format_duration(0), do: "0m"

  def format_duration(minutes) when is_integer(minutes) and minutes > 0 do
    hours = div(minutes, 60)
    mins = rem(minutes, 60)

    case {hours, mins} do
      {0, m} -> "#{m}m"
      {h, 0} -> "#{h}h"
      {h, m} -> "#{h}h#{m}m"
    end
  end

  @doc """
  Get type multiplier for a commit type.
  """
  @spec type_multiplier(commit_type()) :: float()
  def type_multiplier(type), do: Map.get(@type_multipliers, type, 0.6)

  @doc """
  Get GitLab labels for a commit type.
  """
  @spec labels_for_type(commit_type()) :: [String.t()]
  def labels_for_type(:feat), do: ["type::feature"]
  def labels_for_type(:fix), do: ["type::bug"]
  def labels_for_type(:docs), do: ["type::documentation"]
  def labels_for_type(:test), do: ["type::testing"]
  def labels_for_type(:refactor), do: ["type::refactoring"]
  def labels_for_type(:perf), do: ["type::performance"]
  def labels_for_type(:ci), do: ["type::ci"]
  def labels_for_type(:style), do: ["type::style"]
  def labels_for_type(_), do: []

  # --- Private ---

  defp diff_to_base_minutes(lines) when lines < 10, do: 5
  defp diff_to_base_minutes(lines) when lines < 50, do: 15
  defp diff_to_base_minutes(lines) when lines < 200, do: 30
  defp diff_to_base_minutes(lines) when lines < 500, do: 60
  defp diff_to_base_minutes(_), do: 90

  defp round_to_15(minutes), do: ceil(minutes / 15) * 15

  defp deduplicate_by_priority(refs) do
    refs
    |> Enum.group_by(& &1.iid)
    |> Enum.map(fn {_iid, group} ->
      Enum.min_by(group, fn ref ->
        Enum.find_index(@action_priority, &(&1 == ref.action)) || 99
      end)
    end)
    |> Enum.sort_by(& &1.iid)
  end

  defp parse_shortstat(output) do
    insertions =
      case Regex.run(~r/(\d+) insertion/, output) do
        [_, n] -> String.to_integer(n)
        _ -> 0
      end

    deletions =
      case Regex.run(~r/(\d+) deletion/, output) do
        [_, n] -> String.to_integer(n)
        _ -> 0
      end

    insertions + deletions
  end
end
