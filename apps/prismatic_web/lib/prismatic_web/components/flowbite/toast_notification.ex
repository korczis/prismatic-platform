defmodule PrismaticWeb.Components.Flowbite.ToastNotification do
  @moduledoc """
  Flowbite toast notification system for Phoenix LiveView.

  Features:
  - Success, error, warning, info notification types
  - Auto-dismiss with configurable timeout
  - Action buttons (undo, view details)
  - Stacking multiple notifications
  - Position configuration (top-right, top-left, bottom-right, bottom-left)
  - Smooth animations
  - Dark mode support

  ## Example Usage

      # In your LiveView
      @spec handle_event(term(), term(), term()) :: term()
      def handle_event("save", _params, socket) do
        {:noreply,
         socket
         |> put_toast(:success, "Data saved successfully!", duration: 5000)
        }
      end

      # In your template
      <.toast_container toasts={@toasts} position="top-right" />

  ## Integration with Telemetry

      # Automatically show toasts from telemetry events
      def handle_info({[:app, :notification], measurements, metadata, _config}, socket) do
        {:noreply, put_toast(socket, metadata.type, metadata.message)}
      end
  """

  use Phoenix.Component

  alias Phoenix.LiveView.JS

  @doc """
  Renders a container for toast notifications.
  """
  attr :toasts, :list, default: [], doc: "List of toast notifications to display"
  attr :position, :string, default: "top-right", doc: "Position: top-right, top-left, bottom-right, bottom-left"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  @spec toast_container(term()) :: term()
  def toast_container(assigns) do
    ~H"""
    <div
      id="toast-container"
      class={position_classes(@position) <> " " <> @class}
      aria-live="polite"
      aria-atomic="true"
    >
      <%= for toast <- @toasts do %>
        <.toast_item
          id={toast.id}
          type={toast.type}
          message={toast.message}
          duration={toast.duration}
          action={Map.get(toast, :action)}
          dismissible={Map.get(toast, :dismissible) != false}
        />
      <% end %>
    </div>
    """
  end

  @doc """
  Renders a single toast notification.
  """
  attr :id, :string, required: true, doc: "Unique toast ID"
  attr :type, :atom, required: true, doc: "Toast type: success, error, warning, info"
  attr :message, :string, required: true, doc: "Toast message"
  attr :duration, :integer, default: 5000, doc: "Auto-dismiss duration in ms (0 = no auto-dismiss)"
  attr :action, :map, default: nil, doc: "Action button config: %{label: string, event: string, value: any}"
  attr :dismissible, :boolean, default: true, doc: "Show dismiss button"

  @spec toast_item(term()) :: term()
  def toast_item(assigns) do
    ~H"""
    <div
      id={@id}
      class="flex items-center w-full max-w-xs p-4 mb-4 text-gray-500 bg-white rounded-lg shadow dark:text-gray-400 dark:bg-gray-800 animate-slide-in-right"
      role="alert"
      phx-mounted={if @duration > 0, do: auto_dismiss(@id, @duration), else: nil}
    >
      <!-- Icon -->
      <div class={"inline-flex items-center justify-center flex-shrink-0 w-8 h-8 rounded-lg #{type_bg_class(@type)} #{type_text_class(@type)}"}>
        {type_icon(@type)}
        <span class="sr-only">{String.capitalize(to_string(@type))} icon</span>
      </div>
      
    <!-- Message -->
      <div class="ml-3 text-sm font-normal flex-1">
        {@message}
      </div>
      
    <!-- Action Button -->
      <%= if @action do %>
        <button
          type="button"
          phx-click={@action.event}
          phx-value-id={Map.get(@action, :value)}
          class="ml-3 -mx-1.5 -my-1.5 text-indigo-600 hover:text-indigo-700 rounded-lg focus:ring-2 focus:ring-indigo-300 p-1.5 hover:bg-indigo-100 inline-flex h-8 w-8 dark:text-indigo-400 dark:hover:text-indigo-300 dark:hover:bg-gray-700"
        >
          <span class="sr-only">{@action.label}</span>
          <span class="text-xs font-medium">{@action.label}</span>
        </button>
      <% end %>
      
    <!-- Dismiss Button -->
      <%= if @dismissible do %>
        <button
          type="button"
          phx-click={dismiss_toast(@id)}
          class="ml-auto -mx-1.5 -my-1.5 bg-white text-gray-400 hover:text-gray-900 rounded-lg focus:ring-2 focus:ring-gray-300 p-1.5 hover:bg-gray-100 inline-flex h-8 w-8 dark:text-gray-500 dark:hover:text-white dark:bg-gray-800 dark:hover:bg-gray-700"
          aria-label="Close"
        >
          <span class="sr-only">Close</span>
          <svg class="w-3 h-3" aria-hidden="true" fill="none" viewBox="0 0 14 14">
            <path
              stroke="currentColor"
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="m1 1 6 6m0 0 6 6M7 7l6-6M7 7l-6 6"
            />
          </svg>
        </button>
      <% end %>
    </div>
    """
  end

  # Helper Functions

  defp position_classes(position) do
    case position do
      "top-right" -> "fixed top-5 right-5 z-50"
      "top-left" -> "fixed top-5 left-5 z-50"
      "bottom-right" -> "fixed bottom-5 right-5 z-50"
      "bottom-left" -> "fixed bottom-5 left-5 z-50"
      _ -> "fixed top-5 right-5 z-50"
    end
  end

  defp type_bg_class(type) do
    case type do
      :success -> "bg-emerald-100 dark:bg-emerald-800"
      :error -> "bg-red-100 dark:bg-red-800"
      :warning -> "bg-amber-100 dark:bg-amber-800"
      :info -> "bg-blue-100 dark:bg-blue-800"
      _ -> "bg-gray-100 dark:bg-gray-700"
    end
  end

  defp type_text_class(type) do
    case type do
      :success -> "text-emerald-500 dark:text-emerald-200"
      :error -> "text-red-500 dark:text-red-200"
      :warning -> "text-amber-500 dark:text-amber-200"
      :info -> "text-blue-500 dark:text-blue-200"
      _ -> "text-gray-500 dark:text-gray-200"
    end
  end

  defp type_icon(type) do
    case type do
      :success ->
        Phoenix.HTML.raw("""
        <svg class="w-5 h-5" aria-hidden="true" fill="currentColor" viewBox="0 0 20 20">
          <path fill-rule="evenodd" d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z" clip-rule="evenodd"></path>
        </svg>
        """)

      :error ->
        Phoenix.HTML.raw("""
        <svg class="w-5 h-5" aria-hidden="true" fill="currentColor" viewBox="0 0 20 20">
          <path fill-rule="evenodd" d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z" clip-rule="evenodd"></path>
        </svg>
        """)

      :warning ->
        Phoenix.HTML.raw("""
        <svg class="w-5 h-5" aria-hidden="true" fill="currentColor" viewBox="0 0 20 20">
          <path fill-rule="evenodd" d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z" clip-rule="evenodd"></path>
        </svg>
        """)

      :info ->
        Phoenix.HTML.raw("""
        <svg class="w-5 h-5" aria-hidden="true" fill="currentColor" viewBox="0 0 20 20">
          <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a1.5 1.5 0 1 1 0 3 1.5 1.5 0 0 1 0-3ZM12 15H8a1 1 0 0 1 0-2h1v-3H8a1 1 0 0 1 0-2h2a1 1 0 0 1 1 1v4h1a1 1 0 0 1 0 2Z"/>
        </svg>
        """)

      _ ->
        Phoenix.HTML.raw("""
        <svg class="w-5 h-5" aria-hidden="true" fill="currentColor" viewBox="0 0 20 20">
          <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM10 15a1 1 0 1 1 0-2 1 1 0 0 1 0 2Zm1-4a1 1 0 0 1-2 0V6a1 1 0 0 1 2 0v5Z"/>
        </svg>
        """)
    end
  end

  defp dismiss_toast(toast_id) do
    {"ease-in duration-300", "opacity-100 translate-x-0", "opacity-0 translate-x-full"}
    |> JS.transition(
      to: "##{toast_id}",
      time: 300
    )
    |> JS.hide(to: "##{toast_id}")
    |> JS.push("dismiss_toast", value: %{id: toast_id})
  end

  defp auto_dismiss(toast_id, duration) do
    # Simple hide without delay - auto-dismiss will be handled by frontend JavaScript
    # The duration is passed for frontend setTimeout implementation
    %JS{}
    |> JS.set_attribute({"data-auto-dismiss", "true"}, to: "##{toast_id}")
    |> JS.set_attribute({"data-dismiss-delay", "#{duration}"}, to: "##{toast_id}")
  end

  # LiveView Helper Functions

  @doc """
  Adds a toast notification to the socket assigns.

  ## Examples

      socket
      |> put_toast(:success, "Operation completed!")
      |> put_toast(:error, "Something went wrong", duration: 10_000)
      |> put_toast(:info, "New message", action: %{label: "View", event: "view_message", value: msg_id})
  """
  @spec put_toast(term(), term(), term(), term()) :: term()
  def put_toast(socket, type, message, opts \\ []) do
    toast = %{
      id: "toast-#{System.unique_integer([:positive])}",
      type: type,
      message: message,
      duration: Keyword.get(opts, :duration, 5000),
      action: Keyword.get(opts, :action),
      dismissible: Keyword.get(opts, :dismissible, true)
    }

    toasts = Map.get(socket.assigns, :toasts, [])
    assign(socket, :toasts, [toast | toasts])
  end

  @doc """
  Removes a toast notification from the socket assigns.
  """
  @spec dismiss_toast(term(), term()) :: term()
  def dismiss_toast(socket, toast_id) do
    toasts = Map.get(socket.assigns, :toasts, [])
    assign(socket, :toasts, Enum.reject(toasts, &(&1.id == toast_id)))
  end

  @doc """
  Clears all toast notifications from the socket assigns.
  """
  @spec clear_toasts(term()) :: term()
  def clear_toasts(socket) do
    assign(socket, :toasts, [])
  end
end
