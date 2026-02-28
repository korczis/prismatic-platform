defmodule PrismaticWeb.Plugs.CerApiAuthTest do
  @moduledoc """
  Comprehensive tests for CerApiAuth plug.

  Tests authentication methods:
  - X-API-Key header authentication
  - Bearer token (JWT) authentication
  - Basic authentication
  - Anonymous access
  - Scope validation
  - Error handling

  Implementation: PLAT-13007 parallel mission
  Coverage: Full CerApiAuth plug functionality
  """
  use PrismaticWeb.ConnCase, async: true

  alias PrismaticWeb.Plugs.CerApiAuth

  @valid_api_key "test-valid-api-key-abc123"
  @invalid_api_key "***REMOVED***-xyz"

  describe "init/1" do
    test "initializes with default options" do
      opts = CerApiAuth.init([])

      assert opts == %{required_scopes: [], allow_anonymous: false}
    end

    test "initializes with custom scopes" do
      opts = CerApiAuth.init(scopes: [:screen, :vet])

      assert opts.required_scopes == [:screen, :vet]
    end

    test "initializes with anonymous access allowed" do
      opts = CerApiAuth.init(allow_anonymous: true)

      assert opts.allow_anonymous == true
    end

    test "initializes with combined options" do
      opts = CerApiAuth.init(scopes: [:admin], allow_anonymous: true)

      assert opts == %{required_scopes: [:admin], allow_anonymous: true}
    end
  end

  describe "X-API-Key header authentication" do
    setup do
      # Setup test API key in config
      original_keys = Application.get_env(:prismatic_cer, :api_keys, [])
      original_skip = Application.get_env(:prismatic_cer, :skip_api_auth, false)

      Application.put_env(:prismatic_cer, :api_keys, [
        %{
          key: @valid_api_key,
          name: "Test Integration",
          client_id: "test-client",
          scopes: [:screen, :vet, :report],
          rate_limit: 1000
        }
      ])

      Application.put_env(:prismatic_cer, :skip_api_auth, false)

      on_exit(fn ->
        Application.put_env(:prismatic_cer, :api_keys, original_keys)
        Application.put_env(:prismatic_cer, :skip_api_auth, original_skip)
      end)

      :ok
    end

    test "authenticates with valid API key", %{conn: conn} do
      opts = CerApiAuth.init([])

      conn =
        conn
        |> put_req_header("x-api-key", @valid_api_key)
        |> CerApiAuth.call(opts)

      refute conn.halted
      assert conn.assigns[:cer_client_id] == "test-client"
      assert conn.assigns[:cer_client_name] == "Test Integration"
      assert :screen in conn.assigns[:cer_scopes]
      assert conn.assigns[:cer_rate_limit] == 1000
    end

    test "rejects invalid API key", %{conn: conn} do
      opts = CerApiAuth.init([])

      conn =
        conn
        |> put_req_header("x-api-key", @invalid_api_key)
        |> CerApiAuth.call(opts)

      assert conn.halted
      assert conn.status == 401
      assert Jason.decode!(conn.resp_body)["error"] == "Unauthorized"
      assert Jason.decode!(conn.resp_body)["code"] == "CER_AUTH_001"
    end

    test "rejects empty API key", %{conn: conn} do
      opts = CerApiAuth.init([])

      conn =
        conn
        |> put_req_header("x-api-key", "")
        |> CerApiAuth.call(opts)

      assert conn.halted
      assert conn.status == 401
    end

    test "rejects missing API key when anonymous not allowed", %{conn: conn} do
      opts = CerApiAuth.init([])

      conn = CerApiAuth.call(conn, opts)

      assert conn.halted
      assert conn.status == 401
      assert Jason.decode!(conn.resp_body)["message"] =~ "Missing authentication"
    end
  end

  describe "Bearer token authentication" do
    setup do
      original_skip = Application.get_env(:prismatic_cer, :skip_api_auth, false)
      Application.put_env(:prismatic_cer, :skip_api_auth, false)

      on_exit(fn ->
        Application.put_env(:prismatic_cer, :skip_api_auth, original_skip)
      end)

      :ok
    end

    test "rejects invalid bearer token", %{conn: conn} do
      opts = CerApiAuth.init([])

      conn =
        conn
        |> put_req_header("authorization", "Bearer ***REMOVED***")
        |> CerApiAuth.call(opts)

      assert conn.halted
      assert conn.status == 401
      assert Jason.decode!(conn.resp_body)["message"] =~ "Invalid"
    end

    test "rejects malformed bearer token", %{conn: conn} do
      opts = CerApiAuth.init([])

      conn =
        conn
        |> put_req_header("authorization", "Bearer ")
        |> CerApiAuth.call(opts)

      assert conn.halted
      assert conn.status == 401
    end
  end

  describe "Basic authentication" do
    setup do
      original_skip = Application.get_env(:prismatic_cer, :skip_api_auth, false)
      original_basic = Application.get_env(:prismatic_cer, :basic_auth, [])

      Application.put_env(:prismatic_cer, :skip_api_auth, false)

      Application.put_env(:prismatic_cer, :basic_auth, [
        %{
          username: "test_user",
          password: "test_password",
          client_id: "basic-client",
          name: "Basic Auth User",
          scopes: [:read],
          rate_limit: 100
        }
      ])

      on_exit(fn ->
        Application.put_env(:prismatic_cer, :skip_api_auth, original_skip)
        Application.put_env(:prismatic_cer, :basic_auth, original_basic)
      end)

      :ok
    end

    test "authenticates with valid basic auth credentials", %{conn: conn} do
      opts = CerApiAuth.init([])
      encoded = Base.encode64("test_user:test_password")

      conn =
        conn
        |> put_req_header("authorization", "Basic #{encoded}")
        |> CerApiAuth.call(opts)

      refute conn.halted
      assert conn.assigns[:cer_client_id] == "basic-client"
    end

    test "rejects invalid basic auth credentials", %{conn: conn} do
      opts = CerApiAuth.init([])
      encoded = Base.encode64("wrong_user:wrong_password")

      conn =
        conn
        |> put_req_header("authorization", "Basic #{encoded}")
        |> CerApiAuth.call(opts)

      assert conn.halted
      assert conn.status == 401
      assert Jason.decode!(conn.resp_body)["message"] =~ "Invalid credentials"
    end

    test "rejects malformed basic auth header", %{conn: conn} do
      opts = CerApiAuth.init([])

      conn =
        conn
        |> put_req_header("authorization", "Basic not-base64!")
        |> CerApiAuth.call(opts)

      assert conn.halted
      assert conn.status == 401
    end

    test "rejects basic auth without password separator", %{conn: conn} do
      opts = CerApiAuth.init([])
      encoded = Base.encode64("usernameonly")

      conn =
        conn
        |> put_req_header("authorization", "Basic #{encoded}")
        |> CerApiAuth.call(opts)

      assert conn.halted
      assert conn.status == 401
    end
  end

  describe "anonymous access" do
    setup do
      original_skip = Application.get_env(:prismatic_cer, :skip_api_auth, false)
      Application.put_env(:prismatic_cer, :skip_api_auth, false)

      on_exit(fn ->
        Application.put_env(:prismatic_cer, :skip_api_auth, original_skip)
      end)

      :ok
    end

    test "allows anonymous access when configured", %{conn: conn} do
      opts = CerApiAuth.init(allow_anonymous: true)

      conn = CerApiAuth.call(conn, opts)

      refute conn.halted
      assert conn.assigns[:cer_client_id] == "anonymous"
      assert conn.assigns[:cer_client_name] == "Anonymous"
      assert conn.assigns[:cer_scopes] == [:read]
      assert conn.assigns[:cer_rate_limit] == 10
    end

    test "rejects anonymous when not configured", %{conn: conn} do
      opts = CerApiAuth.init(allow_anonymous: false)

      conn = CerApiAuth.call(conn, opts)

      assert conn.halted
      assert conn.status == 401
    end
  end

  describe "scope validation" do
    setup do
      original_keys = Application.get_env(:prismatic_cer, :api_keys, [])
      original_skip = Application.get_env(:prismatic_cer, :skip_api_auth, false)

      Application.put_env(:prismatic_cer, :api_keys, [
        %{
          key: @valid_api_key,
          name: "Limited Scope Key",
          client_id: "limited-client",
          scopes: [:screen, :read],
          rate_limit: 100
        }
      ])

      Application.put_env(:prismatic_cer, :skip_api_auth, false)

      on_exit(fn ->
        Application.put_env(:prismatic_cer, :api_keys, original_keys)
        Application.put_env(:prismatic_cer, :skip_api_auth, original_skip)
      end)

      :ok
    end

    test "allows access when client has required scope", %{conn: conn} do
      opts = CerApiAuth.init(scopes: [:screen])

      conn =
        conn
        |> put_req_header("x-api-key", @valid_api_key)
        |> CerApiAuth.call(opts)

      refute conn.halted
    end

    test "allows access when client has all required scopes", %{conn: conn} do
      opts = CerApiAuth.init(scopes: [:screen, :read])

      conn =
        conn
        |> put_req_header("x-api-key", @valid_api_key)
        |> CerApiAuth.call(opts)

      refute conn.halted
    end

    test "rejects access when client lacks required scope", %{conn: conn} do
      opts = CerApiAuth.init(scopes: [:admin])

      conn =
        conn
        |> put_req_header("x-api-key", @valid_api_key)
        |> CerApiAuth.call(opts)

      assert conn.halted
      assert conn.status == 403
      assert Jason.decode!(conn.resp_body)["error"] == "Forbidden"
      assert Jason.decode!(conn.resp_body)["code"] == "CER_AUTH_002"
      assert Jason.decode!(conn.resp_body)["message"] =~ "Insufficient permissions"
    end

    test "allows access when no scopes required", %{conn: conn} do
      opts = CerApiAuth.init(scopes: [])

      conn =
        conn
        |> put_req_header("x-api-key", @valid_api_key)
        |> CerApiAuth.call(opts)

      refute conn.halted
    end
  end

  describe "API key expiration and disabling" do
    setup do
      original_keys = Application.get_env(:prismatic_cer, :api_keys, [])
      original_skip = Application.get_env(:prismatic_cer, :skip_api_auth, false)
      Application.put_env(:prismatic_cer, :skip_api_auth, false)

      on_exit(fn ->
        Application.put_env(:prismatic_cer, :api_keys, original_keys)
        Application.put_env(:prismatic_cer, :skip_api_auth, original_skip)
      end)

      :ok
    end

    test "rejects disabled API key", %{conn: conn} do
      Application.put_env(:prismatic_cer, :api_keys, [
        %{
          key: "disabled-key",
          name: "Disabled Key",
          client_id: "disabled-client",
          scopes: [:read],
          rate_limit: 100,
          disabled: true
        }
      ])

      opts = CerApiAuth.init([])

      conn =
        conn
        |> put_req_header("x-api-key", "disabled-key")
        |> CerApiAuth.call(opts)

      assert conn.halted
      assert conn.status == 403
      assert Jason.decode!(conn.resp_body)["message"] =~ "disabled"
    end

    test "rejects expired API key", %{conn: conn} do
      past_date = DateTime.add(DateTime.utc_now(), -86_400, :second)

      Application.put_env(:prismatic_cer, :api_keys, [
        %{
          key: "expired-key",
          name: "Expired Key",
          client_id: "expired-client",
          scopes: [:read],
          rate_limit: 100,
          expires_at: past_date
        }
      ])

      opts = CerApiAuth.init([])

      conn =
        conn
        |> put_req_header("x-api-key", "expired-key")
        |> CerApiAuth.call(opts)

      assert conn.halted
      assert conn.status == 401
      assert Jason.decode!(conn.resp_body)["message"] =~ "expired"
    end

    test "allows non-expired API key", %{conn: conn} do
      future_date = DateTime.add(DateTime.utc_now(), 86_400, :second)

      Application.put_env(:prismatic_cer, :api_keys, [
        %{
          key: "valid-key",
          name: "Valid Key",
          client_id: "valid-client",
          scopes: [:read],
          rate_limit: 100,
          expires_at: future_date
        }
      ])

      opts = CerApiAuth.init([])

      conn =
        conn
        |> put_req_header("x-api-key", "valid-key")
        |> CerApiAuth.call(opts)

      refute conn.halted
    end
  end

  describe "environment variable API key" do
    setup do
      original_keys = Application.get_env(:prismatic_cer, :api_keys, [])
      original_skip = Application.get_env(:prismatic_cer, :skip_api_auth, false)
      original_env = System.get_env("CER_API_KEY")

      Application.put_env(:prismatic_cer, :api_keys, [])
      Application.put_env(:prismatic_cer, :skip_api_auth, false)
      System.put_env("CER_API_KEY", "env-api-key-123")

      on_exit(fn ->
        Application.put_env(:prismatic_cer, :api_keys, original_keys)
        Application.put_env(:prismatic_cer, :skip_api_auth, original_skip)

        if original_env do
          System.put_env("CER_API_KEY", original_env)
        else
          System.delete_env("CER_API_KEY")
        end
      end)

      :ok
    end

    test "authenticates with environment variable API key", %{conn: conn} do
      opts = CerApiAuth.init([])

      conn =
        conn
        |> put_req_header("x-api-key", "env-api-key-123")
        |> CerApiAuth.call(opts)

      refute conn.halted
      assert conn.assigns[:cer_client_id] == "env-client"
      assert :screen in conn.assigns[:cer_scopes]
    end
  end

  describe "development mode bypass" do
    setup do
      original_env = Application.get_env(:prismatic_web, :env, :prod)
      original_skip = Application.get_env(:prismatic_cer, :skip_api_auth, false)

      on_exit(fn ->
        Application.put_env(:prismatic_web, :env, original_env)
        Application.put_env(:prismatic_cer, :skip_api_auth, original_skip)
      end)

      :ok
    end

    test "bypasses auth in dev mode when skip_api_auth is true", %{conn: conn} do
      Application.put_env(:prismatic_web, :env, :dev)
      Application.put_env(:prismatic_cer, :skip_api_auth, true)

      opts = CerApiAuth.init([])

      conn = CerApiAuth.call(conn, opts)

      refute conn.halted
      assert conn.assigns[:cer_client_id] == "dev-client"
      assert conn.assigns[:cer_client_name] == "Development"
      assert :admin in conn.assigns[:cer_scopes]
    end

    test "does not bypass in dev mode when skip_api_auth is false", %{conn: conn} do
      Application.put_env(:prismatic_web, :env, :dev)
      Application.put_env(:prismatic_cer, :skip_api_auth, false)

      opts = CerApiAuth.init([])

      conn = CerApiAuth.call(conn, opts)

      assert conn.halted
      assert conn.status == 401
    end

    test "does not bypass in prod mode even if skip_api_auth is true", %{conn: conn} do
      Application.put_env(:prismatic_web, :env, :prod)
      Application.put_env(:prismatic_cer, :skip_api_auth, true)

      opts = CerApiAuth.init([])

      conn = CerApiAuth.call(conn, opts)

      assert conn.halted
      assert conn.status == 401
    end
  end

  describe "authentication priority" do
    setup do
      original_keys = Application.get_env(:prismatic_cer, :api_keys, [])
      original_skip = Application.get_env(:prismatic_cer, :skip_api_auth, false)

      Application.put_env(:prismatic_cer, :api_keys, [
        %{
          key: @valid_api_key,
          name: "API Key Client",
          client_id: "api-key-client",
          scopes: [:screen],
          rate_limit: 100
        }
      ])

      Application.put_env(:prismatic_cer, :skip_api_auth, false)

      on_exit(fn ->
        Application.put_env(:prismatic_cer, :api_keys, original_keys)
        Application.put_env(:prismatic_cer, :skip_api_auth, original_skip)
      end)

      :ok
    end

    test "X-API-Key takes priority over Bearer token", %{conn: conn} do
      opts = CerApiAuth.init([])

      conn =
        conn
        |> put_req_header("x-api-key", @valid_api_key)
        |> put_req_header("authorization", "Bearer some.jwt.token")
        |> CerApiAuth.call(opts)

      refute conn.halted
      assert conn.assigns[:cer_client_id] == "api-key-client"
    end

    test "Bearer token takes priority over Basic auth when no API key", %{conn: conn} do
      original_basic = Application.get_env(:prismatic_cer, :basic_auth, [])

      Application.put_env(:prismatic_cer, :basic_auth, [
        %{
          username: "test_user",
          password: "test_pass",
          client_id: "basic-client",
          scopes: [:read]
        }
      ])

      opts = CerApiAuth.init([])
      _basic_encoded = Base.encode64("test_user:test_pass")

      conn =
        conn
        |> put_req_header("authorization", "Bearer invalid.token.here")
        |> CerApiAuth.call(opts)

      # Bearer token is checked before Basic auth, so invalid Bearer rejects first
      assert conn.halted
      assert conn.status == 401

      Application.put_env(:prismatic_cer, :basic_auth, original_basic)
    end
  end

  describe "error response format" do
    setup do
      original_skip = Application.get_env(:prismatic_cer, :skip_api_auth, false)
      Application.put_env(:prismatic_cer, :skip_api_auth, false)

      on_exit(fn ->
        Application.put_env(:prismatic_cer, :skip_api_auth, original_skip)
      end)

      :ok
    end

    test "returns JSON error response with required fields", %{conn: conn} do
      opts = CerApiAuth.init([])

      conn =
        conn
        |> put_req_header("x-api-key", "invalid")
        |> CerApiAuth.call(opts)

      assert conn.halted
      response = Jason.decode!(conn.resp_body)

      assert Map.has_key?(response, "error")
      assert Map.has_key?(response, "message")
      assert Map.has_key?(response, "code")
    end

    test "sets correct content type header", %{conn: conn} do
      opts = CerApiAuth.init([])

      conn =
        conn
        |> put_req_header("x-api-key", "invalid")
        |> CerApiAuth.call(opts)

      assert get_resp_header(conn, "content-type") == ["application/json; charset=utf-8"]
    end
  end
end
