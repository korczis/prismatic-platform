defmodule PrismaticWeb.Components.Flowbite.ModalDrawer do
  @moduledoc """
  Flowbite modal and drawer components for Phoenix LiveView.

  Features:
  - Slide-in drawers (left, right, top, bottom)
  - Centered modals (small, default, large, extra-large, full-screen)
  - Confirmation dialogs (destructive actions)
  - Multi-step wizards (complex workflows)
  - Loading overlays (async operations)
  - Dark mode support
  - Keyboard navigation (ESC to close)
  - Focus trapping

  ## Example Usage

      # Slide-in drawer
      <.drawer
        id="agent-details-drawer"
        title="Agent Details"
        show={@show_agent_drawer}
        position="right"
      >
        <.agent_details agent={@selected_agent} />
      </.drawer>

      # Confirmation modal
      <.confirmation_modal
        id="delete-confirmation"
        title="Delete Agent?"
        message="Are you sure you want to delete this agent? This action cannot be undone."
        confirm_label="Delete"
        cancel_label="Cancel"
        show={@show_delete_modal}
        on_confirm="delete_agent"
        on_cancel="cancel_delete"
      />

      # Full-screen modal
      <.modal
        id="agent-editor"
        title="Edit Agent Configuration"
        size="full"
        show={@show_editor}
      >
        <.agent_editor_form agent={@selected_agent} />
      </.modal>
  """

  use Phoenix.Component

  alias Phoenix.LiveView.JS

  @doc """
  Renders a slide-in drawer panel.
  """
  attr :id, :string, required: true, doc: "Unique drawer identifier"
  attr :title, :string, default: nil, doc: "Drawer title"
  attr :show, :boolean, default: false, doc: "Whether drawer is visible"
  attr :position, :string, default: "right", doc: "Drawer position: left, right, top, bottom"
  attr :width, :string, default: "w-96", doc: "Drawer width class (for left/right)"
  attr :height, :string, default: "h-96", doc: "Drawer height class (for top/bottom)"
  attr :backdrop, :boolean, default: true, doc: "Show backdrop overlay"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  slot :inner_block, required: true
  slot :footer, doc: "Optional footer content"

  @spec drawer(term()) :: term()
  def drawer(assigns) do
    ~H"""
    <div>
      <!-- Backdrop -->
      <div
        :if={@backdrop && @show}
        id={"#{@id}-backdrop"}
        class="fixed inset-0 bg-gray-900 bg-opacity-50 dark:bg-opacity-80 z-40 transition-opacity"
        phx-click={hide_drawer(@id)}
      >
      </div>
      
    <!-- Drawer -->
      <div
        id={@id}
        class={"fixed #{drawer_position_classes(@position, @width, @height)} bg-white dark:bg-gray-800 z-50 overflow-y-auto transition-transform #{if @show, do: drawer_show_classes(@position), else: drawer_hide_classes(@position)} #{@class}"}
        tabindex="-1"
        aria-labelledby={"#{@id}-label"}
        phx-key="escape"
        phx-window-keydown={if @show, do: hide_drawer(@id), else: nil}
      >
        <!-- Header -->
        <div class="flex items-center justify-between p-4 border-b border-gray-200 dark:border-gray-700">
          <h5
            :if={@title}
            id={"#{@id}-label"}
            class="text-lg font-semibold text-gray-900 dark:text-white"
          >
            {@title}
          </h5>
          <button
            type="button"
            phx-click={hide_drawer(@id)}
            class="text-gray-400 bg-transparent hover:bg-gray-200 hover:text-gray-900 rounded-lg text-sm p-1.5 inline-flex items-center dark:hover:bg-gray-600 dark:hover:text-white"
          >
            <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                clip-rule="evenodd"
              >
              </path>
            </svg>
            <span class="sr-only">Close</span>
          </button>
        </div>
        
    <!-- Body -->
        <div class="p-6">
          {render_slot(@inner_block)}
        </div>
        
    <!-- Footer -->
        <div
          :if={@footer != []}
          class="flex items-center justify-end p-4 border-t border-gray-200 dark:border-gray-700 space-x-2"
        >
          {render_slot(@footer)}
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders a centered modal dialog.
  """
  attr :id, :string, required: true, doc: "Unique modal identifier"
  attr :title, :string, default: nil, doc: "Modal title"
  attr :show, :boolean, default: false, doc: "Whether modal is visible"
  attr :size, :string, default: "default", doc: "Modal size: small, default, large, xl, full"
  attr :backdrop_dismissible, :boolean, default: true, doc: "Close on backdrop click"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  slot :inner_block, required: true
  slot :footer, doc: "Optional footer content"

  @spec modal(term()) :: term()
  def modal(assigns) do
    ~H"""
    <div
      :if={@show}
      id={@id}
      tabindex="-1"
      class="fixed top-0 left-0 right-0 z-50 w-full p-4 overflow-x-hidden overflow-y-auto md:inset-0 h-full max-h-full bg-gray-900 bg-opacity-50 dark:bg-opacity-80 flex items-center justify-center"
      phx-click={if @backdrop_dismissible, do: hide_modal(@id), else: nil}
      phx-key="escape"
      phx-window-keydown={hide_modal(@id)}
    >
      <div class={"relative #{modal_size_classes(@size)} #{@class}"} phx-click="cancel_backdrop_click">
        <!-- Modal content -->
        <div class="relative bg-white rounded-lg shadow dark:bg-gray-800">
          <!-- Header -->
          <div class="flex items-center justify-between p-4 md:p-5 border-b border-gray-200 dark:border-gray-700 rounded-t">
            <h3 :if={@title} class="text-xl font-semibold text-gray-900 dark:text-white">
              {@title}
            </h3>
            <button
              type="button"
              phx-click={hide_modal(@id)}
              class="text-gray-400 bg-transparent hover:bg-gray-200 hover:text-gray-900 rounded-lg text-sm w-8 h-8 ml-auto inline-flex justify-center items-center dark:hover:bg-gray-600 dark:hover:text-white"
            >
              <svg class="w-3 h-3" aria-hidden="true" fill="none" viewBox="0 0 14 14">
                <path
                  stroke="currentColor"
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="m1 1 6 6m0 0 6 6M7 7l6-6M7 7l-6 6"
                />
              </svg>
              <span class="sr-only">Close modal</span>
            </button>
          </div>
          
    <!-- Body -->
          <div class="p-4 md:p-5 space-y-4">
            {render_slot(@inner_block)}
          </div>
          
    <!-- Footer -->
          <div
            :if={@footer != []}
            class="flex items-center justify-end p-4 md:p-5 border-t border-gray-200 dark:border-gray-700 rounded-b space-x-2"
          >
            {render_slot(@footer)}
          </div>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders a confirmation dialog modal.
  """
  attr :id, :string, required: true, doc: "Unique modal identifier"
  attr :title, :string, required: true, doc: "Dialog title"
  attr :message, :string, required: true, doc: "Confirmation message"
  attr :confirm_label, :string, default: "Confirm", doc: "Confirm button label"
  attr :cancel_label, :string, default: "Cancel", doc: "Cancel button label"
  attr :type, :atom, default: :warning, doc: "Dialog type: warning, danger, info"
  attr :show, :boolean, default: false, doc: "Whether dialog is visible"
  attr :on_confirm, :string, required: true, doc: "Event to trigger on confirm"
  attr :on_cancel, :string, default: nil, doc: "Event to trigger on cancel"
  attr :confirm_value, :any, default: nil, doc: "Value to pass with confirm event"

  @spec confirmation_modal(term()) :: term()
  def confirmation_modal(assigns) do
    ~H"""
    <div
      :if={@show}
      id={@id}
      tabindex="-1"
      class="fixed top-0 left-0 right-0 z-50 w-full p-4 overflow-x-hidden overflow-y-auto md:inset-0 h-full max-h-full bg-gray-900 bg-opacity-50 dark:bg-opacity-80 flex items-center justify-center"
    >
      <div class="relative w-full max-w-md max-h-full">
        <div class="relative bg-white rounded-lg shadow dark:bg-gray-800">
          <!-- Close button -->
          <button
            type="button"
            phx-click={if @on_cancel, do: @on_cancel, else: hide_modal(@id)}
            class="absolute top-3 right-2.5 text-gray-400 bg-transparent hover:bg-gray-200 hover:text-gray-900 rounded-lg text-sm w-8 h-8 ml-auto inline-flex justify-center items-center dark:hover:bg-gray-600 dark:hover:text-white"
          >
            <svg class="w-3 h-3" aria-hidden="true" fill="none" viewBox="0 0 14 14">
              <path
                stroke="currentColor"
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="m1 1 6 6m0 0 6 6M7 7l6-6M7 7l-6 6"
              />
            </svg>
            <span class="sr-only">Close modal</span>
          </button>
          
    <!-- Content -->
          <div class="p-6 text-center">
            <!-- Icon -->
            <div class="mx-auto mb-4 text-gray-400 w-12 h-12 dark:text-gray-200">
              {confirmation_icon(@type)}
            </div>
            
    <!-- Title -->
            <h3 class="mb-5 text-lg font-normal text-gray-500 dark:text-gray-400">
              {@title}
            </h3>
            
    <!-- Message -->
            <p class="mb-5 text-sm text-gray-500 dark:text-gray-400">
              {@message}
            </p>
            
    <!-- Actions -->
            <div class="flex justify-center gap-4">
              <button
                type="button"
                phx-click={@on_confirm}
                phx-value-id={@confirm_value}
                class={"text-white #{confirmation_button_class(@type)} focus:ring-4 focus:outline-none font-medium rounded-lg text-sm inline-flex items-center px-5 py-2.5 text-center"}
              >
                {@confirm_label}
              </button>
              <button
                type="button"
                phx-click={if @on_cancel, do: @on_cancel, else: hide_modal(@id)}
                class="text-gray-500 bg-white hover:bg-gray-100 focus:ring-4 focus:outline-none focus:ring-gray-200 rounded-lg border border-gray-200 text-sm font-medium px-5 py-2.5 hover:text-gray-900 focus:z-10 dark:bg-gray-700 dark:text-gray-300 dark:border-gray-500 dark:hover:text-white dark:hover:bg-gray-600 dark:focus:ring-gray-600"
              >
                {@cancel_label}
              </button>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders a loading overlay.
  """
  attr :show, :boolean, default: false, doc: "Whether overlay is visible"
  attr :message, :string, default: "Loading...", doc: "Loading message"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  @spec loading_overlay(term()) :: term()
  def loading_overlay(assigns) do
    ~H"""
    <div
      :if={@show}
      class={"fixed inset-0 bg-gray-900 bg-opacity-75 dark:bg-opacity-90 z-50 flex items-center justify-center #{@class}"}
    >
      <div class="bg-white dark:bg-gray-800 rounded-lg p-8 flex flex-col items-center space-y-4">
        <!-- Spinner -->
        <svg class="animate-spin h-12 w-12 text-indigo-600" fill="none" viewBox="0 0 24 24">
          <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
          <path
            class="opacity-75"
            fill="currentColor"
            d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
          >
          </path>
        </svg>
        
    <!-- Message -->
        <p class="text-lg font-medium text-gray-900 dark:text-white">
          {@message}
        </p>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp drawer_position_classes(position, width, height) do
    case position do
      "left" -> "top-0 left-0 h-full #{width}"
      "right" -> "top-0 right-0 h-full #{width}"
      "top" -> "top-0 left-0 w-full #{height}"
      "bottom" -> "bottom-0 left-0 w-full #{height}"
      _ -> "top-0 right-0 h-full #{width}"
    end
  end

  defp drawer_show_classes(position) do
    case position do
      "left" -> "translate-x-0"
      "right" -> "translate-x-0"
      "top" -> "translate-y-0"
      "bottom" -> "translate-y-0"
      _ -> "translate-x-0"
    end
  end

  defp drawer_hide_classes(position) do
    case position do
      "left" -> "-translate-x-full"
      "right" -> "translate-x-full"
      "top" -> "-translate-y-full"
      "bottom" -> "translate-y-full"
      _ -> "translate-x-full"
    end
  end

  defp modal_size_classes(size) do
    case size do
      "small" -> "w-full max-w-md"
      "default" -> "w-full max-w-2xl"
      "large" -> "w-full max-w-4xl"
      "xl" -> "w-full max-w-6xl"
      "full" -> "w-full h-full"
      _ -> "w-full max-w-2xl"
    end
  end

  defp confirmation_icon(type) do
    case type do
      :danger ->
        Phoenix.HTML.raw("""
        <svg class="mx-auto" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"></path>
        </svg>
        """)

      :warning ->
        Phoenix.HTML.raw("""
        <svg class="mx-auto" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z"></path>
        </svg>
        """)

      :info ->
        Phoenix.HTML.raw("""
        <svg class="mx-auto" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"></path>
        </svg>
        """)

      _ ->
        Phoenix.HTML.raw("""
        <svg class="mx-auto" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8.228 9c.549-1.165 2.03-2 3.772-2 2.21 0 4 1.343 4 3 0 1.4-1.278 2.575-3.006 2.907-.542.104-.994.54-.994 1.093m0 3h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"></path>
        </svg>
        """)
    end
  end

  defp confirmation_button_class(type) do
    case type do
      :danger -> "bg-red-600 hover:bg-red-700 focus:ring-red-300 dark:focus:ring-red-800"
      :warning -> "bg-amber-600 hover:bg-amber-700 focus:ring-amber-300 dark:focus:ring-amber-800"
      :info -> "bg-blue-600 hover:bg-blue-700 focus:ring-blue-300 dark:focus:ring-blue-800"
      _ -> "bg-indigo-600 hover:bg-indigo-700 focus:ring-indigo-300 dark:focus:ring-indigo-800"
    end
  end

  defp hide_drawer(drawer_id) do
    JS.push("hide_drawer", value: %{id: drawer_id})
  end

  defp hide_modal(modal_id) do
    JS.push("hide_modal", value: %{id: modal_id})
  end
end
