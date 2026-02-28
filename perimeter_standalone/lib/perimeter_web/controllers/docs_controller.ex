defmodule PrismaticPerimeterWeb.DocsController do
  @moduledoc """
  Swagger UI controller for Prismatic Perimeter API documentation.

  Provides interactive API documentation at /api/perimeter/docs
  """

  use Phoenix.Controller, formats: [:html]

  def init(opts), do: opts

  @doc """
  Renders the Swagger UI for Perimeter API.
  """
  def index(conn, _params) do
    html(conn, """
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>Prismatic Perimeter API - Documentation</title>
      <link rel="stylesheet" type="text/css" href="https://unpkg.com/swagger-ui-dist@5.9.0/swagger-ui.css" />
      <link rel="icon" type="image/png" href="https://unpkg.com/swagger-ui-dist@5.9.0/favicon-32x32.png" sizes="32x32" />
      <style>
        body {
          margin: 0;
          padding: 0;
        }
        .topbar {
          background-color: #1f2937;
        }
        .topbar-wrapper {
          padding: 1rem 2rem;
        }
        .topbar-wrapper img {
          height: 32px;
        }
        .swagger-ui .topbar .download-url-wrapper {
          display: none;
        }
      </style>
    </head>
    <body>
      <div id="swagger-ui"></div>
      <script src="https://unpkg.com/swagger-ui-dist@5.9.0/swagger-ui-bundle.js" crossorigin></script>
      <script src="https://unpkg.com/swagger-ui-dist@5.9.0/swagger-ui-standalone-preset.js" crossorigin></script>
      <script>
        window.onload = function() {
          const ui = SwaggerUIBundle({
            url: "/api/perimeter/openapi.json",
            dom_id: '#swagger-ui',
            deepLinking: true,
            presets: [
              SwaggerUIBundle.presets.apis,
              SwaggerUIStandalonePreset
            ],
            plugins: [
              SwaggerUIBundle.plugins.DownloadUrl
            ],
            layout: "StandaloneLayout",
            defaultModelsExpandDepth: 1,
            defaultModelExpandDepth: 1,
            docExpansion: "list",
            filter: true,
            showExtensions: true,
            showCommonExtensions: true,
            tryItOutEnabled: true,
            persistAuthorization: true,
            validatorUrl: null
          });

          window.ui = ui;
        };
      </script>
    </body>
    </html>
    """)
  end
end
