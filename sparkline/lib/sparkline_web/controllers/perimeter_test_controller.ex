defmodule SparklineWeb.PerimeterTestController do
  @moduledoc """
  Test controller for Risk Scorecard development.
  """
  use SparklineWeb, :controller

  def index(conn, _params) do
    # Render a simple test page with links to test the LiveView
    html = """
    <!DOCTYPE html>
    <html>
    <head>
      <title>Risk Scorecard Test</title>
      <meta name="csrf-token" content="#{get_csrf_token()}" />
      <link href="https://cdn.jsdelivr.net/npm/tailwindcss@2.2.19/dist/tailwind.min.css" rel="stylesheet">
    </head>
    <body class="bg-gray-50">
      <div class="max-w-4xl mx-auto py-12 px-4">
        <h1 class="text-3xl font-bold text-gray-900 mb-8">Risk Scorecard Test Page</h1>

        <div class="space-y-4">
          <div class="bg-white shadow rounded-lg p-6">
            <h2 class="text-xl font-semibold mb-4">Test Domains</h2>
            <ul class="space-y-2">
              <li>
                <a href="/perimeter/risk-scorecard/google.com" class="text-blue-600 hover:text-blue-800 underline">
                  Test with google.com
                </a>
              </li>
              <li>
                <a href="/perimeter/risk-scorecard/example.com" class="text-blue-600 hover:text-blue-800 underline">
                  Test with example.com
                </a>
              </li>
              <li>
                <a href="/perimeter/risk-scorecard/github.com" class="text-blue-600 hover:text-blue-800 underline">
                  Test with github.com
                </a>
              </li>
            </ul>
          </div>

          <div class="bg-white shadow rounded-lg p-6">
            <h2 class="text-xl font-semibold mb-4">Features to Test</h2>
            <ul class="list-disc list-inside space-y-1 text-gray-700">
              <li>Overall risk grade (A-F) display</li>
              <li>7 weighted risk factors breakdown</li>
              <li>Evidence chain with confidence scores</li>
              <li>Trend analysis charts</li>
              <li>Real-time updates via WebSocket</li>
              <li>Export report functionality</li>
            </ul>
          </div>
        </div>
      </div>
    </body>
    </html>
    """

    conn
    |> put_resp_content_type("text/html")
    |> send_resp(200, html)
  end
end