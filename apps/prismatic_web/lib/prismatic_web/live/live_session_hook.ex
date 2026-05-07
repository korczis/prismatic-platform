# KNOW:EXEMPT - Internal infrastructure hook, not a domain concept
# DOCS:NO_DOC_OK - on_mount/4 documented via @doc
defmodule PrismaticWeb.LiveSessionHook do
  @moduledoc """
  LiveView `on_mount` hook that records the current live_session name on the
  socket assigns under `:live_session`.

  `PrismaticWeb.Nav.smart_link/1` reads this assign to decide whether a target
  path is in the same `live_session` (→ `<.link navigate>`) or in a different
  one (→ `<.link href>`, full reload, no warning).

  ## Usage

      live_session :landing,
        on_mount: [
          PrismaticWeb.LocaleHook,
          PrismaticWeb.SocialMetaHook,
          {PrismaticWeb.LiveSessionHook, :landing}
        ] do
        live "/", Landing.DecisionLandingLive, :index
      end

  The atom passed via the second tuple element (`:landing`) is the live_session
  name. It is verified against the curated map in `PrismaticWeb.Nav` at compile
  time to catch typos.
  """

  import Phoenix.Component, only: [assign: 3]

  alias Phoenix.LiveView.Socket

  @doc """
  Records the live_session name on the socket assigns.

  The first argument is the session atom (e.g. `:landing`, `:hub`). It is
  trusted because router.ex is hand-curated; we do not accept arbitrary input.
  """
  @spec on_mount(atom(), map(), map(), Socket.t()) :: {:cont, Socket.t()}
  def on_mount(session_name, _params, _session, socket) when is_atom(session_name) do
    {:cont, assign(socket, :live_session, session_name)}
  end
end
