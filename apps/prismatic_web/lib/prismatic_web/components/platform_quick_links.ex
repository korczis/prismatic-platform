defmodule PrismaticWeb.Components.PlatformQuickLinks do
  @moduledoc """
  Compact cross-navigation bar connecting core platform sections.

  Renders a horizontal strip of linked sections (Labs, Academy, IDE, LLM,
  Prompts, Agents, Analytics, Blackboard) with active-section highlighting.
  Designed as a lightweight, self-contained function component using inline
  Heroicons SVG and TailwindCSS only.
  """

  use Phoenix.Component

  alias Phoenix.LiveView.Rendered

  @sections [
    %{key: :labs, label: "Labs", path: "/labs", icon: :beaker},
    %{key: :academy, label: "Academy", path: "/hub/academy", icon: :academic_cap},
    %{key: :ide, label: "IDE", path: "/hub/ide-revamped", icon: :code},
    %{key: :dd, label: "DD", path: "/hub/dd/cases", icon: :magnifying_glass},
    %{key: :llm, label: "LLM", path: "/hub/llm", icon: :cpu_chip},
    %{key: :prompts, label: "Prompts", path: "/hub/prompts", icon: :document},
    %{key: :agents, label: "Agents", path: "/hub/agents", icon: :users},
    %{key: :analytics, label: "Analytics", path: "/hub/analytics/dashboard", icon: :chart},
    %{key: :blackboard, label: "Blackboard", path: "/hub/blackboard", icon: :clipboard},
    %{key: :api, label: "API", path: "/swaggerui", icon: :server}
  ]

  @doc """
  Renders a compact horizontal navigation bar for cross-platform section linking.

  ## Attributes

    * `active` - atom identifying the currently active section
      (`:labs`, `:academy`, `:ide`, `:dd`, `:llm`, `:prompts`, `:agents`,
       `:analytics`, `:blackboard`, `:api`). Defaults to `nil`.
  """
  attr :active, :atom, default: nil

  @spec platform_quick_links(map()) :: Rendered.t()
  def platform_quick_links(assigns) do
    assigns = assign(assigns, :sections, @sections)

    ~H"""
    <nav
      role="navigation"
      aria-label="Platform Quick Links"
      class="flex items-center gap-1 px-4 py-2 bg-gray-800 border-b border-gray-700 overflow-x-auto"
    >
      <.link
        :for={section <- @sections}
        navigate={section.path}
        class={[
          "flex items-center gap-1.5 px-3 py-1.5 text-sm font-medium rounded-md whitespace-nowrap transition-colors",
          if(@active == section.key,
            do: "text-blue-400 border-b-2 border-blue-400",
            else: "text-gray-300 hover:text-white hover:bg-gray-700"
          )
        ]}
        aria-current={if(@active == section.key, do: "page")}
      >
        <.quick_link_icon name={section.icon} />
        {section.label}
      </.link>
    </nav>
    """
  end

  attr :name, :atom, required: true

  @spec quick_link_icon(map()) :: Rendered.t()
  defp quick_link_icon(assigns) do
    ~H"""
    <svg
      xmlns="http://www.w3.org/2000/svg"
      fill="none"
      viewBox="0 0 24 24"
      stroke-width="1.5"
      stroke="currentColor"
      class="w-4 h-4 flex-shrink-0"
    >
      <path
        :if={@name == :beaker}
        stroke-linecap="round"
        stroke-linejoin="round"
        d="M9.75 3.104v5.714a2.25 2.25 0 0 1-.659 1.591L5 14.5M9.75 3.104c-.251.023-.501.05-.75.082m.75-.082a24.301 24.301 0 0 1 4.5 0m0 0v5.714a2.25 2.25 0 0 0 .659 1.591L19 14.5M14.25 3.104c.251.023.501.05.75.082M19 14.5l-1.47 4.409a2.25 2.25 0 0 1-2.133 1.541H8.603a2.25 2.25 0 0 1-2.134-1.541L5 14.5m14 0H5"
      />
      <path
        :if={@name == :academic_cap}
        stroke-linecap="round"
        stroke-linejoin="round"
        d="M4.26 10.147a60.438 60.438 0 0 0-.491 6.347A48.62 48.62 0 0 1 12 20.904a48.62 48.62 0 0 1 8.232-4.41 60.46 60.46 0 0 0-.491-6.347m-15.482 0a23.838 23.838 0 0 0-1.012 5.434c3.104-1.26 6.436-1.95 9.892-1.95 3.456 0 6.788.69 9.892 1.95a23.837 23.837 0 0 0-1.012-5.434m-17.76 0L12 2.25l8.26 7.897m-16.52 0h16.52"
      />
      <path
        :if={@name == :code}
        stroke-linecap="round"
        stroke-linejoin="round"
        d="M17.25 6.75 22.5 12l-5.25 5.25m-10.5 0L1.5 12l5.25-5.25m7.5-3-4.5 16.5"
      />
      <path
        :if={@name == :cpu_chip}
        stroke-linecap="round"
        stroke-linejoin="round"
        d="M8.25 3v1.5M4.5 8.25H3m18 0h-1.5M4.5 12H3m18 0h-1.5m-13.5 3.75H3m18 0h-1.5M8.25 19.5V21M12 3v1.5m0 15V21m3.75-18v1.5m0 15V21m-9-1.5h10.5a2.25 2.25 0 0 0 2.25-2.25V6.75a2.25 2.25 0 0 0-2.25-2.25H6.75A2.25 2.25 0 0 0 4.5 6.75v10.5a2.25 2.25 0 0 0 2.25 2.25Zm.75-12h9v9h-9v-9Z"
      />
      <path
        :if={@name == :document}
        stroke-linecap="round"
        stroke-linejoin="round"
        d="M19.5 14.25v-2.625a3.375 3.375 0 0 0-3.375-3.375h-1.5A1.125 1.125 0 0 1 13.5 7.125v-1.5a3.375 3.375 0 0 0-3.375-3.375H8.25m2.25 0H5.625c-.621 0-1.125.504-1.125 1.125v17.25c0 .621.504 1.125 1.125 1.125h12.75c.621 0 1.125-.504 1.125-1.125V11.25a9 9 0 0 0-9-9Z"
      />
      <path
        :if={@name == :users}
        stroke-linecap="round"
        stroke-linejoin="round"
        d="M15 19.128a9.38 9.38 0 0 0 2.625.372 9.337 9.337 0 0 0 4.121-.952 4.125 4.125 0 0 0-7.533-2.493M15 19.128v-.003c0-1.113-.285-2.16-.786-3.07M15 19.128v.106A12.318 12.318 0 0 1 8.624 21c-2.331 0-4.512-.645-6.374-1.766l-.001-.109a6.375 6.375 0 0 1 11.964-3.07M12 6.375a3.375 3.375 0 1 1-6.75 0 3.375 3.375 0 0 1 6.75 0Zm8.25 2.25a2.625 2.625 0 1 1-5.25 0 2.625 2.625 0 0 1 5.25 0Z"
      />
      <path
        :if={@name == :chart}
        stroke-linecap="round"
        stroke-linejoin="round"
        d="M3 13.125C3 12.504 3.504 12 4.125 12h2.25c.621 0 1.125.504 1.125 1.125v6.75C7.5 20.496 6.996 21 6.375 21h-2.25A1.125 1.125 0 0 1 3 19.875v-6.75ZM9.75 8.625c0-.621.504-1.125 1.125-1.125h2.25c.621 0 1.125.504 1.125 1.125v11.25c0 .621-.504 1.125-1.125 1.125h-2.25a1.125 1.125 0 0 1-1.125-1.125V8.625ZM16.5 4.125c0-.621.504-1.125 1.125-1.125h2.25C20.496 3 21 3.504 21 4.125v15.75c0 .621-.504 1.125-1.125 1.125h-2.25a1.125 1.125 0 0 1-1.125-1.125V4.125Z"
      />
      <path
        :if={@name == :clipboard}
        stroke-linecap="round"
        stroke-linejoin="round"
        d="M15.666 3.888A2.25 2.25 0 0 0 13.5 2.25h-3c-1.03 0-1.9.693-2.166 1.638m7.332 0c.055.194.084.4.084.612v0a.75.75 0 0 1-.75.75H9.75a.75.75 0 0 1-.75-.75v0c0-.212.03-.418.084-.612m7.332 0c.646.049 1.288.11 1.927.184 1.1.128 1.907 1.077 1.907 2.185V19.5a2.25 2.25 0 0 1-2.25 2.25H6.75A2.25 2.25 0 0 1 4.5 19.5V6.257c0-1.108.806-2.057 1.907-2.185a48.208 48.208 0 0 1 1.927-.184"
      />
      <path
        :if={@name == :magnifying_glass}
        stroke-linecap="round"
        stroke-linejoin="round"
        d="m21 21-5.197-5.197m0 0A7.5 7.5 0 1 0 5.196 5.196a7.5 7.5 0 0 0 10.607 10.607Z"
      />
      <path
        :if={@name == :server}
        stroke-linecap="round"
        stroke-linejoin="round"
        d="M21.75 17.25v-.228a4.5 4.5 0 0 0-.12-1.03l-2.268-9.64a3.375 3.375 0 0 0-3.285-2.602H7.923a3.375 3.375 0 0 0-3.285 2.602l-2.268 9.64a4.5 4.5 0 0 0-.12 1.03v.228m19.5 0a3 3 0 0 1-3 3H5.25a3 3 0 0 1-3-3m19.5 0a3 3 0 0 0-3-3H5.25a3 3 0 0 0-3 3m16.5 0h.008v.008h-.008v-.008Zm-3 0h.008v.008h-.008v-.008Z"
      />
    </svg>
    """
  end
end
