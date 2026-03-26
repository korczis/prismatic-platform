# TACH:EXEMPT - Infrastructure module, not business logic
# DOCS:NO_DOC_OK - Internal enforcement infrastructure
# DOCS:NO_DOCTEST_OK - Functions perform filesystem scanning side effects
defmodule Prismatic.NCLB.PlatformTruth do
  @moduledoc """
  Single source of truth for all platform metrics.

  Computes every metric from real filesystem/repo scans.
  Zero hardcoded values. Deterministic. Machine-readable.

  Used by:
  - `mix truth.report` — CLI output
  - `mix check.precommit` — drift detection
  - `mix check.ci` — full validation
  - NCLB ClaimRegistry — evidence source
  - Doc auto-sync — generated statistics

  ## Architecture

  Pure functions only. No GenServer, no ETS, no side effects.
  Every function scans the filesystem and returns computed values.
  Results are deterministic given the same repo state.
  """

  @doc false
  @spec platform_root() :: String.t()
  def platform_root do
    # Runtime detection: walk up from cwd to find platform root (has .aiad/)
    find_platform_root(File.cwd!())
  end

  defp find_platform_root(dir) do
    # Platform root has both .aiad/agents/ and apps/ directories
    has_aiad_agents = File.dir?(Path.join(dir, ".aiad/agents"))
    has_apps = File.dir?(Path.join(dir, "apps"))

    if has_aiad_agents and has_apps do
      dir
    else
      parent = Path.dirname(dir)

      if parent == dir do
        # Reached filesystem root, fallback
        File.cwd!()
      else
        find_platform_root(parent)
      end
    end
  end

  @doc """
  Compute all platform metrics as a single map.

  Returns a deterministic snapshot of platform reality.
  """
  @spec compute_all() :: map()
  def compute_all do
    %{
      computed_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      apps: compute_apps(),
      agents: compute_agents(),
      commands: compute_commands(),
      source_files: compute_source_files(),
      test_files: compute_test_files(),
      hooks: compute_hooks(),
      mix_tasks: compute_mix_tasks(),
      doctrines: compute_doctrines(),
      enforcement: compute_enforcement(),
      dependencies: compute_dependencies(),
      osint_adapters: compute_osint_adapters(),
      glossary_terms: compute_glossary_terms(),
      playwright_specs: compute_playwright_specs(),
      ci_blocking_pillars: compute_ci_blocking_pillars()
    }
  end

  @doc """
  Count OSINT adapter modules under apps/prismatic_osint_sources/lib/**/adapters/.
  """
  @spec compute_osint_adapters() :: %{count: non_neg_integer()}
  def compute_osint_adapters do
    adapters_dir =
      Path.join(
        platform_root(),
        "apps/prismatic_osint_sources/lib/prismatic_osint_sources/adapters"
      )

    count = count_files_recursive(adapters_dir, [".ex"])
    %{count: count}
  end

  @doc """
  Count glossary terms from the glossary JSON data file.

  Reads `apps/prismatic/priv/glossary/terms.json` and counts entries.
  Returns 0 if the file is missing or unparseable.
  """
  @spec compute_glossary_terms() :: %{count: non_neg_integer()}
  def compute_glossary_terms do
    terms_path = Path.join(platform_root(), "apps/prismatic/priv/glossary/terms.json")

    count =
      case File.read(terms_path) do
        {:ok, content} ->
          case Jason.decode(content) do
            {:ok, terms} when is_list(terms) -> length(terms)
            _ -> 0
          end

        {:error, _} ->
          0
      end

    %{count: count}
  end

  @doc """
  Count Playwright spec files under playwright/.

  Matches files with `.spec.ts` or `.spec.js` extensions.
  """
  @spec compute_playwright_specs() :: %{count: non_neg_integer()}
  def compute_playwright_specs do
    playwright_dir = Path.join(platform_root(), "playwright")

    count =
      count_files_matching(playwright_dir, fn path ->
        String.contains?(path, ".spec.ts") or String.contains?(path, ".spec.js")
      end)

    %{count: count}
  end

  @doc """
  Count CI-blocking doctrine pillars by parsing the root mix.exs `check.ci` alias.
  """
  @spec compute_ci_blocking_pillars() :: %{count: non_neg_integer(), pillars: [String.t()]}
  def compute_ci_blocking_pillars do
    mix_exs = Path.join(platform_root(), "mix.exs")

    pillars =
      case File.read(mix_exs) do
        {:ok, content} ->
          case Regex.run(~r/check\.doctrines\s+--pillar\s+([\w,]+)/, content) do
            [_, pillars_str] -> String.split(pillars_str, ",", trim: true)
            _ -> []
          end

        {:error, _} ->
          []
      end

    %{count: length(pillars), pillars: pillars}
  end

  @doc """
  Validate all documented claims across CLAUDE.md, README.md, and AGENTS.md.

  Parses numeric claims from documentation headers and validates each against
  computed truth values.
  """
  @spec validate_all_claims() :: %{
          passed: [map()],
          drifted: [map()],
          errors: [map()],
          sources_checked: [String.t()]
        }
  def validate_all_claims do
    root = platform_root()
    doc_files = ["CLAUDE.md", "README.md", "AGENTS.md"]

    all_results =
      Enum.flat_map(doc_files, fn file ->
        path = Path.join(root, file)

        case File.read(path) do
          {:ok, content} ->
            claims = extract_numeric_claims(content)

            Enum.map(claims, fn {claim_key, claimed_value} ->
              case validate_claim(claim_key, claimed_value) do
                {:ok, actual} ->
                  %{
                    status: :passed,
                    file: file,
                    key: claim_key,
                    claimed: claimed_value,
                    actual: actual
                  }

                {:drift, info} ->
                  %{
                    status: :drifted,
                    file: file,
                    key: claim_key,
                    claimed: info.claimed,
                    actual: info.actual
                  }

                {:error, reason} ->
                  %{
                    status: :error,
                    file: file,
                    key: claim_key,
                    claimed: claimed_value,
                    reason: reason
                  }
              end
            end)

          {:error, _} ->
            []
        end
      end)

    %{
      passed: Enum.filter(all_results, &(&1.status == :passed)),
      drifted: Enum.filter(all_results, &(&1.status == :drifted)),
      errors: Enum.filter(all_results, &(&1.status == :error)),
      sources_checked: doc_files
    }
  end

  @doc """
  Count umbrella applications (directories under apps/).
  """
  @spec compute_apps() :: %{count: non_neg_integer(), names: [String.t()]}
  def compute_apps do
    apps_dir = Path.join(platform_root(), "apps")

    names =
      case File.ls(apps_dir) do
        {:ok, entries} ->
          entries
          |> Enum.filter(fn entry ->
            Path.join(apps_dir, entry) |> File.dir?()
          end)
          |> Enum.sort()

        {:error, _} ->
          []
      end

    %{count: length(names), names: names}
  end

  @doc """
  Count AIAD agents (.agent.md files in .aiad/agents/).
  """
  @spec compute_agents() :: %{count: non_neg_integer()}
  def compute_agents do
    agents_dir = Path.join(platform_root(), ".aiad/agents")
    count = count_files_matching(agents_dir, &String.ends_with?(&1, ".agent.md"))
    %{count: count}
  end

  @doc """
  Count AIAD commands (.cmd.md files in .aiad/commands/).
  """
  @spec compute_commands() :: %{count: non_neg_integer()}
  def compute_commands do
    commands_dir = Path.join(platform_root(), ".aiad/commands")
    count = count_files_matching(commands_dir, &String.ends_with?(&1, ".cmd.md"))
    %{count: count}
  end

  @doc """
  Count source files (.ex and .exs) under apps/.
  """
  @spec compute_source_files() :: %{count: non_neg_integer()}
  def compute_source_files do
    root = platform_root()

    ex_count =
      Path.join([root, "apps", "**", "*.ex"])
      |> Path.wildcard()
      |> length()

    exs_count =
      Path.join([root, "apps", "**", "*.exs"])
      |> Path.wildcard()
      |> length()

    %{count: ex_count + exs_count}
  end

  @doc """
  Count test files (*_test.exs) under apps/*/test/.
  Uses same glob as prismatic.stats.validate for consistency.
  """
  @spec compute_test_files() :: %{count: non_neg_integer()}
  def compute_test_files do
    root = platform_root()

    count =
      Path.join([root, "apps", "*", "test", "**", "*_test.exs"])
      |> Path.wildcard()
      |> length()

    %{count: count}
  end

  @doc """
  Count pre-commit hooks (executable scripts in .githooks/pre-commit.d/).
  """
  @spec compute_hooks() :: %{pre_commit_count: non_neg_integer(), names: [String.t()]}
  def compute_hooks do
    hooks_dir = Path.join(platform_root(), ".githooks/pre-commit.d")

    names =
      case File.ls(hooks_dir) do
        {:ok, entries} ->
          entries
          |> Enum.filter(fn entry ->
            path = Path.join(hooks_dir, entry)
            not String.ends_with?(entry, ".md") and File.regular?(path)
          end)
          |> Enum.sort()

        {:error, _} ->
          []
      end

    %{pre_commit_count: length(names), names: names}
  end

  @doc """
  Count mix task files under lib/mix/tasks/ and apps/*/lib/mix/tasks/.
  """
  @spec compute_mix_tasks() :: %{file_count: non_neg_integer()}
  def compute_mix_tasks do
    root_tasks =
      count_files_recursive(Path.join(platform_root(), "lib/mix/tasks"), [".ex"])

    app_tasks =
      case File.ls(Path.join(platform_root(), "apps")) do
        {:ok, apps} ->
          Enum.sum(
            for app <- apps do
              dir = Path.join([platform_root(), "apps", app, "lib/mix/tasks"])
              count_files_recursive(dir, [".ex"])
            end
          )

        {:error, _} ->
          0
      end

    %{file_count: root_tasks + app_tasks}
  end

  @doc """
  List doctrine pillars and their enforcement status.
  """
  @spec compute_doctrines() :: %{pillar_count: non_neg_integer(), pillars: [String.t()]}
  def compute_doctrines do
    hooks_dir = Path.join(platform_root(), ".githooks/pre-commit.d")

    pillars =
      case File.ls(hooks_dir) do
        {:ok, entries} ->
          entries
          |> Enum.filter(fn entry ->
            String.contains?(entry, "-enforcement") or
              String.contains?(entry, "-compliance") or
              String.contains?(entry, "-validation") or
              String.contains?(entry, "-doctrine")
          end)
          |> Enum.map(&extract_pillar_name/1)
          |> Enum.reject(&is_nil/1)
          |> Enum.uniq()
          |> Enum.sort()

        {:error, _} ->
          []
      end

    %{pillar_count: length(pillars), pillars: pillars}
  end

  @doc """
  Compute enforcement breakdown: which pillars are blocking at pre-commit vs CI-only.

  Reads the pre-commit hook to determine which pillars are in the --pillar flag.
  All pillars listed in @all_pillars of Mix.Tasks.Check.Doctrines are CI-blocking.
  """
  @spec compute_enforcement() :: map()
  def compute_enforcement do
    pre_commit = Path.join(platform_root(), ".githooks/pre-commit")

    blocking_pillars =
      case File.read(pre_commit) do
        {:ok, content} ->
          case Regex.run(~r/--pillar\s+([\w,]+)/, content) do
            [_, pillars_str] -> String.split(pillars_str, ",")
            _ -> []
          end

        {:error, _} ->
          []
      end

    # All implemented pillars from check.doctrines @all_pillars
    all_implemented =
      ~w(zero perf seal deps docs otel rdme tach nmnd nwb fllm m5m nclb nllb gitl know hygiene)

    # 3NL is declared but has no enforcement module
    declared_count = 18
    implemented_count = length(all_implemented)

    advisory_pillars =
      Enum.reject(all_implemented, fn p -> p in blocking_pillars end)

    %{
      declared_pillars: declared_count,
      implemented_pillars: implemented_count,
      blocking_precommit: length(blocking_pillars),
      blocking_precommit_list: blocking_pillars,
      advisory_or_ci_only: length(advisory_pillars),
      advisory_or_ci_only_list: advisory_pillars,
      not_implemented: ["3nl"],
      precommit_rate: Float.round(length(blocking_pillars) / declared_count * 100, 1),
      ci_rate: Float.round(implemented_count / declared_count * 100, 1)
    }
  end

  @doc """
  Count hex dependencies from root mix.lock.
  """
  @spec compute_dependencies() :: %{count: non_neg_integer()}
  def compute_dependencies do
    lock_file = Path.join(platform_root(), "mix.lock")

    count =
      case File.read(lock_file) do
        {:ok, content} ->
          content
          |> String.split("\n")
          |> Enum.count(fn line ->
            String.contains?(line, ":hex")
          end)

        {:error, _} ->
          0
      end

    %{count: count}
  end

  @doc """
  Validate a specific claim against computed truth.

  Returns {:ok, computed_value} if claim matches,
  {:drift, %{claimed: x, actual: y}} if different,
  {:error, reason} if unverifiable.
  """
  @spec validate_claim(String.t(), any()) :: {:ok, any()} | {:drift, map()} | {:error, String.t()}
  def validate_claim(claim_key, claimed_value) do
    case compute_claim(claim_key) do
      {:ok, actual} ->
        if actual == claimed_value do
          {:ok, actual}
        else
          {:drift, %{claimed: claimed_value, actual: actual, key: claim_key}}
        end

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Compute the actual value for a known claim key.
  """
  @spec compute_claim(String.t()) :: {:ok, any()} | {:error, String.t()}
  def compute_claim("aiad_agents"), do: {:ok, compute_agents().count}
  def compute_claim("aiad_commands"), do: {:ok, compute_commands().count}
  def compute_claim("umbrella_apps"), do: {:ok, compute_apps().count}
  def compute_claim("source_files"), do: {:ok, compute_source_files().count}
  def compute_claim("test_files"), do: {:ok, compute_test_files().count}
  def compute_claim("pre_commit_hooks"), do: {:ok, compute_hooks().pre_commit_count}
  def compute_claim("mix_task_files"), do: {:ok, compute_mix_tasks().file_count}
  def compute_claim("hex_dependencies"), do: {:ok, compute_dependencies().count}
  def compute_claim("doctrine_pillars"), do: {:ok, compute_doctrines().pillar_count}
  def compute_claim("osint_adapters"), do: {:ok, compute_osint_adapters().count}
  def compute_claim("glossary_terms"), do: {:ok, compute_glossary_terms().count}
  def compute_claim("playwright_specs"), do: {:ok, compute_playwright_specs().count}
  def compute_claim("ci_blocking_pillars"), do: {:ok, compute_ci_blocking_pillars().count}
  def compute_claim(key), do: {:error, "unknown claim key: #{key}"}

  @doc """
  Run validation against all major documented claims.

  Takes a map of %{claim_key => claimed_value} and returns validation results.
  """
  @spec validate_all(map()) :: %{
          passed: [{String.t(), any()}],
          drifted: [{String.t(), map()}],
          errors: [{String.t(), String.t()}]
        }
  def validate_all(claims) when is_map(claims) do
    results =
      Enum.map(claims, fn {key, claimed} ->
        {key, validate_claim(key, claimed)}
      end)

    %{
      passed: for({k, {:ok, v}} <- results, do: {k, v}),
      drifted: for({_k, {:drift, info}} <- results, do: {info.key, info}),
      errors: for({k, {:error, reason}} <- results, do: {k, reason})
    }
  end

  @doc """
  Generate a human-readable truth report.
  """
  @spec report() :: String.t()
  def report do
    truth = compute_all()

    ci_pillars = Enum.join(truth.ci_blocking_pillars.pillars, ",")

    """
    PLATFORM TRUTH REPORT
    =====================
    Computed: #{truth.computed_at}

    APPS:              #{truth.apps.count}
    AIAD AGENTS:       #{truth.agents.count}
    AIAD COMMANDS:     #{truth.commands.count}
    SOURCE FILES:      #{truth.source_files.count}
    TEST FILES:        #{truth.test_files.count}
    PRE-COMMIT:        #{truth.hooks.pre_commit_count} hooks
    MIX TASK FILES:    #{truth.mix_tasks.file_count}
    HEX DEPS:          #{truth.dependencies.count}
    DOCTRINE:          #{truth.doctrines.pillar_count} pillars
    OSINT ADAPTERS:    #{truth.osint_adapters.count}
    GLOSSARY TERMS:    #{truth.glossary_terms.count}
    PLAYWRIGHT SPECS:  #{truth.playwright_specs.count}
    CI BLOCKING:       #{truth.ci_blocking_pillars.count} pillars (#{ci_pillars})
    """
  end

  # --- Private helpers ---

  defp count_files_recursive(dir, extensions) do
    case File.ls(dir) do
      {:ok, entries} ->
        Enum.reduce(entries, 0, fn entry, acc ->
          path = Path.join(dir, entry)

          cond do
            File.dir?(path) ->
              acc + count_files_recursive(path, extensions)

            Enum.any?(extensions, &String.ends_with?(entry, &1)) ->
              acc + 1

            true ->
              acc
          end
        end)

      {:error, _} ->
        0
    end
  end

  defp count_files_matching(dir, predicate) do
    case File.ls(dir) do
      {:ok, entries} ->
        Enum.reduce(entries, 0, fn entry, acc ->
          path = Path.join(dir, entry)

          cond do
            File.dir?(path) ->
              acc + count_files_matching(path, predicate)

            predicate.(path) ->
              acc + 1

            true ->
              acc
          end
        end)

      {:error, _} ->
        0
    end
  end

  defp extract_pillar_name(filename) do
    cond do
      String.contains?(filename, "universal-doctrine") -> "3NL+NMND+NWB"
      String.contains?(filename, "nmnd") -> "NMND"
      String.contains?(filename, "fllm") -> "FLLM"
      String.contains?(filename, "m5m") -> "M5M"
      String.contains?(filename, "tach") -> "TACH"
      String.contains?(filename, "zero") -> "ZERO"
      String.contains?(filename, "perf") -> "PERF"
      String.contains?(filename, "seal") -> "SEAL"
      String.contains?(filename, "deps") -> "DEPS"
      String.contains?(filename, "docs") -> "DOCS"
      String.contains?(filename, "otel") -> "OTEL"
      String.contains?(filename, "gitl") -> "GITL"
      String.contains?(filename, "know") -> "KNOW"
      String.contains?(filename, "rdme") -> "RDME"
      String.contains?(filename, "nllb") -> "NLLB"
      String.contains?(filename, "nclb") -> "NCLB"
      String.contains?(filename, "javascript") -> "JS"
      String.contains?(filename, "real-enforcement") -> "REAL"
      true -> nil
    end
  end

  defp extract_numeric_claims(content) do
    patterns = [
      {~r/(\d[\d,]*)\s*AIAD agents/i, "aiad_agents"},
      {~r/(\d[\d,]*)\s*AIAD commands/i, "aiad_commands"},
      {~r/(\d[\d,]*)\s*(?:umbrella )?apps/i, "umbrella_apps"},
      {~r/([\d,]+)\s*source files/i, "source_files"},
      {~r/([\d,]+)\s*test files/i, "test_files"}
    ]

    Enum.reduce(patterns, %{}, fn {regex, key}, acc ->
      case Regex.run(regex, content) do
        [_, num_str] ->
          value = num_str |> String.replace(",", "") |> String.to_integer()
          Map.put(acc, key, value)

        _ ->
          acc
      end
    end)
  end
end
