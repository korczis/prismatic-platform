defmodule PrismaticWeb.StrategicPresentationController do
  @moduledoc """
  Serves the self-contained strategic presentation (Prismatic × Progressus × REDACTED).

  The presentation is a single self-contained HTML file with embedded CSS/JS living
  under `priv/strategic_presentations/`. It is served raw via `send_file/3` rather than
  a HEEx template because the embedded JavaScript template literals and CSS use `{`/`}`
  characters that would collide with HEEx interpolation.
  """

  use PrismaticWeb, :controller

  def index(conn, _params) do
    path = presentation_path()

    if File.exists?(path) do
      conn
      |> put_resp_header("content-type", "text/html; charset=utf-8")
      # private/no-store: authenticated route with sensitive content — must not be
      # stored by shared caches or CDNs where it could reach unauthenticated parties.
      |> put_resp_header("cache-control", "private, no-store")
      |> send_file(200, path)
    else
      # Defensive: priv asset missing (e.g. not bundled into a release) — fail with a
      # clean 404 rather than crashing the request process on send_file/3.
      conn
      |> put_resp_content_type("text/plain")
      |> send_resp(404, "Strategic presentation not available")
    end
  end

  # Resolved at runtime (not compile time) so the path is correct under releases.
  # The :strategic_presentation_path app env override exists for testability.
  defp presentation_path do
    Application.get_env(:prismatic_web, :strategic_presentation_path) ||
      Application.app_dir(:prismatic_web, "priv/strategic_presentations/index.html")
  end
end
