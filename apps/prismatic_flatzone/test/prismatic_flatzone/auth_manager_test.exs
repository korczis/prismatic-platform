defmodule PrismaticFlatzone.AuthManagerTest do
  use ExUnit.Case, async: false

  alias PrismaticFlatzone.AuthManager

  setup do
    Application.put_env(:prismatic_flatzone, :http_client, PrismaticFlatzone.Client.HttpMock)
    Application.delete_env(:prismatic_flatzone, :username)
    Application.delete_env(:prismatic_flatzone, :password)

    # AuthManager is auto-started by app supervisor. Reset its state.
    if Process.whereis(AuthManager), do: AuthManager.logout()

    on_exit(fn ->
      Application.delete_env(:prismatic_flatzone, :username)
      Application.delete_env(:prismatic_flatzone, :password)
      Process.delete(:flatzone_mock_mode)
      if Process.whereis(AuthManager), do: AuthManager.logout()
    end)

    :ok
  end

  describe "decode_jwt_expiry/1" do
    test "extracts exp claim from valid JWT" do
      payload = %{"exp" => 9_999_999_999, "sub" => "user"}
      jwt = build_jwt(payload)
      assert {:ok, 9_999_999_999} = AuthManager.decode_jwt_expiry(jwt)
    end

    test "returns :no_exp when exp claim is missing" do
      jwt = build_jwt(%{"sub" => "user", "iat" => 1_000_000})
      assert {:error, :no_exp} = AuthManager.decode_jwt_expiry(jwt)
    end

    test "returns :malformed for single-segment string" do
      assert {:error, :malformed} = AuthManager.decode_jwt_expiry("notajwt")
    end

    test "returns :malformed for empty string" do
      assert {:error, :malformed} = AuthManager.decode_jwt_expiry("")
    end

    test "returns :malformed for invalid base64 payload" do
      assert {:error, :malformed} = AuthManager.decode_jwt_expiry("h.!!!.s")
    end

    test "returns :malformed for non-binary input" do
      assert {:error, :malformed} = AuthManager.decode_jwt_expiry(nil)
      assert {:error, :malformed} = AuthManager.decode_jwt_expiry(:atom)
      assert {:error, :malformed} = AuthManager.decode_jwt_expiry(123)
    end
  end

  describe "without credentials" do
    test "current_token returns :not_authenticated" do
      assert {:error, :not_authenticated} = AuthManager.current_token()
    end

    test "force_refresh returns :authentication_failed when no creds" do
      assert {:error, :authentication_failed} = AuthManager.force_refresh()
    end
  end

  describe "with credentials (force_refresh path)" do
    setup do
      Application.put_env(:prismatic_flatzone, :username, "user@example.com")
      Application.put_env(:prismatic_flatzone, :password, "secret")
      :ok
    end

    test "force_refresh from logged-out state performs login" do
      # AuthManager is in :not_authenticated (we cleared in setup).
      # force_refresh should detect that and call login.
      assert {:ok, token} = AuthManager.force_refresh()
      assert String.contains?(token, "mock-jwt-for-")
    end

    test "current_token returns logged-in token after force_refresh" do
      assert {:ok, _} = AuthManager.force_refresh()
      assert {:ok, token} = AuthManager.current_token()
      assert String.contains?(token, "mock-jwt-")
    end

    test "force_refresh on authenticated state cycles to refreshed token" do
      # Step 1: get to :authenticated via login
      assert {:ok, _login_token} = AuthManager.force_refresh()
      # Step 2: force_refresh again — should call refresh_token mutation, not login
      assert {:ok, refreshed} = AuthManager.force_refresh()
      assert refreshed == "mock-jwt-refreshed"
    end

    test "logout clears state to :not_authenticated" do
      assert {:ok, _} = AuthManager.force_refresh()
      AuthManager.logout()
      Process.sleep(20)
      assert {:error, :not_authenticated} = AuthManager.current_token()
    end
  end

  defp build_jwt(payload) do
    header = Base.url_encode64(~s({"alg":"HS256","typ":"JWT"}), padding: false)
    payload_b64 = Base.url_encode64(Jason.encode!(payload), padding: false)
    sig = Base.url_encode64("fake-signature", padding: false)
    "#{header}.#{payload_b64}.#{sig}"
  end
end
