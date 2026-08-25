defmodule Mix.Tasks.Knowledge.SyncTest do
  @moduledoc """
  End-to-end coverage of `Mix.Tasks.Knowledge.Sync`'s write path: disk
  writes, manifest updates, and — the gap an AI review caught in this
  same change — the manual-modification/conflict-detection guarantee
  actually holding across two syncs against a real fixture tree, not just
  the individual `Knowledge.Manifest` unit tests in isolation.
  """

  use ExUnit.Case, async: false

  alias Mix.Tasks.Knowledge.Sync

  @moduletag :tmp_dir

  setup %{tmp_dir: tmp_dir} do
    init_fixture_repo(tmp_dir)
    {:ok, root: tmp_dir}
  end

  # A real (if tiny) git repo is required — Knowledge.Source discovers via
  # `git ls-files`, not a filesystem walk.
  defp init_fixture_repo(root) do
    File.mkdir_p!(Path.join(root, "docs"))
    File.write!(Path.join(root, "docs/foo.md"), "# Foo\n\nOriginal content.\n")
    File.write!(Path.join(root, "README.md"), "# Fixture Repo\n")

    {_out, 0} = System.cmd("git", ["init", "-q"], cd: root)
    {_out, 0} = System.cmd("git", ["config", "user.email", "test@example.com"], cd: root)
    {_out, 0} = System.cmd("git", ["config", "user.name", "Test"], cd: root)
    {_out, 0} = System.cmd("git", ["add", "-A"], cd: root)
    {_out, 0} = System.cmd("git", ["commit", "-q", "-m", "init"], cd: root)
  end

  defp note_path_for(root, relative_source) do
    manifest = Knowledge.Manifest.load(Path.join(root, "obsidian/_system/manifest.json"))
    entry = Map.fetch!(manifest.entries, relative_source)
    Path.join([root, "obsidian", entry.note])
  end

  describe "full sync pipeline" do
    test "first run creates notes and a manifest entry per source", %{root: root} do
      started_at = System.monotonic_time(:microsecond)
      result = Sync.sync(root, false, false, [], started_at)

      created = Enum.count(result.write_plan, fn {a, _, _} -> a == :create end)
      assert created == 2

      note_path = note_path_for(root, "docs/foo.md")
      assert File.exists?(note_path)
      assert File.read!(note_path) =~ "Original content."

      manifest = Knowledge.Manifest.load(Path.join(root, "obsidian/_system/manifest.json"))
      assert Map.has_key?(manifest.entries, "docs/foo.md")
      assert Map.has_key?(manifest.entries, "README.md")
    end

    test "validation passes against the actual rendered vault (not the repo root)", %{root: root} do
      # Regression test: Validator.validate/2 joins its vault_root argument
      # with each node's note_path, which is relative to obsidian/. Passing
      # the repo root instead of the vault directory made every generated
      # note look unreadable (invalid_frontmatter for all of them), which
      # would make `mix knowledge.sync --check` fail on every single sync
      # regardless of actual content correctness.
      started_at = System.monotonic_time(:microsecond)
      result = Sync.sync(root, false, false, [], started_at)

      assert result.validation.ok?
      assert result.validation.invalid_frontmatter == []
    end

    test "second run with unchanged sources skips every note (idempotent)", %{root: root} do
      started_at = System.monotonic_time(:microsecond)
      Sync.sync(root, false, false, [], started_at)

      result2 = Sync.sync(root, false, false, [], started_at)

      assert Enum.all?(result2.write_plan, fn {action, _, _} -> action == :skip end)
      refute result2.stale?
    end

    test "stale? is true when a source changed since the last sync (drives --check's exit code)", %{
      root: root
    } do
      # `run/1`'s --check branch (`opts[:check] and result.stale?` -> exit
      # 1) can't be exercised directly in a test process (it calls
      # `exit({:shutdown, 1})`, which would kill the test). `stale?` is the
      # exact boolean that decision is made from, computed once in sync/5 —
      # asserting it directly here is the closest safe equivalent to
      # testing the --check branch itself, and is what an AI review pass
      # asked to see confirmed.
      started_at = System.monotonic_time(:microsecond)
      first = Sync.sync(root, false, false, [], started_at)
      assert first.stale?

      unchanged = Sync.sync(root, false, false, [], started_at)
      refute unchanged.stale?

      File.write!(Path.join(root, "docs/foo.md"), "# Foo\n\nChanged again.\n")
      {_out, 0} = System.cmd("git", ["add", "-A"], cd: root)
      {_out, 0} = System.cmd("git", ["commit", "-q", "-m", "change again"], cd: root)

      changed = Sync.sync(root, false, false, [], started_at)
      assert changed.stale?
    end

    test "a hand-edited generated note is NOT silently overwritten on the next sync", %{
      root: root
    } do
      started_at = System.monotonic_time(:microsecond)
      Sync.sync(root, false, false, [], started_at)

      note_path = note_path_for(root, "docs/foo.md")
      File.write!(note_path, "HAND-EDITED CONTENT, not from any sync\n")

      # Change the source too, so the next sync actually attempts to
      # re-render this note (an unchanged source would just :skip and never
      # reach the conflict check at all — this test must force :update).
      File.write!(Path.join(root, "docs/foo.md"), "# Foo\n\nCHANGED content.\n")
      {_out, 0} = System.cmd("git", ["add", "-A"], cd: root)
      {_out, 0} = System.cmd("git", ["commit", "-q", "-m", "change foo"], cd: root)

      Sync.sync(root, false, false, [], started_at)

      # The hand edit must survive — this is the exact guarantee an AI
      # review flagged as unwired (manual_conflict?/2 previously only
      # compared against the *new* render's content, never against the
      # manifest's recorded note_hash, so this assertion would have failed
      # before the fix).
      assert File.read!(note_path) == "HAND-EDITED CONTENT, not from any sync\n"
    end

    test "a conflicted node is visibly flagged in the MOC and JSON graph, not silently listed", %{
      root: root
    } do
      started_at = System.monotonic_time(:microsecond)
      Sync.sync(root, false, false, [], started_at)

      note_path = note_path_for(root, "docs/foo.md")
      File.write!(note_path, "HAND-EDITED\n")

      File.write!(Path.join(root, "docs/foo.md"), "# Foo\n\nCHANGED content.\n")
      {_out, 0} = System.cmd("git", ["add", "-A"], cd: root)
      {_out, 0} = System.cmd("git", ["commit", "-q", "-m", "change foo"], cd: root)

      Sync.sync(root, false, false, [], started_at)

      # A second AI-review finding: MOCs/Home/the JSON graph were rendered
      # from the full "as if everything wrote successfully" node set
      # regardless of conflicts, so a conflicted node's NEW title/note_path
      # would appear as if it matched what's actually on disk. This test
      # asserts the conflict is visibly surfaced instead.
      moc_content = File.read!(Path.join(root, "obsidian/00 MOCs/Guides.md"))
      assert moc_content =~ "sync conflict"

      graph_json = File.read!(Path.join(root, "obsidian/_system/knowledge-graph.json"))
      {:ok, decoded} = Jason.decode(graph_json)
      foo_json_node = Enum.find(decoded["nodes"], &(&1["source"]["path"] == "docs/foo.md"))
      assert foo_json_node["metadata"]["sync_conflict"] == true
    end

    test "--force overrides a manual-modification conflict", %{root: root} do
      started_at = System.monotonic_time(:microsecond)
      Sync.sync(root, false, false, [], started_at)

      note_path = note_path_for(root, "docs/foo.md")
      File.write!(note_path, "HAND-EDITED CONTENT\n")

      File.write!(Path.join(root, "docs/foo.md"), "# Foo\n\nCHANGED content.\n")
      {_out, 0} = System.cmd("git", ["add", "-A"], cd: root)
      {_out, 0} = System.cmd("git", ["commit", "-q", "-m", "change foo"], cd: root)

      Sync.sync(root, false, false, [force: true], started_at)

      refute File.read!(note_path) == "HAND-EDITED CONTENT\n"
      assert File.read!(note_path) =~ "CHANGED content."
    end

    test "--dry-run reports the write plan without touching disk", %{root: root} do
      started_at = System.monotonic_time(:microsecond)
      result = Sync.sync(root, true, false, [], started_at)

      created = Enum.count(result.write_plan, fn {a, _, _} -> a == :create end)
      assert created == 2
      refute File.exists?(Path.join(root, "obsidian"))
    end
  end

  describe "moc_grouping_overrides/0 consistency (AI review finding)" do
    test "every override key is a real folder name in Knowledge.Renderer.Moc.moc_specs()" do
      # @moc_grouping_overrides hardcodes folder names ("Components")
      # independently of Knowledge.Renderer.Moc's @moc_specs. A rename of
      # that folder label in one module without the other would otherwise
      # silently fall back to :document_type grouping instead of failing —
      # this test makes that drift fail loudly instead.
      known_folders = Knowledge.Renderer.Moc.moc_specs() |> Enum.map(&elem(&1, 0)) |> MapSet.new()
      override_keys = Sync.moc_grouping_overrides() |> Map.keys() |> MapSet.new()

      assert MapSet.subset?(override_keys, known_folders),
             "moc_grouping_overrides/0 references folder(s) not present in Moc.moc_specs(): " <>
               inspect(MapSet.difference(override_keys, known_folders))
    end
  end
end
