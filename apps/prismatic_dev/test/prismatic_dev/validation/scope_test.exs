defmodule Prismatic.Dev.Validation.ScopeTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Validation.Scope

  doctest Scope

  # Fixture umbrella with the two documented graph-extraction hazards:
  # a commented-out in_umbrella dep (must NOT create an edge) and an
  # `in_umbrella: true, runtime: <expr>` dep (MUST create an edge).
  defp fixture_umbrella!(tmp_dir) do
    write_app = fn app, deps_source ->
      dir = Path.join([tmp_dir, "apps", app])
      File.mkdir_p!(dir)

      File.write!(Path.join(dir, "mix.exs"), """
      defmodule #{Macro.camelize(app)}.MixProject do
        use Mix.Project

        def project, do: [app: :#{app}, version: "0.1.0", deps: deps()]

        defp deps do
          [
      #{deps_source}
          ]
        end
      end
      """)
    end

    write_app.("core_app", "")

    write_app.("mid_app", """
        {:core_app, in_umbrella: true},
        # {:ghost_app, in_umbrella: true},
        {:ex_doc, "~> 0.31", only: :dev}
    """)

    write_app.("top_app", """
        {:mid_app, in_umbrella: true, runtime: System.get_env("STANDALONE") != "true"}
    """)

    write_app.("island_app", "")
    tmp_dir
  end

  describe "app_graph/1" do
    @tag :tmp_dir
    test "parses in_umbrella edges, ignoring comments, keeping runtime: forms", %{tmp_dir: tmp} do
      root = fixture_umbrella!(tmp)
      {:ok, graph} = Scope.app_graph(root)

      assert graph["mid_app"] == ["core_app"], "commented ghost_app must not create an edge"
      assert graph["top_app"] == ["mid_app"], "runtime:-suffixed in_umbrella dep must survive"
      assert graph["core_app"] == []
      assert graph["island_app"] == []
    end
  end

  describe "app_graph_with_warnings/1 — unparseable mix.exs" do
    @tag :tmp_dir
    test "widens a broken app to depend on every other app and says why", %{tmp_dir: tmp} do
      root = fixture_umbrella!(tmp)
      broken = Path.join(root, "apps/broken_app/mix.exs")
      File.mkdir_p!(Path.dirname(broken))

      File.write!(
        broken,
        "defmodule Broken do\n  def deps do [ {:core_app, in_umbrella: true\nend"
      )

      {:ok, graph, warnings} = Scope.app_graph_with_warnings(root)

      assert graph["broken_app"] == ["core_app", "island_app", "mid_app", "top_app"],
             "unknown edges must widen, never shrink, the affected set"

      assert [warning] = warnings
      assert warning =~ "broken_app: mix.exs unreadable or unparseable"
      assert warning =~ "parse line"

      # A change in any app now selects the broken one — the conservative outcome.
      {:ok, scope} = Scope.resolve(root, changed_files: ["apps/island_app/lib/y.ex"])
      assert "broken_app" in scope.affected_apps
      assert Enum.any?(scope.why, &(&1 =~ "broken_app: mix.exs unreadable"))
    end

    @tag :tmp_dir
    test "a healthy umbrella produces no warnings", %{tmp_dir: tmp} do
      root = fixture_umbrella!(tmp)
      assert {:ok, _graph, []} = Scope.app_graph_with_warnings(root)
    end
  end

  describe "owning_app/1 — path shapes" do
    test "rename destinations (the only path git -z reports under ACMR) are attributed" do
      assert {:ok, "prismatic_web"} = Scope.owning_app("apps/prismatic_web/lib/renamed_to.ex")
    end

    test "a leading ./ is not a root-relative path and is not attributed" do
      assert :none = Scope.owning_app("./apps/prismatic_web/lib/x.ex")
    end
  end

  describe "dependents_closure/2" do
    test "includes seeds and transitive dependents only" do
      graph = %{"a" => [], "b" => ["a"], "c" => ["b"], "d" => []}
      assert Scope.dependents_closure(graph, ["a"]) == ["a", "b", "c"]
      assert Scope.dependents_closure(graph, ["d"]) == ["d"]
      assert Scope.dependents_closure(graph, []) == []
    end
  end

  describe "resolve/2 with explicit changed files" do
    @tag :tmp_dir
    test "maps files to owning apps and expands the reverse closure", %{tmp_dir: tmp} do
      root = fixture_umbrella!(tmp)

      {:ok, scope} =
        Scope.resolve(root, changed_files: ["apps/core_app/lib/x.ex", "docs/readme.md"])

      assert scope.owning_apps == ["core_app"]
      assert scope.affected_apps == ["core_app", "mid_app", "top_app"]
      refute scope.root_invalidated?
      assert Enum.any?(scope.why, &String.contains?(&1, "core_app"))
      assert scope.reasons["mid_app"] == ["reverse dependency on a changed app"]
    end

    @tag :tmp_dir
    test "root mix.exs change invalidates every app with a WHY entry", %{tmp_dir: tmp} do
      root = fixture_umbrella!(tmp)

      {:ok, scope} = Scope.resolve(root, changed_files: ["mix.exs", "apps/core_app/lib/x.ex"])

      assert scope.root_invalidated?
      assert scope.affected_apps == ["core_app", "island_app", "mid_app", "top_app"]
      assert [why | _] = scope.why
      assert why =~ "root-level change"
    end

    @tag :tmp_dir
    test "config/** change invalidates every app", %{tmp_dir: tmp} do
      root = fixture_umbrella!(tmp)
      {:ok, scope} = Scope.resolve(root, changed_files: ["config/test.exs"])
      assert scope.root_invalidated?
      assert scope.owning_apps == []
    end

    @tag :tmp_dir
    test "docs-only change yields an empty affected set", %{tmp_dir: tmp} do
      root = fixture_umbrella!(tmp)
      {:ok, scope} = Scope.resolve(root, changed_files: ["docs/a.md", "README.md"])
      assert scope.owning_apps == []
      assert scope.affected_apps == []
      refute scope.root_invalidated?
    end
  end

  describe "owning_app/1 and root_invalidating?/1" do
    test "app ownership requires the apps/<name>/ prefix" do
      assert Scope.owning_app("apps/x/lib/a.ex") == {:ok, "x"}
      assert Scope.owning_app("apps_x/lib/a.ex") == :none
      assert Scope.owning_app("lib/mix/tasks/a.ex") == :none
    end

    test "root invalidation covers exactly the compile-identity root inputs" do
      assert Scope.root_invalidating?("mix.exs")
      assert Scope.root_invalidating?("mix.lock")
      assert Scope.root_invalidating?(".tool-versions")
      assert Scope.root_invalidating?("config/prod.exs")
      refute Scope.root_invalidating?("apps/x/mix.exs")
      refute Scope.root_invalidating?("justfile")
    end
  end
end
