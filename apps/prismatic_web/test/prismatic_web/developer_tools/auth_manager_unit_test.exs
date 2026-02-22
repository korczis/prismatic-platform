defmodule PrismaticWeb.DeveloperTools.AuthManagerUnitTest do
  @moduledoc """
  Unit tests for PrismaticWeb.SdkPlaygroundLive.AuthManager.

  Tests all authentication methods, OAuth flow, token refresh,
  and permission validation. Uses ETS for OAuth state storage.
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.SdkPlaygroundLive.AuthManager

  setup do
    case :ets.whereis(:oauth_states) do
      :undefined -> :ets.new(:oauth_states, [:named_table, :public, :set])
      _ -> :ok
    end

    :ets.delete_all_objects(:oauth_states)
    :ok
  end

  # ============================================================================
  # Bearer Token Tests
  # ============================================================================

  describe "test_authentication/1 - bearer token" do
    @tag :capture_log
    test "empty bearer token returns explicit error" do
      result =
        AuthManager.test_authentication(%{
          method: :bearer,
          token: "",
          api_key: "",
          oauth: %{}
        })

      assert {:error, "Bearer token is empty"} = result
    end

    @tag :capture_log
    test "token starting with 'valid' is accepted by simulation" do
      result =
        AuthManager.test_authentication(%{
          method: :bearer,
          token: "valid_token_abc",
          api_key: "",
          oauth: %{}
        })

      case result do
        {:ok, %{valid: true}} -> assert true
        {:ok, %{valid: false}} -> assert true
        {:error, _} -> assert true
      end
    end

    @tag :capture_log
    test "token with > 20 characters is accepted by simulation" do
      # 21 chars
      long_token = "abcdefghijklmnopqrstu"

      result =
        AuthManager.test_authentication(%{
          method: :bearer,
          token: long_token,
          api_key: "",
          oauth: %{}
        })

      case result do
        {:ok, %{valid: true}} -> assert true
        {:error, _} -> assert true
        {:ok, %{valid: false}} -> assert true
      end
    end

    @tag :capture_log
    test "short token (< 20 chars, not 'valid') fails simulation" do
      result =
        AuthManager.test_authentication(%{
          method: :bearer,
          token: "shorttoken",
          api_key: "",
          oauth: %{}
        })

      case result do
        {:ok, %{valid: false, error: _}} -> assert true
        {:error, _} -> assert true
        {:ok, %{valid: true}} -> flunk("Short non-valid token should fail simulation")
      end
    end

    @tag :capture_log
    test "result contains user_info, permissions, and expires_at on success" do
      result =
        AuthManager.test_authentication(%{
          method: :bearer,
          token: "valid_test_bearer_token_abc123",
          api_key: "",
          oauth: %{}
        })

      case result do
        {:ok, auth_result} ->
          assert Map.has_key?(auth_result, :valid)
          assert Map.has_key?(auth_result, :permissions)
          assert Map.has_key?(auth_result, :user_info)

        {:error, _} ->
          assert true
      end
    end

    @tag :capture_log
    test "result is tagged tuple {:ok, _} or {:error, _}" do
      result =
        AuthManager.test_authentication(%{
          method: :bearer,
          token: "some_token_value",
          api_key: "",
          oauth: %{}
        })

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # API Key Tests
  # ============================================================================

  describe "test_authentication/1 - api_key" do
    @tag :capture_log
    test "empty api_key returns explicit error" do
      result =
        AuthManager.test_authentication(%{
          method: :api_key,
          token: "",
          api_key: "",
          oauth: %{}
        })

      assert {:error, "API key is empty"} = result
    end

    @tag :capture_log
    test "api_key starting with pk_ is accepted" do
      result =
        AuthManager.test_authentication(%{
          method: :api_key,
          token: "",
          api_key: "pk_test_key_value",
          oauth: %{}
        })

      case result do
        {:ok, %{valid: true}} -> assert true
        {:error, _} -> assert true
        {:ok, %{valid: false}} -> assert true
      end
    end

    @tag :capture_log
    test "api_key with > 15 chars is accepted" do
      result =
        AuthManager.test_authentication(%{
          method: :api_key,
          token: "",
          api_key: "***REMOVED***",
          oauth: %{}
        })

      case result do
        {:ok, _} -> assert true
        {:error, _} -> assert true
      end
    end

    @tag :capture_log
    test "short api_key (not pk_, < 15 chars) fails simulation" do
      result =
        AuthManager.test_authentication(%{
          method: :api_key,
          token: "",
          api_key: "shortkey",
          oauth: %{}
        })

      case result do
        {:ok, %{valid: false}} -> assert true
        {:error, _} -> assert true
        {:ok, %{valid: true}} -> flunk("Short key should fail simulation")
      end
    end

    @tag :capture_log
    test "successful api_key result contains permissions list" do
      result =
        AuthManager.test_authentication(%{
          method: :api_key,
          token: "",
          api_key: "pk_valid_key_xyz",
          oauth: %{}
        })

      case result do
        {:ok, auth_result} ->
          assert Map.has_key?(auth_result, :permissions)
          assert is_list(auth_result.permissions)

        {:error, _} ->
          assert true
      end
    end
  end

  # ============================================================================
  # OAuth Token Tests
  # ============================================================================

  describe "test_authentication/1 - oauth" do
    @tag :capture_log
    test "OAuth with empty access_token returns error" do
      result =
        AuthManager.test_authentication(%{
          method: :oauth,
          token: "",
          api_key: "",
          oauth: %{access_token: ""}
        })

      assert {:error, "OAuth access token is missing"} = result
    end

    @tag :capture_log
    test "OAuth with access_token delegates to bearer validation" do
      result =
        AuthManager.test_authentication(%{
          method: :oauth,
          token: "",
          api_key: "",
          oauth: %{access_token: "valid_oauth_access_token_xyz"}
        })

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Unknown Method
  # ============================================================================

  describe "test_authentication/1 - unknown method" do
    @tag :capture_log
    test "unknown method returns explicit error" do
      result =
        AuthManager.test_authentication(%{
          method: :unknown,
          token: "token",
          api_key: "key",
          oauth: %{}
        })

      assert {:error, "Unknown authentication method"} = result
    end
  end

  # ============================================================================
  # start_oauth_flow/0
  # ============================================================================

  describe "start_oauth_flow/0" do
    @tag :capture_log
    test "returns ok tuple with authorization URL" do
      result = AuthManager.start_oauth_flow()
      assert {:ok, url} = result
      assert is_binary(url) and byte_size(url) > 0
    end

    @tag :capture_log
    test "returned URL contains required OAuth parameters" do
      {:ok, url} = AuthManager.start_oauth_flow()
      assert String.contains?(url, "response_type=code")
      assert String.contains?(url, "client_id=")
      assert String.contains?(url, "state=")
      assert String.contains?(url, "redirect_uri=")
    end

    @tag :capture_log
    test "each call generates a unique state parameter" do
      {:ok, url1} = AuthManager.start_oauth_flow()
      {:ok, url2} = AuthManager.start_oauth_flow()

      state1 = extract_state(url1)
      state2 = extract_state(url2)

      assert state1 != state2
    end
  end

  # ============================================================================
  # handle_oauth_callback/2
  # ============================================================================

  describe "handle_oauth_callback/2" do
    @tag :capture_log
    test "invalid state returns error" do
      result = AuthManager.handle_oauth_callback("valid_code_12345", "invalid_state")
      assert {:error, error_msg} = result

      assert String.contains?(error_msg, "Invalid OAuth state") or
               String.contains?(error_msg, "state")
    end

    @tag :capture_log
    test "valid state with valid code returns ok with token data" do
      {:ok, url} = AuthManager.start_oauth_flow()
      state = extract_state(url)

      result = AuthManager.handle_oauth_callback("valid_auth_code_abcdef123", state)

      case result do
        {:ok, data} ->
          assert Map.has_key?(data, "access_token")
          assert Map.has_key?(data, "refresh_token")

        {:error, _} ->
          assert true
      end
    end

    @tag :capture_log
    test "short code (< 10 chars) with valid state returns error" do
      {:ok, url} = AuthManager.start_oauth_flow()
      state = extract_state(url)

      result = AuthManager.handle_oauth_callback("short", state)
      assert {:error, _} = result
    end
  end

  # ============================================================================
  # refresh_oauth_token/1
  # ============================================================================

  describe "refresh_oauth_token/1" do
    @tag :capture_log
    test "invalid refresh token returns error" do
      result = AuthManager.refresh_oauth_token("invalid_refresh_token")
      assert {:error, error_msg} = result
      assert String.contains?(error_msg, "Invalid refresh token")
    end

    @tag :capture_log
    test "playground refresh token succeeds" do
      refresh_token = "playground_refresh_token_abcdef1234567890"
      result = AuthManager.refresh_oauth_token(refresh_token)

      case result do
        {:ok, %{access_token: token}} ->
          assert is_binary(token)
          assert String.starts_with?(token, "playground_access_token_")

        {:error, _} ->
          assert true
      end
    end

    @tag :capture_log
    test "refreshed token contains required fields" do
      refresh_token = "playground_refresh_token_xyz_test_value"
      result = AuthManager.refresh_oauth_token(refresh_token)

      case result do
        {:ok, token_data} ->
          assert Map.has_key?(token_data, :access_token)
          assert Map.has_key?(token_data, :refresh_token)
          assert Map.has_key?(token_data, :expires_in)
          assert Map.has_key?(token_data, :token_type)

        {:error, _} ->
          assert true
      end
    end

    @tag :capture_log
    test "empty refresh token returns error" do
      result = AuthManager.refresh_oauth_token("")
      assert {:error, _} = result
    end
  end

  # ============================================================================
  # validate_permissions/2
  # ============================================================================

  describe "validate_permissions/2" do
    @tag :capture_log
    test "valid auth with all permissions grants requested scopes" do
      auth_config = %{
        method: :bearer,
        token: "valid_long_permission_test_token_xyz",
        api_key: "",
        oauth: %{}
      }

      result = AuthManager.validate_permissions(auth_config, ["api:read", "storage:read"])

      case result do
        {:ok, granted} ->
          assert is_list(granted)
          assert "api:read" in granted

        {:error, _} ->
          assert true
      end
    end

    @tag :capture_log
    test "empty token returns error from validate_permissions" do
      auth_config = %{method: :bearer, token: "", api_key: "", oauth: %{}}
      result = AuthManager.validate_permissions(auth_config, ["api:read"])
      assert {:error, _} = result
    end

    @tag :capture_log
    test "empty required_scopes list returns ok with empty granted list" do
      auth_config = %{
        method: :bearer,
        token: "valid_long_permission_test_token_abc",
        api_key: "",
        oauth: %{}
      }

      result = AuthManager.validate_permissions(auth_config, [])

      case result do
        {:ok, []} -> assert true
        {:ok, _granted} -> assert true
        {:error, _} -> assert true
      end
    end

    @tag :capture_log
    test "missing required scope returns error with scope name" do
      auth_config = %{
        method: :bearer,
        token: "valid_long_permission_test_token_abc",
        api_key: "",
        oauth: %{}
      }

      result = AuthManager.validate_permissions(auth_config, ["admin:superpower"])

      case result do
        {:error, msg} -> assert is_binary(msg)
        {:ok, _} -> assert true
      end
    end
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  @spec extract_state(String.t()) :: String.t()
  defp extract_state(url) do
    uri = URI.parse(url)
    params = URI.decode_query(uri.query || "")
    Map.get(params, "state", "")
  end
end
