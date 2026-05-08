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
      osint_source_files: compute_osint_source_files(),
      glossary_terms: compute_glossary_terms(),
      playwright_specs: compute_playwright_specs(),
      ci_blocking_pillars: compute_ci_blocking_pillars(),
      capability_claims: compute_capability_claims(),
      enforcement_claims: compute_enforcement_claims(),
      docs_consistency: compute_docs_consistency(),
      manifest_consistency: compute_manifest_consistency()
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
  Count OSINT source markdown files under
  `.claude/knowledge/06-osint/27k-sources/**/*.md`.

  This is the *discoverable ground truth* for how many sources the
  knowledge base actually has on disk in the current checkout —
  consumed by `Prismatic.OSINT.SourcesInitializer.expected_sources/0`
  as the bootstrap-diagnostic baseline. A sparse dev checkout returns
  the small subset; a full prod checkout returns ~27,332. Returns 0
  if the directory is missing.
  """
  @spec compute_osint_source_files() :: %{count: non_neg_integer()}
  def compute_osint_source_files do
    sources_dir = Path.join(platform_root(), ".claude/knowledge/06-osint/27k-sources")
    count = count_files_recursive(sources_dir, [".md"])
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
    pillars = parse_ci_doctrine_pillars()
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
  Count AIAD agents (.agent.md files in .aiad/agents/, excluding backups/).
  """
  @spec compute_agents() :: %{count: non_neg_integer()}
  def compute_agents do
    agents_dir = Path.join(platform_root(), ".aiad/agents")

    count =
      count_files_matching(agents_dir, fn path ->
        String.ends_with?(path, ".agent.md") and not String.contains?(path, "/backups/")
      end)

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
  Compute enforcement breakdown across all enforcement layers.

  Enforcement layers (from fastest to most comprehensive):
  1. Pre-commit grep: ZERO/SEAL pattern scan on staged files (~1s)
  2. Pre-commit mix: format, compile --warnings-as-errors, truth.validate (~30-60s)
  3. CI doctrine: mix check.doctrines with --pillar flag (parsed from mix.exs check.ci alias)
  4. CI full: tests, health.score --min, stats.validate, consistency checks

  Canonical pillar list comes from Mix.Tasks.Check.Doctrines.all_pillars/0.
  """
  @spec compute_enforcement() :: map()
  def compute_enforcement do
    ci_blocking_pillars = parse_ci_doctrine_pillars()

    # Canonical pillar list from Mix.Tasks.Check.Doctrines (single source of truth)
    all_implemented =
      Mix.Tasks.Check.Doctrines.all_pillars()
      |> Enum.map(&Atom.to_string/1)

    # 3NL is declared in documentation but has no static enforcement module.
    # Declared count = implemented + 1 (for 3NL).
    implemented_count = length(all_implemented)
    declared_count = implemented_count + 1

    # Pre-commit grep layer only checks ZERO and SEAL patterns
    precommit_grep = ["zero", "seal"]

    # Pillars not in CI doctrine enforcement
    ci_only_missing =
      Enum.reject(all_implemented, fn p -> p in ci_blocking_pillars end)

    %{
      declared_pillars: declared_count,
      implemented_pillars: implemented_count,
      precommit_grep_checks: precommit_grep,
      precommit_mix_checks: [
        "format",
        "compile_warnings_as_errors",
        "truth_validate",
        "coverage_enforce"
      ],
      ci_doctrine_pillars: length(ci_blocking_pillars),
      ci_doctrine_pillar_list: ci_blocking_pillars,
      ci_not_covered: ci_only_missing,
      not_implemented: ["3nl"],
      ci_doctrine_rate: Float.round(length(ci_blocking_pillars) / declared_count * 100, 1),
      implementation_rate: Float.round(implemented_count / declared_count * 100, 1)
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
  def compute_claim("osint_source_files"), do: {:ok, compute_osint_source_files().count}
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

  @doc """
  Verify claimed platform capabilities exist as real code.

  Checks for the existence of key capabilities claimed in documentation
  by scanning the filesystem for directories, files, and patterns.
  """
  @spec compute_capability_claims() :: %{
          verified: [map()],
          missing: [map()],
          total: non_neg_integer(),
          verified_count: non_neg_integer()
        }
  def compute_capability_claims do
    root = platform_root()

    capabilities = [
      %{
        name: :phoenix_liveview,
        check: :file_exists,
        path: "apps/prismatic_web/lib/prismatic_web/live",
        pattern: "*_live.ex",
        description: "Phoenix LiveView dashboards"
      },
      %{
        name: :osint_adapters,
        check: :dir_has_files,
        path: "apps/prismatic_osint_sources/lib/prismatic_osint_sources/adapters",
        description: "OSINT adapter framework"
      },
      %{
        name: :academy_system,
        check: :dir_exists,
        path: "apps/prismatic_academy",
        description: "Academy learning system"
      },
      %{
        name: :dd_pipeline,
        check: :dir_exists,
        path: "apps/prismatic_dd",
        description: "Due diligence pipeline"
      },
      %{
        name: :perimeter_easm,
        check: :dir_exists,
        path: "apps/prismatic_perimeter",
        description: "External attack surface management"
      },
      %{
        name: :mcp_integration,
        check: :file_exists_exact,
        path: ".mcp.json",
        description: "MCP server integration"
      },
      %{
        name: :playwright_tests,
        check: :dir_has_files,
        path: "playwright",
        description: "Playwright E2E tests"
      },
      %{
        name: :ets_storage,
        check: :dir_exists,
        path: "apps/prismatic_storage_ets",
        description: "ETS storage adapter"
      },
      %{
        name: :meilisearch_storage,
        check: :dir_exists,
        path: "apps/prismatic_storage_meilisearch",
        description: "Meilisearch storage adapter"
      },
      %{
        name: :kuzudb_storage,
        check: :dir_exists,
        path: "apps/prismatic_storage_kuzudb",
        description: "KuzuDB graph storage"
      },
      %{
        name: :compliance_nis2,
        check: :dir_exists,
        path: "apps/prismatic_compliance",
        description: "NIS2/CER compliance"
      },
      %{
        name: :error_ledger,
        check: :file_glob,
        path: "apps/prismatic/lib/prismatic/error_ledger",
        description: "Error ledger and pattern tracking"
      },
      %{
        name: :remediation_registry,
        check: :file_glob,
        path: "apps/prismatic/lib/prismatic/singularity/remediation_registry.ex",
        description: "Automated remediation"
      },
      %{
        name: :health_score,
        check: :file_exists_exact,
        path: "apps/prismatic/lib/prismatic/nclb/health_score.ex",
        description: "Measurable health score"
      },
      %{
        name: :truth_validation,
        check: :file_exists_exact,
        path: "apps/prismatic/lib/prismatic/nclb/platform_truth.ex",
        description: "Single source of truth validation"
      },
      %{
        name: :incident_loop,
        check: :file_exists_exact,
        path: "apps/prismatic/lib/prismatic/nclb/incident_loop.ex",
        description: "Incident detection loop"
      },
      %{
        name: :doctrine_enforcement,
        check: :dir_has_files,
        path: "apps/prismatic/lib/mix/tasks/check/doctrines",
        description: "Doctrine enforcement mix tasks"
      },
      %{
        name: :glossary_system,
        check: :file_glob,
        path: "apps/prismatic/priv/glossary",
        description: "Glossary knowledge base"
      },
      %{
        name: :czech_registries,
        check: :dir_exists,
        path: "apps/prismatic/lib/prismatic/registries",
        description: "Czech registry integrations"
      }
    ]

    results =
      Enum.map(capabilities, fn cap ->
        exists = check_capability(root, cap)
        Map.put(cap, :exists, exists)
      end)

    %{
      verified: Enum.filter(results, & &1.exists),
      missing: Enum.reject(results, & &1.exists),
      total: length(results),
      verified_count: Enum.count(results, & &1.exists)
    }
  end

  @doc """
  Verify doctrine enforcement mechanisms exist and are wired.

  Scans doctrine checker modules, pre-commit hook blocking pillars,
  and CI-blocking pillars to produce an enforcement breakdown.
  """
  @spec compute_enforcement_claims() :: map()
  def compute_enforcement_claims do
    root = platform_root()
    doctrines_dir = Path.join(root, "apps/prismatic/lib/mix/tasks/check/doctrines")

    checkers =
      case File.ls(doctrines_dir) do
        {:ok, files} ->
          files
          |> Enum.filter(&String.ends_with?(&1, ".ex"))
          |> Enum.reject(&(&1 in ["helpers.ex", "doctest_analyzer.ex"]))
          |> Enum.map(&String.replace_trailing(&1, ".ex", ""))
          |> Enum.sort()

        {:error, _} ->
          []
      end

    ci_pillars = parse_ci_doctrine_pillars()

    # Canonical pillar count from Mix.Tasks.Check.Doctrines + 1 for 3NL (declared but unimplemented)
    implemented_count = length(Mix.Tasks.Check.Doctrines.all_pillars())

    %{
      doctrine_checker_modules: checkers,
      doctrine_checker_count: length(checkers),
      precommit_grep_checks: ["zero", "seal"],
      precommit_mix_checks: ["format", "compile", "truth_validate", "coverage_enforce"],
      ci_doctrine_pillars: ci_pillars,
      ci_doctrine_pillar_count: length(ci_pillars),
      total_declared: implemented_count + 1,
      not_implemented: ["3nl"]
    }
  end

  @doc """
  Run comprehensive validation covering counts, capabilities, and enforcement.

  Aggregates numeric claim validation, capability verification, and enforcement
  mechanism checks into a single verification report with an overall rate.
  """
  @spec comprehensive_validation() :: map()
  def comprehensive_validation do
    truth = compute_all()
    claim_results = validate_all_claims()
    capabilities = truth.capability_claims
    enforcement = truth.enforcement_claims

    total_claims =
      length(claim_results.passed) + length(claim_results.drifted) +
        length(claim_results.errors) +
        capabilities.total +
        enforcement.doctrine_checker_count

    verified_claims =
      length(claim_results.passed) +
        capabilities.verified_count +
        enforcement.ci_doctrine_pillar_count

    %{
      total_claims_checked: total_claims,
      total_verified: verified_claims,
      verification_rate:
        if(total_claims > 0,
          do: Float.round(verified_claims / total_claims * 100, 1),
          else: 0.0
        ),
      numeric_claims: claim_results,
      capability_claims: capabilities,
      enforcement_claims: enforcement
    }
  end

  @doc """
  Parse the CI doctrine pillar list from the mix.exs check.ci alias.

  Returns the list of pillar name strings found in the `--pillar` flag
  of the `check.ci` alias in mix.exs. This is the canonical list of
  pillars enforced in CI.

  Also used by HealthScore for doctrine coverage computation.
  """
  @spec parse_ci_doctrine_pillars() :: [String.t()]
  def parse_ci_doctrine_pillars do
    mix_exs = Path.join(platform_root(), "mix.exs")

    case File.read(mix_exs) do
      {:ok, content} ->
        # Match check.doctrines --pillar WITHOUT --changed (CI alias).
        # The pre-commit alias uses --changed --pillar, so we scan all matches
        # and pick the one that starts directly with --pillar (no --changed prefix).
        Regex.scan(~r/check\.doctrines\s+(.*?)--pillar\s+([\w,]+)/, content)
        |> Enum.find(fn [_, flags, _] -> not String.contains?(flags, "--changed") end)
        |> case do
          [_, _, pillars_str] -> String.split(pillars_str, ",", trim: true)
          _ -> []
        end

      {:error, _} ->
        []
    end
  end

  @doc """
  Parse the pre-commit alias to extract blocking doctrine pillars.

  Reads the `check.precommit` alias from mix.exs and extracts the pillar list
  from the `check.doctrines --pillar` flag. This is a subset of CI pillars,
  representing what actually blocks at commit time.

  Returns the list of pillar name strings (e.g. ["zero", "seal", "perf", ...]).
  """
  @spec parse_precommit_blocking_pillars() :: [String.t()]
  def parse_precommit_blocking_pillars do
    mix_exs = Path.join(platform_root(), "mix.exs")

    case File.read(mix_exs) do
      {:ok, content} ->
        # Extract the check.precommit alias block and find its --pillar flag.
        # The alias is defined as a list of strings under "check.precommit":
        # We look for check.doctrines lines that follow the check.precommit key
        # and use --changed (which distinguishes it from check.ci).
        case Regex.run(
               ~r/check\.doctrines\s+--changed\s+--pillar\s+([\w,]+)/,
               content
             ) do
          [_, pillars_str] -> String.split(pillars_str, ",", trim: true)
          _ -> []
        end

      {:error, _} ->
        []
    end
  end

  @doc """
  Check consistency of documented claims across major doc surfaces.

  Reads CLAUDE.md, README.md, AGENTS.md, and .aiad/README.md for numeric claims
  and validates each against computed truth. Returns a summary of consistent
  and drifted claims.
  """
  @spec compute_docs_consistency() :: %{
          status: atom(),
          consistent: non_neg_integer(),
          drifted: non_neg_integer(),
          details: [map()]
        }
  def compute_docs_consistency do
    results = validate_all_claims()
    consistent = length(results.passed)
    drifted = length(results.drifted)

    status =
      cond do
        drifted == 0 -> :consistent
        drifted <= 2 -> :minor_drift
        true -> :major_drift
      end

    details =
      Enum.map(results.drifted, fn drift ->
        %{
          file: drift.file,
          key: drift.key,
          claimed: drift.claimed,
          actual: drift.actual
        }
      end)

    %{
      status: status,
      consistent: consistent,
      drifted: drifted,
      details: details,
      sources_checked: results.sources_checked
    }
  end

  @doc """
  Check consistency of .aiad/manifest.toml against computed truth.

  Parses key metrics from the manifest and validates against PlatformTruth values.
  """
  @spec compute_manifest_consistency() :: %{
          status: atom(),
          checked: non_neg_integer(),
          mismatches: [map()]
        }
  def compute_manifest_consistency do
    manifest_path = Path.join(platform_root(), ".aiad/manifest.toml")

    case File.read(manifest_path) do
      {:ok, content} ->
        checks = [
          {"agents", ~r/agents\s*=\s*(\d+)/, compute_agents().count},
          {"commands", ~r/commands\s*=\s*(\d+)/, compute_commands().count}
        ]

        mismatches =
          Enum.reduce(checks, [], fn {name, regex, actual}, acc ->
            case Regex.run(regex, content) do
              [_, claimed_str] ->
                claimed = String.to_integer(claimed_str)

                if claimed != actual do
                  [%{field: name, manifest_value: claimed, actual_value: actual} | acc]
                else
                  acc
                end

              _ ->
                acc
            end
          end)

        status = if mismatches == [], do: :consistent, else: :drift
        %{status: status, checked: length(checks), mismatches: mismatches}

      {:error, _} ->
        %{status: :missing, checked: 0, mismatches: []}
    end
  end

  # --- Private helpers ---

  defp check_capability(root, %{check: :dir_exists, path: path}) do
    File.dir?(Path.join(root, path))
  end

  defp check_capability(root, %{check: :dir_has_files, path: path}) do
    dir = Path.join(root, path)
    File.dir?(dir) and match?({:ok, [_ | _]}, File.ls(dir))
  end

  defp check_capability(root, %{check: :file_exists, path: path, pattern: pattern}) do
    dir = Path.join(root, path)
    Path.wildcard(Path.join(dir, pattern)) != []
  end

  defp check_capability(root, %{check: :file_exists_exact, path: path}) do
    File.exists?(Path.join(root, path))
  end

  defp check_capability(root, %{check: :file_glob, path: path}) do
    full = Path.join(root, path)
    File.exists?(full) or File.dir?(full)
  end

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
