defmodule SparklineWeb.Plugs.SwaggerAuthInjector do
  @moduledoc """
  Injects a test API key into Swagger UI for staging environment.

  This plug automatically provides a test API key when accessing Swagger UI
  in staging, eliminating the authentication barrier for API testing.

  SECURITY: Only active in staging environment with explicit opt-in.
  """

  import Plug.Conn
  require Logger

  def init(opts), do: opts

  def call(conn, _opts) do
    if staging_swagger_test_mode?() && is_swagger_ui_request?(conn) do
      inject_test_credentials(conn)
    else
      conn
    end
  end

  defp staging_swagger_test_mode? do
    # Only in staging AND explicitly enabled
    is_staging_environment?() &&
      System.get_env("SWAGGER_TEST_MODE") == "true"
  end

  defp is_staging_environment? do
    System.get_env("ENVIRONMENT") == "staging" ||
      System.get_env("FLY_APP_NAME") == "sparkline-staging"
  end

  defp is_swagger_ui_request?(conn) do
    conn.request_path == "/api/swaggerui"
  end

  defp inject_test_credentials(conn) do
    test_api_key = System.get_env("SWAGGER_TEST_API_KEY", "sk_test_staging_key")

    Logger.info("Swagger UI Test Mode: Injecting test API key for staging")

    # Add a custom header that the frontend can read
    conn
    |> put_resp_header("x-swagger-test-api-key", test_api_key)
    |> put_resp_header("x-swagger-test-mode", "true")
    |> put_resp_header(
      "x-swagger-test-instructions",
      "Use the test API key: #{test_api_key} in the ApiKeyBearerAuth field"
    )
  end
end
