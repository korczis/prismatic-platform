defmodule Mix.Tasks.Promo.Passes.AbsoluteStyleTest do
  @moduledoc """
  Tests for the absolute-style link rewriter pass — `[text](/path/)` →
  `[text](@/path.md)`.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Promo.Passes.AbsoluteStyle

  setup do
    tmp = Path.join(System.tmp_dir!(), "absolute_style_#{System.unique_integer([:positive])}")
    File.mkdir_p!(Path.join(tmp, "lab"))
    File.mkdir_p!(Path.join(tmp, "glossary"))
    File.write!(Path.join([tmp, "lab", "_index.md"]), "lab index")
    File.write!(Path.join([tmp, "lab", "agent-prototyping.md"]), "lab page")
    File.write!(Path.join([tmp, "glossary", "agent.md"]), "glossary entry")
    File.write!(Path.join([tmp, "glossary", "_index.md"]), "glossary index")
    on_exit(fn -> File.rm_rf!(tmp) end)
    {:ok, content_root: tmp}
  end

  test "id and name are stable", _ do
    assert AbsoluteStyle.id() == :absolute_style
    assert AbsoluteStyle.name() == "ABSOLUTE_STYLE"
  end

  test "rewrites absolute link to existing target", %{content_root: root} do
    file = Path.join([root, "lab", "page.md"])
    File.write!(file, "See [agent](/glossary/agent/) for details.\n")

    {:ok, count} = AbsoluteStyle.run([file], content_root: root)

    assert count == 1
    assert File.read!(file) =~ "[agent](@/glossary/agent.md)"
  end

  test "rewrites section index reference to _index.md", %{content_root: root} do
    file = Path.join([root, "lab", "page.md"])
    File.write!(file, "Browse [glossary](/glossary/).\n")

    {:ok, 1} = AbsoluteStyle.run([file], content_root: root)
    assert File.read!(file) =~ "@/glossary/_index.md"
  end

  test "leaves unknown sections untouched", %{content_root: root} do
    file = Path.join([root, "lab", "page.md"])
    File.write!(file, "API at [endpoint](/api/v1/health).\n")

    {:ok, 0} = AbsoluteStyle.run([file], content_root: root)
    assert File.read!(file) =~ "(/api/v1/health)"
  end

  test "skips fenced code blocks (```)", %{content_root: root} do
    file = Path.join([root, "lab", "page.md"])

    File.write!(file, """
    Prose: see [agent](/glossary/agent/).

    ```
    Code: do not touch [agent](/glossary/agent/) here.
    ```

    More [agent](/glossary/agent/).
    """)

    {:ok, 2} = AbsoluteStyle.run([file], content_root: root)

    text = File.read!(file)
    assert text =~ "Prose: see [agent](@/glossary/agent.md)"
    assert text =~ "Code: do not touch [agent](/glossary/agent/) here"
    assert text =~ "More [agent](@/glossary/agent.md)"
  end

  test "skips tilde fences (~~~)", %{content_root: root} do
    file = Path.join([root, "lab", "page.md"])

    File.write!(file, """
    ~~~
    [agent](/glossary/agent/)
    ~~~

    [agent](/glossary/agent/) outside
    """)

    {:ok, 1} = AbsoluteStyle.run([file], content_root: root)

    text = File.read!(file)
    assert text =~ "~~~\n[agent](/glossary/agent/)\n~~~"
    assert text =~ "[agent](@/glossary/agent.md) outside"
  end

  test "respects per-file NLLB:ABS_OK marker", %{content_root: root} do
    file = Path.join([root, "lab", "page.md"])

    File.write!(file, """
    <!-- NLLB:ABS_OK -->
    [agent](/glossary/agent/) stays absolute.
    """)

    {:ok, 0} = AbsoluteStyle.run([file], content_root: root)
    assert File.read!(file) =~ "[agent](/glossary/agent/)"
  end

  test "is idempotent", %{content_root: root} do
    file = Path.join([root, "lab", "page.md"])
    File.write!(file, "[a](/glossary/agent/) and [b](/lab/agent-prototyping/)\n")

    {:ok, 2} = AbsoluteStyle.run([file], content_root: root)
    after_first = File.read!(file)

    {:ok, 0} = AbsoluteStyle.run([file], content_root: root)
    after_second = File.read!(file)

    assert after_first == after_second
  end

  test "--check mode emits violations and does NOT write", %{content_root: root} do
    file = Path.join([root, "lab", "page.md"])
    original = "[agent](/glossary/agent/)\n"
    File.write!(file, original)

    {:violations, viols} = AbsoluteStyle.run([file], content_root: root, check: true)

    assert length(viols) == 1
    assert hd(viols).pass == :absolute_style
    assert File.read!(file) == original
  end
end
