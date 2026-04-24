defmodule PrismaticWeb.Landing.DecisionLandingLinksTest do
  @moduledoc """
  Exhaustive link verification for the Decision landing page.

  For every internal link the landing emits, this test hits the route
  and asserts the response is NOT a 404 or 500. Auth-walled routes
  (redirect to /login) and public routes (200 OK) both count as valid —
  the only failure condition is "route doesn't exist" or "route crashes".

  This test is what makes the "everything 100% working" claim truthful.
  """

  use PrismaticWeb.ConnCase, async: false

  @moduletag timeout: 180_000

  @public_landing_links [
    "/",
    "/blog",
    "/cer",
    "/commands",
    "/corporate-dd",
    "/developers",
    "/glossary",
    "/hr-screening",
    "/investigate",
    "/labs",
    "/osint-dossier",
    "/osint/demo",
    "/osint/public/email",
    "/osint/tools",
    "/plugin-kit",
    "/sdk",
    "/security",
    "/swaggerui"
  ]

  @auth_landing_links [
    "/hub/academy",
    "/hub/agents",
    "/hub/dd/cases",
    "/hub/dd/decisions",
    "/hub/dd/decisions/calibration",
    "/hub/health-dashboard",
    "/hub/kernel",
    "/hub/kernel/routes",
    "/hub/osint/tools"
  ]

  describe "public landing links" do
    for path <- @public_landing_links do
      test "GET #{path} does not crash and is not 404", %{conn: conn} do
        conn = get(conn, unquote(path))

        assert conn.status in [200, 301, 302, 307, 308],
               "#{unquote(path)} returned #{conn.status} — expected 2xx or 3xx redirect"
      end
    end
  end

  describe "auth-walled landing links" do
    for path <- @auth_landing_links do
      test "GET #{path} routes correctly (200 or auth redirect)", %{conn: conn} do
        conn = get(conn, unquote(path))

        # Auth-walled pages may redirect to /login or /auth/login.
        # Either way, they must NOT 404 or 500.
        assert conn.status in [200, 301, 302, 303, 307, 308],
               "#{unquote(path)} returned #{conn.status} — expected 2xx or 3xx redirect"
      end
    end
  end

  describe "landing page itself" do
    test "root / renders successfully", %{conn: conn} do
      conn = get(conn, "/")
      assert conn.status == 200
    end

    test "all landing-authored hrefs are covered by this test module", %{conn: _conn} do
      # Guards against landing author adding a new link without adding a
      # matching per-route test. We extract every `navigate={~p"..."}` from
      # the source file and require each literal path to appear in this
      # module's public or auth link lists.
      source_path =
        Path.join([
          __DIR__,
          "..",
          "..",
          "..",
          "..",
          "lib",
          "prismatic_web",
          "live",
          "landing",
          "decision_landing_live.ex"
        ])
        |> Path.expand()

      source = File.read!(source_path)

      literal_paths =
        Regex.scan(~r/navigate=\{~p"(\/[a-zA-Z][^"#?{]*)"\}/, source)
        |> Enum.map(fn [_, p] -> p end)
        |> Enum.reject(fn p -> String.contains?(p, "#") or String.contains?(p, "{") end)
        |> Enum.uniq()

      known = @public_landing_links ++ @auth_landing_links
      missing = literal_paths -- known
      # Root "/" and blog slug pattern are inherently tested elsewhere.
      missing = missing -- ["/"]

      assert missing == [],
             "Landing exposes these paths with no link test coverage: #{inspect(missing)}"
    end
  end
end
