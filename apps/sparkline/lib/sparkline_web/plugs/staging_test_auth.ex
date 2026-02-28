defmodule SparklineWeb.Plugs.StagingTestAuth do
  @moduledoc """
  Provides test authentication capabilities for staging environment.

  This plug allows API testing in staging without requiring full authentication
  flow, while maintaining security through environment-based activation.

  ## Security Features:
  - Only active in staging environment
  - Requires explicit STAGING_TEST_AUTH=true environment variable
  - Logs all test auth usage for audit
  - Auto-disabled in production

  ## Usage:
  Set these environment variables in staging:
  - STAGING_TEST_AUTH=true (enables test mode)
  - STAGING_TEST_API_KEY=sk_test_xxx (the test key to accept)
  """

  import Plug.Conn
  # alias SparklineWeb.JsonUtils # Unused
  require Logger

  def init(opts), do: opts

  def call(conn, _opts) do
    if staging_test_mode_enabled?() do
      check_test_authentication(conn)
    else
      conn
    end
  end

  defp staging_test_mode_enabled? do
    is_staging_environment?() &&
      System.get_env("STAGING_TEST_AUTH") == "true"
  end

  defp is_staging_environment? do
    System.get_env("ENVIRONMENT") == "staging" ||
      System.get_env("FLY_APP_NAME") == "sparkline-staging"
  end

  defp check_test_authentication(conn) do
    test_api_key = System.get_env("STAGING_TEST_API_KEY", "***REMOVED***")

    with {:ok, provided_key} <- extract_api_key(conn),
         true <- provided_key == test_api_key do
      Logger.info("Staging Test Auth: Authenticated with test API key")

      # Assign test workspace and API key data
      conn
      |> assign(:current_api_key, %{
        id: "test-api-key-staging",
        workspace_id: "test-workspace-staging",
        name: "Staging Test Key",
        permissions: ["*"]
      })
      |> assign(:current_workspace_id, "test-workspace-staging")
      |> assign(:current_workspace, %{
        id: "test-workspace-staging",
        name: "Staging Test Workspace",
        credits_balance: 1000
      })
      |> put_resp_header("x-staging-test-auth", "true")
    else
      _ ->
        # Not using test key, continue with normal auth flow
        conn
    end
  end

  defp extract_api_key(conn) do
    case Plug.Conn.get_req_header(conn, "authorization") do
      ["Bearer " <> token] ->
        {:ok, String.trim(token)}

      ["ApiKey " <> api_key] ->
        {:ok, String.trim(api_key)}

      [] ->
        case Plug.Conn.get_req_header(conn, "x-api-key") do
          [api_key] -> {:ok, String.trim(api_key)}
          [] -> {:error, :missing_api_key}
        end

      _ ->
        {:error, :missing_api_key}
    end
  end
end
