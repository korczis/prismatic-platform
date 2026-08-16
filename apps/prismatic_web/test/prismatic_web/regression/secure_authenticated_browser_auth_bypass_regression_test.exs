defmodule PrismaticWeb.SecureAuthenticatedBrowserAuthBypassRegressionTest do
  @moduledoc """
  Regression test for AUTH BYPASS: `:secure_authenticated_browser` never
  rejected anyone.

  ## Root cause

  `PrismaticWeb.Plugs.Auth` never leaves `current_user` as `nil` — an
  unauthenticated request (no `user_token` in the session, or an invalid
  one) gets a synthetic "guest" user assigned instead, with
  `assigns[:guest?]` set to `true`. `PrismaticWeb.Plugs.RequireAuthenticatedUser`
  used to check only `current_user == nil` to decide whether to reject a
  request, so it NEVER rejected a guest request — every route piped
  through `:secure_authenticated_browser` (and `:authenticated_browser`,
  which shares the same plug chain) was silently open to anyone, whether
  logged in or not.

  This test exercises a real route from the router (not just the plug in
  isolation) so it also catches any future regression introduced by
  reordering the pipeline or swapping the auth plugs.
  """

  use PrismaticWeb.ConnCase, async: true

  describe "unauthenticated request to a :secure_authenticated_browser route" do
    test "GET /hub/billing/checkout/cancel redirects to /login, NOT 200", %{conn: conn} do
      conn = get(conn, ~p"/hub/billing/checkout/cancel")

      refute conn.status == 200

      assert redirected_to(conn) == "/login"
    end

    test "GET /hub/billing/checkout/success redirects to /login, NOT 200", %{conn: conn} do
      conn = get(conn, ~p"/hub/billing/checkout/success")

      refute conn.status == 200

      assert redirected_to(conn) == "/login"
    end
  end

  describe "authenticated request to a :secure_authenticated_browser route" do
    setup [:register_and_log_in_user]

    test "GET /hub/billing/checkout/cancel is NOT redirected to /login", %{conn: conn} do
      conn = get(conn, ~p"/hub/billing/checkout/cancel")

      # The controller itself redirects to /billing on success -- what
      # matters for this regression test is that the auth pipeline let a
      # real, authenticated user through instead of bouncing to /login.
      assert redirected_to(conn) == "/billing"
    end
  end
end
