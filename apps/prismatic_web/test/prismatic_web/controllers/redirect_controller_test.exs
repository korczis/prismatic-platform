# TACH:E2E_OK - Controller redirect tests use ConnCase (integration-level)
defmodule PrismaticWeb.API.RedirectControllerTest do
  @moduledoc """
  Tests for redirect controller actions.
  """
  use PrismaticWeb.ConnCase

  describe "labs/2" do
    test "redirects /hub/labs to /labs", %{conn: conn} do
      conn = get(conn, "/hub/labs")
      assert redirected_to(conn, 302) == "/labs"
    end

    test "preserves query string on redirect", %{conn: conn} do
      conn = get(conn, "/hub/labs?case_id=test-123")
      assert redirected_to(conn, 302) == "/labs?case_id=test-123"
    end
  end
end
