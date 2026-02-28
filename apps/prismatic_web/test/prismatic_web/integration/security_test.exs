defmodule PrismaticWeb.Integration.SecurityTest do
  use PrismaticWeb.ConnCase, async: true

  alias PrismaticWeb.Accounts.ApiTokens
  alias PrismaticWeb.Accounts.User

  test "login flow" do
    # Create user
    user = PrismaticWeb.Repo.insert!(%User{email: "test@example.com", hashed_password: "password"})

    # Login
    conn = post(build_conn(), "/login", %{"email" => "test@example.com", "password" => "password"})
    assert redirected_to(conn) == "/dashboard"

    # Check session
    conn = get(conn, "/dashboard")
    assert conn.status == 200
  end

  test "API auth" do
    # Create user and token
    user = PrismaticWeb.Repo.insert!(%User{email: "api@example.com", hashed_password: "password"})

    {:ok, token} = ApiTokens.generate_token(user, "test")

    # API call
    conn = put_req_header(build_conn(), "authorization", "Bearer #{token}")
    conn = get(conn, "/api/health")
    assert conn.status == 200
  end

  test "RBAC deny" do
    # Viewer user
    user = PrismaticWeb.Repo.insert!(%User{email: "viewer@example.com", hashed_password: "password"})

    {:ok, token} = ApiTokens.generate_token(user, "test")

    # Try admin endpoint
    conn = put_req_header(build_conn(), "authorization", "Bearer #{token}")
    conn = get(conn, "/api/admin/users")
    assert conn.status == 403
  end
end
