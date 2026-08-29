defmodule PrismaticWeb.Components.CommandPalette do
  @moduledoc """
  Global Command Palette component (Cmd+K / Ctrl+K).

  Provides a global search and navigation interface accessible from any page.
  Aggregates navigation routes, glossary terms, and common actions into a
  single searchable interface.

  ## Usage in root layout

      <.global_command_palette id="global-command-palette" />

  ## Keyboard shortcuts

  - `Cmd+K` / `Ctrl+K` - Toggle palette
  - `Arrow Up/Down` - Navigate results
  - `Enter` - Execute selected action
  - `Escape` - Close palette
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents, only: [icon: 1]

  alias Phoenix.LiveView.Rendered

  @doc """
  Renders the global command palette overlay.

  The palette is hidden by default and toggled via keyboard shortcut (Cmd+K).
  Uses Alpine.js for client-side search and navigation.
  """
  attr :id, :string, default: "global-command-palette"

  @spec global_command_palette(map()) :: Rendered.t()
  def global_command_palette(assigns) do
    assigns = assign(assigns, :nav_items, nav_items())

    ~H"""
    <div
      id={@id}
      phx-hook="GlobalCommandPalette"
      x-data={"commandPalette(#{Jason.encode!(@nav_items)})"}
      x-show="open"
      x-cloak
      x-on:keydown.escape.window="close()"
      x-on:keydown.meta.k.window.prevent="toggle()"
      x-on:keydown.ctrl.k.window.prevent="toggle()"
      class="fixed inset-0 z-[100] overflow-y-auto"
      role="dialog"
      aria-modal="true"
      aria-label="Command palette"
    >
      <%!-- Backdrop --%>
      <div
        x-show="open"
        x-transition:enter="transition ease-out duration-200"
        x-transition:enter-start="opacity-0"
        x-transition:enter-end="opacity-100"
        x-transition:leave="transition ease-in duration-150"
        x-transition:leave-start="opacity-100"
        x-transition:leave-end="opacity-0"
        class="fixed inset-0 bg-gray-950/80 backdrop-blur-sm"
        x-on:click="close()"
      >
      </div>

      <%!-- Palette --%>
      <div class="relative flex items-start justify-center min-h-screen pt-[15vh] px-4">
        <div
          x-show="open"
          x-transition:enter="transition ease-out duration-200"
          x-transition:enter-start="opacity-0 scale-95"
          x-transition:enter-end="opacity-100 scale-100"
          x-transition:leave="transition ease-in duration-150"
          x-transition:leave-start="opacity-100 scale-100"
          x-transition:leave-end="opacity-0 scale-95"
          class="w-full max-w-xl bg-gray-900 rounded-xl shadow-2xl border border-white/10 overflow-hidden"
          x-on:click.outside="close()"
        >
          <%!-- Search input --%>
          <div class="flex items-center px-4 border-b border-white/10">
            <.icon name="hero-magnifying-glass" class="w-5 h-5 text-gray-400 flex-shrink-0" />
            <input
              x-ref="searchInput"
              x-model="query"
              x-on:input="search()"
              x-on:keydown.arrow-down.prevent="selectNext()"
              x-on:keydown.arrow-up.prevent="selectPrev()"
              x-on:keydown.enter.prevent="executeSelected()"
              type="text"
              class="w-full px-3 py-4 bg-transparent text-white placeholder-gray-500 focus:outline-none text-base"
              placeholder="Search pages, terms, actions..."
              autocomplete="off"
              spellcheck="false"
            />
            <kbd class="hidden sm:inline-flex items-center px-2 py-1 text-xs text-gray-500 bg-gray-800 rounded border border-gray-700">
              ESC
            </kbd>
          </div>

          <%!-- Results --%>
          <div class="max-h-80 overflow-y-auto py-2" x-show="results.length > 0">
            <template x-for="(item, index) in results" x-bind:key="item.path">
              <a
                x-bind:href="item.path"
                x-on:click="close()"
                x-bind:class="{
                  'bg-indigo-600/20 text-white': selectedIndex === index,
                  'text-gray-300 hover:bg-white/5': selectedIndex !== index
                }"
                class="flex items-center gap-3 px-4 py-2.5 cursor-pointer transition-colors"
                x-on:mouseenter="selectedIndex = index"
              >
                <span
                  class="flex-shrink-0 w-8 h-8 flex items-center justify-center rounded-lg bg-gray-800 text-sm"
                  x-text="item.icon"
                >
                </span>
                <div class="flex-1 min-w-0">
                  <div class="text-sm font-medium truncate" x-text="item.label"></div>
                  <div class="text-xs text-gray-500 truncate" x-text="item.section"></div>
                </div>
                <span class="flex-shrink-0 text-xs text-gray-600" x-text="item.path"></span>
              </a>
            </template>
          </div>

          <%!-- Empty state --%>
          <div x-show="query.length > 0 && results.length === 0" class="px-4 py-8 text-center">
            <p class="text-gray-500 text-sm">No results for "<span x-text="query"></span>"</p>
          </div>

          <%!-- Footer --%>
          <div class="flex items-center justify-between px-4 py-2.5 border-t border-white/10 text-xs text-gray-500">
            <div class="flex items-center gap-3">
              <span class="flex items-center gap-1">
                <kbd class="px-1.5 py-0.5 bg-gray-800 rounded border border-gray-700">↑↓</kbd> navigate
              </span>
              <span class="flex items-center gap-1">
                <kbd class="px-1.5 py-0.5 bg-gray-800 rounded border border-gray-700">↵</kbd> open
              </span>
              <span class="flex items-center gap-1">
                <kbd class="px-1.5 py-0.5 bg-gray-800 rounded border border-gray-700">esc</kbd> close
              </span>
            </div>
            <span x-text="results.length + ' results'"></span>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @spec nav_items() :: [map()]
  defp nav_items do
    static_items() ++ glossary_items() ++ agent_items()
  end

  @doc """
  The fixed navigation entries offered by the command palette.

  Public because the palette advertises paths to users and a dangling entry is only
  a 404 at click time — `command_palette_test.exs` asserts every path here resolves
  against the router, which it cannot do through a private function. It was `defp`
  while three tests already called it, so that file failed on every run.
  """
  @spec static_items() :: [%{label: String.t(), path: String.t(), section: String.t(), icon: String.t()}]
  def static_items do
    [
      # Investigate
      %{label: "Dashboard", path: "/hub/dashboard", section: "Investigate", icon: "📊"},
      %{label: "New Investigation", path: "/hub/dd/investigate", section: "Investigate", icon: "🔍"},
      %{label: "DD Cases", path: "/hub/dd/cases", section: "Investigate", icon: "📁"},
      %{label: "OSINT Cases", path: "/hub/osint/cases", section: "Investigate", icon: "📁"},
      %{label: "Entities", path: "/hub/dd/entities", section: "Investigate", icon: "👤"},
      %{label: "Evidence Graph", path: "/hub/dd/graph", section: "Investigate", icon: "🕸"},
      %{label: "OSINT Tools", path: "/hub/osint/tools", section: "Investigate", icon: "🔧"},
      %{label: "Reports", path: "/hub/osint/reports", section: "Investigate", icon: "📄"},
      # Monitor
      %{label: "Attack Surface", path: "/hub/perimeter/assets", section: "Monitor", icon: "🛡"},
      %{label: "EASM Dashboard", path: "/hub/perimeter/easm", section: "Monitor", icon: "🛡"},
      %{label: "Compliance", path: "/hub/perimeter/compliance", section: "Monitor", icon: "✅"},
      %{label: "Breach Detection", path: "/hub/osint/breach", section: "Monitor", icon: "⚠"},
      # Decide
      %{label: "Risk Dashboard", path: "/hub/enterprise/risk", section: "Decide", icon: "📈"},
      %{label: "DD Dataroom", path: "/hub/dd/dataroom", section: "Decide", icon: "📦"},
      %{label: "Vendor Assessment", path: "/hub/dd/capital", section: "Decide", icon: "⚖"},
      %{label: "Market Intelligence", path: "/hub/enterprise/market", section: "Decide", icon: "🌍"},
      %{label: "Analytics", path: "/hub/analytics/dashboard", section: "Decide", icon: "📊"},
      # Learn
      %{label: "Academy", path: "/hub/academy", section: "Learn", icon: "🎓"},
      %{label: "Glossary", path: "/hub/glossary", section: "Learn", icon: "📖"},
      %{label: "Simulation Lab", path: "/hub/crisis/simulation-lab", section: "Learn", icon: "🧪"},
      %{label: "Prompt Library", path: "/hub/prompts", section: "Learn", icon: "📝"},
      # System
      %{label: "Health", path: "/hub/health-dashboard", section: "System", icon: "💚"},
      %{label: "Agents", path: "/hub/agents", section: "System", icon: "🤖"},
      %{label: "MCP", path: "/hub/mcp", section: "System", icon: "🔌"},
      %{label: "Blackboard", path: "/hub/blackboard", section: "System", icon: "📋"},
      %{label: "LLM Hub", path: "/hub/llm", section: "System", icon: "💬"},
      %{label: "IDE", path: "/hub/ide-revamped", section: "System", icon: "💻"},
      %{label: "Kernel", path: "/hub/kernel", section: "System", icon: "⚙"},
      %{label: "Settings", path: "/hub/kernel/settings", section: "System", icon: "🔧"}
    ]
  end

  defp glossary_items do
    PrismaticWeb.Contexts.GlossaryContext.list_glossary_terms()
    |> Enum.take(100)
    |> Enum.map(fn term ->
      %{
        label: Map.get(term, :title, Map.get(term, :id, "")),
        path: "/glossary/#{Map.get(term, :id, "")}",
        section: "Glossary",
        icon: "📖"
      }
    end)
  rescue
    _e -> []
  end

  defp agent_items do
    case PrismaticWeb.Contexts.AgentRegistry.list_agents() do
      agents when is_list(agents) ->
        agents
        |> Enum.take(50)
        |> Enum.map(fn agent ->
          id = Map.get(agent, :id, Map.get(agent, "id", ""))
          name = Map.get(agent, :name, Map.get(agent, "name", id))

          %{
            label: name,
            path: "/hub/agents/#{id}",
            section: "Agents",
            icon: "🤖"
          }
        end)

      _ ->
        []
    end
  rescue
    _e -> []
  end
end
