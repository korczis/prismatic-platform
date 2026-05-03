defmodule Mix.Tasks.Promo.Passes.AnchorMismatchTest do
  @moduledoc """
  Tests for the anchor-mismatch detector + auto-fixer pass.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Promo.Passes.AnchorMismatch

  setup do
    tmp = Path.join(System.tmp_dir!(), "anchor_mismatch_#{System.unique_integer([:positive])}")
    File.mkdir_p!(tmp)
    on_exit(fn -> File.rm_rf!(tmp) end)
    {:ok, content_root: tmp}
  end

  test "id and name", _ do
    assert AnchorMismatch.id() == :anchor_mismatch
    assert AnchorMismatch.name() == "ANCHOR_MISMATCH"
  end

  test "slugify produces Zola-compatible slugs", _ do
    assert AnchorMismatch.slugify("9. Scenare a typologicke zaskolení") ==
             "9-scenare-a-typologicke-zaskoleni"

    assert AnchorMismatch.slugify("Hello World") == "hello-world"
    assert AnchorMismatch.slugify("Q&A: Frequently Asked") == "qa-frequently-asked"
  end

  test "extract_slugs finds explicit {#anchor} tags", _ do
    text = "## Section A {#a}\n\n## Section B {#b}\n"
    slugs = AnchorMismatch.extract_slugs(text)
    assert MapSet.member?(slugs, "a")
    assert MapSet.member?(slugs, "b")
  end

  test "extract_slugs finds implicit slugs from headings", _ do
    text = "## Hello World\n\n## Another Section\n"
    slugs = AnchorMismatch.extract_slugs(text)
    assert MapSet.member?(slugs, "hello-world")
    assert MapSet.member?(slugs, "another-section")
  end

  test "auto-fixes #9-scenare → #9-scenare-a-typologicke when target heading exists", %{content_root: root} do
    target = Path.join(root, "target.md")
    File.write!(target, "# Title\n\n## 9. Scenare a typologicke zaskolení\n")

    source = Path.join(root, "source.md")
    File.write!(source, "See [details](@/target.md#9-scenare).\n")

    {:ok, 1} = AnchorMismatch.run([source], content_root: root)

    assert File.read!(source) =~ "@/target.md#9-scenare-a-typologicke-zaskoleni"
  end

  test "leaves matching anchor untouched", %{content_root: root} do
    target = Path.join(root, "target.md")
    File.write!(target, "## My Section {#my-section}\n")

    source = Path.join(root, "source.md")
    File.write!(source, "[link](@/target.md#my-section)\n")

    {:ok, 0} = AnchorMismatch.run([source], content_root: root)
  end

  test "--check emits violation when no high-confidence match exists", %{content_root: root} do
    target = Path.join(root, "target.md")
    File.write!(target, "## Hello\n")

    source = Path.join(root, "source.md")
    File.write!(source, "[link](@/target.md#totally-unrelated)\n")

    {:violations, viols} = AnchorMismatch.run([source], content_root: root, check: true)

    assert length(viols) == 1
    assert hd(viols).pass == :anchor_mismatch
    assert hd(viols).message =~ "totally-unrelated"
  end

  test "best_match prefers prefix-expansion candidate", _ do
    slugs = MapSet.new(["9-scenare-a-typologicke-zaskoleni", "other"])
    assert AnchorMismatch.best_match("9-scenare", slugs) == "9-scenare-a-typologicke-zaskoleni"
  end
end
