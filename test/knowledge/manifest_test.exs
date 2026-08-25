defmodule Knowledge.ManifestTest do
  use ExUnit.Case, async: true

  alias Knowledge.Manifest

  @moduletag :tmp_dir

  describe "load/1" do
    test "returns an empty manifest when no file exists yet" do
      manifest = Manifest.load("/nonexistent/path/manifest.json")
      assert manifest.entries == %{}
      assert manifest.schema_version == 1
    end
  end

  describe "load/1 — corruption must not be silently treated as absence (AI review finding)" do
    test "raises CorruptError on unparseable JSON rather than returning an empty manifest", %{
      tmp_dir: tmp_dir
    } do
      path = Path.join(tmp_dir, "manifest.json")
      File.write!(path, "{not valid json")

      assert_raise Manifest.CorruptError, fn -> Manifest.load(path) end
    end

    test "raises CorruptError on valid JSON missing the entries key", %{tmp_dir: tmp_dir} do
      path = Path.join(tmp_dir, "manifest.json")
      File.write!(path, Jason.encode!(%{schema_version: 1}))

      assert_raise Manifest.CorruptError, fn -> Manifest.load(path) end
    end

    test "raises CorruptError when an individual entry is malformed", %{tmp_dir: tmp_dir} do
      path = Path.join(tmp_dir, "manifest.json")
      File.write!(path, Jason.encode!(%{entries: %{"foo.md" => %{bogus: true}}}))

      assert_raise Manifest.CorruptError, fn -> Manifest.load(path) end
    end

    test "a fully valid manifest still loads normally (no false positives)", %{tmp_dir: tmp_dir} do
      path = Path.join(tmp_dir, "manifest.json")

      File.write!(
        path,
        Jason.encode!(%{entries: %{"foo.md" => %{source_hash: "abc", note: "Foo.md"}}})
      )

      manifest = Manifest.load(path)
      assert manifest.entries["foo.md"].source_hash == "abc"
    end
  end

  describe "save/2 and load/1 round-trip", %{tmp_dir: tmp_dir} do
    test "persists and reloads entries identically", %{tmp_dir: tmp_dir} do
      path = Path.join(tmp_dir, "manifest.json")

      manifest =
        %Manifest{}
        |> Manifest.put("docs/a.md", %{
          source_hash: "abc123",
          note: "Guides/A.md",
          note_hash: "def456",
          generated_at: "2026-08-23T00:00:00Z"
        })

      :ok = Manifest.save(manifest, path)
      reloaded = Manifest.load(path)

      assert reloaded.entries["docs/a.md"].source_hash == "abc123"
      assert reloaded.entries["docs/a.md"].note == "Guides/A.md"
    end
  end

  describe "classify/3 — incremental sync decisions" do
    test "a never-seen source path classifies as :create" do
      manifest = %Manifest{}
      assert Manifest.classify(manifest, "docs/new.md", "hash1") == :create
    end

    test "an unchanged source hash classifies as :skip" do
      manifest =
        Manifest.put(%Manifest{}, "docs/a.md", %{
          source_hash: "hash1",
          note: "x.md",
          note_hash: nil,
          generated_at: nil
        })

      assert Manifest.classify(manifest, "docs/a.md", "hash1") == :skip
    end

    test "a changed source hash classifies as :update" do
      manifest =
        Manifest.put(%Manifest{}, "docs/a.md", %{
          source_hash: "hash1",
          note: "x.md",
          note_hash: nil,
          generated_at: nil
        })

      assert Manifest.classify(manifest, "docs/a.md", "hash2") == :update
    end
  end

  describe "orphaned_sources/2" do
    test "flags manifest entries whose source path no longer appears in discovery" do
      manifest =
        %Manifest{}
        |> Manifest.put("docs/gone.md", %{source_hash: "h", note: "x.md", note_hash: nil, generated_at: nil})
        |> Manifest.put("docs/still-here.md", %{
          source_hash: "h",
          note: "y.md",
          note_hash: nil,
          generated_at: nil
        })

      assert Manifest.orphaned_sources(manifest, ["docs/still-here.md"]) == ["docs/gone.md"]
    end
  end

  describe "manual_modification?/3 — conflict protection" do
    test "detects drift between recorded note_hash and current on-disk hash" do
      manifest =
        Manifest.put(%Manifest{}, "docs/a.md", %{
          source_hash: "h",
          note: "x.md",
          note_hash: "expected_hash",
          generated_at: nil
        })

      assert Manifest.manual_modification?(manifest, "docs/a.md", "different_hash") == true
      assert Manifest.manual_modification?(manifest, "docs/a.md", "expected_hash") == false
    end

    test "no recorded note_hash means no conflict can be detected (never false-positives)" do
      manifest =
        Manifest.put(%Manifest{}, "docs/a.md", %{
          source_hash: "h",
          note: "x.md",
          note_hash: nil,
          generated_at: nil
        })

      assert Manifest.manual_modification?(manifest, "docs/a.md", "anything") == false
    end
  end
end
