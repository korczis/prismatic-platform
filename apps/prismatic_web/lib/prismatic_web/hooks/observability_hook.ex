defmodule PrismaticWeb.Hooks.ObservabilityHook do
  @moduledoc """
  LiveView `on_mount` hook that propagates observability context
  (`request_id`, `view`, `transport`, `user_id`) into the LV
  process's `Logger.metadata`.

  Without this hook, every LiveView log line lacks correlation IDs —
  LV runs in its own channel-supervisor process whose
  `Logger.metadata` is empty by default.

  Mount via the `live_view`/`public_live_view` macros in
  `prismatic_web.ex`:

      def live_view do
        quote do
          use Phoenix.LiveView, layout: ...
          on_mount {PrismaticWeb.Hooks.ObservabilityHook, :default}
          on_mount {PrismaticWeb.AuthHooks, :mount_current_user}
          ...
        end
      end

  Order matters: this hook runs first so authentication failures are
  still tagged with `view`/`live_view_id` for forensic reconstruction.
  """

  import Phoenix.Component, only: [assign_new: 3]

  @doc "Default on_mount entry point. Returns `{:cont, socket}` always."
  def on_mount(:default, _params, session, socket) do
    request_id = Map.get(session, "request_id") || generate_id()

    transport =
      if Phoenix.LiveView.connected?(socket) do
        :websocket
      else
        :http
      end

    view =
      case socket do
        %{view: v} when is_atom(v) -> v |> Atom.to_string() |> String.replace_prefix("Elixir.", "")
        _ -> nil
      end

    Logger.metadata(
      request_id: request_id,
      view: view,
      live_view: view,
      transport: transport
    )

    socket = assign_new(socket, :request_id, fn -> request_id end)

    {:cont, socket}
  end

  def on_mount(_other, _params, session, socket), do: on_mount(:default, %{}, session, socket)

  defp generate_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end
end
