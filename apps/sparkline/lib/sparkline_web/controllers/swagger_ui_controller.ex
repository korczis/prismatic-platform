defmodule SparklineWeb.SwaggerUIController do
  @moduledoc """
  Custom Swagger UI controller with environment banner.
  """

  use SparklineWeb, :controller

  def index(conn, _params) do
    environment = detect_environment()
    custom_css = generate_banner_css(environment)

    opts = [
      path: "/api/openapi",
      swagger_ui_opts: %{
        "persistAuthorization" => true,
        "displayOperationId" => true,
        "showExtensions" => true,
        "showCommonExtensions" => true,
        "customCss" => custom_css
      }
    ]

    OpenApiSpex.Plug.SwaggerUI.call(conn, OpenApiSpex.Plug.SwaggerUI.init(opts))
  end

  defp detect_environment do
    case System.get_env("FLY_APP_NAME") do
      "sparkline-staging" ->
        :staging

      "sparkline" ->
        :production

      _ ->
        # Fallback: check if STAGING_ENV is set
        if System.get_env("STAGING_ENV") == "true", do: :staging, else: :production
    end
  end

  defp generate_banner_css(:production) do
    """
    body::before {
      content: '🔴 PRODUCTION ENVIRONMENT';
      display: block;
      background: #dc2626;
      color: white;
      text-align: center;
      font-weight: bold;
      font-size: 18px;
      padding: 12px;
      position: sticky;
      top: 0;
      z-index: 9999;
      box-shadow: 0 2px 8px rgba(0,0,0,0.2);
      font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
      letter-spacing: 1px;
    }
    """
  end

  defp generate_banner_css(:staging) do
    """
    body::before {
      content: '🔵 STAGING ENVIRONMENT';
      display: block;
      background: #2563eb;
      color: white;
      text-align: center;
      font-weight: bold;
      font-size: 18px;
      padding: 12px;
      position: sticky;
      top: 0;
      z-index: 9999;
      box-shadow: 0 2px 8px rgba(0,0,0,0.2);
      font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
      letter-spacing: 1px;
    }
    """
  end
end
