defmodule Prismatic.Dev.Validation.Profiles do
  @moduledoc """
  The canonical validation node registry — the single place where the meaning
  of FAST / STANDARD / MERGE / FULL is defined.

  Every node records `absorbed_from` provenance pointing at the legacy surface
  it replaces (mix.exs aliases, `scripts/ci/quality-*.sh`, `.githooks`,
  `scripts/wt/operations.sh::wt_test`, `scripts/ci/local-gitlab-ci.sh`,
  GitLab YAML). The EPIC 0 evidence base for this union lives in
  `docs/development/tooling-consolidation/` (see `topology.md` §2 and
  `parity-old-baseline.md`).

  Deliberate, documented semantic changes vs the legacy surfaces
  (none of them silent — each is recorded in the parity report):

    * **D1 — forced compile relocation**: `check.precommit` forced a full
      umbrella recompile (`--force`, measured ≈ 231 s floor per commit) on
      every commit. Canonically, incremental `compile.strict` runs from
      FAST, and the forced variant (`compile.strict --force`) is a
      FULL-profile node (`:compile_forced`) that *supersedes* the incremental
      one. Both use `compile.strict` because a root
      `compile --warnings-as-errors` exits 0 on a child app's warning (#2070).
    * **D2 — content-scoped promo/dd gates**: `promo.*` link checks and
      `dd.cases.validate` run only when content/cases paths changed — link
      graphs cannot change when no content file changed.
    * **D3 — Layer-1 grep subsumption**: the pre-commit hook's inline
      ZERO/SEAL grep is a drifted subset of the `zero`/`seal` pillars already
      executed by `:doctrines_changed`; it has no separate node.
    * **Profiles are cumulative** with `supersedes` dedup: e.g. FULL runs
      `:doctrines_all` and therefore skips `:doctrines_changed`.
  """

  alias Prismatic.Dev.Validation.Node

  @ci_test_exclusions ~w(--exclude integration --exclude e2e --exclude slow
                         --exclude property --exclude performance --exclude external)

  @doctrine_pillars_changed "zero,seal,perf,hygiene,nmnd,tach,deps,rdme"
  @doctrine_pillars_all "zero,seal,perf,hygiene,nmnd,tach,docs,deps,rdme,nwb,fllm,otel,m5m,nclb,gitl,know,nllb"

  @promo_paths ~r{^(apps/prismatic_web/priv/content/|sites/promo/)}
  @dd_paths ~r{^cases/}
  @osint_paths ~r{osint|tool_detail|tool_registry|toolbox|category_live}
  @deps_paths ~r{(^|/)mix\.(exs|lock)$}

  @doc """
  The full canonical node registry, in stable definition order.

  ## Examples

      iex> nodes = Prismatic.Dev.Validation.Profiles.nodes()
      iex> Enum.map(nodes, & &1.id) |> Enum.uniq() |> length() == length(nodes)
      true
  """
  @spec nodes() :: [Node.t()]
  def nodes do
    [
      # ── FAST ──────────────────────────────────────────────────────────────
      %Node{
        id: :format_check,
        description: "mix format --check-formatted (whole tree)",
        profile: :fast,
        # The guard first drops mix format's subdirectory cache (absolute
        # paths, reused without comparing the cwd, #2072). --purge-only: this
        # node also runs inside the merge-result worktree, which shares the
        # pushing worktree's build directory by design.
        command:
          {:shell,
           [
             "bash",
             "-c",
             "bash scripts/dev/format-cache-guard.sh --purge-only && mix format --check-formatted"
           ]},
        class: :blocking,
        fingerprint_inputs: [:tree, :toolchain],
        absorbed_from: [
          "mix.exs check.precommit step 1",
          "scripts/ci/quality-fast.sh step 1",
          "scripts/ci/quality-full.sh step 1",
          "scripts/wt/operations.sh wt_test"
        ]
      },
      %Node{
        id: :compile_affected,
        # Not `mix compile --warnings-as-errors`: at the umbrella root it exits 0
        # while a child app prints a warning (#2070). compile.strict fails on
        # every warning the compiler recorded for an apps/ project.
        description: "mix compile.strict (incremental; replays recorded warnings)",
        profile: :fast,
        requires: [:format_check],
        command: {:mix, ["compile.strict"]},
        class: :blocking,
        timeout_ms: 3_600_000,
        fingerprint_inputs: [:tree, :toolchain, :lockfile],
        absorbed_from: [
          "scripts/ci/quality-fast.sh step 2",
          "scripts/wt/operations.sh wt_test",
          "mix.exs check.precommit step 2 (minus --force — decision D1)"
        ]
      },
      %Node{
        id: :doctrines_changed,
        description: "mix check.doctrines --changed (8 pre-commit pillars, staged files)",
        profile: :fast,
        requires: [:compile_affected],
        command: {:mix, ["check.doctrines", "--changed", "--pillar", @doctrine_pillars_changed]},
        class: :blocking,
        fingerprint_inputs: [:changed_files, :toolchain],
        absorbed_from: [
          "mix.exs check.precommit step 3",
          ".githooks/pre-commit Layer 1 ZERO/SEAL grep (subset — decision D3)",
          ".githooks/pre-commit Layer 2"
        ]
      },

      # ── STANDARD ──────────────────────────────────────────────────────────
      %Node{
        id: :ratchet_zero_bare_rescue,
        description: "ZERO bare-rescue ratchet (baseline-gated full-tree scan)",
        profile: :standard,
        command: {:shell, ["bash", "scripts/validate-zero-bare-rescue.sh", "check"]},
        class: :blocking,
        fingerprint_inputs: [:tree],
        absorbed_from: ["mix.exs check.precommit", "mix.exs check.ci"]
      },
      %Node{
        id: :ratchet_tach_missing_tests,
        description: "TACH missing-tests ratchet (baseline-gated full-tree scan)",
        profile: :standard,
        command: {:shell, ["bash", "scripts/validate-tach-missing-tests.sh", "check"]},
        class: :blocking,
        fingerprint_inputs: [:tree],
        absorbed_from: ["mix.exs check.precommit", "mix.exs check.ci"]
      },
      %Node{
        id: :ratchet_set_e_arithmetic,
        description: "set -e arithmetic ratchet (((var++)) abort class)",
        profile: :standard,
        command: {:shell, ["bash", "scripts/validate-set-e-arithmetic.sh", "check"]},
        class: :blocking,
        fingerprint_inputs: [:tree],
        absorbed_from: ["mix.exs check.precommit", "mix.exs check.ci"]
      },
      %Node{
        id: :ratchet_fllm_fouc,
        description: "FLLM FOUC ratchet",
        profile: :standard,
        command: {:shell, ["bash", "scripts/validate-fllm-fouc.sh", "check"]},
        class: :blocking,
        fingerprint_inputs: [:tree],
        absorbed_from: ["mix.exs check.precommit", "mix.exs check.ci"]
      },
      %Node{
        id: :ratchet_promo_broken_refs,
        description: "Promo broken-refs ratchet",
        profile: :standard,
        applicability: {:changed_paths, @promo_paths},
        command: {:shell, ["bash", "scripts/validate-promo-broken-refs.sh", "check"]},
        class: :blocking,
        fingerprint_inputs: [:changed_files],
        absorbed_from: ["mix.exs check.precommit", "mix.exs check.ci"]
      },
      %Node{
        id: :ratchet_decision_pipeline,
        description: "Decision-pipeline audit ratchet (advisory Phase 2)",
        profile: :standard,
        command: {:shell, ["bash", "scripts/validate-decision-pipeline-audit.sh", "check"]},
        class: :advisory,
        fingerprint_inputs: [:tree],
        absorbed_from: ["mix.exs check.precommit (|| true)", "mix.exs check.ci (|| true)"]
      },
      %Node{
        id: :ratchet_i18n,
        description: "i18n audit ratchet (advisory Phase 1)",
        profile: :standard,
        command: {:shell, ["bash", "scripts/validate-i18n-audit.sh", "check"]},
        class: :advisory,
        fingerprint_inputs: [:tree],
        absorbed_from: ["mix.exs check.precommit (|| true)", "mix.exs check.ci (|| true)"]
      },
      %Node{
        id: :promo_links,
        description:
          "promo.fix_links --check + promo.check_anchors (content-scoped — decision D2)",
        profile: :standard,
        applicability: {:changed_paths, @promo_paths},
        command:
          {:mix,
           ["do", "promo.fix_links", "--check", "+", "promo.check_anchors", "--check", "--quiet"]},
        class: :blocking,
        fingerprint_inputs: [:changed_files],
        absorbed_from: ["mix.exs check.precommit steps 4-5", "mix.exs check.ci"]
      },
      %Node{
        id: :dd_cases_validate,
        description: "DD canonical case schema gate (cases-scoped — decision D2)",
        profile: :standard,
        applicability: {:changed_paths, @dd_paths},
        command: {:mix, ["dd.cases.validate", "--quiet"]},
        class: :blocking,
        fingerprint_inputs: [:changed_files],
        absorbed_from: ["mix.exs check.precommit"]
      },
      %Node{
        id: :osint_pipeline_tests,
        description: "OSINT tool pipeline tests (osint-path-scoped)",
        profile: :standard,
        applicability: {:changed_paths, @osint_paths},
        command:
          {:mix,
           [
             "test",
             "apps/prismatic_osint_core/test/prismatic_osint_core/tool_chain_integration_test.exs",
             "apps/prismatic_osint_core/test/prismatic_osint_core/rate_limiter_test.exs",
             "apps/prismatic_osint_core/test/prismatic_osint_core/tool_registry_test.exs",
             "apps/prismatic_osint_core/test/prismatic_osint_core/tool_executor_test.exs",
             "apps/prismatic_osint_core/test/prismatic_osint_core/tool_test.exs"
           ]},
        env: %{"MIX_ENV" => "test"},
        class: :blocking,
        timeout_ms: 1_800_000,
        fingerprint_inputs: [:changed_files, :toolchain],
        absorbed_from: [".githooks/pre-commit Layer 3"]
      },
      %Node{
        id: :credo_advisory,
        description: "mix credo --mute-exit-status (advisory style report)",
        profile: :standard,
        requires: [:compile_affected],
        command: {:mix, ["credo", "--mute-exit-status"]},
        class: :advisory,
        fingerprint_inputs: [:tree],
        absorbed_from: ["mix.exs check.ci"]
      },
      %Node{
        id: :tests_affected,
        description:
          "mix test --stale with CI tag exclusions (Mix staleness = affected selection)",
        profile: :standard,
        requires: [:compile_affected],
        applicability: :affected_apps,
        command: {:mix, ["test", "--stale", "--max-failures", "10" | @ci_test_exclusions]},
        env: %{"MIX_ENV" => "test"},
        class: :blocking,
        timeout_ms: 3_600_000,
        fingerprint_inputs: [:tree, :toolchain, :lockfile],
        absorbed_from: [
          "scripts/wt/operations.sh wt_test standard (mix test --stale)",
          "mix.exs check.ci test exclusions"
        ]
      },
      %Node{
        id: :truth_validate,
        description: "mix truth.validate (runs LAST — regenerates quality-dna JSON)",
        profile: :standard,
        requires: [:format_check, :compile_affected, :doctrines_changed],
        command: {:mix, ["truth.validate"]},
        class: :blocking,
        fingerprint_inputs: [:tree],
        absorbed_from: [
          "mix.exs check.precommit (last step)",
          "scripts/ci/quality-full.sh step 6"
        ]
      },

      # ── MERGE ─────────────────────────────────────────────────────────────
      %Node{
        id: :deps_unused,
        description: "mix deps.unlock --check-unused (lockfile consistency)",
        profile: :merge,
        applicability: {:changed_paths, @deps_paths},
        command: {:mix, ["deps.unlock", "--check-unused"]},
        class: :blocking,
        fingerprint_inputs: [:lockfile],
        absorbed_from: ["mix.exs deps.audit alias", "scripts/ci/quality-full.sh step 9"]
      },
      %Node{
        id: :merge_result,
        description:
          "Merge-result validation in an isolated worktree (#1929 identity assertion and #1930 differential semantics preserved verbatim)",
        profile: :merge,
        requires: [:compile_affected],
        applicability: {:env_absent, "PRISMATIC_DEV_IN_MERGE_RESULT"},
        command: {:shell, ["bash", "scripts/ci/quality-merge-result.sh"]},
        env: %{"PRISMATIC_DEV_IN_MERGE_RESULT" => "1"},
        class: :blocking,
        timeout_ms: 5_400_000,
        fingerprint_inputs: [:tree, :base_sha, :toolchain],
        absorbed_from: [
          "scripts/ci/quality-merge-result.sh (invoked as node implementation; its mutation suites test_merge_result_*.sh stay valid unmodified)"
        ]
      },

      # ── FULL ──────────────────────────────────────────────────────────────
      %Node{
        id: :compile_forced,
        description: "mix compile.strict --force (full recompile of apps/ — decision D1)",
        profile: :full,
        requires: [:format_check],
        supersedes: [:compile_affected],
        command: {:mix, ["compile.strict", "--force"]},
        class: :blocking,
        timeout_ms: 3_600_000,
        fingerprint_inputs: [:tree, :toolchain, :lockfile],
        absorbed_from: ["mix.exs check.precommit step 2 (--force relocated to FULL)"]
      },
      %Node{
        id: :doctrines_all,
        description: "mix check.doctrines (17 CI pillars, full scan)",
        profile: :full,
        requires: [:compile_forced],
        supersedes: [:doctrines_changed],
        command: {:mix, ["check.doctrines", "--pillar", @doctrine_pillars_all]},
        class: :blocking,
        timeout_ms: 3_600_000,
        fingerprint_inputs: [:tree, :toolchain],
        absorbed_from: ["mix.exs check.ci", "scripts/ci/quality-full.sh step 3"]
      },
      %Node{
        id: :truth_strict,
        description: "mix truth.validate --strict",
        profile: :full,
        requires: [:doctrines_all],
        supersedes: [:truth_validate],
        command: {:mix, ["truth.validate", "--strict"]},
        class: :blocking,
        fingerprint_inputs: [:tree],
        absorbed_from: ["mix.exs check.ci"]
      },
      %Node{
        id: :stats_validate,
        description: "mix prismatic.stats.validate (documented platform statistics)",
        profile: :full,
        command: {:mix, ["prismatic.stats.validate"]},
        class: :blocking,
        fingerprint_inputs: [:tree],
        absorbed_from: ["mix.exs check.ci"]
      },
      %Node{
        id: :check_consistency,
        description: "mix check.consistency",
        profile: :full,
        command: {:mix, ["check.consistency"]},
        class: :blocking,
        fingerprint_inputs: [:tree],
        absorbed_from: ["mix.exs check.ci"]
      },
      %Node{
        id: :credo_strict,
        description: "mix credo --strict",
        profile: :full,
        requires: [:compile_forced],
        supersedes: [:credo_advisory],
        command: {:mix, ["credo", "--strict"]},
        class: :blocking,
        fingerprint_inputs: [:tree],
        absorbed_from: [
          "scripts/ci/quality-full.sh step 5",
          "scripts/wt/operations.sh wt_test strict",
          ".gitlab-ci/scripts/quality-unified.sh"
        ]
      },
      %Node{
        id: :sobelow,
        description: "mix sobelow --config (security static analysis)",
        profile: :full,
        command: {:mix, ["sobelow", "--config"]},
        class: :blocking,
        fingerprint_inputs: [:tree],
        absorbed_from: ["scripts/ci/quality-full.sh step 8", "mix.exs audit alias"]
      },
      %Node{
        id: :hex_audit,
        description: "mix hex.audit (retired/vulnerable dependency advisory database)",
        profile: :full,
        command: {:mix, ["hex.audit"]},
        class: :blocking,
        fingerprint_inputs: [:lockfile],
        absorbed_from: ["mix.exs deps.audit alias", "scripts/ci/quality-full.sh step 9"]
      },
      %Node{
        id: :health_score,
        description: "mix health.score --min 60",
        profile: :full,
        command: {:mix, ["health.score", "--min", "60"]},
        class: :blocking,
        fingerprint_inputs: [:tree],
        absorbed_from: ["mix.exs check.ci"]
      },
      %Node{
        id: :test_full,
        description: "Full test suite with CI tag exclusions",
        profile: :full,
        requires: [:compile_forced],
        supersedes: [:tests_affected],
        command: {:mix, ["test", "--max-failures", "20" | @ci_test_exclusions]},
        env: %{"MIX_ENV" => "test"},
        class: :blocking,
        timeout_ms: 7_200_000,
        fingerprint_inputs: [:tree, :toolchain, :lockfile],
        absorbed_from: [
          "mix.exs check.ci test step",
          "scripts/ci/quality-full.sh step 10",
          "scripts/wt/operations.sh wt_test full"
        ]
      }
    ]
  end

  @doc """
  Nodes belonging to a cumulative profile, before scope filtering.

  ## Examples

      iex> ids = Prismatic.Dev.Validation.Profiles.for_profile(:fast) |> Enum.map(& &1.id)
      iex> ids == [:format_check, :compile_affected, :doctrines_changed]
      true
  """
  @spec for_profile(Node.profile()) :: [Node.t()]
  def for_profile(profile) do
    Enum.filter(nodes(), &Node.in_profile?(&1, profile))
  end
end
