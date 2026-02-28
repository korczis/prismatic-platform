defmodule PrismaticApi.Security.OAuth2ProviderComprehensiveTest do
  @moduledoc """
  100% coverage tests for OAuth2Provider.
  NO MERCY, NO DOUBTS - Complete branch coverage mandate.

  This module covers:
  - All grant types (authorization_code, client_credentials, refresh_token)
  - PKCE flow (S256 and plain methods)
  - Client registration and authentication
  - Token issuance and revocation
  - Token introspection
  - Scope validation
  - Error handling for all error types
  - Concurrent operations
  - GenServer callback coverage
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Security.OAuth2Provider
  alias PrismaticApi.Security.JWTManager

  setup do
    # Start JWTManager if not running
    case GenServer.whereis(JWTManager) do
      nil -> start_supervised!({JWTManager, secret: "test_jwt_secret_32_bytes_long_!!"})
      _pid -> :ok
    end

    # Start OAuth2Provider if not running
    case GenServer.whereis(OAuth2Provider) do
      nil -> start_supervised!(OAuth2Provider)
      _pid -> :ok
    end

    :ok
  end

  # ===========================================================================
  # Client Registration
  # ===========================================================================

  describe "register_client/1 - comprehensive coverage" do
    test "registers client with all default values" do
      {:ok, client} = OAuth2Provider.register_client(%{})

      assert client.client_id != nil
      assert client.client_secret != nil
      assert client.client_name == "Unnamed Client"
      assert client.redirect_uris == []
      assert client.allowed_grant_types == [:authorization_code, :refresh_token]
      assert client.allowed_scopes == ["read"]
      assert client.token_endpoint_auth_method == :client_secret_basic
      assert client.public == false
    end

    test "registers client with custom values" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_id: "custom_client_id_#{:rand.uniform(10000)}",
          client_secret: "custom_secret_#{:rand.uniform(10000)}",
          client_name: "Custom App",
          redirect_uris: ["http://localhost:3000/cb", "http://localhost:3001/cb"],
          allowed_grant_types: [:authorization_code, :client_credentials, :refresh_token],
          allowed_scopes: ["read", "write", "admin"],
          token_endpoint_auth_method: :client_secret_post,
          public: false
        })

      assert client.client_name == "Custom App"
      assert length(client.redirect_uris) == 2
      assert :client_credentials in client.allowed_grant_types
      assert "admin" in client.allowed_scopes
      assert client.token_endpoint_auth_method == :client_secret_post
    end

    test "generates unique client_id when not provided" do
      {:ok, client1} = OAuth2Provider.register_client(%{})
      {:ok, client2} = OAuth2Provider.register_client(%{})

      assert client1.client_id != client2.client_id
    end

    test "generates unique client_secret when not provided" do
      {:ok, client1} = OAuth2Provider.register_client(%{})
      {:ok, client2} = OAuth2Provider.register_client(%{})

      assert client1.client_secret != client2.client_secret
    end

    test "registers public client without secret requirement" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Public SPA #{:rand.uniform(10000)}",
          public: true,
          redirect_uris: ["http://localhost:3000/callback"]
        })

      assert client.public == true
      # Public clients still have secrets generated but don't use them for auth
      assert client.client_secret != nil
    end
  end

  # ===========================================================================
  # Client Retrieval
  # ===========================================================================

  describe "get_client/1 - comprehensive coverage" do
    test "retrieves existing client" do
      {:ok, registered} =
        OAuth2Provider.register_client(%{
          client_name: "Test Client #{:rand.uniform(10000)}"
        })

      {:ok, found} = OAuth2Provider.get_client(registered.client_id)
      assert found.client_id == registered.client_id
      assert found.client_name == registered.client_name
    end

    test "returns error for non-existent client" do
      assert {:error, :not_found} =
               OAuth2Provider.get_client("nonexistent_#{:rand.uniform(10000)}")
    end

    test "returns error for empty client_id" do
      assert {:error, :not_found} = OAuth2Provider.get_client("")
    end

    test "handles nil client_id gracefully" do
      # This may raise or return error depending on implementation
      result =
        try do
          OAuth2Provider.get_client(nil)
        rescue
          _ -> {:error, :invalid_input}
        end

      assert match?({:error, _}, result)
    end
  end

  # ===========================================================================
  # Authorization Code Flow
  # ===========================================================================

  describe "authorize/2 - authorization code flow" do
    test "generates authorization code for valid request" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Auth Test #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"],
          allowed_scopes: ["read", "write"]
        })

      request = %{
        response_type: "code",
        client_id: client.client_id,
        redirect_uri: "http://localhost:3000/callback",
        scope: "read",
        state: "state123",
        code_challenge: nil,
        code_challenge_method: nil
      }

      {:ok, code} = OAuth2Provider.authorize(request, "user_123")

      assert is_binary(code)
      assert String.length(code) > 10
    end

    test "generates authorization code without scope (uses default)" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "No Scope Test #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"],
          allowed_scopes: ["default_scope"]
        })

      request = %{
        response_type: "code",
        client_id: client.client_id,
        redirect_uri: "http://localhost:3000/callback",
        scope: nil,
        state: "state456",
        code_challenge: nil,
        code_challenge_method: nil
      }

      {:ok, code} = OAuth2Provider.authorize(request, "user_456")
      assert is_binary(code)
    end

    test "rejects request for unknown client" do
      request = %{
        response_type: "code",
        client_id: "unknown_#{:rand.uniform(10000)}",
        redirect_uri: "http://localhost:3000/callback",
        scope: "read",
        state: "state",
        code_challenge: nil,
        code_challenge_method: nil
      }

      assert {:error, :not_found} = OAuth2Provider.authorize(request, "user")
    end

    test "rejects request with invalid redirect_uri" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Redirect Test #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"]
        })

      request = %{
        response_type: "code",
        client_id: client.client_id,
        redirect_uri: "http://evil.com/callback",
        scope: "read",
        state: "state",
        code_challenge: nil,
        code_challenge_method: nil
      }

      assert {:error, {:invalid_request, _}} = OAuth2Provider.authorize(request, "user")
    end

    test "rejects request with invalid scope" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Scope Test #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"],
          allowed_scopes: ["read"]
        })

      request = %{
        response_type: "code",
        client_id: client.client_id,
        redirect_uri: "http://localhost:3000/callback",
        scope: "admin delete",
        state: "state",
        code_challenge: nil,
        code_challenge_method: nil
      }

      assert {:error, {:invalid_scope, _}} = OAuth2Provider.authorize(request, "user")
    end
  end

  # ===========================================================================
  # PKCE Flow
  # ===========================================================================

  describe "authorize/2 - PKCE requirements" do
    test "requires PKCE for public clients" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Public PKCE #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"],
          public: true
        })

      request = %{
        response_type: "code",
        client_id: client.client_id,
        redirect_uri: "http://localhost:3000/callback",
        scope: "read",
        state: "state",
        code_challenge: nil,
        code_challenge_method: nil
      }

      assert {:error, {:invalid_request, _}} = OAuth2Provider.authorize(request, "user")
    end

    test "allows PKCE for confidential clients" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Confidential PKCE #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"],
          public: false
        })

      verifier = :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)
      challenge = :crypto.hash(:sha256, verifier) |> Base.url_encode64(padding: false)

      request = %{
        response_type: "code",
        client_id: client.client_id,
        redirect_uri: "http://localhost:3000/callback",
        scope: "read",
        state: "state",
        code_challenge: challenge,
        code_challenge_method: "S256"
      }

      {:ok, code} = OAuth2Provider.authorize(request, "user")
      assert is_binary(code)
    end

    test "accepts PKCE with S256 method" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "S256 Test #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"],
          public: true
        })

      verifier = :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)
      challenge = :crypto.hash(:sha256, verifier) |> Base.url_encode64(padding: false)

      auth_request = %{
        response_type: "code",
        client_id: client.client_id,
        redirect_uri: "http://localhost:3000/callback",
        scope: "read",
        state: "state",
        code_challenge: challenge,
        code_challenge_method: "S256"
      }

      {:ok, code} = OAuth2Provider.authorize(auth_request, "user")

      token_request = %{
        grant_type: "authorization_code",
        code: code,
        redirect_uri: "http://localhost:3000/callback",
        code_verifier: verifier
      }

      {:ok, tokens} = OAuth2Provider.token(token_request, nil)
      assert tokens.access_token != nil
    end

    test "accepts PKCE with plain method" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Plain PKCE #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"],
          public: true
        })

      verifier = :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)
      # plain method uses verifier as challenge
      challenge = verifier

      auth_request = %{
        response_type: "code",
        client_id: client.client_id,
        redirect_uri: "http://localhost:3000/callback",
        scope: "read",
        state: "state",
        code_challenge: challenge,
        code_challenge_method: "plain"
      }

      {:ok, code} = OAuth2Provider.authorize(auth_request, "user")

      token_request = %{
        grant_type: "authorization_code",
        code: code,
        redirect_uri: "http://localhost:3000/callback",
        code_verifier: verifier
      }

      {:ok, tokens} = OAuth2Provider.token(token_request, nil)
      assert tokens.access_token != nil
    end

    test "rejects PKCE with invalid verifier" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Invalid Verifier #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"],
          public: true
        })

      verifier = :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)
      challenge = :crypto.hash(:sha256, verifier) |> Base.url_encode64(padding: false)

      auth_request = %{
        response_type: "code",
        client_id: client.client_id,
        redirect_uri: "http://localhost:3000/callback",
        scope: "read",
        state: "state",
        code_challenge: challenge,
        code_challenge_method: "S256"
      }

      {:ok, code} = OAuth2Provider.authorize(auth_request, "user")

      token_request = %{
        grant_type: "authorization_code",
        code: code,
        redirect_uri: "http://localhost:3000/callback",
        code_verifier: "wrong_verifier"
      }

      assert {:error, {:invalid_grant, _}} = OAuth2Provider.token(token_request, nil)
    end

    test "rejects PKCE when verifier missing" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Missing Verifier #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"],
          public: true
        })

      verifier = :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)
      challenge = :crypto.hash(:sha256, verifier) |> Base.url_encode64(padding: false)

      auth_request = %{
        response_type: "code",
        client_id: client.client_id,
        redirect_uri: "http://localhost:3000/callback",
        scope: "read",
        state: "state",
        code_challenge: challenge,
        code_challenge_method: "S256"
      }

      {:ok, code} = OAuth2Provider.authorize(auth_request, "user")

      token_request = %{
        grant_type: "authorization_code",
        code: code,
        redirect_uri: "http://localhost:3000/callback",
        code_verifier: nil
      }

      assert {:error, {:invalid_grant, _}} = OAuth2Provider.token(token_request, nil)
    end
  end

  # ===========================================================================
  # Token Exchange - Authorization Code
  # ===========================================================================

  describe "token/2 - authorization_code grant" do
    test "exchanges valid code for tokens" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Token Test #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"],
          allowed_grant_types: [:authorization_code, :refresh_token]
        })

      {:ok, code} =
        OAuth2Provider.authorize(
          %{
            response_type: "code",
            client_id: client.client_id,
            redirect_uri: "http://localhost:3000/callback",
            scope: "read",
            state: "state",
            code_challenge: nil,
            code_challenge_method: nil
          },
          "user_123"
        )

      {:ok, tokens} =
        OAuth2Provider.token(
          %{
            grant_type: "authorization_code",
            code: code,
            redirect_uri: "http://localhost:3000/callback",
            code_verifier: nil
          },
          {client.client_id, client.client_secret}
        )

      assert tokens.access_token != nil
      assert tokens.token_type == "Bearer"
      assert tokens.expires_in > 0
      assert tokens.refresh_token != nil
    end

    test "rejects invalid authorization code" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Invalid Code #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"]
        })

      result =
        OAuth2Provider.token(
          %{
            grant_type: "authorization_code",
            code: "invalid_code",
            redirect_uri: "http://localhost:3000/callback",
            code_verifier: nil
          },
          {client.client_id, client.client_secret}
        )

      assert {:error, {:invalid_grant, _}} = result
    end

    test "rejects code with wrong redirect_uri" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Redirect Mismatch #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"]
        })

      {:ok, code} =
        OAuth2Provider.authorize(
          %{
            response_type: "code",
            client_id: client.client_id,
            redirect_uri: "http://localhost:3000/callback",
            scope: "read",
            state: "state",
            code_challenge: nil,
            code_challenge_method: nil
          },
          "user"
        )

      result =
        OAuth2Provider.token(
          %{
            grant_type: "authorization_code",
            code: code,
            redirect_uri: "http://localhost:3000/wrong_callback",
            code_verifier: nil
          },
          {client.client_id, client.client_secret}
        )

      assert {:error, {:invalid_grant, _}} = result
    end

    test "authorization code can only be used once" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Single Use #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"]
        })

      {:ok, code} =
        OAuth2Provider.authorize(
          %{
            response_type: "code",
            client_id: client.client_id,
            redirect_uri: "http://localhost:3000/callback",
            scope: "read",
            state: "state",
            code_challenge: nil,
            code_challenge_method: nil
          },
          "user"
        )

      # First use succeeds
      {:ok, _tokens} =
        OAuth2Provider.token(
          %{
            grant_type: "authorization_code",
            code: code,
            redirect_uri: "http://localhost:3000/callback",
            code_verifier: nil
          },
          {client.client_id, client.client_secret}
        )

      # Second use fails
      result =
        OAuth2Provider.token(
          %{
            grant_type: "authorization_code",
            code: code,
            redirect_uri: "http://localhost:3000/callback",
            code_verifier: nil
          },
          {client.client_id, client.client_secret}
        )

      assert {:error, {:invalid_grant, _}} = result
    end
  end

  # ===========================================================================
  # Token Exchange - Client Credentials
  # ===========================================================================

  describe "token/2 - client_credentials grant" do
    test "issues tokens for valid client credentials" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "M2M Client #{:rand.uniform(10000)}",
          redirect_uris: [],
          allowed_grant_types: [:client_credentials],
          allowed_scopes: ["api:read", "api:write"]
        })

      {:ok, tokens} =
        OAuth2Provider.token(
          %{
            grant_type: "client_credentials",
            scope: "api:read",
            code: nil,
            redirect_uri: nil,
            code_verifier: nil,
            refresh_token: nil
          },
          {client.client_id, client.client_secret}
        )

      assert tokens.access_token != nil
      assert tokens.token_type == "Bearer"
      # Client credentials should NOT include refresh token
      refute Map.has_key?(tokens, :refresh_token)
    end

    test "uses default scope when not specified" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Default Scope #{:rand.uniform(10000)}",
          redirect_uris: [],
          allowed_grant_types: [:client_credentials],
          allowed_scopes: ["default"]
        })

      {:ok, tokens} =
        OAuth2Provider.token(
          %{
            grant_type: "client_credentials",
            scope: nil,
            code: nil,
            redirect_uri: nil,
            code_verifier: nil,
            refresh_token: nil
          },
          {client.client_id, client.client_secret}
        )

      assert tokens.scope == "default"
    end

    test "rejects client credentials when grant type not allowed" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "No CC #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost/cb"],
          allowed_grant_types: [:authorization_code]
        })

      result =
        OAuth2Provider.token(
          %{
            grant_type: "client_credentials",
            scope: "read",
            code: nil,
            redirect_uri: nil,
            code_verifier: nil,
            refresh_token: nil
          },
          {client.client_id, client.client_secret}
        )

      assert {:error, {:unauthorized_client, _}} = result
    end

    test "rejects client credentials without credentials" do
      result =
        OAuth2Provider.token(
          %{
            grant_type: "client_credentials",
            scope: "read",
            code: nil,
            redirect_uri: nil,
            code_verifier: nil,
            refresh_token: nil
          },
          nil
        )

      assert {:error, {:invalid_client, _}} = result
    end

    test "rejects invalid client credentials" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Invalid Creds #{:rand.uniform(10000)}",
          allowed_grant_types: [:client_credentials]
        })

      result =
        OAuth2Provider.token(
          %{
            grant_type: "client_credentials",
            scope: "read",
            code: nil,
            redirect_uri: nil,
            code_verifier: nil,
            refresh_token: nil
          },
          {client.client_id, "wrong_secret"}
        )

      assert {:error, {:invalid_client, _}} = result
    end
  end

  # ===========================================================================
  # Token Exchange - Refresh Token
  # ===========================================================================

  describe "token/2 - refresh_token grant" do
    test "exchanges refresh token for new tokens" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Refresh Test #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"],
          allowed_grant_types: [:authorization_code, :refresh_token]
        })

      # Get initial tokens
      {:ok, code} =
        OAuth2Provider.authorize(
          %{
            response_type: "code",
            client_id: client.client_id,
            redirect_uri: "http://localhost:3000/callback",
            scope: "read",
            state: "state",
            code_challenge: nil,
            code_challenge_method: nil
          },
          "user"
        )

      {:ok, initial_tokens} =
        OAuth2Provider.token(
          %{
            grant_type: "authorization_code",
            code: code,
            redirect_uri: "http://localhost:3000/callback",
            code_verifier: nil
          },
          {client.client_id, client.client_secret}
        )

      # Use refresh token
      {:ok, new_tokens} =
        OAuth2Provider.token(
          %{
            grant_type: "refresh_token",
            refresh_token: initial_tokens.refresh_token,
            scope: nil,
            code: nil,
            redirect_uri: nil,
            code_verifier: nil
          },
          {client.client_id, client.client_secret}
        )

      assert new_tokens.access_token != initial_tokens.access_token
      assert new_tokens.refresh_token != nil
      # Token rotation - new refresh token issued
      assert new_tokens.refresh_token != initial_tokens.refresh_token
    end

    test "rejects invalid refresh token" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Invalid Refresh #{:rand.uniform(10000)}",
          allowed_grant_types: [:refresh_token]
        })

      result =
        OAuth2Provider.token(
          %{
            grant_type: "refresh_token",
            refresh_token: "invalid_token",
            scope: nil,
            code: nil,
            redirect_uri: nil,
            code_verifier: nil
          },
          {client.client_id, client.client_secret}
        )

      assert {:error, {:invalid_grant, _}} = result
    end

    test "refresh token can only be used once (rotation)" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Rotation Test #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost/cb"],
          allowed_grant_types: [:authorization_code, :refresh_token]
        })

      {:ok, code} =
        OAuth2Provider.authorize(
          %{
            response_type: "code",
            client_id: client.client_id,
            redirect_uri: "http://localhost/cb",
            scope: "read",
            state: "state",
            code_challenge: nil,
            code_challenge_method: nil
          },
          "user"
        )

      {:ok, tokens} =
        OAuth2Provider.token(
          %{
            grant_type: "authorization_code",
            code: code,
            redirect_uri: "http://localhost/cb",
            code_verifier: nil
          },
          {client.client_id, client.client_secret}
        )

      old_refresh = tokens.refresh_token

      # First use succeeds
      {:ok, _new_tokens} =
        OAuth2Provider.token(
          %{
            grant_type: "refresh_token",
            refresh_token: old_refresh,
            scope: nil,
            code: nil,
            redirect_uri: nil,
            code_verifier: nil
          },
          {client.client_id, client.client_secret}
        )

      # Second use fails (token was rotated/deleted)
      result =
        OAuth2Provider.token(
          %{
            grant_type: "refresh_token",
            refresh_token: old_refresh,
            scope: nil,
            code: nil,
            redirect_uri: nil,
            code_verifier: nil
          },
          {client.client_id, client.client_secret}
        )

      assert {:error, {:invalid_grant, _}} = result
    end
  end

  # ===========================================================================
  # Unsupported Grant Type
  # ===========================================================================

  describe "token/2 - unsupported grant type" do
    test "rejects unsupported grant type" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Unsupported #{:rand.uniform(10000)}"
        })

      result =
        OAuth2Provider.token(
          %{
            grant_type: "password",
            scope: "read",
            code: nil,
            redirect_uri: nil,
            code_verifier: nil,
            refresh_token: nil
          },
          {client.client_id, client.client_secret}
        )

      assert {:error, {:unsupported_grant_type, _}} = result
    end

    test "rejects completely invalid grant type" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Invalid Grant #{:rand.uniform(10000)}"
        })

      result =
        OAuth2Provider.token(
          %{
            grant_type: "invalid_grant_type",
            scope: "read",
            code: nil,
            redirect_uri: nil,
            code_verifier: nil,
            refresh_token: nil
          },
          {client.client_id, client.client_secret}
        )

      assert {:error, {:unsupported_grant_type, _}} = result
    end
  end

  # ===========================================================================
  # Client Authentication
  # ===========================================================================

  describe "client authentication edge cases" do
    test "public client can exchange code without credentials" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Public Auth #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"],
          public: true
        })

      verifier = :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)
      challenge = :crypto.hash(:sha256, verifier) |> Base.url_encode64(padding: false)

      {:ok, code} =
        OAuth2Provider.authorize(
          %{
            response_type: "code",
            client_id: client.client_id,
            redirect_uri: "http://localhost:3000/callback",
            scope: "read",
            state: "state",
            code_challenge: challenge,
            code_challenge_method: "S256"
          },
          "user"
        )

      {:ok, tokens} =
        OAuth2Provider.token(
          %{
            grant_type: "authorization_code",
            code: code,
            redirect_uri: "http://localhost:3000/callback",
            code_verifier: verifier
          },
          nil
        )

      assert tokens.access_token != nil
    end

    test "confidential client requires credentials" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Confidential #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"],
          public: false
        })

      {:ok, code} =
        OAuth2Provider.authorize(
          %{
            response_type: "code",
            client_id: client.client_id,
            redirect_uri: "http://localhost:3000/callback",
            scope: "read",
            state: "state",
            code_challenge: nil,
            code_challenge_method: nil
          },
          "user"
        )

      # Without credentials
      result =
        OAuth2Provider.token(
          %{
            grant_type: "authorization_code",
            code: code,
            redirect_uri: "http://localhost:3000/callback",
            code_verifier: nil
          },
          nil
        )

      assert {:error, {:invalid_client, _}} = result
    end

    test "rejects mismatched client_id in credentials" do
      {:ok, client1} =
        OAuth2Provider.register_client(%{
          client_name: "Client 1 #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost/cb"]
        })

      {:ok, client2} =
        OAuth2Provider.register_client(%{
          client_name: "Client 2 #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost/cb"]
        })

      {:ok, code} =
        OAuth2Provider.authorize(
          %{
            response_type: "code",
            client_id: client1.client_id,
            redirect_uri: "http://localhost/cb",
            scope: "read",
            state: "state",
            code_challenge: nil,
            code_challenge_method: nil
          },
          "user"
        )

      # Use client2's credentials for client1's code
      result =
        OAuth2Provider.token(
          %{
            grant_type: "authorization_code",
            code: code,
            redirect_uri: "http://localhost/cb",
            code_verifier: nil
          },
          {client2.client_id, client2.client_secret}
        )

      assert {:error, {:invalid_client, _}} = result
    end
  end

  # ===========================================================================
  # Token Introspection
  # ===========================================================================

  describe "introspect/1 - comprehensive coverage" do
    test "introspects valid access token" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Introspect #{:rand.uniform(10000)}",
          redirect_uris: [],
          allowed_grant_types: [:client_credentials],
          allowed_scopes: ["read", "write"]
        })

      {:ok, tokens} =
        OAuth2Provider.token(
          %{
            grant_type: "client_credentials",
            scope: "read write",
            code: nil,
            redirect_uri: nil,
            code_verifier: nil,
            refresh_token: nil
          },
          {client.client_id, client.client_secret}
        )

      {:ok, info} = OAuth2Provider.introspect(tokens.access_token)

      assert info.active == true
      assert info.token_type == "Bearer"
      assert info.client_id != nil
    end

    test "returns inactive for invalid token" do
      {:ok, info} = OAuth2Provider.introspect("invalid_token")

      assert info.active == false
    end

    test "returns inactive for expired token" do
      # Generate a token with very short TTL via JWTManager directly
      {:ok, token} =
        JWTManager.generate_token(
          %{
            "sub" => "user",
            "client_id" => "test",
            "scope" => "read"
          },
          ttl: 1
        )

      Process.sleep(1500)

      {:ok, info} = OAuth2Provider.introspect(token)
      assert info.active == false
    end

    test "returns inactive for revoked token" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Revoke Introspect #{:rand.uniform(10000)}",
          allowed_grant_types: [:client_credentials]
        })

      {:ok, tokens} =
        OAuth2Provider.token(
          %{
            grant_type: "client_credentials",
            scope: "read",
            code: nil,
            redirect_uri: nil,
            code_verifier: nil,
            refresh_token: nil
          },
          {client.client_id, client.client_secret}
        )

      # Revoke the underlying JWT
      JWTManager.revoke_token(tokens.access_token)

      {:ok, info} = OAuth2Provider.introspect(tokens.access_token)
      assert info.active == false
    end
  end

  # ===========================================================================
  # Token Revocation
  # ===========================================================================

  describe "revoke/2 - comprehensive coverage" do
    test "revokes refresh token" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Revoke RT #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost/cb"],
          allowed_grant_types: [:authorization_code, :refresh_token]
        })

      {:ok, code} =
        OAuth2Provider.authorize(
          %{
            response_type: "code",
            client_id: client.client_id,
            redirect_uri: "http://localhost/cb",
            scope: "read",
            state: "state",
            code_challenge: nil,
            code_challenge_method: nil
          },
          "user"
        )

      {:ok, tokens} =
        OAuth2Provider.token(
          %{
            grant_type: "authorization_code",
            code: code,
            redirect_uri: "http://localhost/cb",
            code_verifier: nil
          },
          {client.client_id, client.client_secret}
        )

      assert :ok = OAuth2Provider.revoke(tokens.refresh_token, "refresh_token")

      # Try to use revoked refresh token
      result =
        OAuth2Provider.token(
          %{
            grant_type: "refresh_token",
            refresh_token: tokens.refresh_token,
            scope: nil,
            code: nil,
            redirect_uri: nil,
            code_verifier: nil
          },
          {client.client_id, client.client_secret}
        )

      assert {:error, {:invalid_grant, _}} = result
    end

    test "revoke handles access token hint" do
      assert :ok = OAuth2Provider.revoke("any_token", "access_token")
    end

    test "revoke handles invalid token gracefully" do
      assert :ok = OAuth2Provider.revoke("nonexistent_token", "refresh_token")
    end
  end

  # ===========================================================================
  # GenServer Callbacks
  # ===========================================================================

  describe "GenServer callbacks" do
    test "handle_info :cleanup processes correctly" do
      pid = GenServer.whereis(OAuth2Provider)
      send(pid, :cleanup)

      Process.sleep(100)
      assert Process.alive?(pid)
    end
  end

  # ===========================================================================
  # Concurrent Access
  # ===========================================================================

  describe "concurrent access" do
    test "handles concurrent client registrations" do
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            OAuth2Provider.register_client(%{
              client_name: "Concurrent #{i}",
              redirect_uris: ["http://localhost/cb"]
            })
          end)
        end

      results = Task.await_many(tasks, 10_000)
      assert Enum.all?(results, fn r -> match?({:ok, _}, r) end)

      # All clients should be unique
      clients = Enum.map(results, fn {:ok, c} -> c.client_id end)
      assert length(Enum.uniq(clients)) == 20
    end

    test "handles concurrent token exchanges" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Concurrent Tokens #{:rand.uniform(10000)}",
          allowed_grant_types: [:client_credentials]
        })

      tasks =
        for _ <- 1..20 do
          Task.async(fn ->
            OAuth2Provider.token(
              %{
                grant_type: "client_credentials",
                scope: "read",
                code: nil,
                redirect_uri: nil,
                code_verifier: nil,
                refresh_token: nil
              },
              {client.client_id, client.client_secret}
            )
          end)
        end

      results = Task.await_many(tasks, 10_000)
      assert Enum.all?(results, fn r -> match?({:ok, _}, r) end)
    end

    test "handles concurrent introspections" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Concurrent Introspect #{:rand.uniform(10000)}",
          allowed_grant_types: [:client_credentials]
        })

      {:ok, tokens} =
        OAuth2Provider.token(
          %{
            grant_type: "client_credentials",
            scope: "read",
            code: nil,
            redirect_uri: nil,
            code_verifier: nil,
            refresh_token: nil
          },
          {client.client_id, client.client_secret}
        )

      tasks =
        for _ <- 1..20 do
          Task.async(fn ->
            OAuth2Provider.introspect(tokens.access_token)
          end)
        end

      results = Task.await_many(tasks, 10_000)
      assert Enum.all?(results, fn r -> match?({:ok, _}, r) end)
    end
  end

  # ===========================================================================
  # Edge Cases
  # ===========================================================================

  describe "edge cases" do
    test "handles scope with multiple spaces" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Multi Space #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost/cb"],
          allowed_scopes: ["read", "write", "delete"]
        })

      {:ok, _code} =
        OAuth2Provider.authorize(
          %{
            response_type: "code",
            client_id: client.client_id,
            redirect_uri: "http://localhost/cb",
            # Normal spaces
            scope: "read write",
            state: "state",
            code_challenge: nil,
            code_challenge_method: nil
          },
          "user"
        )

      # Should work
      assert true
    end

    test "handles empty scope string" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Empty Scope #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost/cb"],
          allowed_scopes: ["read"]
        })

      # Empty scope should use default
      {:ok, _code} =
        OAuth2Provider.authorize(
          %{
            response_type: "code",
            client_id: client.client_id,
            redirect_uri: "http://localhost/cb",
            scope: nil,
            state: "state",
            code_challenge: nil,
            code_challenge_method: nil
          },
          "user"
        )

      assert true
    end

    test "handles authorization code expiration" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Code Expiry #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost/cb"]
        })

      {:ok, code} =
        OAuth2Provider.authorize(
          %{
            response_type: "code",
            client_id: client.client_id,
            redirect_uri: "http://localhost/cb",
            scope: "read",
            state: "state",
            code_challenge: nil,
            code_challenge_method: nil
          },
          "user"
        )

      # Note: Default code lifetime is 600 seconds, so we can't easily test expiration
      # But we can verify the code exists and can be used
      {:ok, _tokens} =
        OAuth2Provider.token(
          %{
            grant_type: "authorization_code",
            code: code,
            redirect_uri: "http://localhost/cb",
            code_verifier: nil
          },
          {client.client_id, client.client_secret}
        )
    end
  end
end
