# TACH:EXEMPT - Plug module, thin static file server wrapper
# DOCS:EXEMPT - Infrastructure plug, no public API
# KNOW:INTERNAL - Infrastructure plug, no domain concept
defmodule PrismaticWeb.Plugs.ExDocStatic do
  @moduledoc """
  Serves ExDoc-generated documentation from /docs path.

  Serves pre-built HTML from the project's `doc/` directory,
  making API documentation available in the web UI at `/docs`.

  Falls back to a "docs not generated" message if `doc/` doesn't exist.
  """

  @behaviour Plug

  @impl true
  def init(opts), do: opts

  @impl true
  def call(%{path_info: ["docs" | rest]} = conn, _opts) do
    # Check multiple possible doc locations:
    # 1. Release: /app/doc (Docker/Fly.io)
    # 2. Dev: project_root/doc (local development)
    candidates = [
      "/app/doc",
      Path.join(File.cwd!(), "doc")
    ]

    root = Enum.find(candidates, &File.dir?/1)

    if root do
      file_path =
        case rest do
          [] -> "index.html"
          path -> Enum.join(path, "/")
        end

      full_path = Path.join(root, file_path)

      # Try with .html extension for ExDoc module pages (e.g., /docs/Prismatic -> Prismatic.html)
      full_path =
        if File.exists?(full_path) do
          full_path
        else
          html_path = full_path <> ".html"
          if File.exists?(html_path), do: html_path, else: full_path
        end

      if File.exists?(full_path) do
        content_type = MIME.type(Path.extname(full_path))

        conn
        |> Plug.Conn.put_resp_content_type(content_type)
        |> Plug.Conn.send_file(200, full_path)
        |> Plug.Conn.halt()
      else
        # Docs not generated - redirect to API docs
        conn
        |> Plug.Conn.put_resp_header("location", "/api/perimeter/docs")
        |> Plug.Conn.send_resp(302, "Documentation available at /api/perimeter/docs")
        |> Plug.Conn.halt()
      end
    else
      # No doc directory found - redirect to API docs
      conn
      |> Plug.Conn.put_resp_header("location", "/api/perimeter/docs")
      |> Plug.Conn.send_resp(302, "Documentation available at /api/perimeter/docs")
      |> Plug.Conn.halt()
    end
  end

  def call(conn, _opts), do: conn
end
