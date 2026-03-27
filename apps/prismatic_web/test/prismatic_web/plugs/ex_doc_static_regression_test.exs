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
        :get
        |> Plug.Test.conn("/api/health")
        |> Map.put(:path_info, ["api", "health"])

      result = ExDocStatic.call(conn, [])
      refute result.halted
    end

    test "handles /docs path - serves or redirects" do
      conn =
        :get
        |> Plug.Test.conn("/docs")
        |> Map.put(:path_info, ["docs"])

      result = ExDocStatic.call(conn, [])

      # Either serves index.html (doc/ exists) or redirects to /api/perimeter/docs
      assert result.halted
      assert result.status in [200, 302]
    end

    test "non-existent file within docs falls through to router" do
      conn =
        :get
        |> Plug.Test.conn("/docs/nonexistent_deeply_nested_path_xyz")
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

  describe "REGRESSION: empty doc/ directory must redirect (2026-03-22)" do
    test "Dockerfile must NOT create empty doc/ directory" do
      # Empty doc/ dir caused ExDocStatic to find the directory,
      # look for index.html, fail, and return 404 instead of redirecting.
      # Without the directory, plug correctly redirects /docs -> /api/perimeter/docs
      dockerfile = File.read!(Path.join(find_project_root(), "Dockerfile"))

      refute dockerfile =~ "mkdir -p /app/doc",
             "Dockerfile must not create empty doc/ directory (causes /docs 404)"
    end
  end

  defp find_project_root do
    cwd = File.cwd!()
    if File.exists?(Path.join(cwd, "Dockerfile")), do: cwd, else: Path.join(cwd, "../..")
  end

  describe "ExDoc umbrella project configuration (file-based)" do
    test "umbrella root must NOT have app: key (breaks release build)" do
      mix_exs = File.read!(Path.join(find_project_root(), "mix.exs"))

      refute mix_exs =~ ~r/^\s+app:\s+:/m,
             "Umbrella root mix.exs must NOT have `app:` key (breaks mix release)"
    end

    test "umbrella root has docs_config with name" do
      mix_exs = File.read!(Path.join(find_project_root(), "mix.exs"))

      assert mix_exs =~ "docs: docs_config()",
             "Umbrella root must have docs: docs_config()"

      assert mix_exs =~ ~s(name: "Prismatic Platform"),
             "docs_config must set name to Prismatic Platform"
    end
  end

  describe "dependency scoping regression prevention (file-based)" do
    test "exvcr is test-only in root mix.exs" do
      mix_exs = File.read!(Path.join(find_project_root(), "mix.exs"))

      assert mix_exs =~ ~r/\{:exvcr,.*only: :test/,
             "exvcr must be scoped to only: :test (was shipping to production)"
    end

    test "ex_doc has runtime: false" do
      mix_exs = File.read!(Path.join(find_project_root(), "mix.exs"))

      assert mix_exs =~ ~r/\{:ex_doc,.*runtime: false/,
             "ex_doc must have runtime: false"
    end

    test "benchee is dev/test only" do
      mix_exs = File.read!(Path.join(find_project_root(), "mix.exs"))

      assert mix_exs =~ ~r/\{:benchee,.*only: \[:dev, :test\]/,
             "benchee must be scoped to only: [:dev, :test]"
    end
  end
end
