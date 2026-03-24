# KNOW:EXEMPT - Internal infrastructure module, not a domain concept
# DOCS:NO_DOC_OK - Controller actions documented via @doc + @moduledoc
defmodule PrismaticWeb.LocaleController do
  @moduledoc """
  Handles locale switching requests.

  Accepts a POST with a `locale` parameter, validates it, persists
  the choice in the session, and redirects back to the referring page.

  ## Examples

      POST /locale/switch?locale=cs
      -> redirects back with session locale set to "cs"
  """
  use PrismaticWeb, :controller

  alias PrismaticWeb.Locale

  @doc """
  Switches the user's locale preference.

  Validates the requested locale, stores it in the session, and redirects
  to the referer or root path.
  """
  @spec switch(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def switch(conn, %{"locale" => locale}) do
    locale = Locale.sanitize(locale)

    conn
    |> put_session(Locale.session_key(), locale)
    |> redirect(to: redirect_path(conn))
  end

  def switch(conn, _params) do
    conn
    |> redirect(to: redirect_path(conn))
  end

  defp redirect_path(conn) do
    case Plug.Conn.get_req_header(conn, "referer") do
      [referer | _] ->
        uri = URI.parse(referer)
        uri.path || "/"

      _ ->
        "/"
    end
  end
end
