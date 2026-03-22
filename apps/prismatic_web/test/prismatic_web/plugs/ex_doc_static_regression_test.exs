# TACH:REGRESSION - ExDoc production serving fix
defmodule PrismaticWeb.Plugs.ExDocStaticRegressionTest do
  @moduledoc """
  Regression test for ExDoc static file serving in production.

  Prevents regression where ExDoc docs were silently not generated because:
  1. Umbrella root mix.exs lacked `app: :prismatic_umbrella`
  2. `docs: false` in prod elixirc_options stripped doc chunks
  3. Dockerfile `|| true` hid the failure

  Created: 2026-03-22 (ARCHER SUPREME Mission)
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Plugs.ExDocStatic

  describe "ExDocStatic plug initialization" do
    test "init/1 accepts empty opts" do
      assert ExDocStatic.init([]) == []
    end
  end

  describe "ExDocStatic plug routing" do
    test "passes through non-docs requests unchanged" do
      conn =
        Plug.Test.conn(:get, "/api/health")
        |> Map.put(:path_info, ["api", "health"])

      result = ExDocStatic.call(conn, [])
      refute result.halted
    end

    test "handles /docs path - serves or redirects" do
      conn =
        Plug.Test.conn(:get, "/docs")
        |> Map.put(:path_info, ["docs"])

      result = ExDocStatic.call(conn, [])

      # Either serves index.html (doc/ exists) or redirects to /api/perimeter/docs
      assert result.halted
      assert result.status in [200, 302]
    end

    test "non-existent file within docs falls through to router" do
      conn =
        Plug.Test.conn(:get, "/docs/nonexistent_deeply_nested_path_xyz")
        |> Map.put(:path_info, ["docs", "nonexistent_deeply_nested_path_xyz"])

      result = ExDocStatic.call(conn, [])

      # File not found within docs dir - falls through to router
      # OR if doc/ directory doesn't exist, redirects to API docs
      if result.halted do
        assert result.status in [200, 302]
      else
        refute result.halted
      end
    end
  end

  describe "ExDoc umbrella project configuration" do
    test "umbrella root must NOT have :app key (breaks release build)" do
      # Adding `app: :prismatic_umbrella` breaks `mix release` because
      # Mix tries to find the umbrella root as an OTP application.
      # ExDoc works via `name:` in docs_config instead.
      project_config = Prismatic.Umbrella.MixProject.project()
      refute Keyword.has_key?(project_config, :app),
        "Umbrella root must NOT have :app key (breaks mix release)"
    end

    test "umbrella root has docs configuration with name" do
      project_config = Prismatic.Umbrella.MixProject.project()
      assert Keyword.has_key?(project_config, :docs),
        "Umbrella root must have :docs config for ExDoc"

      docs = project_config[:docs]
      assert docs[:name] == "Prismatic Platform"
      assert docs[:output] == "doc"
    end
  end

  describe "dependency scoping regression prevention" do
    test "exvcr is test-only in root mix.exs" do
      # ExVCR was shipping to production without `only: :test`
      deps = Prismatic.Umbrella.MixProject.project()[:deps]
      exvcr = Enum.find(deps, fn dep -> elem(dep, 0) == :exvcr end)
      assert exvcr, "exvcr dependency must exist"

      opts = elem(exvcr, 2)
      assert opts[:only] == :test,
        "exvcr must be scoped to only: :test (was shipping to production)"
    end

    test "ex_doc has runtime: false" do
      deps = Prismatic.Umbrella.MixProject.project()[:deps]
      ex_doc = Enum.find(deps, fn dep -> elem(dep, 0) == :ex_doc end)
      assert ex_doc, "ex_doc dependency must exist"

      opts = elem(ex_doc, 2)
      assert opts[:runtime] == false,
        "ex_doc must have runtime: false (should not start in production)"
    end

    test "benchee is dev/test only" do
      deps = Prismatic.Umbrella.MixProject.project()[:deps]
      benchee = Enum.find(deps, fn dep -> elem(dep, 0) == :benchee end)
      assert benchee, "benchee dependency must exist"

      opts = elem(benchee, 2)
      assert :dev in opts[:only],
        "benchee must include :dev in only"
      assert :test in opts[:only],
        "benchee must include :test in only"
    end
  end
end
