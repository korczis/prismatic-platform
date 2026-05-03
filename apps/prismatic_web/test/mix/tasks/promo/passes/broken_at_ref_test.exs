defmodule Mix.Tasks.Promo.Passes.BrokenAtRefTest do
  @moduledoc """
  Tests for the broken-`@/` reference detector pass.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Promo.Passes.BrokenAtRef

  setup do
    tmp = Path.join(System.tmp_dir!(), "broken_at_ref_#{System.unique_integer([:positive])}")
    File.mkdir_p!(Path.join(tmp, "glossary"))
    File.write!(Path.join([tmp, "glossary", "exists.md"]), "+++\ntitle = \"Exists\"\n+++\n")
    on_exit(fn -> File.rm_rf!(tmp) end)
    {:ok, content_root: tmp}
  end

  test "id and name", _ do
    assert BrokenAtRef.id() == :broken_at_ref
    assert BrokenAtRef.name() == "BROKEN_AT_REF"
  end

  test "passes when all @/ references resolve", %{content_root: root} do
    file = Path.join(root, "page.md")
    File.write!(file, "See [a](@/glossary/exists.md).\n")

    {:ok, 0} = BrokenAtRef.run([file], content_root: root)
  end

  test "detects @/ ref to non-existent file", %{content_root: root} do
    file = Path.join(root, "page.md")
    File.write!(file, "Bad [b](@/glossary/missing.md).\n")

    {:ok, 1} = BrokenAtRef.run([file], content_root: root)
  end

  test "--check mode emits violation", %{content_root: root} do
    file = Path.join(root, "page.md")
    File.write!(file, "[b](@/glossary/missing.md)\n")

    {:violations, viols} = BrokenAtRef.run([file], content_root: root, check: true)

    assert length(viols) == 1
    assert hd(viols).pass == :broken_at_ref
    assert hd(viols).message =~ "@/glossary/missing.md"
  end

  test "deduplicates multiple refs to same broken target", %{content_root: root} do
    file = Path.join(root, "page.md")
    File.write!(file, "[a](@/glossary/missing.md) and [b](@/glossary/missing.md)\n")

    {:ok, 1} = BrokenAtRef.run([file], content_root: root)
  end
end
