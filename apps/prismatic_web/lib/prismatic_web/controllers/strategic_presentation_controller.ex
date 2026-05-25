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
    # Resolved at runtime (not compile time) so the path is correct under releases.
    path = Application.app_dir(:prismatic_web, "priv/strategic_presentations/index.html")

    conn
    |> put_resp_header("content-type", "text/html; charset=utf-8")
    |> put_resp_header("cache-control", "public, max-age=300")
    |> send_file(200, path)
  end
end
