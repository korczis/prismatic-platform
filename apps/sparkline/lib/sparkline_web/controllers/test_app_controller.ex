defmodule SparklineWeb.TestAppController do
  @moduledoc """
  Test controller for development - bypasses authentication.

  **SECURITY**: This controller is protected by compile-time guards.
  In production builds, all functions return 404 Not Found.

  THIS SHOULD ONLY BE USED IN DEVELOPMENT MODE.
  """
  use SparklineWeb, :controller

  # SECURITY: Compile-time guard - only compile actual implementations in dev/test environments
  if Application.compile_env(:sparkline, :dev_routes) do
    def index(conn, _params) do
      html_content = """
      <!DOCTYPE html>
      <html>
      <head>
        <title>Test Analysis App</title>
        <meta name="csrf-token" content="#{get_csrf_token()}">
        <style>
          body { font-family: sans-serif; max-width: 800px; margin: 0 auto; padding: 20px; }
          .result { background: #f0f0f0; padding: 20px; margin: 20px 0; border-radius: 5px; }
          .form-group { margin: 15px 0; }
          label { display: block; margin-bottom: 5px; }
          input, textarea, select { width: 100%; padding: 8px; }
          button { background: #007bff; color: white; padding: 10px 20px; border: none; border-radius: 5px; cursor: pointer; }
        </style>
      </head>
      <body>
        <h1>Test Analysis App</h1>
        #{if analysis_result = get_session(conn, :analysis_result) do
        """
        <div class="result">
          <h2>Analysis Result</h2>
          <p><strong>Verdict:</strong> #{Map.get(analysis_result, "verdict", "N/A")}</p>
          <p><strong>Confidence:</strong> #{Float.round(Map.get(analysis_result, "confidence", 0) * 100, 0)}%</p>
          <form action="/test/clear" method="post">
            <input type="hidden" name="_csrf_token" value="#{get_csrf_token()}" />
            <button type="submit">Clear Result</button>
          </form>
        </div>
        """
      else
        ""
      end}
        <form action="/test/analyze" method="post">
          <input type="hidden" name="_csrf_token" value="#{get_csrf_token()}" />
          <div class="form-group">
            <label for="content">Content Text *</label>
            <textarea name="content" id="content" rows="5" required></textarea>
          </div>
          <div class="form-group">
            <label for="platform">Platform</label>
            <select name="platform" id="platform">
              <option value="x">X (Twitter)</option>
              <option value="linkedin">LinkedIn</option>
            </select>
          </div>
          <button type="submit">Analyze Content</button>
        </form>
      </body>
      </html>
      """

      conn
      |> put_resp_content_type("text/html")
      |> send_resp(200, html_content)
    end

    def analyze(conn, params) do
      content = Map.get(params, "content", "")
      platform = Map.get(params, "platform", "x")
      result = SparklineWeb.AppAnalyzeController.process_text_only(content, platform)

      case result do
        {:ok, analysis_result} ->
          conn
          |> put_session(
            :analysis_result,
            SparklineWeb.AppAnalyzeController.format_result(analysis_result)
          )
          |> put_flash(:info, "Analysis completed successfully")
          |> redirect(to: "/test")

        {:error, reason} ->
          conn
          |> delete_session(:analysis_result)
          |> put_flash(:error, SparklineWeb.AppAnalyzeController.format_error(reason))
          |> redirect(to: "/test")
      end
    end

    def clear(conn, _params) do
      conn
      |> delete_session(:analysis_result)
      |> redirect(to: "/test")
    end

    defdelegate process_text_only(content, platform), to: SparklineWeb.AppAnalyzeController
    defdelegate format_result(analysis_result), to: SparklineWeb.AppAnalyzeController
    defdelegate format_error(reason), to: SparklineWeb.AppAnalyzeController
  else
    # Production build - all endpoints return 404
    require Logger

    def index(conn, _params), do: not_available(conn)
    def analyze(conn, _params), do: not_available(conn)
    def clear(conn, _params), do: not_available(conn)

    defp not_available(conn) do
      Logger.warning("[SECURITY] Production access attempt to TestAppController",
        path: conn.request_path,
        remote_ip: to_string(:inet.ntoa(conn.remote_ip))
      )

      conn
      |> put_status(:not_found)
      |> text("Not available")
      |> halt()
    end
  end
end
