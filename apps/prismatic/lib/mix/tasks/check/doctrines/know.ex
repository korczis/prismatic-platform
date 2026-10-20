# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Know do
  @moduledoc """
  KNOW (Knowledge Coverage) doctrine enforcement.

  Validates that modules have glossary coverage: the domain segment of a
  module name (`Prismatic.Osint.Foo` -> `osint`) must appear as whole words in
  one of the glossary sources under `apps/prismatic_web/lib/**/glossary*`.
  A multi-word segment matches its words written together or apart:
  `ThreatIntel` is covered by "ThreatIntel", "threat_intel" or "Threat Intel".
  A substring match counted `ai` as covered by "maintain" and `ui` by "build",
  so most short domains passed without any glossary entry.

  ## Modes

  - `--changed` (staged files): judges only the lib files this commit **adds**,
    one violation per uncovered file. The added set comes from
    `git diff --cached --diff-filter=A`. If git cannot answer, the check raises
    `Mix.Tasks.Check.Doctrines.Helpers.GitCommandError`, because an unknown
    added set means nothing has been checked.
  - Full scan: judges every lib file it is given and reports **one violation
    per uncovered domain**, on the domain's first file, with the domain's file
    count. A full scan used to consult the staged diff as well, which is empty
    outside a commit, so it judged nothing and always passed.

  ## Where it runs

  KNOW is not in `check.precommit`, so it never judges a commit. It runs in
  full-scan jobs (`check.ci`, the advisory `doctrine:enforcement` CI job) and in
  manual runs; the mode is chosen by the runner's `--changed` switch
  (`Mix.Tasks.Check.Doctrines.run/1` passes its parsed options through).

  Files carrying `# KNOW:EXEMPT`, or the policy's glossary opt-outs
  `# KNOW:INTERNAL` and `# KNOW:GLOSSARY_OK`
  (`.aiad/policies/know-knowledge-doctrine.policy.md`), are skipped. The domains
  `web`, `mix`, `tasks` and `test` are always considered covered.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers
  # Defined in helpers.ex next to Helpers.staged_files/0, which raises it too.
  alias Mix.Tasks.Check.Doctrines.Helpers.GitCommandError

  # `--no-color` keeps a user's `color.diff=always` from wrapping each path in
  # escape codes, which would make no added path match.
  @added_args ["diff", "--cached", "--diff-filter=A", "--name-only", "--no-color"]

  @glossary_glob "apps/prismatic_web/lib/**/glossary*"

  # Longest run of glossary words a domain is matched against
  # (`ZeroDowntimeEvolution` is three).
  @max_domain_words 4

  @always_covered ~w(web mix tasks test)

  @typep glossary :: %{sources: non_neg_integer(), terms: MapSet.t(String.t())}

  # Documented KNOW opt-outs that waive glossary coverage. KNOW:EXEMPT is matched
  # by Helpers.exempt?/3; these two are the policy's narrower markers.
  @glossary_opt_outs ["# KNOW:INTERNAL", "# KNOW:GLOSSARY_OK"]

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    if opts[:changed] do
      check_added(files)
    else
      check_all(files)
    end
  end

  # Only new files matter in a commit. The staged-added list is invariant for the
  # whole run, so it is discovered ONCE; it used to be re-spawned per candidate
  # file (~6.9k git subprocesses on a full scan, the N+1 class of #2055).
  #
  # Membership is an exact path match. Substring membership judged a modified root
  # `lib/x.ex` as new whenever an `apps/<app>/lib/x.ex` was added (#2050).
  @spec check_added([String.t()]) :: Helpers.check_result()
  defp check_added(files) do
    added = staged_added_paths()

    new_modules =
      files
      |> Helpers.lib_files_only()
      |> Enum.filter(&MapSet.member?(added, &1))

    if new_modules == [] do
      :ok
    else
      glossary = glossary_terms()

      new_modules
      |> Enum.flat_map(fn file ->
        case module_domain(file) do
          {:ok, domain} -> file_violation(file, domain, glossary)
          :skip -> []
        end
      end)
      |> Helpers.to_result()
    end
  end

  # A full scan judges every module it is given. Reporting per domain rather than
  # per file keeps one missing glossary topic from producing hundreds of lines.
  @spec check_all([String.t()]) :: Helpers.check_result()
  defp check_all(files) do
    domains =
      files
      |> Helpers.lib_files_only()
      |> Enum.flat_map(fn file ->
        case module_domain(file) do
          {:ok, domain} -> [{domain, file}]
          :skip -> []
        end
      end)

    if domains == [] do
      :ok
    else
      glossary = glossary_terms()

      domains
      |> Enum.reject(fn {domain, _file} -> covered?(domain, glossary) end)
      |> Enum.group_by(fn {domain, _file} -> domain end, fn {_domain, file} -> file end)
      |> Enum.sort()
      |> Enum.map(fn {domain, domain_files} ->
        domain_violation(domain, domain_files, glossary)
      end)
      |> Helpers.to_result()
    end
  end

  @spec staged_added_paths() :: MapSet.t(String.t())
  defp staged_added_paths do
    case System.cmd("git", @added_args, stderr_to_stdout: true) do
      {output, 0} ->
        output |> String.split("\n", trim: true) |> MapSet.new()

      {output, status} ->
        raise GitCommandError,
          command: Enum.join(["git" | @added_args], " "),
          exit_status: status,
          output: output
    end
  end

  @spec module_domain(String.t()) :: {:ok, String.t()} | :skip
  defp module_domain(file) do
    content = Helpers.read_file(file)

    with false <- Helpers.exempt?(content, file, :know),
         false <- Enum.any?(@glossary_opt_outs, &Helpers.has_marker?(content, &1)),
         [_, module_name] <- Regex.run(~r/defmodule\s+([A-Z][A-Za-z0-9.]+)/, content),
         # A single-segment module (`defmodule Foo`) has no domain segment to judge.
         [_root, segment | _] <- String.split(module_name, ".") do
      {:ok, String.downcase(segment)}
    else
      _ -> :skip
    end
  end

  # Read once per run: the glossary sources are ~300 KB, and reading and
  # downcasing them per module turned a full scan into gigabytes of work.
  # A source that cannot be read contributes no words, so the domains it would
  # have covered are reported as uncovered: the failure shows up as violations,
  # never as a pass.
  #
  # The terms are every run of 1..@max_domain_words consecutive glossary words,
  # concatenated. A domain is a downcased module segment (letters and digits
  # only), so membership is a whole-word match for a one-word domain and a
  # match of the same words in sequence for a CamelCase one.
  #
  # When no source matches the glob (the glob is relative to the cwd, so a run
  # outside the umbrella root finds none) the violations say so, instead of
  # reading as real gaps.
  @spec glossary_terms() :: glossary()
  defp glossary_terms do
    paths = Path.wildcard(@glossary_glob)

    terms =
      paths
      |> Enum.flat_map(fn path ->
        case File.read(path) do
          {:ok, content} -> content |> words() |> joined_runs([])
          {:error, _reason} -> []
        end
      end)
      |> MapSet.new()

    %{sources: length(paths), terms: terms}
  end

  # Splits on anything but letters and digits, and on a lower-to-upper case
  # change, so "ThreatIntel", "threat_intel" and "Threat Intel" give the same
  # words.
  @spec words(String.t()) :: [String.t()]
  defp words(text) do
    text
    |> String.replace(~r/([a-z0-9])([A-Z])/, "\\1 \\2")
    |> String.downcase()
    |> String.split(~r/[^a-z0-9]+/, trim: true)
  end

  @spec joined_runs([String.t()], [String.t()]) :: [String.t()]
  defp joined_runs([], acc), do: acc

  defp joined_runs([_ | rest] = words, acc) do
    runs = words |> Enum.take(@max_domain_words) |> Enum.scan(&(&2 <> &1))
    joined_runs(rest, runs ++ acc)
  end

  @spec covered?(String.t(), glossary()) :: boolean()
  defp covered?(domain, glossary) do
    domain in @always_covered or MapSet.member?(glossary.terms, domain)
  end

  @spec missing_sources_note(glossary()) :: String.t()
  defp missing_sources_note(%{sources: 0}),
    do: " No glossary source matched #{@glossary_glob} from #{File.cwd!()}."

  defp missing_sources_note(_glossary), do: ""

  @spec file_violation(String.t(), String.t(), glossary()) :: [Helpers.violation()]
  defp file_violation(file, domain, glossary) do
    if covered?(domain, glossary) do
      []
    else
      [
        Helpers.violation(
          file,
          "MISSING_GLOSSARY",
          "New module in '#{domain}' domain without glossary coverage." <>
            missing_sources_note(glossary),
          :know
        )
      ]
    end
  end

  @spec domain_violation(String.t(), [String.t()], glossary()) :: Helpers.violation()
  defp domain_violation(domain, domain_files, glossary) do
    [first | _] = Enum.sort(domain_files)

    Helpers.violation(
      first,
      "MISSING_GLOSSARY",
      "Domain '#{domain}' has #{length(domain_files)} module file(s) and no glossary coverage." <>
        missing_sources_note(glossary),
      :know
    )
  end
end
