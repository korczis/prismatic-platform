defmodule PrismaticClaude.UIBindings do
  @moduledoc """
  Utility functions for processing UI_BINDINGS from Mendel plans and delivering to LiveView (push_event/3).
  Independent of specific LiveView panels – sends neutral events.

  ## Usage

  In a LiveView module:

      @spec handle_event(term(), term(), term()) :: term()
      def handle_event("apply_plan", _params, socket) do
        {:noreply,
         socket
         |> assign(mendel_plan: plan)
         |> UIBindings.push_events_from_plan()
         |> put_flash(:info, "Mendel plan applied")}
      end
  """

  @spec validate(map()) :: :ok | {:error, term()}
  @doc """
  Executes validate.

    iex> PrismaticClaude.UIBindings.validate(match_1)
    result

    iex> PrismaticClaude.UIBindings.validate(match_2)
    result

    iex> PrismaticClaude.UIBindings.validate(match_3)
    result
  """
  def validate(%{"UI_BINDINGS" => _} = _plan), do: :ok
  def validate(%{UI_BINDINGS: _} = _plan), do: :ok
  def validate(_), do: {:error, :missing_ui_bindings}

  @doc """
  Pushes LiveView events from the Mendel plan's UI_BINDINGS section.
  Expects socket to have `mendel_plan` in assigns.
  """
  @spec push_events_from_plan(term()) :: term()
  @doc """
  Executes push events from plan.

    iex> PrismaticClaude.UIBindings.push_events_from_plan(match_1)
    result

    iex> PrismaticClaude.UIBindings.push_events_from_plan(match_2)
    result

    iex> PrismaticClaude.UIBindings.push_events_from_plan(match_3)
    result
  """
  def push_events_from_plan(%{assigns: %{mendel_plan: plan}} = socket) do
    bindings =
      Map.get(plan, "UI_BINDINGS") ||
        Map.get(plan, :UI_BINDINGS) ||
        %{}

    socket
    |> push_live_events(bindings)
    |> refresh_panes(bindings)
    |> show_toasts(bindings)
  end

  # Private functions for different event types

  defp push_live_events(socket, %{"live_events" => list}) when is_list(list) do
    Enum.reduce(list, socket, fn %{"name" => name, "payload" => payload}, sock ->
      push_event_safe(sock, name, payload)
    end)
  end

  defp push_live_events(socket, %{live_events: list}) when is_list(list) do
    Enum.reduce(list, socket, fn %{name: name, payload: payload}, sock ->
      push_event_safe(sock, name, payload)
    end)
  end

  defp push_live_events(socket, _), do: socket

  defp refresh_panes(socket, %{"panes" => list}) when is_list(list) do
    Enum.reduce(list, socket, fn pane, sock ->
      action = pane["action"] || Map.get(pane, :action) || "refresh"
      push_event_safe(sock, "pane:" <> to_string(action), pane)
    end)
  end

  defp refresh_panes(socket, %{panes: list}) when is_list(list) do
    Enum.reduce(list, socket, fn pane, sock ->
      action = Map.get(pane, :action) || "refresh"
      push_event_safe(sock, "pane:" <> to_string(action), pane)
    end)
  end

  defp refresh_panes(socket, _), do: socket

  defp show_toasts(socket, %{"toasts" => list}) when is_list(list) do
    Enum.reduce(list, socket, fn toast, sock ->
      push_event_safe(sock, "toast", toast)
    end)
  end

  defp show_toasts(socket, %{toasts: list}) when is_list(list) do
    Enum.reduce(list, socket, fn toast, sock ->
      push_event_safe(sock, "toast", toast)
    end)
  end

  defp show_toasts(socket, _), do: socket

  # Safe Phoenix.LiveView.push_event that works when module not available
  defp push_event_safe(socket, event, payload) do
    if Code.ensure_loaded?(Phoenix.LiveView) do
      apply(Phoenix.LiveView, :push_event, [socket, event, payload])
    else
      socket
    end
  end
end
