# TACH:REGRESSION - ExDoc production serving fix
defmodule PrismaticWeb.Plugs.ExDocStaticRegressionTest do
  @moduledoc """
  Regression test for ExDoc static file serving in production.

  Prevents regression where ExDoc docs were silently not generated because:
  1. Umbrella root mix.exs lacked `app: :prismatic_umbrella`
  2. `docs: false` in prod elixirc_options stripped doc chunks
  3. Dockerfile `|| true` hid the failure

  Also covers the 2026-07-12 hardening (see ADR
  `.aiad/prompts/exdoc-docs-portal/ADR-2026-07-12-exdoc-docs-portal.md`):
  runtime enable/disable gating via `Prismatic.DocsPortal`, auth gating
  (guest redirect to `/login`), and the missing-`doc/`-directory 404
  (replacing the legacy redirect-to-Swagger-UI fallback).

  Created: 2026-03-22 (ARCHER SUPREME Mission)
  Updated: 2026-07-12 (ExDoc Docs Portal mission — auth/config hardening)

  NOTE: This module mutates the shared `:prismatic, :docs_portal` application
  env and (in one describe block) a shared `doc/` directory at the project
  root, so it deliberately runs `async: false`.
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.Plugs.ExDocStatic

  setup do
    original = Application.get_env(:prismatic, :docs_portal)
    on_exit(fn -> Application.put_env(:prismatic, :docs_portal, original) end)
    :ok
  end

  defp enable_docs(overrides \\ %{}) do
    config = Map.merge(%{enabled: true, require_auth: true, path: "/docs"}, overrides)
    Application.put_env(:prismatic, :docs_portal, config)
  end

  defp disable_docs do
    Application.put_env(:prismatic, :docs_portal, %{enabled: false})
  end

  defp docs_conn(path_info, assigns \\ %{}) do
    :get
    |> Plug.Test.conn("/" <> Enum.join(path_info, "/"))
    |> Map.put(:path_info, path_info)
    |> Map.update!(:assigns, &Map.merge(&1, assigns))
  end

  defp guest_conn(path_info) do
    docs_conn(path_info, %{
      guest?: true,
      current_user: %{id: "guest", email: "guest@prismatic.local"}
    })
  end

  defp authenticated_conn(path_info) do
    docs_conn(path_info, %{
      guest?: false,
      current_user: %{id: "user-123", email: "developer@prismatic.local"}
    })
  end

  describe "ExDocStatic plug initialization" do
    test "init/1 accepts empty opts" do
      assert ExDocStatic.init([]) == []
    end
  end

  describe "ExDocStatic plug routing" do
    test "passes through non-docs requests unchanged regardless of config" do
      enable_docs()

      conn =
        :get
        |> Plug.Test.conn("/api/health")
        |> Map.put(:path_info, ["api", "health"])

      result = ExDocStatic.call(conn, [])
      refute result.halted
    end

    test "passes through non-GET requests to the docs path unchanged" do
      enable_docs()

      conn =
        :post
        |> Plug.Test.conn("/docs")
        |> Map.put(:path_info, ["docs"])

      result = ExDocStatic.call(conn, [])
      refute result.halted
    end
  end

  describe "REGRESSION: feature disabled must 404, not redirect (2026-07-12)" do
    test "GET /docs returns 404 when Prismatic.DocsPortal.enabled?/0 is false" do
      disable_docs()

      conn = docs_conn(["docs"])
      result = ExDocStatic.call(conn, [])

      assert result.halted
      assert result.status == 404
      assert Plug.Conn.get_resp_header(result, "location") == []
    end

    test "GET /docs/anything also returns 404 when disabled" do
      disable_docs()

      conn = docs_conn(["docs", "Prismatic", "Demo.html"])
      result = ExDocStatic.call(conn, [])

      assert result.halted
      assert result.status == 404
    end
  end

  describe "REGRESSION: require_auth guest gating (2026-07-12)" do
    test "GET /docs redirects a guest session to /login when require_auth is true" do
      enable_docs(%{require_auth: true})

      conn = guest_conn(["docs"])
      result = ExDocStatic.call(conn, [])

      assert result.halted
      assert result.status == 302
      assert Plug.Conn.get_resp_header(result, "location") == ["/login"]
    end

    test "GET /docs does not redirect an authenticated (non-guest) session" do
      enable_docs(%{require_auth: true})

      conn = authenticated_conn(["docs"])
      result = ExDocStatic.call(conn, [])

      # No doc/ fixture in this test: falls through to the missing-artifact
      # 404, but critically NOT a 302 redirect to /login.
      assert result.halted
      refute result.status == 302
    end

    test "GET /docs does not require auth when require_auth is false, even as a guest" do
      enable_docs(%{require_auth: false})

      conn = guest_conn(["docs"])
      result = ExDocStatic.call(conn, [])

      assert result.halted
      refute result.status == 302
    end
  end

  describe "REGRESSION: missing doc/ directory 404s with a warning, no Swagger redirect (2026-07-12)" do
    test "GET /docs 404s when no doc/ directory exists on disk" do
      # This test environment never has a built doc/ (mix prismatic.docs.build
      # is out of scope for this mission and not run here), so this exercises
      # the real "missing artifact" branch.
      enable_docs(%{require_auth: false})

      conn = docs_conn(["docs"])
      result = ExDocStatic.call(conn, [])

      assert result.halted
      assert result.status == 404
      assert Plug.Conn.get_resp_header(result, "location") == []
    end
  end

  describe "REGRESSION: enabled + authenticated serves real content (2026-07-12)" do
    # Exercises actual file serving without permanently disturbing a doc/
    # directory a concurrent `mix prismatic.docs.build` run may have already
    # produced: any pre-existing doc/ is backed up before the test and
    # restored afterwards rather than deleted.
    setup do
      doc_root = Path.join(File.cwd!(), "doc")
      backup_root = doc_root <> ".ex_doc_static_regression_test_backup"

      pre_existing? = File.exists?(doc_root)
      if pre_existing?, do: File.rename!(doc_root, backup_root)

      File.mkdir_p!(doc_root)
      File.write!(Path.join(doc_root, "index.html"), "<html><body>Prismatic Docs Fixture</body></html>")

      subdir = Path.join(doc_root, "sub")
      File.mkdir_p!(subdir)
      File.write!(Path.join(subdir, "Page.html"), "<html><body>Nested Page</body></html>")

      on_exit(fn ->
        File.rm_rf!(doc_root)
        if pre_existing?, do: File.rename!(backup_root, doc_root)
      end)

      :ok
    end

    test "GET /docs serves index.html for an authenticated non-guest session" do
      enable_docs(%{require_auth: true})

      conn = authenticated_conn(["docs"])
      result = ExDocStatic.call(conn, [])

      assert result.halted
      assert result.status == 200
      assert result.resp_body =~ "Prismatic Docs Fixture"
    end

    test "GET /docs/sub/Page (no .html suffix) resolves the .html file on disk" do
      enable_docs(%{require_auth: false})

      conn = docs_conn(["docs", "sub", "Page"])
      result = ExDocStatic.call(conn, [])

      assert result.halted
      assert result.status == 200
      assert result.resp_body =~ "Nested Page"
    end

    test "GET /docs/../../../etc/passwd style traversal is rejected" do
      enable_docs(%{require_auth: false})

      # path_info segments are constructed directly (bypassing URL parsing,
      # matching the existing test style in this file) to simulate a
      # malicious or malformed upstream path.
      conn = docs_conn(["docs", "..", "..", "etc", "passwd"])
      result = ExDocStatic.call(conn, [])

      assert result.halted
      assert result.status == 404
    end

    test "GET /docs/nonexistent_deeply_nested_path_xyz 404s cleanly" do
      enable_docs(%{require_auth: false})

      conn = docs_conn(["docs", "nonexistent_deeply_nested_path_xyz"])
      result = ExDocStatic.call(conn, [])

      assert result.halted
      assert result.status == 404
    end

    test "respects a custom configured path" do
      enable_docs(%{require_auth: false, path: "/developer-docs"})

      conn = docs_conn(["developer-docs"])
      result = ExDocStatic.call(conn, [])

      assert result.halted
      assert result.status == 200
      assert result.resp_body =~ "Prismatic Docs Fixture"
    end

    test "does not match when the configured path differs from the request" do
      enable_docs(%{require_auth: false, path: "/developer-docs"})

      conn = docs_conn(["docs"])
      result = ExDocStatic.call(conn, [])

      refute result.halted
    end
  end

  describe "REGRESSION: empty doc/ directory must not exist in the Docker image (2026-03-22)" do
    test "Dockerfile must NOT create empty doc/ directory" do
      # An empty doc/ dir causes ExDocStatic to find the directory, look for
      # index.html, fail to find it, and 404 (formerly: redirect) — same
      # user-visible failure as doc/ not existing at all, just with an extra
      # directory left behind. Without the directory, the plug correctly
      # 404s "doc/ not found" instead.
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
