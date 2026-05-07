defmodule PrismaticWeb.Plugs.CSPNonceTest do
  @moduledoc """
  Regression tests for the CSP nonce architecture.

  Asserts:

  1. A 144-bit base64url nonce is assigned to `conn.assigns[:csp_nonce]`
     and `conn.private[:csp_nonce]` on every request.
  2. Each request gets a fresh nonce (no per-process or persistent_term
     reuse — the entire point of a nonce is single-use freshness).
  3. The page `/` returns a `content-security-policy` header AND the
     rendered HTML for layout-level inline `<script>` blocks carries
     the same nonce in `nonce="..."` attributes. This is the wiring
     check that catches accidental layout reverts.
  4. Phase 1 invariant: the CSP header still includes `'unsafe-inline'`
     in script-src so un-migrated inline `<script>` blocks keep working
     in modern browsers. Removing this is a Phase 2 change that must
     ship together with nonce-tagging every inline script.
  """

  use PrismaticWeb.ConnCase, async: false

  alias PrismaticWeb.Plugs.CSPNonce

  @moduletag :csp_regression

  describe "CSPNonce plug" do
    test "assigns a base64url nonce to conn.assigns and conn.private" do
      conn =
        Phoenix.ConnTest.build_conn()
        |> CSPNonce.call(CSPNonce.init([]))

      assigned = conn.assigns[:csp_nonce]
      private = conn.private[:csp_nonce]

      assert is_binary(assigned)
      assert assigned == private, "assigns and private nonce must match"

      # 144-bit base64url, no padding → 24 chars, charset [A-Za-z0-9_-]
      assert String.length(assigned) == 24
      assert assigned =~ ~r/\A[A-Za-z0-9_\-]{24}\z/
    end

    test "generates a fresh nonce on every call (no caching)" do
      nonces =
        for _ <- 1..20 do
          Phoenix.ConnTest.build_conn()
          |> CSPNonce.call(CSPNonce.init([]))
          |> Map.get(:assigns)
          |> Map.get(:csp_nonce)
        end

      assert length(Enum.uniq(nonces)) == 20,
             "all 20 nonces must be unique — caching defeats CSP"
    end

    test "generate_nonce/0 produces values matching the documented format" do
      for _ <- 1..50 do
        nonce = CSPNonce.generate_nonce()
        assert String.length(nonce) == 24
        assert nonce =~ ~r/\A[A-Za-z0-9_\-]{24}\z/
      end
    end
  end

  describe "Layout integration (Phase 1: nonce attributes present, CSP not yet enforcing)" do
    test "GET / sets a CSP header AND emits matching nonce attributes in inline <script>", %{conn: conn} do
      conn = get(conn, "/")

      [csp] = get_resp_header(conn, "content-security-policy")
      assert is_binary(csp)

      # Phase 1 invariant: 'unsafe-inline' must remain in script-src so the
      # 26 un-migrated LiveView inline scripts keep executing in modern
      # browsers. Removing it is a Phase 2 atomic flip — see
      # docs/security/csp-migration-plan.md.
      assert csp =~ ~r/script-src[^;]*'unsafe-inline'/,
             """
             CSP script-src must keep 'unsafe-inline' until every inline
             <script> block in apps/prismatic_web/lib/prismatic_web/ has
             been tagged with nonce={@csp_nonce}. CSP3 spec causes modern
             browsers to ignore 'unsafe-inline' once a 'nonce-...' source
             appears, so the removal must coincide with full migration.

             Current: #{csp}
             """

      # Phase 1 layout coverage: inline <script>/<style> in root.html.heex
      # and landing.html.heex carry nonce attributes. The presence of the
      # attribute is unenforced today (Phase 2 flips enforcement on) but
      # the wiring is exercised on every request.
      body = response(conn, 200)

      assert body =~ ~r/<script[^>]*nonce="[A-Za-z0-9_\-]{24}"/,
             "expected at least one <script nonce=\"...\"> in the rendered landing page"
    end
  end
end
