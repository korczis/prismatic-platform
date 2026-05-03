defmodule Mix.Tasks.Promo.Passes.SectionTypoTest do
  @moduledoc """
  Tests for the section-typo redirect pass — replaces known typo
  prefixes within link syntax with verified canonical paths.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Promo.Passes.SectionTypo

  setup do
    tmp = Path.join(System.tmp_dir!(), "section_typo_#{System.unique_integer([:positive])}")
    File.mkdir_p!(Path.join([tmp, "kompendium", "06-klinicke-aplikace"]))
    File.write!(Path.join([tmp, "kompendium", "06-klinicke-aplikace", "_index.md"]), "canonical index")
    File.mkdir_p!(Path.join(tmp, "lab"))
    on_exit(fn -> File.rm_rf!(tmp) end)
    {:ok, content_root: tmp}
  end

  test "id and name", _ do
    assert SectionTypo.id() == :section_typo
    assert SectionTypo.name() == "SECTION_TYPO"
  end

  test "redirects typo prefix to canonical when canonical exists", %{content_root: root} do
    file = Path.join([root, "lab", "page.md"])
    File.write!(file, "See [clinical](/kompendium/06-klinicke/foo/) for context.\n")

    {:ok, count} = SectionTypo.run([file], content_root: root)

    assert count >= 1
    text = File.read!(file)
    assert text =~ "/kompendium/06-klinicke-aplikace/foo/"
    refute text =~ "/kompendium/06-klinicke/foo/"
  end

  test "skips redirects when canonical does not exist", %{content_root: root} do
    file = Path.join([root, "lab", "page.md"])
    original = "[x](/kompendium/totally-unknown/) text\n"
    File.write!(file, original)

    {:ok, 0} = SectionTypo.run([file], content_root: root)
    assert File.read!(file) == original
  end

  test "verify_mappings filters out unverified targets", %{content_root: root} do
    mappings = %{
      "/kompendium/06-klinicke/" => "/kompendium/06-klinicke-aplikace/",
      "/kompendium/missing/" => "/kompendium/also-missing/"
    }

    verified = SectionTypo.verify_mappings(mappings, root)
    assert Map.has_key?(verified, "/kompendium/06-klinicke/")
    refute Map.has_key?(verified, "/kompendium/missing/")
  end

  test "is idempotent — second run = 0 changes", %{content_root: root} do
    file = Path.join([root, "lab", "page.md"])
    File.write!(file, "[x](/kompendium/06-klinicke/foo/)\n")

    {:ok, _} = SectionTypo.run([file], content_root: root)
    after_first = File.read!(file)

    {:ok, 0} = SectionTypo.run([file], content_root: root)
    assert File.read!(file) == after_first
  end

  test "--check mode emits violations without writing", %{content_root: root} do
    file = Path.join([root, "lab", "page.md"])
    original = "[x](/kompendium/06-klinicke/foo/)\n"
    File.write!(file, original)

    {:violations, viols} = SectionTypo.run([file], content_root: root, check: true)

    assert length(viols) == 1
    assert hd(viols).pass == :section_typo
    assert File.read!(file) == original
  end
end
