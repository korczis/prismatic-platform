defmodule PrismaticWeb.Components.InspectPanel do
  @moduledoc """
  Inspect Panel component (Cmd+I slide-out drawer).

  Provides progressive disclosure of technical details on any detail page.
  Shows agent activity, raw data, pipeline state, and execution logs.

  ## Usage in a detail LiveView

      # In mount:
      socket = assign(socket, :show_inspect, false)

      # In template:
      <.inspect_panel
        id="inspect-panel"
        show={@show_inspect}
        on_close="close_inspect"
      >
        <:agents>
          <.agent_activity agents={@active_agents} />
        </:agents>
        <:data>
          <pre>{Jason.encode!(@raw_data, pretty: true)}</pre>
        </:data>
      </.inspect_panel>

      # Handle toggle:
      def handle_event("toggle_inspect", _, socket) do
        {:noreply, update(socket, :show_inspect, &(!&1))}
      end

  ## Keyboard shortcut

  Add to your LiveView: `phx-window-keydown="keydown"` and handle "i" key
  with meta/ctrl modifier.
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents, only: [icon: 1]

  alias Phoenix.LiveView.Rendered

  @doc """
  Renders the inspect panel as a right-side drawer.
  """
  attr :id, :string, default: "inspect-panel"
  attr :show, :boolean, default: false
  attr :on_close, :string, default: "close_inspect"
  attr :title, :string, default: "Inspector"

  slot :agents, doc: "Agent activity content"
  slot :data, doc: "Raw data content"
  slot :pipeline, doc: "Pipeline state content"
  slot :logs, doc: "Execution log content"

  @spec inspect_panel(map()) :: Rendered.t()
  def inspect_panel(assigns) do
    ~H"""
    <%!-- Backdrop --%>
    <div
      :if={@show}
      class="fixed inset-0 bg-gray-950/50 z-[90] transition-opacity"
      phx-click={@on_close}
    >
    </div>

    <%!-- Panel --%>
    <aside
      id={@id}
      class={[
        "fixed top-16 right-0 z-[91] w-[420px] h-[calc(100vh-4rem)] bg-gray-900 border-l border-white/10 shadow-2xl",
        "transform transition-transform duration-300 ease-in-out overflow-hidden",
        if(@show, do: "translate-x-0", else: "translate-x-full")
      ]}
      aria-label="Inspector panel"
    >
      <%!-- Header --%>
      <div class="flex items-center justify-between px-4 py-3 border-b border-white/10">
        <div class="flex items-center gap-2">
          <.icon name="hero-eye" class="w-5 h-5 text-indigo-400" />
          <h3 class="text-sm font-semibold text-white">{@title}</h3>
        </div>
        <div class="flex items-center gap-2">
          <kbd class="px-1.5 py-0.5 text-[10px] text-gray-500 bg-gray-800 rounded border border-gray-700">
            Cmd+I
          </kbd>
          <button
            phx-click={@on_close}
            class="p-1 text-gray-400 hover:text-white rounded transition-colors"
            aria-label="Close inspector"
          >
            <.icon name="hero-x-mark" class="w-4 h-4" />
          </button>
        </div>
      </div>

      <%!-- Tab content area --%>
      <div class="h-full overflow-y-auto pb-20">
        <%!-- Agents section --%>
        <div :if={@agents != []} class="border-b border-white/5">
          <div class="px-4 py-2.5 bg-gray-800/50">
            <h4 class="text-xs font-semibold text-gray-400 uppercase tracking-wider flex items-center gap-2">
              <.icon name="hero-user-group" class="w-3.5 h-3.5" /> Agents
            </h4>
          </div>
          <div class="px-4 py-3">
            {render_slot(@agents)}
          </div>
        </div>

        <%!-- Raw Data section --%>
        <div :if={@data != []} class="border-b border-white/5">
          <div class="px-4 py-2.5 bg-gray-800/50">
            <h4 class="text-xs font-semibold text-gray-400 uppercase tracking-wider flex items-center gap-2">
              <.icon name="hero-code-bracket" class="w-3.5 h-3.5" /> Raw Data
            </h4>
          </div>
          <div class="px-4 py-3">
            {render_slot(@data)}
          </div>
        </div>

        <%!-- Pipeline section --%>
        <div :if={@pipeline != []} class="border-b border-white/5">
          <div class="px-4 py-2.5 bg-gray-800/50">
            <h4 class="text-xs font-semibold text-gray-400 uppercase tracking-wider flex items-center gap-2">
              <.icon name="hero-arrows-right-left" class="w-3.5 h-3.5" /> Pipeline
            </h4>
          </div>
          <div class="px-4 py-3">
            {render_slot(@pipeline)}
          </div>
        </div>

        <%!-- Logs section --%>
        <div :if={@logs != []} class="border-b border-white/5">
          <div class="px-4 py-2.5 bg-gray-800/50">
            <h4 class="text-xs font-semibold text-gray-400 uppercase tracking-wider flex items-center gap-2">
              <.icon name="hero-document-text" class="w-3.5 h-3.5" /> Execution Log
            </h4>
          </div>
          <div class="px-4 py-3">
            {render_slot(@logs)}
          </div>
        </div>

        <%!-- Empty state --%>
        <div :if={@agents == [] && @data == [] && @pipeline == [] && @logs == []} class="px-4 py-12 text-center">
          <.icon name="hero-eye-slash" class="w-8 h-8 text-gray-600 mx-auto mb-3" />
          <p class="text-sm text-gray-500">No inspection data available for this page.</p>
          <p class="text-xs text-gray-600 mt-1">Navigate to a detail page to see agent activity and raw data.</p>
        </div>
      </div>
    </aside>
    """
  end
end
