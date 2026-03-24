# KNOW:EXEMPT - Internal infrastructure plug, not a domain concept
# DOCS:NO_DOC_OK - @impl Plug callbacks documented via @moduledoc
defmodule PrismaticWeb.Plugs.Locale do
  @moduledoc """
  Plug that resolves and sets the Gettext locale for each request.

  Uses `PrismaticWeb.Locale` to resolve the locale from the standard
  precedence chain (param > session > Accept-Language > default), then:

  1. Sets the Gettext locale for the current process
  2. Persists the resolved locale in the session
  3. Stores it in `conn.assigns.locale` for templates

  ## Usage

  Add to a router pipeline:

      pipeline :browser do
        plug :accepts, ["html"]
        plug :fetch_session
        plug PrismaticWeb.Plugs.Locale
        # ...
      end
  """

  @behaviour Plug

  alias PrismaticWeb.Locale

  @impl Plug
  @spec init(keyword()) :: keyword()
  def init(opts), do: opts

  @impl Plug
  @spec call(Plug.Conn.t(), keyword()) :: Plug.Conn.t()
  def call(conn, _opts) do
    locale = Locale.resolve_from_conn(conn)

    Gettext.put_locale(PrismaticWeb.Gettext, locale)

    conn
    |> Plug.Conn.put_session(Locale.session_key(), locale)
    |> Plug.Conn.assign(:locale, locale)
  end
end
