defmodule Mix.Tasks.Aiad.Agents.SyncSymlinksTest do
  @moduledoc """
  Regression test for the agent-registration symlink gap: 386 of 552
  canonical `.aiad/agents/**/*.agent.md` files had no corresponding
  `.claude/agents/<slug>.md` symlink, because the only symlink-creation
  mechanism was a one-time manual backfill (commit `18f9a8eaf7`,
  2026-02-19) that was never wired to run again.

  Exercises `mix aiad.agents.sync_symlinks` against a disposable fixture
  tree (not the real repo's 552 agents) so it never mutates real
  `.claude/agents/` state during the test run.
  """

  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  setup do
    root = Path.join(System.tmp_dir!(), "cdup_sync_fixture_#{System.unique_integer([:positive])}")
    File.mkdir_p!(Path.join(root, ".claude/agents"))
    File.mkdir_p!(Path.join(root, ".aiad/agents"))

    on_exit(fn -> File.rm_rf!(root) end)

    {:ok, root: root}
  end

  defp write_agent(root, slug, content) do
    File.write!(Path.join(root, ".aiad/agents/#{slug}.agent.md"), content)
  end

  defp valid_frontmatter(slug, description) do
    """
    ---
    name: #{slug}
    description: #{description}
    ---

    Body.
    """
  end

  test "reports zero missing when everything is already registered", %{root: root} do
    write_agent(
      root,
      "already-registered",
      valid_frontmatter(
        "already-registered",
        "Already registered agent with a long enough description."
      )
    )

    link = Path.join(root, ".claude/agents/already-registered.md")
    File.ln_s!("../../.aiad/agents/already-registered.agent.md", link)

    output =
      capture_io(fn ->
        assert catch_error_or_ok(fn ->
                 Mix.Tasks.Aiad.Agents.SyncSymlinks.run(["--check", "--root", root])
               end)
      end)

    assert output =~ "Canonical agents: 1"
    assert output =~ "Already registered: 1"
    assert output =~ "Nothing to link."
  end

  test "--check reports a linkable agent with valid frontmatter but does not create it", %{
    root: root
  } do
    write_agent(
      root,
      "hub-link-validator-specialist",
      valid_frontmatter(
        "hub-link-validator-specialist",
        "Validates and fixes /hub/ prefix routing for links between scopes."
      )
    )

    output =
      capture_io(fn ->
        catch_error_or_ok(fn ->
          Mix.Tasks.Aiad.Agents.SyncSymlinks.run(["--check", "--root", root])
        end)
      end)

    assert output =~ "Missing symlink, passes registration checks (linkable): 1"
    refute File.exists?(Path.join(root, ".claude/agents/hub-link-validator-specialist.md"))
  end

  test "skips an agent with no frontmatter and reports the reason", %{root: root} do
    write_agent(root, "no-frontmatter-agent", """
    ---

    ## 3NL+NMND+NWB Universal Doctrine Enforcement

    Some boilerplate with no name/description fields.
    """)

    output =
      capture_io(fn ->
        catch_error_or_ok(fn ->
          Mix.Tasks.Aiad.Agents.SyncSymlinks.run(["--check", "--root", root])
        end)
      end)

    assert output =~ "Missing symlink, passes registration checks (linkable): 0"
    assert output =~ "no-frontmatter-agent: missing `name`"
  end

  test "skips an agent whose frontmatter name is not a valid slug format", %{root: root} do
    write_agent(
      root,
      "universal-ai-coordinator",
      valid_frontmatter(
        "Universal AI Coordinator",
        "Cross-platform coordination agent for multiple AI tool integrations."
      )
    )

    output =
      capture_io(fn ->
        catch_error_or_ok(fn ->
          Mix.Tasks.Aiad.Agents.SyncSymlinks.run(["--check", "--root", root])
        end)
      end)

    assert output =~ "invalid `name`"
  end

  test "skips an agent whose frontmatter name is a valid slug but does not match its own filename",
       %{
         root: root
       } do
    write_agent(
      root,
      "universal-ai-coordinator",
      valid_frontmatter(
        "universal-ai-coordinator-v2",
        "Cross-platform coordination agent for multiple AI tool integrations."
      )
    )

    output =
      capture_io(fn ->
        catch_error_or_ok(fn ->
          Mix.Tasks.Aiad.Agents.SyncSymlinks.run(["--check", "--root", root])
        end)
      end)

    assert output =~ "does not match slug"
  end

  test "skips an agent with a description duplicating an already-registered agent", %{
    root: root
  } do
    shared_description = "Shared description text that is long enough to pass the length check."

    write_agent(root, "existing-agent", valid_frontmatter("existing-agent", shared_description))

    File.ln_s!(
      "../../.aiad/agents/existing-agent.agent.md",
      Path.join(root, ".claude/agents/existing-agent.md")
    )

    write_agent(
      root,
      "duplicate-description-agent",
      valid_frontmatter("duplicate-description-agent", shared_description)
    )

    output =
      capture_io(fn ->
        catch_error_or_ok(fn ->
          Mix.Tasks.Aiad.Agents.SyncSymlinks.run(["--check", "--root", root])
        end)
      end)

    assert output =~
             "duplicate-description-agent: description duplicates an already-registered agent"
  end

  test "rejects BOTH agents when two currently-unregistered candidates share a description, regardless of enumeration order",
       %{root: root} do
    # Regression for an order-dependence bug: the original implementation
    # accumulated a "seen" set incrementally during a single pass over
    # Path.wildcard's results, so whichever of two duplicate-description
    # agents happened to be enumerated FIRST was linked while only the
    # second was rejected — an outcome dependent on filesystem-specific,
    # non-guaranteed wildcard ordering. Both must be rejected, always.
    shared_description =
      "Duplicate description shared between two currently-unregistered candidate agents."

    write_agent(root, "candidate-a", valid_frontmatter("candidate-a", shared_description))
    write_agent(root, "candidate-b", valid_frontmatter("candidate-b", shared_description))

    output =
      capture_io(fn ->
        catch_error_or_ok(fn ->
          Mix.Tasks.Aiad.Agents.SyncSymlinks.run(["--check", "--root", root])
        end)
      end)

    assert output =~ "Missing symlink, passes registration checks (linkable): 0"

    assert output =~
             "candidate-a: description duplicates another currently-unregistered agent"

    assert output =~
             "candidate-b: description duplicates another currently-unregistered agent"

    refute File.exists?(Path.join(root, ".claude/agents/candidate-a.md"))
    refute File.exists?(Path.join(root, ".claude/agents/candidate-b.md"))
  end

  test "a dangling symlink is not treated as registered — the canonical agent is still offered for linking",
       %{root: root} do
    # A stray/broken .claude/agents/<slug>.md symlink (pointing at a
    # nonexistent or wrong target) must not silently mask a canonical
    # agent that has no WORKING registration — Claude Code can't resolve
    # a dangling link any more than a missing one.
    write_agent(
      root,
      "dangling-target-agent",
      valid_frontmatter(
        "dangling-target-agent",
        "A canonical agent whose only existing symlink points at the wrong, nonexistent target."
      )
    )

    File.ln_s!(
      "../../.aiad/agents/this-file-does-not-exist.agent.md",
      Path.join(root, ".claude/agents/dangling-target-agent.md")
    )

    output =
      capture_io(fn ->
        catch_error_or_ok(fn ->
          Mix.Tasks.Aiad.Agents.SyncSymlinks.run(["--check", "--root", root])
        end)
      end)

    assert output =~ "Already registered: 0"
    assert output =~ "Missing symlink, passes registration checks (linkable): 1"
  end

  test "apply mode creates a correct relative symlink for a valid agent", %{root: root} do
    write_agent(
      root,
      "liveview-mount-hardening-specialist",
      valid_frontmatter(
        "liveview-mount-hardening-specialist",
        "Systematic LiveView mount defensive hardening for production resilience."
      )
    )

    capture_io(fn ->
      Mix.Tasks.Aiad.Agents.SyncSymlinks.run(["--root", root])
    end)

    link = Path.join(root, ".claude/agents/liveview-mount-hardening-specialist.md")
    assert File.lstat!(link).type == :symlink

    assert {:ok, "../../.aiad/agents/liveview-mount-hardening-specialist.agent.md"} =
             File.read_link(link)

    # The symlink resolves to the exact source content.
    assert File.read!(link) ==
             File.read!(
               Path.join(root, ".aiad/agents/liveview-mount-hardening-specialist.agent.md")
             )
  end

  test "apply mode preserves nested subdirectory depth in the relative symlink target", %{
    root: root
  } do
    File.mkdir_p!(Path.join(root, ".aiad/agents/osint"))

    File.write!(
      Path.join(root, ".aiad/agents/osint/nested-agent.agent.md"),
      valid_frontmatter(
        "nested-agent",
        "A nested canonical agent used to verify relative symlink depth handling."
      )
    )

    capture_io(fn ->
      Mix.Tasks.Aiad.Agents.SyncSymlinks.run(["--root", root])
    end)

    link = Path.join(root, ".claude/agents/nested-agent.md")
    assert {:ok, "../../.aiad/agents/osint/nested-agent.agent.md"} = File.read_link(link)
  end

  # `--check` calls `Mix.raise/1` when there is linkable work pending, which
  # is normal control flow for this task (non-zero exit for CI/pre-commit
  # usage), not a test failure — swallow it so assertions can inspect the
  # captured output either way.
  defp catch_error_or_ok(fun) do
    fun.()
  rescue
    Mix.Error -> :raised
  end
end
