#!/usr/bin/env python3
import http.server
import json

SWAGGER_HTML = """<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Prismatic Perimeter API - Documentation</title>
  <link rel="stylesheet" type="text/css" href="https://cdnjs.cloudflare.com/ajax/libs/swagger-ui/4.18.3/swagger-ui.css" />
  <link rel="icon" type="image/png" href="https://cdnjs.cloudflare.com/ajax/libs/swagger-ui/4.18.3/favicon-32x32.png" sizes="32x32" />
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
  <script src="https://cdnjs.cloudflare.com/ajax/libs/swagger-ui/4.18.3/swagger-ui-bundle.js" crossorigin></script>
  <script src="https://cdnjs.cloudflare.com/ajax/libs/swagger-ui/4.18.3/swagger-ui-standalone-preset.js" crossorigin></script>
  <script>
    window.onload = function() {
      const ui = SwaggerUIBundle({
        url: "/api/perimeter/openapi",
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
      console.log("✅ Swagger UI 4.18.3 loaded successfully!");
    };
  </script>
</body>
</html>"""

# Sample OpenAPI spec
OPENAPI_SPEC = {
    "openapi": "3.1.0",
    "info": {
        "title": "Prismatic Perimeter API",
        "version": "1.0.0",
        "description": "External Attack Surface Management API"
    },
    "paths": {
        "/api/v1/security-ratings": {
            "post": {
                "summary": "Create Security Rating",
                "operationId": "createSecurityRating",
                "responses": {
                    "200": {
                        "description": "Success",
                        "content": {
                            "application/json": {
                                "schema": {
                                    "type": "object"
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

class Handler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/api/perimeter/docs':
            self.send_response(200)
            self.send_header('Content-Type', 'text/html')
            self.end_headers()
            self.wfile.write(SWAGGER_HTML.encode())
        elif self.path == '/api/perimeter/openapi':
            self.send_response(200)
            self.send_header('Content-Type', 'application/json')
            self.end_headers()
            self.wfile.write(json.dumps(OPENAPI_SPEC).encode())
        else:
            self.send_response(404)
            self.end_headers()

if __name__ == '__main__':
    print("🚀 Starting test server on http://localhost:8080")
    print("📖 Swagger UI: http://localhost:8080/api/perimeter/docs")
    print("📄 OpenAPI spec: http://localhost:8080/api/perimeter/openapi")
    server = http.server.HTTPServer(('localhost', 8080), Handler)
    server.serve_forever()