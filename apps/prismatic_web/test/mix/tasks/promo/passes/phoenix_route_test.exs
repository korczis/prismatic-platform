defmodule Mix.Tasks.Promo.Passes.PhoenixRouteTest do
  @moduledoc """
  Tests for the Phoenix-route → cross_link shortcode migration pass.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Promo.Passes.PhoenixRoute

  setup do
    tmp = Path.join(System.tmp_dir!(), "phoenix_route_#{System.unique_integer([:positive])}")
    File.mkdir_p!(tmp)
    on_exit(fn -> File.rm_rf!(tmp) end)
    {:ok, content_root: tmp}
  end

  test "id and name", _ do
    assert PhoenixRoute.id() == :phoenix_route
    assert PhoenixRoute.name() == "PHOENIX_ROUTE"
  end

  test "migrates raw markdown link to cross_link shortcode", %{content_root: root} do
    file = Path.join(root, "page.md")
    File.write!(file, "Visit [Decisions](/decisions/) for details.\n")

    {:ok, 1} = PhoenixRoute.run([file], content_root: root)

    text = File.read!(file)
    assert text =~ ~s|{{ cross_link(path="/decisions/", text="Decisions") }}|
    refute text =~ "[Decisions](/decisions/)"
  end

  test "handles route without trailing slash", %{content_root: root} do
    file = Path.join(root, "page.md")
    File.write!(file, "[Investigate](/investigate)\n")

    {:ok, 1} = PhoenixRoute.run([file], content_root: root)
    assert File.read!(file) =~ ~s|{{ cross_link(path="/investigate/", text="Investigate") }}|
  end

  test "skips fenced code blocks", %{content_root: root} do
    file = Path.join(root, "page.md")

    File.write!(file, """
    Prose: [Decisions](/decisions/).

    ```
    Code: [Decisions](/decisions/)
    ```
    """)

    {:ok, 1} = PhoenixRoute.run([file], content_root: root)
    text = File.read!(file)
    assert text =~ ~s|Prose: {{ cross_link(path="/decisions/"|
    assert text =~ "Code: [Decisions](/decisions/)"
  end

  test "is idempotent — shortcode form not re-matched", %{content_root: root} do
    file = Path.join(root, "page.md")
    File.write!(file, "[Decisions](/decisions/)\n")

    {:ok, 1} = PhoenixRoute.run([file], content_root: root)
    after_first = File.read!(file)

    {:ok, 0} = PhoenixRoute.run([file], content_root: root)
    assert File.read!(file) == after_first
  end

  test "--check mode emits violations", %{content_root: root} do
    file = Path.join(root, "page.md")
    File.write!(file, "[Decisions](/decisions/)\n")

    {:violations, viols} = PhoenixRoute.run([file], content_root: root, check: true)

    assert length(viols) == 1
    assert hd(viols).pass == :phoenix_route
  end

  test "longest-prefix-first ordering: /aiad/color-teams matches before generic /aiad", %{content_root: root} do
    file = Path.join(root, "page.md")
    File.write!(file, "[Color Teams](/aiad/color-teams/)\n")

    {:ok, 1} = PhoenixRoute.run([file], content_root: root)
    assert File.read!(file) =~ ~s|path="/aiad/color-teams/"|
  end

  test "default_routes contains expected core entries", _ do
    routes = PhoenixRoute.default_routes()
    assert "/investigate" in routes
    assert "/nabla" in routes
    assert "/decisions" in routes
    assert "/aiad/color-teams" in routes
  end

  test "compile_patterns sorts longest-first", _ do
    patterns = PhoenixRoute.compile_patterns(["/cer", "/aiad/color-teams", "/c"])
    [{first, _}, {second, _}, {third, _}] = patterns
    assert String.length(first) >= String.length(second)
    assert String.length(second) >= String.length(third)
  end
end
