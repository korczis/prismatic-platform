defmodule PrismaticApi.Security.OAuth2ProviderTest do
  @moduledoc """
  Comprehensive tests for OAuth2Provider.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Security.OAuth2Provider
  alias PrismaticApi.Security.JWTManager

  setup do
    case GenServer.whereis(JWTManager) do
      nil -> start_supervised!({JWTManager, secret: "test_jwt_secret"})
      _pid -> :ok
    end

    case GenServer.whereis(OAuth2Provider) do
      nil -> start_supervised!(OAuth2Provider)
      _pid -> :ok
    end

    :ok
  end

  describe "register_client/1" do
    test "registers a new client" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Test App #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"]
        })

      assert client.client_id != nil
      assert client.client_secret != nil
    end

    test "registers a public client" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Public SPA #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"],
          public: true
        })

      assert client.public == true
    end
  end

  describe "get_client/1" do
    test "retrieves an existing client" do
      {:ok, registered} =
        OAuth2Provider.register_client(%{
          client_name: "Lookup Test #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost/cb"]
        })

      {:ok, found} = OAuth2Provider.get_client(registered.client_id)
      assert found.client_id == registered.client_id
    end

    test "returns error for non-existent client" do
      assert {:error, :not_found} = OAuth2Provider.get_client("nonexistent_client_id")
    end
  end

  describe "authorization code flow" do
    test "generates and exchanges authorization code" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Auth Code Client #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"],
          allowed_grant_types: [:authorization_code, :refresh_token],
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

      token_request = %{
        grant_type: "authorization_code",
        code: code,
        redirect_uri: "http://localhost:3000/callback",
        code_verifier: nil
      }

      {:ok, tokens} =
        OAuth2Provider.token(token_request, {client.client_id, client.client_secret})

      assert tokens.access_token != nil
      assert tokens.token_type == "Bearer"
    end

    test "rejects invalid redirect URI" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Invalid Redirect #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"]
        })

      request = %{
        response_type: "code",
        client_id: client.client_id,
        redirect_uri: "http://evil.com/callback",
        scope: "read",
        state: "abc",
        code_challenge: nil,
        code_challenge_method: nil
      }

      assert {:error, {:invalid_request, _}} = OAuth2Provider.authorize(request, "user_123")
    end
  end

  describe "PKCE flow" do
    test "requires PKCE for public clients" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "PKCE Client #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"],
          public: true
        })

      request = %{
        response_type: "code",
        client_id: client.client_id,
        redirect_uri: "http://localhost:3000/callback",
        scope: "read",
        state: "pkce_test",
        code_challenge: nil,
        code_challenge_method: nil
      }

      assert {:error, {:invalid_request, _}} = OAuth2Provider.authorize(request, "user_pkce")
    end

    test "accepts PKCE with S256 challenge" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "PKCE S256 #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost:3000/callback"],
          public: true
        })

      verifier = :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)
      challenge = :crypto.hash(:sha256, verifier) |> Base.url_encode64(padding: false)

      request = %{
        response_type: "code",
        client_id: client.client_id,
        redirect_uri: "http://localhost:3000/callback",
        scope: "read",
        state: "pkce_s256",
        code_challenge: challenge,
        code_challenge_method: "S256"
      }

      {:ok, code} = OAuth2Provider.authorize(request, "user_s256")

      token_request = %{
        grant_type: "authorization_code",
        code: code,
        redirect_uri: "http://localhost:3000/callback",
        code_verifier: verifier
      }

      {:ok, tokens} = OAuth2Provider.token(token_request, nil)
      assert tokens.access_token != nil
    end
  end

  describe "client credentials flow" do
    test "issues tokens for valid credentials" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "M2M Client #{:rand.uniform(10000)}",
          redirect_uris: [],
          allowed_grant_types: [:client_credentials],
          allowed_scopes: ["api:read"]
        })

      token_request = %{
        grant_type: "client_credentials",
        scope: "api:read",
        code: nil,
        redirect_uri: nil,
        code_verifier: nil,
        refresh_token: nil
      }

      {:ok, tokens} =
        OAuth2Provider.token(token_request, {client.client_id, client.client_secret})

      assert tokens.access_token != nil
      refute Map.has_key?(tokens, :refresh_token)
    end
  end

  describe "token introspection" do
    test "introspects valid token" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Introspect #{:rand.uniform(10000)}",
          redirect_uris: [],
          allowed_grant_types: [:client_credentials],
          allowed_scopes: ["read"]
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

      {:ok, introspection} = OAuth2Provider.introspect(tokens.access_token)
      assert introspection.active == true
    end

    test "returns inactive for invalid token" do
      {:ok, introspection} = OAuth2Provider.introspect("invalid_token")
      assert introspection.active == false
    end
  end

  describe "token revocation" do
    test "revokes refresh token" do
      {:ok, client} =
        OAuth2Provider.register_client(%{
          client_name: "Revoke #{:rand.uniform(10000)}",
          redirect_uris: ["http://localhost/cb"],
          allowed_grant_types: [:authorization_code, :refresh_token]
        })

      {:ok, code} =
        OAuth2Provider.authorize(
          %{
            response_type: "code",
            client_id: client.client_id,
            redirect_uri: "http://localhost/cb",
            scope: nil,
            state: "rev",
            code_challenge: nil,
            code_challenge_method: nil
          },
          "revoke_user"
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
    end
  end
end
