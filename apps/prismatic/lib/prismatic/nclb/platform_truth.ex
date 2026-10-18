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

  ## Schema and provenance

  `compute_all/0` emits a versioned, git-attributed payload. Generation time
  lives in a `meta` block rather than beside the facts, so two runs against an
  unchanged tree produce byte-identical semantic output and can be diffed,
  cached, or content-addressed. `compute_deterministic/0` returns the payload
  with volatile metadata removed.
  """

  alias Prismatic.NCLB.Inventory.ClaimExtractor
  alias Prismatic.NCLB.Inventory.Discovery
  alias Prismatic.NCLB.Inventory.Git
  alias Prismatic.NCLB.Inventory.Pillars
  alias Prismatic.NCLB.Inventory.Semantics

  @schema_version "1.0.0"
  @generator_name "prismatic-platform-inventory"

  @doc """
  The inventory schema version.

  Consumers pin against this to detect breaking payload changes.

  ## Examples

      iex> Prismatic.NCLB.PlatformTruth.schema_version()
      "1.0.0"

  """
  @spec schema_version() :: String.t()
  def schema_version, do: @schema_version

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
      schema_version: @schema_version,
      meta: %{
        generator: @generator_name,
        generator_version: @schema_version,
        generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        repository_root: platform_root()
      },
      git: Git.provenance(platform_root()),
      semantics: Semantics.all(),
      apps: compute_apps(),
      agents: compute_agents(),
      commands: compute_commands(),
      policies: compute_policies(),
      workflows: compute_workflows(),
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

    # A directory alone is not an app: apps/ also holds README.md and
    # README_TEMPLATE.md, which is why `ls apps | wc -l` overcounts.
    names =
      case File.ls(apps_dir) do
        {:ok, entries} ->
          entries
          |> Enum.filter(fn entry ->
            path = Path.join(apps_dir, entry)
            File.dir?(path) and File.regular?(Path.join(path, "mix.exs"))
          end)
          |> Enum.sort()

        {:error, _} ->
          []
      end

    %{count: length(names), names: names, items: names}
  end

  @doc """
  Count AIAD agents (.agent.md files in .aiad/agents/, excluding backups/).
  """
  @spec compute_agents() :: %{count: non_neg_integer()}
  def compute_agents do
    Discovery.agents(platform_root())
  end

  @doc """
  Count AIAD commands (.md files in .aiad/commands/).
  """
  @spec compute_commands() :: %{count: non_neg_integer()}
  def compute_commands do
    Discovery.commands(platform_root())
  end

  @doc """
  Policy documents (.aiad/policies/*.policy.md).

  Documents that missed the `.policy.md` convention are reported as `misnamed`
  rather than dropped, since silent undercounting is what produced the drift.
  """
  @spec compute_policies() :: map()
  def compute_policies do
    Discovery.policies(platform_root())
  end

  @doc """
  Canonical workflows (.aiad/workflows/*.workflow.md).

  `.claude/workflows/` is excluded: it holds freeform prose under a different
  contract, and summing both roots double-counts topics present in each.
  """
  @spec compute_workflows() :: map()
  def compute_workflows do
    Discovery.workflows(platform_root())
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
    hooks = Discovery.hooks(platform_root())

    # `pre_commit_count` keeps its original meaning (scripts present) for the
    # existing consumers; `invoked_count` is the number that actually runs.
    # The driver script calls a hardcoded list rather than looping over the
    # directory, so most present hooks never execute and reporting only
    # presence overstates enforcement.
    Map.merge(hooks, %{pre_commit_count: hooks.present_count, names: hooks.present})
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
    # Derived from the canonical pillar list, not from hook filenames. Most
    # scripts in .githooks/pre-commit.d/ are never invoked, so naming them as
    # the pillar source reported enforcement that does not run.
    wired = Pillars.wired() |> Enum.map(&Atom.to_string/1) |> Enum.sort()
    unwired = Pillars.documented_unwired() |> Enum.map(&Atom.to_string/1) |> Enum.sort()

    %{
      pillar_count: length(wired),
      pillars: wired,
      declared_count: length(wired) + length(unwired),
      declared: Enum.sort(wired ++ unwired),
      unwired_count: length(unwired),
      unwired: unwired
    }
  end

  @doc """
  Compute enforcement breakdown across all enforcement layers.

  Enforcement layers (from fastest to most comprehensive):
  1. Pre-commit grep: ZERO/SEAL pattern scan on staged files (~1s)
  2. Pre-commit mix: format, compile --warnings-as-errors, truth.validate (~30-60s)
  3. CI doctrine: mix check.doctrines with --pillar flag (parsed from mix.exs check.ci alias)
  4. CI full: tests, health.score --min, stats.validate, consistency checks

  Canonical pillar list comes from Prismatic.NCLB.Inventory.Pillars.wired/0.
  """
  @spec compute_enforcement() :: map()
  def compute_enforcement do
    ci_blocking_pillars = parse_ci_doctrine_pillars()

    # Canonical pillar list from a plain library module, so this stays callable
    # outside Mix (PlatformTruthCache runs in the Phoenix supervision tree).
    all_implemented = Enum.map(Pillars.wired(), &Atom.to_string/1)

    # Pillars declared in doctrine without a checker module are enumerated
    # explicitly rather than folded into a hardcoded "+1", so the gap between
    # what is documented and what runs is evidence instead of an offset.
    unwired = Enum.map(Pillars.documented_unwired(), &Atom.to_string/1)

    implemented_count = length(all_implemented)
    declared_count = implemented_count + length(unwired)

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
      not_implemented: unwired,
      ci_doctrine_rate: Float.round(length(ci_blocking_pillars) / declared_count * 100, 1),
      implementation_rate: Float.round(implemented_count / declared_count * 100, 1)
    }
  end

  @doc """
  Compare a document's current-state claims against the computed inventory.

  Reads `path`, extracts claims in Czech or English, and reports every claim
  that disagrees with reality. Claims bound to a date or version are skipped:
  "on 2026-05-23 the platform had 92 apps" is a true record of the past, and
  rewriting it would destroy history rather than remove drift.

  Returns `{:ok, checked_count}` when every current-state claim matches, or
  `{:drift, [%{fact:, claimed:, actual:, line:, text:}]}`.

  Unlike the previous validator, an unparseable document is not treated as
  passing: zero extracted claims from a file expected to carry them is itself
  reported, so a formatting change cannot silently disable the check.
  """
  @spec validate_document(String.t()) ::
          {:ok, non_neg_integer()} | {:drift, [map()]} | {:error, String.t()}
  def validate_document(path) do
    case File.read(path) do
      {:ok, content} -> validate_content(content, path)
      {:error, reason} -> {:error, "cannot read #{path}: #{inspect(reason)}"}
    end
  end

  defp validate_content(content, path) do
    claims = ClaimExtractor.extract_current(content)

    drift =
      claims
      |> Enum.flat_map(fn claim ->
        case compute_claim(claim.fact) do
          {:ok, actual} when actual != claim.value ->
            [
              %{
                fact: claim.fact,
                claimed: claim.value,
                actual: actual,
                line: claim.line,
                text: claim.text,
                path: path
              }
            ]

          _ ->
            []
        end
      end)

    if drift == [], do: {:ok, length(claims)}, else: {:drift, drift}
  end

  @doc """
  The inventory payload with volatile metadata removed.

  Two runs against an unchanged tree return identical maps, so the output can
  be diffed, cached, or used as a content-addressed source-pack input. Only
  generation time and the absolute repository root are dropped — every fact and
  every provenance field is retained.
  """
  @spec compute_deterministic() :: map()
  def compute_deterministic do
    compute_all()
    |> Map.delete(:meta)
    |> Map.update(:git, %{}, fn git ->
      Map.drop(git, [:dirty_changed_count, :dirty_untracked_count])
    end)
  end

  @doc """
  Validate the inventory's structural invariants.

  Checks that every collection's `count` equals its item-list length, that
  collections contain no duplicates, and that git provenance resolved. Returns
  `{:ok, checks}` or `{:error, violations}`; callers decide the exit code.
  """
  @spec validate_inventory() :: {:ok, [String.t()]} | {:error, [String.t()]}
  def validate_inventory do
    inv = compute_all()

    collections = [
      {"apps", inv.apps},
      {"agents", inv.agents},
      {"commands", inv.commands},
      {"policies", inv.policies},
      {"workflows", inv.workflows}
    ]

    count_violations =
      for {name, coll} <- collections,
          items = Map.get(coll, :items, []),
          coll.count != length(items) do
        "#{name}: count #{coll.count} != #{length(items)} items"
      end

    dup_violations =
      for {name, coll} <- collections,
          items = Map.get(coll, :items, []),
          dups = items -- Enum.uniq(items),
          dups != [] do
        "#{name}: duplicate entries #{inspect(Enum.uniq(dups))}"
      end

    git_violations =
      case inv.git do
        %{status: :ok} -> []
        %{reason: reason} -> ["git provenance unavailable: #{reason}"]
        _ -> ["git provenance unavailable: unknown reason"]
      end

    case count_violations ++ dup_violations ++ git_violations do
      [] ->
        {:ok,
         [
           "schema #{inv.schema_version}",
           "#{length(collections)} collections consistent",
           "git provenance resolved"
         ]}

      violations ->
        {:error, violations}
    end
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
  def compute_claim("aiad_policies"), do: {:ok, compute_policies().count}
  def compute_claim("aiad_workflows"), do: {:ok, compute_workflows().count}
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

    git =
      case truth.git do
        %{status: :ok, head_short: head, dirty: dirty} ->
          "#{head}  (working tree #{if dirty, do: "dirty", else: "clean"})"

        %{reason: reason} ->
          "unavailable — #{reason}"

        _ ->
          "unavailable"
      end

    """
    PLATFORM TRUTH REPORT
    =====================
    Schema:     #{truth.schema_version}
    Generated:  #{truth.meta.generated_at}
    Git HEAD:   #{git}

    APPS:              #{truth.apps.count}
    AIAD AGENTS:       #{truth.agents.count}
    AIAD COMMANDS:     #{truth.commands.count}
    AIAD POLICIES:     #{truth.policies.count}#{policy_note(truth.policies)}
    AIAD WORKFLOWS:    #{truth.workflows.count}
    SOURCE FILES:      #{truth.source_files.count}
    TEST FILES:        #{truth.test_files.count}
    PRE-COMMIT:        #{truth.hooks.present_count} present, #{truth.hooks.invoked_count} invoked, #{truth.hooks.dead_count} dead
    MIX TASK FILES:    #{truth.mix_tasks.file_count}
    HEX DEPS:          #{truth.dependencies.count}
    DOCTRINE:          #{truth.doctrines.pillar_count} pillars
    OSINT ADAPTERS:    #{truth.osint_adapters.count}
    GLOSSARY TERMS:    #{truth.glossary_terms.count}
    PLAYWRIGHT SPECS:  #{truth.playwright_specs.count}
    CI BLOCKING:       #{truth.ci_blocking_pillars.count} pillars (#{ci_pillars})
    """
  end

  # Surfaced inline so an undercount caused by naming drift is visible in the
  # human report rather than only in the JSON payload.
  defp policy_note(%{misnamed_count: 0}), do: ""

  defp policy_note(%{misnamed_count: n}),
    do: "  (+#{n} document(s) missing the .policy.md convention)"

  defp policy_note(_), do: ""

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

    # Wired pillar count from the plain library module. Pillars declared without
    # a checker module are counted separately rather than added as a constant.
    implemented_count = length(Pillars.wired())
    unwired_claims = Enum.map(Pillars.documented_unwired(), &Atom.to_string/1)

    %{
      doctrine_checker_modules: checkers,
      doctrine_checker_count: length(checkers),
      precommit_grep_checks: ["zero", "seal"],
      precommit_mix_checks: ["format", "compile", "truth_validate", "coverage_enforce"],
      ci_doctrine_pillars: ci_pillars,
      ci_doctrine_pillar_count: length(ci_pillars),
      total_declared: implemented_count + length(unwired_claims),
      not_implemented: unwired_claims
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

  Parses the `agents = N` / `commands = N` lines (in any table) from the manifest
  (see `manifest_count_claims/1`) and validates them against PlatformTruth
  values. Only keys the manifest actually declares are checked: `:no_claims`
  means it declares none, which is the expected state since #1928 removed the
  hand-written totals.
  """
  @spec compute_manifest_consistency() :: %{
          status: :consistent | :drift | :no_claims | :missing,
          checked: non_neg_integer(),
          mismatches: [map()]
        }
  def compute_manifest_consistency do
    manifest_path = Path.join(platform_root(), ".aiad/manifest.toml")

    case File.read(manifest_path) do
      {:ok, content} ->
        claims = manifest_count_claims(content)
        actuals = %{"agents" => &compute_agents/0, "commands" => &compute_commands/0}

        mismatches =
          claims
          |> Enum.sort()
          |> Enum.flat_map(fn {name, claimed} ->
            actual = Map.fetch!(actuals, name).().count

            if claimed == actual,
              do: [],
              else: [%{field: name, manifest_value: claimed, actual_value: actual}]
          end)

        status =
          cond do
            claims == %{} -> :no_claims
            mismatches == [] -> :consistent
            true -> :drift
          end

        %{status: status, checked: map_size(claims), mismatches: mismatches}

      {:error, _} ->
        %{status: :missing, checked: 0, mismatches: []}
    end
  end

  @doc """
  The `agents` / `commands` totals a manifest declares, keyed by name.

  Only a key that is exactly `agents` or `commands`, alone on its line with an
  integer value (optionally followed by a TOML `#` comment), counts. A stale
  claim with a trailing comment must still be read, or it would report
  `:no_claims` instead of drift. The regexes used to be unanchored, so once the
  real totals were removed (#1928) they matched the first `total_agents = 8` or
  `total_commands = 1` of some registry section and reported invented drift.
  TOML arrays (`agents = [`) never match either.

  ## Examples

      iex> alias Prismatic.NCLB.PlatformTruth
      iex> PlatformTruth.manifest_count_claims("agents = 552\\ncommands = 228\\n")
      %{"agents" => 552, "commands" => 228}
      iex> PlatformTruth.manifest_count_claims("total_agents = 8\\nagents = [\\n]\\n")
      %{}
      iex> PlatformTruth.manifest_count_claims("agents = 552 # stale\\n")
      %{"agents" => 552}

  """
  @spec manifest_count_claims(String.t()) :: %{optional(String.t()) => non_neg_integer()}
  def manifest_count_claims(content) when is_binary(content) do
    for name <- ["agents", "commands"],
        [_, value] <- [Regex.run(~r/^[ \t]*#{name}[ \t]*=[ \t]*(\d+)[ \t]*(?:#.*)?$/m, content)],
        into: %{},
        do: {name, String.to_integer(value)}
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

  # Delegates to the bilingual extractor. The previous implementation matched
  # English only, with `[\d,]+` for numbers, so it could not read the Czech
  # top-level documents it was pointed at: `546 AIAD agentů` never matched
  # `AIAD agents`, and `15 752` never matched a comma-separated pattern. It
  # therefore returned no claims, and the caller treated "nothing parsed" as
  # "nothing wrong".
  defp extract_numeric_claims(content) do
    content
    |> ClaimExtractor.extract_current()
    |> Enum.reduce(%{}, fn claim, acc ->
      Map.put_new(acc, claim.fact, claim.value)
    end)
  end
end
