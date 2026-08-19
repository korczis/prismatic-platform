# TACH:EXEMPT - Infrastructure module, not business logic
defmodule Prismatic.NCLB.Inventory.Semantics do
  @moduledoc """
  Machine-readable definitions for every counted platform fact.

  A count without a definition is not a fact — it is a number two tools can
  both compute "correctly" and still disagree about. Every entry here records
  what is counted, what is excluded, and the shell command that reproduces the
  number independently of this codebase.

  These definitions are emitted into the inventory payload, so a consumer that
  disagrees with a count can see exactly which rule produced it.
  """

  @definitions %{
    "umbrella_apps" => %{
      term: "umbrella application",
      definition:
        "A directory directly under apps/ that contains a mix.exs. The root mix.exs sets " <>
          "apps_path: \"apps\" with no apps: key, so membership is implicit and unconditional.",
      includes: "directories under apps/ with mix.exs",
      excludes:
        "plain files under apps/ (README.md, README_TEMPLATE.md); nested apps/*/apps/ build debris",
      reproduce: "find apps -maxdepth 1 -mindepth 1 -type d | wc -l",
      caveat:
        "`ls apps | wc -l` is wrong: it counts two README files as apps. " <>
          "Release-reachability is a different question with a different answer."
    },
    "aiad_agents" => %{
      term: "canonical AIAD agent",
      definition:
        "A git-tracked *.agent.md file anywhere under .aiad/agents/, excluding backups/ and templates.",
      includes:
        "nested domain subdirectories (meta-evolution/, osint/, quantum-security/, transcendent-architecture/)",
      excludes:
        "backups/, *.template.md, README.md, registry.jsonl, .yaml files, .aiad/agents-sandbox/",
      reproduce:
        "find .aiad/agents -name '*.agent.md' -not -path '*/backups/*' -not -name '*.template.md' | wc -l",
      caveat:
        "A flat glob (.aiad/agents/*.agent.md) silently drops 6 agents living in subdirectories. " <>
          "`git ls-files '.aiad/agents/**/*.agent.md'` is ALSO wrong: git ls-files does not " <>
          "expand ** recursively and matches only one level deep. " <>
          "Frontmatter presence is a discoverability property, not an identity property: " <>
          "an agent without frontmatter is a real agent that Claude Code cannot yet invoke."
    },
    "aiad_commands" => %{
      term: "canonical AIAD command",
      definition:
        "A git-tracked *.md file at the top level of .aiad/commands/, excluding README.md.",
      includes: "all command definitions regardless of whether they carry a command-spec block",
      excludes: "README.md (documents the directory contract), registry.jsonl",
      reproduce: "find .aiad/commands -type f -name '*.md' ! -name 'README.md' | wc -l",
      caveat:
        "README.md must be excluded or the platform claims a command named /README. " <>
          "Filtering on the command-spec block would wrongly drop 4 live commands " <>
          "(discover, innovation-pipeline, turbo, universal-ai) — that is a lint concern, " <>
          "not a definition. The Zola mirror under apps/prismatic_web/priv/content/commands/ " <>
          "is a divergent copy, not a symlink, and is never counted."
    },
    "aiad_policies" => %{
      term: "policy document",
      definition: "A git-tracked *.policy.md file in .aiad/policies/.",
      includes: "both blocking and advisory policy documents",
      excludes:
        "retries.yml and scheduling.yml (config, misfiled here); *.md files that missed the .policy.md convention",
      reproduce: "find .aiad/policies -name '*.policy.md' | wc -l",
      caveat:
        "Policies are NOT pillars. Only a minority of policy documents map to a doctrine " <>
          "pillar prefix; the rest are ungated advisory doctrine. 11 policy documents " <>
          "currently miss the .policy.md naming convention and are therefore undercounted."
    },
    "aiad_workflows" => %{
      term: "canonical AIAD workflow",
      definition: "A git-tracked *.workflow.md file in .aiad/workflows/.",
      includes: "workflow definitions carrying the workflow-spec yaml contract",
      excludes:
        ".claude/workflows/ (freeform prose documentation, a different entity); " <>
          "README.md; *.pipe.md; lifecycle .yml configs",
      reproduce: "find .aiad/workflows -name '*.workflow.md' | wc -l",
      caveat:
        "Summing .aiad/workflows and .claude/workflows double-counts: 8 normalized basenames " <>
          "exist in both roots. The two directories are genuinely distinct — different " <>
          "naming conventions, different structure, different content format — not mirrors."
    },
    "doctrine_pillars" => %{
      term: "doctrine pillar",
      definition:
        "An atom in @all_pillars in Mix.Tasks.Check.Doctrines — the set the CI doctrine " <>
          "runner can actually execute.",
      includes: "pillars with a wired checker module",
      excludes:
        "pillars documented but never wired (3NL, CZE, BURL, CDUP, SCTX, FAST); " <>
          "the mloc checker module, which is implemented but absent from @all_pillars",
      reproduce: "grep '@all_pillars' apps/prismatic/lib/mix/tasks/check/doctrines.ex",
      caveat:
        "At least four different pillar counts are defensible and mean different things: " <>
          "documented in CLAUDE.md, wired in @all_pillars, enforced by mix check.ci, and " <>
          "enforced by mix check.precommit. Publishing one number without saying which is " <>
          "the origin of the pillar-count disputes."
    },
    "pre_commit_hooks" => %{
      term: "pre-commit hook",
      definition:
        "A script file in .githooks/pre-commit.d/. Presence and invocation are counted separately.",
      includes: "every executable hook script present on disk",
      excludes: "README.md",
      reproduce: "ls .githooks/pre-commit.d/ | grep -v README | wc -l",
      caveat:
        ".githooks/pre-commit invokes a hardcoded list of hooks — there is no loop over the " <>
          "directory. Most hook scripts present on disk are never executed. Counting files " <>
          "present as 'enforcement' overstates what actually runs, so the inventory reports " <>
          "present, invoked, and dead as distinct numbers."
    },
    "source_files" => %{
      term: "production source file",
      definition: "A git-tracked .ex file under apps/*/lib/.",
      includes: "umbrella application library code only",
      excludes:
        "test files; .exs scripts; root lib/; perimeter_standalone/; prismatic-mcp-cluster/; " <>
          "deps/; _build/; garden/",
      reproduce: "git ls-files apps/ | grep -E '^apps/[^/]+/lib/.*\\.ex$' | wc -l",
      caveat:
        "Published claims in the 15k-20k range count the entire tree, not apps/*/lib/. " <>
          "Those are different measurements, not drift — but they must not be labelled " <>
          "with the same name."
    },
    "test_files" => %{
      term: "test file",
      definition: "A git-tracked *_test.exs file under apps/*/test/.",
      includes: "ExUnit-discoverable test modules in umbrella applications",
      excludes:
        "test/support/ helpers; *_test.ex files (wrong extension, not loaded by ExUnit); root test/",
      reproduce: "git ls-files apps/ | grep -E '^apps/[^/]+/test/.*_test\\.exs$' | wc -l",
      caveat:
        "A large number of *_test.ex files (note: .ex, not .exs) exist under apps/*/test/. " <>
          "ExUnit does not load them and mix compile does not compile them, since they sit " <>
          "outside elixirc_paths. Any test count shifts substantially depending on whether " <>
          "the glob is _test.exs or _test.ex*. This count says nothing about which tests execute."
    }
  }

  @doc "Return the definition map for every counted fact."
  @spec all() :: map()
  def all, do: @definitions

  @doc "Return the definition for one fact key, or `:error` if undefined."
  @spec fetch(String.t()) :: {:ok, map()} | :error
  def fetch(key), do: Map.fetch(@definitions, key)

  @doc "Return every fact key that carries a definition."
  @spec keys() :: [String.t()]
  def keys, do: @definitions |> Map.keys() |> Enum.sort()
end
