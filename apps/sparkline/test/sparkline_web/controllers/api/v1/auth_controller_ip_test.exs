defmodule SparklineWeb.Api.V1.AuthControllerIPTest do
  use SparklineWeb.ConnCase
  alias Sparkline.Auth

  @valid_user_attrs %{
    email: "test@example.com",
    password: "Valid_Password123"
  }

  describe "login IP tracking" do
    setup do
      # Create a user with unique email
      email = "test-#{System.unique_integer([:positive])}@example.com"
      attrs = Map.put(@valid_user_attrs, :email, email)
      {:ok, user} = Auth.register_user(attrs)
      {:ok, user: user, attrs: attrs}
    end

    test "tracks IP from direct connection", %{conn: conn, attrs: attrs} do
      # Simulate direct connection with remote_ip
      conn =
        conn
        |> Map.put(:remote_ip, {192, 168, 1, 100})
        |> put_req_header("content-type", "application/json")
        |> post(
          ~p"/api/v1/auth/login",
          Jason.encode!(%{
            email: attrs.email,
            password: attrs.password
          })
        )

      response = json_response(conn, 200)
      assert %{"access_token" => _, "refresh_token" => _} = response["data"]["tokens"]

      # Verify IP was stored correctly
      user = Auth.get_user_by_email(attrs.email)
      assert user.current_sign_in_ip.address == {192, 168, 1, 100}
    end

    test "tracks IP from x-forwarded-for header", %{conn: conn, attrs: attrs} do
      conn =
        conn
        # Proxy IP
        |> Map.put(:remote_ip, {10, 0, 0, 1})
        |> put_req_header("x-forwarded-for", "203.0.113.50, 198.51.100.1")
        |> put_req_header("content-type", "application/json")
        |> post(
          ~p"/api/v1/auth/login",
          Jason.encode!(%{
            email: attrs.email,
            password: attrs.password
          })
        )

      response = json_response(conn, 200)
      assert %{"access_token" => _, "refresh_token" => _} = response["data"]["tokens"]

      # Should use first IP from x-forwarded-for
      user = Auth.get_user_by_email(attrs.email)
      assert user.current_sign_in_ip.address == {203, 0, 113, 50}
    end

    test "tracks IP from x-real-ip header", %{conn: conn, attrs: attrs} do
      conn =
        conn
        # Proxy IP
        |> Map.put(:remote_ip, {10, 0, 0, 1})
        |> put_req_header("x-real-ip", "198.51.100.200")
        |> put_req_header("content-type", "application/json")
        |> post(
          ~p"/api/v1/auth/login",
          Jason.encode!(%{
            email: attrs.email,
            password: attrs.password
          })
        )

      response = json_response(conn, 200)
      assert %{"access_token" => _, "refresh_token" => _} = response["data"]["tokens"]

      user = Auth.get_user_by_email(attrs.email)
      assert user.current_sign_in_ip.address == {198, 51, 100, 200}
    end

    test "handles IPv6 addresses correctly", %{conn: conn, attrs: attrs} do
      conn =
        conn
        # IPv6 ::1
        |> Map.put(:remote_ip, {0, 0, 0, 0, 0, 0, 0, 1})
        |> put_req_header("content-type", "application/json")
        |> post(
          ~p"/api/v1/auth/login",
          Jason.encode!(%{
            email: attrs.email,
            password: attrs.password
          })
        )

      response = json_response(conn, 200)
      assert %{"access_token" => _, "refresh_token" => _} = response["data"]["tokens"]

      user = Auth.get_user_by_email(attrs.email)
      assert user.current_sign_in_ip.address == {0, 0, 0, 0, 0, 0, 0, 1}
    end

    test "handles invalid IP in headers gracefully", %{conn: conn, attrs: attrs} do
      conn =
        conn
        |> Map.put(:remote_ip, {172, 16, 0, 1})
        |> put_req_header("x-forwarded-for", "not-an-ip-address")
        |> put_req_header("content-type", "application/json")
        |> post(
          ~p"/api/v1/auth/login",
          Jason.encode!(%{
            email: attrs.email,
            password: attrs.password
          })
        )

      response = json_response(conn, 200)
      assert %{"access_token" => _, "refresh_token" => _} = response["data"]["tokens"]

      # Should fall back to remote_ip
      user = Auth.get_user_by_email(attrs.email)
      assert user.current_sign_in_ip.address == {172, 16, 0, 1}
    end

    test "handles nil remote_ip without crashing", %{conn: conn, attrs: attrs} do
      conn =
        conn
        |> Map.put(:remote_ip, nil)
        |> put_req_header("content-type", "application/json")
        |> post(
          ~p"/api/v1/auth/login",
          Jason.encode!(%{
            email: attrs.email,
            password: attrs.password
          })
        )

      response = json_response(conn, 200)
      assert %{"access_token" => _, "refresh_token" => _} = response["data"]["tokens"]

      # IP should be nil
      user = Auth.get_user_by_email(attrs.email)
      assert is_nil(user.current_sign_in_ip)
    end

    test "preserves last_sign_in_ip on subsequent logins", %{conn: conn, attrs: attrs} do
      # First login
      conn1 =
        conn
        |> Map.put(:remote_ip, {192, 168, 1, 1})
        |> put_req_header("content-type", "application/json")
        |> post(
          ~p"/api/v1/auth/login",
          Jason.encode!(%{
            email: attrs.email,
            password: attrs.password
          })
        )

      assert json_response(conn1, 200)

      # Second login with different IP
      conn2 =
        conn
        |> Map.put(:remote_ip, {10, 0, 0, 1})
        |> put_req_header("content-type", "application/json")
        |> post(
          ~p"/api/v1/auth/login",
          Jason.encode!(%{
            email: attrs.email,
            password: attrs.password
          })
        )

      assert json_response(conn2, 200)

      # Check both IPs are stored correctly
      user = Auth.get_user_by_email(attrs.email)
      assert user.last_sign_in_ip.address == {192, 168, 1, 1}
      assert user.current_sign_in_ip.address == {10, 0, 0, 1}
    end
  end

  describe "authentication without IP tracking" do
    setup do
      # Create a user with unique email
      email = "test-#{System.unique_integer([:positive])}@example.com"
      attrs = Map.put(@valid_user_attrs, :email, email)
      {:ok, user} = Auth.register_user(attrs)
      {:ok, user: user, attrs: attrs}
    end

    test "login still works when IP extraction fails completely", %{conn: conn, attrs: attrs} do
      # Simulate a scenario where IP cannot be determined
      conn =
        conn
        |> Map.put(:remote_ip, nil)
        |> put_req_header("x-forwarded-for", "")
        |> put_req_header("content-type", "application/json")
        |> post(
          ~p"/api/v1/auth/login",
          Jason.encode!(%{
            email: attrs.email,
            password: attrs.password
          })
        )

      # Authentication should still succeed
      response = json_response(conn, 200)
      assert %{"access_token" => _, "refresh_token" => _} = response["data"]["tokens"]

      user = Auth.get_user_by_email(attrs.email)
      assert user.sign_in_count == 1
      assert is_nil(user.current_sign_in_ip)
    end
  end
end
