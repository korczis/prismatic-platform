defmodule PrismaticWeb.Integration.GuestUserFlowTest do
  @moduledoc """
  Integration tests for the complete guest user flow.
  Tests the entire system from seeding to API usage to LiveView integration.
  """
  use PrismaticWeb.ConnCase, async: true

  alias PrismaticWeb.Accounts

  describe "guest user integration flow" do
    test "complete guest user lifecycle", %{conn: conn} do
      # 1. Ensure guest user exists (simulating seeds)
      guest_user = ensure_guest_user_exists()

      # 2. Test initial session state (no auth)
      conn = get(conn, ~p"/api/session")
      initial_response = json_response(conn, 200)

      assert initial_response["user"]["email"] == "guest@prismatic.local"
      assert initial_response["guest"] == true
      assert initial_response["session_active"] == false

      # 3. Create explicit guest session
      conn = post(build_conn(), ~p"/api/session/guest")
      guest_response = json_response(conn, 200)

      assert guest_response["user"]["email"] == "guest@prismatic.local"
      assert guest_response["guest"] == true
      assert guest_response["message"] == "Guest session created successfully"

      # 4. Verify session state after guest creation
      conn = get(build_conn(), ~p"/api/session")
      after_guest_response = json_response(conn, 200)

      assert after_guest_response["user"]["email"] == "guest@prismatic.local"
      assert after_guest_response["guest"] == true

      # 5. Destroy session
      conn = delete(build_conn(), ~p"/api/session")
      destroy_response = json_response(conn, 200)

      assert destroy_response["message"] == "Session destroyed successfully"
      assert destroy_response["guest"] == true
      assert destroy_response["session_active"] == false

      # 6. Verify system returns to guest state
      conn = get(build_conn(), ~p"/api/session")
      final_response = json_response(conn, 200)

      assert final_response["user"]["email"] == "guest@prismatic.local"
      assert final_response["guest"] == true
    end

    test "authenticated user to guest transition", %{conn: conn} do
      # 1. Create authenticated user
      user = user_fixture()
      {token, _user_token} = Accounts.create_user_session_token(user)

      # 2. Verify authenticated session
      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_token, token)
        |> get(~p"/api/session")

      auth_response = json_response(conn, 200)
      assert auth_response["user"]["email"] == user.email
      assert auth_response["guest"] == false
      assert auth_response["session_active"] == true

      # 3. Destroy authenticated session
      conn =
        build_conn()
        |> init_test_session(%{user_token: token})
        |> delete(~p"/api/session")

      destroy_response = json_response(conn, 200)
      assert destroy_response["message"] == "Session destroyed successfully"
      assert destroy_response["guest"] == true

      # 4. Verify transition to guest
      conn = get(build_conn(), ~p"/api/session")
      guest_response = json_response(conn, 200)

      assert guest_response["user"]["email"] == "guest@prismatic.local"
      assert guest_response["guest"] == true
    end

    test "invalid token handling gracefully transitions to guest", %{conn: conn} do
      # 1. Set invalid token
      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_token, "invalid_token_123")
        |> get(~p"/api/session")

      response = json_response(conn, 200)

      # 2. Should gracefully fall back to guest
      assert response["user"]["email"] == "guest@prismatic.local"
      assert response["guest"] == true
      assert response["session_active"] == false

      # 3. Verify invalid token was cleared by making another request
      conn = get(build_conn(), ~p"/api/session")
      clean_response = json_response(conn, 200)

      assert clean_response["user"]["email"] == "guest@prismatic.local"
      assert clean_response["guest"] == true
    end

    test "concurrent guest sessions work independently", %{conn: _conn} do
      # Simulate multiple concurrent guest sessions
      sessions = Enum.map(1..3, fn _i -> build_conn() end)

      # All should get guest user independently
      responses =
        Enum.map(sessions, fn session_conn ->
          session_conn
          |> get(~p"/api/session")
          |> json_response(200)
        end)

      # All should be guest sessions
      Enum.each(responses, fn response ->
        assert response["user"]["email"] == "guest@prismatic.local"
        assert response["guest"] == true
      end)

      # Each session should be independent (can create guest explicitly)
      guest_responses =
        Enum.map(sessions, fn session_conn ->
          session_conn
          |> post(~p"/api/session/guest")
          |> json_response(200)
        end)

      Enum.each(guest_responses, fn response ->
        assert response["message"] == "Guest session created successfully"
        assert response["guest"] == true
      end)
    end
  end

  describe "error handling and edge cases" do
    test "handles missing guest user gracefully", %{conn: conn} do
      # Even if guest user is missing from database, should work
      # (tests the fallback mechanism in Auth plug)

      conn = get(conn, ~p"/api/session")
      response = json_response(conn, 200)

      assert response["user"]["email"] == "guest@prismatic.local"
      assert response["user"]["id"] == "00000000-0000-0000-0000-000000000001"
      assert response["guest"] == true
    end

    test "API responses have consistent structure", %{conn: conn} do
      # Test all endpoints return consistent JSON structure

      # GET session
      get_response = conn |> get(~p"/api/session") |> json_response(200)
      assert_has_required_keys(get_response, ["user", "guest", "session_active", "timestamp"])
      assert_has_user_keys(get_response["user"], ["id", "email", "confirmed_at", "guest"])

      # POST guest
      post_response = build_conn() |> post(~p"/api/session/guest") |> json_response(200)
      assert_has_required_keys(post_response, ["user", "guest", "message", "timestamp"])
      assert_has_user_keys(post_response["user"], ["id", "email", "confirmed_at", "guest"])

      # DELETE session
      delete_response = build_conn() |> delete(~p"/api/session") |> json_response(200)
      assert_has_required_keys(delete_response, ["message", "guest", "session_active", "timestamp"])
    end

    test "timestamps are valid ISO8601 format", %{conn: conn} do
      conn = get(conn, ~p"/api/session")
      response = json_response(conn, 200)

      # Timestamp should be parseable
      {:ok, _datetime, _offset} = DateTime.from_iso8601(response["timestamp"])

      # User confirmed_at should be parseable
      {:ok, _naive_datetime} = NaiveDateTime.from_iso8601(response["user"]["confirmed_at"])
    end

    test "guest user ID is consistent across requests", %{conn: conn} do
      # Make multiple requests and verify same guest user ID
      responses =
        Enum.map(1..5, fn _i ->
          build_conn()
          |> get(~p"/api/session")
          |> json_response(200)
        end)

      user_ids = Enum.map(responses, fn response -> response["user"]["id"] end)

      # All should be the same stable UUID
      assert Enum.all?(user_ids, fn id -> id == "00000000-0000-0000-0000-000000000001" end)
    end
  end

  # Helper functions

  defp ensure_guest_user_exists do
    PrismaticWeb.Repo.get_by(Accounts.User, email: "guest@prismatic.local") ||
      PrismaticWeb.Repo.insert!(%Accounts.User{
        id: "00000000-0000-0000-0000-000000000001",
        email: "guest@prismatic.local",
        hashed_password: nil,
        password_reset_required: false,
        confirmed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> NaiveDateTime.truncate(:second),
        inserted_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      })
  end

  defp user_fixture(attrs \\ %{}) do
    unique_email = "user#{System.unique_integer([:positive])}@example.com"

    {:ok, user} =
      attrs
      |> Enum.into(%{
        email: unique_email,
        password: "hello world!"
      })
      |> Accounts.register_user()

    user
  end

  defp assert_has_required_keys(map, required_keys) do
    Enum.each(required_keys, fn key ->
      assert Map.has_key?(map, key), "Missing required key: #{key}"
    end)
  end

  defp assert_has_user_keys(user_map, required_keys) do
    Enum.each(required_keys, fn key ->
      assert Map.has_key?(user_map, key), "Missing required user key: #{key}"
    end)
  end
end
