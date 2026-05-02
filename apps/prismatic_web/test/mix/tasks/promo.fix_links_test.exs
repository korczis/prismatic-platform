defmodule Mix.Tasks.Promo.FixLinksTest do
  @moduledoc """
  Integration tests for `mix promo.fix_links`. Each test builds an isolated
  fake repo under `System.tmp_dir!()` with a `.git` directory and the
  expected `apps/prismatic_web/priv/content/` layout, then `File.cd!`s into
  it before invoking the task. This exercises the real `find_repo_root!`
  walk and the real `Path.wildcard`/`File.regular?` resolution.
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Promo.FixLinks

  @content_subpath "apps/prismatic_web/priv/content"

  setup do
    tmp = Path.join(System.tmp_dir!(), "promo_fix_links_#{System.unique_integer([:positive])}")
    content_dir = Path.join(tmp, @content_subpath)
    File.mkdir_p!(Path.join(content_dir, "lab"))
    File.mkdir_p!(Path.join(content_dir, "glossary"))
    File.mkdir_p!(Path.join(content_dir, "kompendium"))
    File.write!(Path.join(tmp, ".git"), "gitdir: ../fake")

    File.write!(
      Path.join([content_dir, "lab", "_index.md"]),
      "lab index\n"
    )

    File.write!(
      Path.join([content_dir, "lab", "agent-prototyping.md"]),
      "lab page about agents\n"
    )

    File.write!(
      Path.join([content_dir, "glossary", "agent.md"]),
      "glossary entry\n"
    )

    on_exit(fn -> File.rm_rf!(tmp) end)

    {:ok, tmp: tmp, content_dir: content_dir}
  end

  defp run_in(tmp, args) do
    File.cd!(tmp, fn -> capture_io(fn -> FixLinks.run(args) end) end)
  end

  test "rewrites a single absolute link to @/ syntax", %{tmp: tmp, content_dir: content_dir} do
    target = Path.join([content_dir, "lab", "page.md"])
    File.write!(target, "See [agent](/glossary/agent/) please.\n")
    File.write!(Path.join(content_dir, "_index.md"), "root index\n")
    File.write!(Path.join([content_dir, "lab", "page.md"]), "See [agent](/glossary/agent/) please.\n")

    run_in(tmp, ["--scope", "lab", "--quiet"])

    assert File.read!(target) =~ "[agent](@/glossary/agent.md)"
  end

  test "rewrites section index reference to _index.md", %{tmp: tmp, content_dir: content_dir} do
    target = Path.join([content_dir, "lab", "page.md"])
    File.write!(target, "Browse [glossary](/glossary/).\n")

    run_in(tmp, ["--scope", "lab", "--quiet"])

    assert File.read!(target) =~ "[glossary](@/glossary/_index.md)"
  end

  test "leaves unknown sections alone (not in KNOWN_SECTIONS)", %{tmp: tmp, content_dir: content_dir} do
    target = Path.join([content_dir, "lab", "page.md"])
    File.write!(target, "Hit [api](/api/v1/health) externally.\n")

    run_in(tmp, ["--scope", "lab", "--quiet"])

    assert File.read!(target) =~ "[api](/api/v1/health)"
  end

  test "skips fenced code blocks (```)", %{tmp: tmp, content_dir: content_dir} do
    target = Path.join([content_dir, "lab", "page.md"])

    File.write!(target, """
    Prose: see [agent](/glossary/agent/).

    ```
    Code: do not touch [agent](/glossary/agent/) here.
    ```

    More prose [agent](/glossary/agent/) again.
    """)

    run_in(tmp, ["--scope", "lab", "--quiet"])

    text = File.read!(target)
    # Prose links rewritten
    assert text =~ "Prose: see [agent](@/glossary/agent.md)"
    assert text =~ "More prose [agent](@/glossary/agent.md) again"
    # Code-block link unchanged
    assert text =~ "Code: do not touch [agent](/glossary/agent/) here"
  end

  test "skips tilde fences (~~~)", %{tmp: tmp, content_dir: content_dir} do
    target = Path.join([content_dir, "lab", "page.md"])

    File.write!(target, """
    ~~~
    [agent](/glossary/agent/)
    ~~~

    [agent](/glossary/agent/) outside
    """)

    run_in(tmp, ["--scope", "lab", "--quiet"])

    text = File.read!(target)
    # Inside tilde fence — unchanged
    assert text =~ "~~~\n[agent](/glossary/agent/)\n~~~"
    # Outside fence — rewritten
    assert text =~ "[agent](@/glossary/agent.md) outside"
  end

  test "respects per-file NLLB:ABS_OK marker", %{tmp: tmp, content_dir: content_dir} do
    target = Path.join([content_dir, "lab", "page.md"])

    File.write!(target, """
    <!-- NLLB:ABS_OK -->
    [agent](/glossary/agent/) stays absolute on purpose.
    """)

    run_in(tmp, ["--scope", "lab", "--quiet"])

    assert File.read!(target) =~ "[agent](/glossary/agent/) stays absolute on purpose"
    refute File.read!(target) =~ "@/glossary/agent.md"
  end

  test "is idempotent (running twice == running once)", %{tmp: tmp, content_dir: content_dir} do
    target = Path.join([content_dir, "lab", "page.md"])
    File.write!(target, "[a](/glossary/agent/) and [b](/lab/agent-prototyping/)\n")

    run_in(tmp, ["--scope", "lab", "--quiet"])
    after_first = File.read!(target)

    run_in(tmp, ["--scope", "lab", "--quiet"])
    after_second = File.read!(target)

    assert after_first == after_second
    assert after_first =~ "[a](@/glossary/agent.md)"
    assert after_first =~ "[b](@/lab/agent-prototyping.md)"
  end

  test "--scope restricts to one section", %{tmp: tmp, content_dir: content_dir} do
    lab_target = Path.join([content_dir, "lab", "page.md"])
    glos_target = Path.join([content_dir, "glossary", "term.md"])

    File.write!(lab_target, "[a](/glossary/agent/)\n")
    File.write!(glos_target, "[b](/lab/agent-prototyping/)\n")

    run_in(tmp, ["--scope", "lab", "--quiet"])

    assert File.read!(lab_target) =~ "@/glossary/agent.md"
    # glossary file untouched
    assert File.read!(glos_target) =~ "[b](/lab/agent-prototyping/)"
  end

  test "deeply nested resolution: /kompendium/sub/page/", %{tmp: tmp, content_dir: content_dir} do
    File.mkdir_p!(Path.join([content_dir, "kompendium", "01-predmluva"]))

    File.write!(
      Path.join([content_dir, "kompendium", "01-predmluva", "ucel.md"]),
      "ucel content"
    )

    target = Path.join([content_dir, "lab", "page.md"])
    File.write!(target, "[k](/kompendium/01-predmluva/ucel/)\n")

    run_in(tmp, ["--scope", "lab", "--quiet"])

    assert File.read!(target) =~ "[k](@/kompendium/01-predmluva/ucel.md)"
  end

  test "module exists and exports run/1" do
    assert function_exported?(FixLinks, :run, 1)
  end

  test "moduledoc references @/path.md syntax" do
    {_, doc, _, _, _} = Code.fetch_docs(FixLinks)
    body = doc["en"] || doc[:en] || ""
    assert String.contains?(body, "@/section/slug.md")
    assert String.contains?(body, "--check")
    assert String.contains?(body, "--staged")
  end
end
