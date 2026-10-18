# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
# DOCS:NO_DOC_OK - Mix.Task helper functions with clear names
# DOCS:NO_SPEC_OK - Mix.Task internal helpers
# DOCS:NO_DOCTEST_OK - Functions perform filesystem side effects
defmodule Mix.Tasks.Prismatic.Stats.Validate do
  @moduledoc """
  Validates platform statistics across documentation files against filesystem reality.

  Computes authoritative counts by scanning the filesystem, then compares against
  claims in CLAUDE.md, README.md, AGENTS.md, and additional files in .aiad/ and
  .claude/ directories. Exits non-zero on discrepancies.

  ## Usage

      mix prismatic.stats.validate
      mix prismatic.stats.validate --json
      mix prismatic.stats.validate --fix

  ## Metrics Validated

  - Umbrella apps (dirs in apps/ with mix.exs)
  - AIAD agents (*.agent.md files in .aiad/agents/, recursive)
  - AIAD commands (*.md files in .aiad/commands/)
  - Source files (*.ex in apps/*/lib/, recursive)
  - Test files (*_test.exs in apps/*/test/, recursive)
  - Pre-commit hooks (files in .githooks/pre-commit.d/)

  ## Files Validated

  - CLAUDE.md, README.md, AGENTS.md (root documentation)
  - .aiad/README.md (AIAD standard documentation)
  - .aiad/manifest.toml (AIAD manifest with entity counts)
  - .claude/modules/core/core-platform.md (core platform module)
  - .claude/README.md (Claude intelligence command center)

  ## Exit Codes

  - 0: All claims match filesystem reality
  - 1: One or more discrepancies found
  """

  use Mix.Task

  alias Prismatic.NCLB.Inventory.Discovery

  require Logger

  @shortdoc "Validate platform statistics against filesystem reality"

  @switches [
    json: :boolean,
    fix: :boolean,
    verbose: :boolean
  ]

  @doc_files ~w(CLAUDE.md README.md AGENTS.md .aiad/README.md .aiad/manifest.toml .claude/modules/core/core-platform.md .claude/README.md)

  @type metric_name ::
          :umbrella_apps
          | :aiad_agents
          | :aiad_commands
          | :source_files
          | :test_files
          | :precommit_hooks
  @type claim :: %{file: String.t(), metric: metric_name(), claimed: non_neg_integer()}
  @type discrepancy :: %{
          file: String.t(),
          metric: metric_name(),
          claimed: non_neg_integer(),
          actual: non_neg_integer()
        }

  @impl Mix.Task
  @doc """
  Runs the stats validation task.

  Parses CLI arguments, computes filesystem counts, extracts doc claims,
  compares them, and reports results. Exits with code 1 on discrepancies.

  ## Examples

      iex> Mix.Tasks.Prismatic.Stats.Validate.run([])
      :ok

  """
  @spec run(list(String.t())) :: :ok
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)
    root = root_path()

    actual = compute_actual_counts(root)
    claims = extract_all_claims(root)
    discrepancies = find_discrepancies(actual, claims)

    if Keyword.get(opts, :json) do
      output_json(actual, claims, discrepancies)
    else
      output_human(actual, claims, discrepancies, opts)
    end

    if discrepancies != [] do
      Mix.raise("Stats validation failed: #{length(discrepancies)} discrepancy(ies) found")
    end

    :ok
  end

  # ---------------------------------------------------------------------------
  # Filesystem counting (authoritative source of truth)
  # ---------------------------------------------------------------------------

  @doc """
  Computes authoritative platform counts from the filesystem.

  Returns a map of metric names to their actual integer counts. All counting
  is done via `File.ls!/1` and `Path.wildcard/1` with no application dependency.

  ## Examples

      iex> counts = Mix.Tasks.Prismatic.Stats.Validate.compute_actual_counts("/path/to/project")
      iex> is_integer(counts.umbrella_apps)
      true

  """
  @spec compute_actual_counts(String.t()) :: %{metric_name() => non_neg_integer()}
  def compute_actual_counts(root) do
    %{
      umbrella_apps: count_umbrella_apps(root),
      aiad_agents: count_aiad_agents(root),
      aiad_commands: count_aiad_commands(root),
      source_files: count_source_files(root),
      test_files: count_test_files(root),
      precommit_hooks: count_precommit_hooks(root)
    }
  end

  @doc """
  Counts umbrella applications (directories under apps/ containing mix.exs).

  ## Examples

      iex> count = Mix.Tasks.Prismatic.Stats.Validate.count_umbrella_apps("/path/to/project")
      iex> is_integer(count) and count >= 0
      true

  """
  @spec count_umbrella_apps(String.t()) :: non_neg_integer()
  def count_umbrella_apps(root) do
    apps_dir = Path.join(root, "apps")

    if File.dir?(apps_dir) do
      apps_dir
      |> File.ls!()
      |> Enum.count(fn entry ->
        Path.join([apps_dir, entry, "mix.exs"]) |> File.exists?()
      end)
    else
      0
    end
  end

  @doc """
  Counts AIAD agents by the canonical rule of `Prismatic.NCLB.Inventory.Discovery.agents/1`:
  `*.agent.md` under .aiad/agents/, without backups/ and templates.

  ## Examples

      iex> count = Mix.Tasks.Prismatic.Stats.Validate.count_aiad_agents("/path/to/project")
      iex> is_integer(count) and count >= 0
      true

  """
  @spec count_aiad_agents(String.t()) :: non_neg_integer()
  def count_aiad_agents(root), do: Discovery.agents(root).count

  @doc """
  Counts AIAD commands under .aiad/commands/, by the canonical rule of
  `Prismatic.NCLB.Inventory.Discovery.commands/1`: the directory's README.md documents the
  contract and is not a command. A second glob here counted it, so this task and
  `mix truth.validate` reported 234 and 233 for the same tree.

  ## Examples

      iex> count = Mix.Tasks.Prismatic.Stats.Validate.count_aiad_commands("/path/to/project")
      iex> is_integer(count) and count >= 0
      true

  """
  @spec count_aiad_commands(String.t()) :: non_neg_integer()
  def count_aiad_commands(root), do: Discovery.commands(root).count

  @doc """
  Counts Elixir source files (*.ex and *.exs) recursively under apps/.

  This matches the documented definition of "source files" which includes
  all Elixir files (lib, test, config, migrations) across the umbrella.

  ## Examples

      iex> count = Mix.Tasks.Prismatic.Stats.Validate.count_source_files("/path/to/project")
      iex> is_integer(count) and count >= 0
      true

  """
  @spec count_source_files(String.t()) :: non_neg_integer()
  def count_source_files(root) do
    ex_files =
      Path.join([root, "apps", "**", "*.ex"])
      |> Path.wildcard()

    exs_files =
      Path.join([root, "apps", "**", "*.exs"])
      |> Path.wildcard()

    length(ex_files) + length(exs_files)
  end

  @doc """
  Counts test files (*_test.exs) recursively under apps/*/test/.

  ## Examples

      iex> count = Mix.Tasks.Prismatic.Stats.Validate.count_test_files("/path/to/project")
      iex> is_integer(count) and count >= 0
      true

  """
  @spec count_test_files(String.t()) :: non_neg_integer()
  def count_test_files(root) do
    Path.join([root, "apps", "*", "test", "**", "*_test.exs"])
    |> Path.wildcard()
    |> length()
  end

  @doc """
  Counts pre-commit hook scripts in .githooks/pre-commit.d/.

  ## Examples

      iex> count = Mix.Tasks.Prismatic.Stats.Validate.count_precommit_hooks("/path/to/project")
      iex> is_integer(count) and count >= 0
      true

  """
  @spec count_precommit_hooks(String.t()) :: non_neg_integer()
  def count_precommit_hooks(root) do
    hooks_dir = Path.join([root, ".githooks", "pre-commit.d"])

    if File.dir?(hooks_dir) do
      hooks_dir
      |> File.ls!()
      |> Enum.count(fn entry ->
        path = Path.join(hooks_dir, entry)

        File.regular?(path) and not String.starts_with?(entry, ".") and
          not String.ends_with?(entry, ".md")
      end)
    else
      0
    end
  end

  # ---------------------------------------------------------------------------
  # Documentation claim extraction
  # ---------------------------------------------------------------------------

  @doc """
  The documents, relative to the umbrella root, that this task reads claims from.

  Exposed so tests check the real list instead of a hand-copied mirror of it.

  ## Examples

      iex> "README.md" in Mix.Tasks.Prismatic.Stats.Validate.doc_files()
      true

  """
  @spec doc_files() :: [String.t()]
  def doc_files, do: @doc_files

  @doc """
  Extracts all numeric claims from all validated documentation files.

  Returns a flat list of claim maps, each containing the source file,
  metric name, and the claimed integer value.

  ## Examples

      iex> claims = Mix.Tasks.Prismatic.Stats.Validate.extract_all_claims("/path/to/project")
      iex> is_list(claims)
      true

  """
  @spec extract_all_claims(String.t()) :: list(claim())
  def extract_all_claims(root) do
    @doc_files
    |> Enum.flat_map(fn file ->
      path = Path.join(root, file)

      if File.exists?(path) do
        extract_claims_from_file(path, file)
      else
        []
      end
    end)
  end

  @doc """
  Extracts numeric metric claims from a single documentation file.

  Parses the file content looking for known patterns that declare platform
  statistics (agent counts, app counts, etc.) and returns structured claims.

  ## Examples

      iex> claims = Mix.Tasks.Prismatic.Stats.Validate.extract_claims_from_file("/path/CLAUDE.md", "CLAUDE.md")
      iex> is_list(claims)
      true

  """
  @spec extract_claims_from_file(String.t(), String.t()) :: list(claim())
  def extract_claims_from_file(path, filename) do
    case File.read(path) do
      {:ok, content} ->
        parse_claims(content, filename)

      {:error, reason} ->
        Logger.warning("Could not read #{path}: #{inspect(reason)}")
        []
    end
  end

  @spec parse_claims(String.t(), String.t()) :: list(claim())
  defp parse_claims(content, filename) do
    extractors = [
      {:aiad_agents, &extract_agents_claim/1},
      {:aiad_commands, &extract_commands_claim/1},
      {:umbrella_apps, &extract_apps_claim/1},
      {:source_files, &extract_source_files_claim/1},
      {:test_files, &extract_test_files_claim/1},
      {:precommit_hooks, &extract_hooks_claim/1}
    ]

    Enum.flat_map(extractors, fn {metric, extractor} ->
      case extractor.(content) do
        {:ok, value} -> [%{file: filename, metric: metric, claimed: value}]
        :not_found -> []
      end
    end)
  end

  @spec extract_agents_claim(String.t()) :: {:ok, non_neg_integer()} | :not_found
  defp extract_agents_claim(content) do
    extract_number(content, [
      ~r/\*\*(?:AIAD\s+)?[Aa]gents?\*\*\s*\|\s*([\d,]+)/,
      ~r/([\d,]+)\s+(?:AIAD\s+)?agents?\s*\|/,
      ~r/\|\s*\*\*(?:AIAD\s+)?Agents?\*\*\s*\|\s*([\d,]+)/,
      ~r/([\d,]+)\s+agents?\s*\|/,
      # TOML: agents = 1091
      ~r/^agents\s*=\s*([\d,]+)/m,
      # Markdown bold label: **AIAD Agents**: 1,091
      ~r/\*\*AIAD\s+Agents?\*\*:\s*([\d,]+)/,
      # Comma-separated list: "1,091 agents, 228 commands"
      ~r/([\d,]+)\s+agents?,/
    ])
  end

  @spec extract_commands_claim(String.t()) :: {:ok, non_neg_integer()} | :not_found
  defp extract_commands_claim(content) do
    extract_number(content, [
      ~r/([\d,]+)\s+(?:AIAD\s+)?commands?\s*\|/i,
      ~r/\|\s*\*\*Commands?\*\*\s*\|\s*([\d,]+)/,
      ~r/([\d,]+)\s+\(AIAD\)/,
      # TOML: commands = 228
      ~r/^commands\s*=\s*([\d,]+)/m,
      # Markdown bold label: **AIAD Commands**: 228
      ~r/\*\*AIAD\s+Commands?\*\*:\s*([\d,]+)/,
      # Comma-separated list: "228 AIAD commands,"
      ~r/([\d,]+)\s+AIAD\s+commands?,/
    ])
  end

  @spec extract_apps_claim(String.t()) :: {:ok, non_neg_integer()} | :not_found
  defp extract_apps_claim(content) do
    extract_number(content, [
      ~r/([\d,]+)\s+apps?\s*\|/,
      ~r/\|\s*\*\*(?:Umbrella\s+)?Apps?\*\*\s*\|\s*([\d,]+)/,
      ~r/([\d,]+)\s+(?:OTP\s+)?applications?\s/i,
      # Markdown bold label: **Umbrella Apps**: 142
      ~r/\*\*Umbrella\s+Apps?\*\*:\s*([\d,]+)/,
      # Comma-separated list: "142 umbrella apps,"
      ~r/([\d,]+)\s+umbrella\s+apps?,/
    ])
  end

  @spec extract_source_files_claim(String.t()) :: {:ok, non_neg_integer()} | :not_found
  defp extract_source_files_claim(content) do
    extract_number(content, [
      ~r/([\d,]+)\s+source\s+files?\s*\|/,
      ~r/\|\s*\*\*Source\s+Files?\*\*\s*\|\s*([\d,]+)/,
      # Comma-separated list: "17,606 source files,"
      ~r/([\d,]+)\s+source\s+files?,/
    ])
  end

  @spec extract_test_files_claim(String.t()) :: {:ok, non_neg_integer()} | :not_found
  defp extract_test_files_claim(content) do
    extract_number(content, [
      ~r/([\d,]+)\s+test\s+files?\s*\|/i,
      ~r/\|\s*\*\*Test\s+Files?\*\*\s*\|\s*([\d,]+)/,
      # End-of-line: "6,377 test files"
      ~r/([\d,]+)\s+test\s+files?$/m
    ])
  end

  @spec extract_hooks_claim(String.t()) :: {:ok, non_neg_integer()} | :not_found
  defp extract_hooks_claim(content) do
    extract_number(content, [
      ~r/([\d,]+)\s+pre-commit\s+hooks?/i,
      ~r/\|\s*\*\*Pre-commit\s+Hooks?\*\*\s*\|\s*([\d,]+)/,
      # Comma-separated: "21 pre-commit hooks (18-pillar),"
      ~r/([\d,]+)\s+pre-commit\s+hooks?\s*\(/
    ])
  end

  @spec extract_number(String.t(), list(Regex.t())) :: {:ok, non_neg_integer()} | :not_found
  defp extract_number(_content, []), do: :not_found

  defp extract_number(content, [pattern | rest]) do
    case Regex.run(pattern, content) do
      [_, number_str] when number_str != "" ->
        cleaned = String.replace(number_str, ",", "")

        if cleaned != "" and String.match?(cleaned, ~r/^\d+$/) do
          {:ok, String.to_integer(cleaned)}
        else
          extract_number(content, rest)
        end

      _no_match ->
        extract_number(content, rest)
    end
  end

  # ---------------------------------------------------------------------------
  # Comparison
  # ---------------------------------------------------------------------------

  @doc """
  Finds discrepancies between actual filesystem counts and documented claims.

  Returns a list of discrepancy maps for each claim that does not match
  the corresponding actual count.

  ## Examples

      iex> actual = %{umbrella_apps: 141, aiad_agents: 1085}
      iex> claims = [%{file: "CLAUDE.md", metric: :umbrella_apps, claimed: 141}]
      iex> Mix.Tasks.Prismatic.Stats.Validate.find_discrepancies(actual, claims)
      []

  """
  @spec find_discrepancies(
          %{metric_name() => non_neg_integer()},
          list(claim())
        ) :: list(discrepancy())
  def find_discrepancies(actual, claims) do
    Enum.filter(claims, fn %{metric: metric, claimed: claimed} ->
      actual_value = Map.get(actual, metric, 0)
      actual_value != claimed
    end)
    |> Enum.map(fn claim ->
      Map.put(claim, :actual, Map.get(actual, claim.metric, 0))
    end)
  end

  # ---------------------------------------------------------------------------
  # Output formatters
  # ---------------------------------------------------------------------------

  @spec output_json(map(), list(claim()), list(discrepancy())) :: :ok
  defp output_json(actual, claims, discrepancies) do
    result = %{
      actual: actual,
      claims: claims,
      discrepancies: discrepancies,
      valid: discrepancies == [],
      validated_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    IO.puts(Jason.encode!(result, pretty: true))
  end

  @spec output_human(map(), list(claim()), list(discrepancy()), keyword()) :: :ok
  defp output_human(actual, claims, discrepancies, opts) do
    IO.puts("")
    IO.puts("\e[1;36mPLATFORM STATS VALIDATION\e[0m")
    IO.puts("\e[90m" <> String.duplicate("=", 60) <> "\e[0m")
    IO.puts("")

    IO.puts("\e[1mFilesystem Reality (authoritative):\e[0m")
    IO.puts("")
    IO.puts("  Umbrella Apps:     #{fmt(actual.umbrella_apps)}")
    IO.puts("  AIAD Agents:       #{fmt(actual.aiad_agents)}")
    IO.puts("  AIAD Commands:     #{fmt(actual.aiad_commands)}")
    IO.puts("  Source Files:      #{fmt(actual.source_files)}")
    IO.puts("  Test Files:        #{fmt(actual.test_files)}")
    IO.puts("  Pre-commit Hooks:  #{fmt(actual.precommit_hooks)}")
    IO.puts("")

    if Keyword.get(opts, :verbose) || Keyword.get(opts, :fix) do
      IO.puts("\e[1mClaims found in documentation:\e[0m")
      IO.puts("")

      if claims == [] do
        IO.puts("  (no claims found)")
      else
        for claim <- claims do
          actual_val = Map.get(actual, claim.metric, 0)
          match? = actual_val == claim.claimed
          status = if match?, do: "\e[32mOK\e[0m", else: "\e[31mMISMATCH\e[0m"

          IO.puts(
            "  #{status}  #{claim.file} -> #{format_metric(claim.metric)}: " <>
              "claimed #{fmt(claim.claimed)}, actual #{fmt(actual_val)}"
          )
        end
      end

      IO.puts("")
    end

    if discrepancies == [] do
      IO.puts("\e[32mAll #{length(claims)} claim(s) match filesystem reality.\e[0m")
    else
      IO.puts("\e[31mDISCREPANCIES FOUND (#{length(discrepancies)}):\e[0m")
      IO.puts("")

      for d <- discrepancies do
        IO.puts(
          "  \e[31m[FAIL]\e[0m #{d.file} -> #{format_metric(d.metric)}: " <>
            "claimed \e[33m#{fmt(d.claimed)}\e[0m, actual \e[32m#{fmt(d.actual)}\e[0m"
        )
      end

      IO.puts("")

      if Keyword.get(opts, :fix) do
        IO.puts("\e[1mSuggested fixes:\e[0m")
        IO.puts("")

        for d <- discrepancies do
          IO.puts(
            "  #{d.file}: update #{format_metric(d.metric)} from #{fmt(d.claimed)} to #{fmt(d.actual)}"
          )
        end

        IO.puts("")
      end
    end

    IO.puts("")
  end

  @spec fmt(non_neg_integer()) :: String.t()
  defp fmt(n) when n >= 1_000 do
    n
    |> Integer.to_string()
    |> String.graphemes()
    |> Enum.reverse()
    |> Enum.chunk_every(3)
    |> Enum.map(&Enum.reverse/1)
    |> Enum.reverse()
    |> Enum.join(",")
  end

  defp fmt(n), do: Integer.to_string(n)

  @spec format_metric(metric_name()) :: String.t()
  defp format_metric(:umbrella_apps), do: "umbrella apps"
  defp format_metric(:aiad_agents), do: "AIAD agents"
  defp format_metric(:aiad_commands), do: "AIAD commands"
  defp format_metric(:source_files), do: "source files"
  defp format_metric(:test_files), do: "test files"
  defp format_metric(:precommit_hooks), do: "pre-commit hooks"

  @spec root_path() :: String.t()
  defp root_path do
    Mix.Project.config()[:lockfile]
    |> Path.dirname()
  rescue
    _e in [RuntimeError, ArgumentError] -> File.cwd!()
  end
end
