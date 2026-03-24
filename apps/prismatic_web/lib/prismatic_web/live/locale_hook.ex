# KNOW:EXEMPT - Internal infrastructure hook, not a domain concept
# DOCS:NO_DOC_OK - on_mount/4 documented via @doc
defmodule PrismaticWeb.LocaleHook do
  @moduledoc """
  LiveView on_mount hook that restores the Gettext locale from the session.

  LiveView processes run in their own process, so the Gettext locale set by
  `PrismaticWeb.Plugs.Locale` does not carry over. This hook reads the
  locale from the session and sets it in the LiveView process.

  ## Usage

  Add to live_session in router.ex:

      live_session :my_session,
        on_mount: [PrismaticWeb.LocaleHook] do
        live "/path", MyLive
      end
  """

  import Phoenix.Component, only: [assign: 3]
  alias PrismaticWeb.Locale

  @doc """
  Sets the Gettext locale from the session on LiveView mount.

  Assigns `:locale` to the socket for use in templates.
  """
  @spec on_mount(atom(), map(), map(), Phoenix.LiveView.Socket.t()) ::
          {:cont, Phoenix.LiveView.Socket.t()}
  def on_mount(:default, _params, session, socket) do
    locale = Locale.resolve_from_session(session)
    Gettext.put_locale(PrismaticWeb.Gettext, locale)

    {:cont, assign(socket, :locale, locale)}
  end
end
