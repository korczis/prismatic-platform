defmodule PrismaticWeb.DeveloperPortalLive do
  @moduledoc """
  Developer Portal - Comprehensive documentation and API access.

  Central hub for developers to access:
  - API documentation and interactive playground
  - SDK downloads and integration guides
  - Plugin development resources
  - UI component library and examples
  - Security best practices and compliance guides
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Developer Portal")
      |> assign(:active_tab, "overview")
      |> assign(:developer_resources, build_developer_resources())
      |> assign(:api_stats, build_api_stats())
      |> assign(:recent_updates, build_recent_updates())

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"tab" => tab}, _uri, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("select_tab", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/developers/#{tab}")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <!-- Header -->
      <div class="bg-gradient-to-r from-blue-900 to-purple-900">
        <div class="max-w-7xl mx-auto px-4 py-12">
          <h1 class="text-4xl font-bold text-white mb-4">
            Developer Portal
          </h1>
          <p class="text-xl text-gray-300 max-w-3xl">
            Everything you need to build on the Prismatic Platform. Access our APIs,
            download SDKs, explore UI components, and integrate intelligence capabilities
            into your applications.
          </p>
        </div>
      </div>
      
    <!-- Navigation Tabs -->
      <div class="bg-white/[0.03] border-b border-gray-800">
        <div class="max-w-7xl mx-auto px-4">
          <nav class="flex space-x-8">
            <%= for {tab, label} <- [
              {"overview", "Overview"},
              {"api", "API"},
              {"sdk", "SDKs"},
              {"plugins", "Plugins"},
              {"components", "UI Components"},
              {"security", "Security"}
            ] do %>
              <button
                phx-click="select_tab"
                phx-value-tab={tab}
                class={[
                  "py-4 px-1 border-b-2 font-medium text-sm transition-colors",
                  if(@active_tab == tab,
                    do: "border-blue-500 text-blue-400",
                    else: "border-transparent text-gray-400 hover:text-gray-300 hover:border-gray-700"
                  )
                ]}
              >
                {label}
              </button>
            <% end %>
          </nav>
        </div>
      </div>
      
    <!-- Content -->
      <div class="max-w-7xl mx-auto px-4 py-8">
        <%= case @active_tab do %>
          <% "overview" -> %>
            {render_overview(assigns)}
          <% "api" -> %>
            {render_api_tab(assigns)}
          <% "sdk" -> %>
            {render_sdk_tab(assigns)}
          <% "plugins" -> %>
            {render_plugins_tab(assigns)}
          <% "components" -> %>
            {render_components_tab(assigns)}
          <% "security" -> %>
            {render_security_tab(assigns)}
          <% _ -> %>
            {render_overview(assigns)}
        <% end %>
      </div>
    </div>
    """
  end

  # Tab render functions

  defp render_overview(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
      <!-- Quick Stats -->
      <div class="lg:col-span-3 grid grid-cols-1 lg:grid-cols-4 gap-6 mb-8">
        <div class="bg-white/[0.03] rounded-lg p-6">
          <div class="text-2xl font-bold text-white">{@api_stats.total_endpoints}</div>
          <div class="text-sm text-gray-400">API Endpoints</div>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-6">
          <div class="text-2xl font-bold text-green-400">{@api_stats.response_time}</div>
          <div class="text-sm text-gray-400">Avg Response</div>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-6">
          <div class="text-2xl font-bold text-blue-400">{@api_stats.uptime}</div>
          <div class="text-sm text-gray-400">Uptime</div>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-6">
          <div class="text-2xl font-bold text-purple-400">{@api_stats.requests_today}</div>
          <div class="text-sm text-gray-400">Requests Today</div>
        </div>
      </div>
      
    <!-- Developer Resources -->
      <div class="lg:col-span-2">
        <h2 class="text-2xl font-bold text-white mb-6">Developer Resources</h2>
        <div class="space-y-8">
          <%= for category <- @developer_resources do %>
            <div>
              <h3 class="text-lg font-semibold text-white mb-4">{category.category}</h3>
              <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
                <%= for item <- category.items do %>
                  <.link
                    navigate={item.link}
                    class="block p-4 bg-white/[0.03] rounded-lg hover:bg-white/[0.05] transition-colors"
                  >
                    <h4 class="font-medium text-white mb-2">{item.name}</h4>
                    <p class="text-sm text-gray-400">{item.description}</p>
                  </.link>
                <% end %>
              </div>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Recent Updates -->
      <div>
        <h2 class="text-2xl font-bold text-white mb-6">Recent Updates</h2>
        <div class="space-y-4">
          <%= for update <- @recent_updates do %>
            <div class="p-4 bg-white/[0.03] rounded-lg">
              <div class="text-sm text-gray-400 mb-2">{update.date}</div>
              <h4 class="font-medium text-white mb-2">{update.title}</h4>
              <p class="text-sm text-gray-400">{update.description}</p>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp render_api_tab(assigns) do
    ~H"""
    <div class="max-w-4xl">
      <h2 class="text-2xl font-bold text-white mb-6">API Documentation</h2>
      <div class="bg-white/[0.03] rounded-lg p-6">
        <p class="text-gray-300 mb-4">
          The Prismatic Platform provides a comprehensive REST API for integrating
          intelligence capabilities into your applications.
        </p>
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <.link
            navigate={~p"/api/openapi"}
            class="block p-4 bg-blue-600 rounded-lg hover:bg-blue-700 transition-colors"
          >
            <h3 class="font-semibold text-white mb-2">OpenAPI Specification</h3>
            <p class="text-blue-100">View the complete API specification</p>
          </.link>
          <.link
            navigate={~p"/api/swaggerui"}
            class="block p-4 bg-green-600 rounded-lg hover:bg-green-700 transition-colors"
          >
            <h3 class="font-semibold text-white mb-2">Interactive Playground</h3>
            <p class="text-green-100">Try API calls in your browser</p>
          </.link>
        </div>
      </div>
    </div>
    """
  end

  defp render_sdk_tab(assigns) do
    ~H"""
    <div class="max-w-4xl">
      <h2 class="text-2xl font-bold text-white mb-6">Software Development Kits</h2>
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <div class="bg-white/[0.03] rounded-lg p-6">
          <h3 class="text-lg font-semibold text-white mb-4">TypeScript SDK</h3>
          <p class="text-gray-400 mb-4">Full-featured client with type safety and auto-completion.</p>
          <code class="block bg-gray-800 p-3 rounded text-sm text-gray-300 mb-4">
            npm install @prismatic/sdk
          </code>
          <.link navigate={~p"/sdk"} class="text-blue-400 hover:text-blue-300">View Documentation →</.link>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-6">
          <h3 class="text-lg font-semibold text-white mb-4">Python SDK</h3>
          <p class="text-gray-400 mb-4">Async/await support with comprehensive error handling.</p>
          <code class="block bg-gray-800 p-3 rounded text-sm text-gray-300 mb-4">
            pip install prismatic-sdk
          </code>
          <.link navigate={~p"/sdk"} class="text-blue-400 hover:text-blue-300">View Documentation →</.link>
        </div>
      </div>
    </div>
    """
  end

  defp render_plugins_tab(assigns) do
    ~H"""
    <div class="max-w-4xl">
      <h2 class="text-2xl font-bold text-white mb-6">Plugin Development</h2>
      <div class="bg-white/[0.03] rounded-lg p-6">
        <p class="text-gray-300 mb-6">
          Build custom intelligence adapters and extend platform capabilities
          with our plugin development kit.
        </p>
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <div>
            <h3 class="text-lg font-semibold text-white mb-3">Getting Started</h3>
            <ul class="space-y-2 text-gray-400">
              <li>• Plugin architecture overview</li>
              <li>• Development environment setup</li>
              <li>• Creating your first adapter</li>
              <li>• Testing and deployment</li>
            </ul>
          </div>
          <div>
            <h3 class="text-lg font-semibold text-white mb-3">Advanced Topics</h3>
            <ul class="space-y-2 text-gray-400">
              <li>• Custom data sources</li>
              <li>• Authentication patterns</li>
              <li>• Error handling strategies</li>
              <li>• Performance optimization</li>
            </ul>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_components_tab(assigns) do
    ~H"""
    <div class="max-w-4xl">
      <h2 class="text-2xl font-bold text-white mb-6">UI Components</h2>
      <div class="bg-white/[0.03] rounded-lg p-6">
        <p class="text-gray-300 mb-6">
          Pre-built UI components for React, Vue, and vanilla JavaScript
          to quickly integrate Prismatic Platform features.
        </p>
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
          <div class="text-center">
            <div class="w-16 h-16 bg-blue-600 rounded-lg mx-auto mb-4 flex items-center justify-center">
              <svg class="w-8 h-8 text-white" fill="currentColor" viewBox="0 0 24 24">
                <path d="M14.23 12.004a2.236 2.236 0 0 1-2.235 2.236 2.236 2.236 0 0 1-2.236-2.236 2.236 2.236 0 0 1 2.235-2.236 2.236 2.236 0 0 1 2.236 2.236zm2.648-10.69c-1.346 0-3.107.96-4.888 2.622-1.78-1.653-3.542-2.602-4.887-2.602-.41 0-.783.093-1.106.278-1.375.793-1.683 3.264-.973 6.365C1.98 8.917 0 10.42 0 12.004c0 1.59 1.99 3.097 5.043 4.03-.704 3.113-.39 5.588.988 6.38.32.187.69.275 1.102.275 1.345 0 3.107-.96 4.888-2.624 1.78 1.654 3.542 2.603 4.887 2.603.41 0 .783-.09 1.106-.275 1.374-.792 1.683-3.263.973-6.365C22.02 15.096 24 13.59 24 12.004c0-1.59-1.99-3.097-5.043-4.032.704-3.11.39-5.587-.988-6.38-.318-.184-.688-.277-1.092-.278zm-.005 1.09v.006c.225 0 .406.044.558.127.666.382.955 1.835.73 3.704-.054.46-.142.945-.25 1.44-.96-.236-2.006-.417-3.107-.534-.66-.905-1.345-1.727-2.035-2.447 1.592-1.48 3.087-2.292 4.105-2.295zm-9.77.02c1.012 0 2.514.808 4.11 2.28-.686.72-1.37 1.537-2.02 2.442-1.107.117-2.154.298-3.113.538-.112-.49-.195-.964-.254-1.42-.23-1.868.054-3.32.714-3.707.19-.09.4-.127.563-.132zm4.882 3.05c.455.468.91.992 1.36 1.564-.44-.02-.89-.034-1.36-.034-.47 0-.92.014-1.36.034.44-.572.895-1.096 1.36-1.564zM12 8.1c.74 0 1.477.034 2.202.093.406.582.802 1.203 1.183 1.86.372.64.71 1.29 1.018 1.946-.308.655-.646 1.31-1.013 1.95-.38.66-.773 1.288-1.18 1.87-.728.063-1.466.098-2.21.098-.74 0-1.477-.035-2.202-.093-.406-.582-.802-1.204-1.183-1.86-.372-.64-.71-1.29-1.018-1.946.303-.657.646-1.313 1.013-1.954.38-.66.773-1.286 1.18-1.868.728-.064 1.466-.099 2.21-.099zm-3.635.254c-.24.377-.48.763-.704 1.16-.225.39-.435.782-.635 1.174-.265-.656-.49-1.31-.676-1.947.64-.15 1.315-.283 2.015-.386zm7.26 0c.695.103 1.365.23 2.006.387-.18.632-.405 1.282-.66 1.933-.2-.39-.41-.783-.64-1.174-.225-.392-.465-.774-.705-1.146zm3.063.675c.484.15.944.317 1.375.498 1.732.74 2.852 1.708 2.852 2.476-.005.768-1.125 1.74-2.857 2.475-.42.18-.88.342-1.355.493-.28-.958-.646-1.956-1.1-2.98.45-1.017.81-2.01 1.085-2.964zm-13.395.004c.278.96.645 1.957 1.1 2.98-.45 1.017-.812 2.01-1.086 2.964-.484-.15-.944-.318-1.37-.5-1.732-.737-2.852-1.706-2.852-2.474 0-.768 1.12-1.742 2.852-2.476.42-.18.88-.342 1.356-.494zm11.678 4.28c.265.657.49 1.312.676 1.948-.64.157-1.316.29-2.016.39.24-.375.48-.762.705-1.158.225-.39.435-.788.636-1.18zm-9.945.02c.2.392.41.783.64 1.175.23.39.465.772.705 1.143-.695-.102-1.365-.23-2.006-.386.18-.63.406-1.282.66-1.933zM17.92 16.32c.112.493.2.968.254 1.423.23 1.868-.054 3.32-.714 3.708-.147.09-.338.128-.563.128-1.012 0-2.514-.807-4.11-2.28.686-.72 1.37-1.536 2.02-2.44 1.107-.118 2.154-.3 3.113-.54zm-11.83.01c.96.234 2.006.415 3.107.532.66.905 1.345 1.727 2.035 2.446-1.595 1.483-3.092 2.295-4.11 2.295-.22-.005-.406-.05-.553-.132-.666-.38-.955-1.834-.73-3.703.054-.46.142-.944.25-1.438zm4.56.64c.44.02.89.034 1.36.034.47 0 .92-.014 1.36-.034-.44.572-.895 1.095-1.36 1.56-.465-.467-.92-.990-1.36-1.56z" />
              </svg>
            </div>
            <h3 class="font-semibold text-white">React</h3>
            <p class="text-sm text-gray-400">Hooks and components</p>
          </div>
          <div class="text-center">
            <div class="w-16 h-16 bg-green-600 rounded-lg mx-auto mb-4 flex items-center justify-center">
              <svg class="w-8 h-8 text-white" fill="currentColor" viewBox="0 0 24 24">
                <path d="M24,1.61H14.06L12,5.16,9.94,1.61H0L12,22.39ZM12,14.08,5.16,2.23H9.59L12,6.41l2.41-4.18h4.43Z" />
              </svg>
            </div>
            <h3 class="font-semibold text-white">Vue</h3>
            <p class="text-sm text-gray-400">Composition API</p>
          </div>
          <div class="text-center">
            <div class="w-16 h-16 bg-yellow-600 rounded-lg mx-auto mb-4 flex items-center justify-center">
              <svg class="w-8 h-8 text-white" fill="currentColor" viewBox="0 0 24 24">
                <path d="M0 0h24v24H0V0zm22.034 18.276c-.175-1.095-.888-2.015-3.003-2.873-.736-.345-1.554-.585-1.797-1.14-.091-.33-.105-.51-.046-.705.15-.646.915-.84 1.515-.66.39.12.75.42.976.9 1.034-.676 1.034-.676 1.755-1.125-.27-.42-.404-.601-.586-.78-.63-.705-1.469-1.065-2.834-1.034l-.705.089c-.676.165-1.32.525-1.71 1.005-1.14 1.291-.811 3.541.569 4.471 1.365 1.02 3.361 1.244 3.616 2.205.24 1.17-.87 1.545-1.966 1.41-.811-.18-1.26-.586-1.755-1.336l-1.83 1.051c.21.48.45.689.81 1.109 1.74 1.756 6.09 1.666 6.871-1.004.029-.09.24-.705.074-1.65l.046.067zm-8.983-7.245h-2.248c0 1.938-.009 3.864-.009 5.805 0 1.232.063 2.363-.138 2.711-.33.689-1.18.601-1.566.48-.396-.196-.597-.466-.83-.855-.063-.105-.11-.196-.127-.196l-1.825 1.125c.305.63.75 1.172 1.324 1.517.855.51 2.004.675 3.207.405.783-.226 1.458-.691 1.811-1.411.51-.93.402-2.07.397-3.346.012-2.054 0-4.109 0-6.179l.004-.056z" />
              </svg>
            </div>
            <h3 class="font-semibold text-white">JavaScript</h3>
            <p class="text-sm text-gray-400">Web Components</p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_security_tab(assigns) do
    ~H"""
    <div class="max-w-4xl">
      <h2 class="text-2xl font-bold text-white mb-6">Security & Compliance</h2>
      <div class="space-y-6">
        <div class="bg-white/[0.03] rounded-lg p-6">
          <h3 class="text-lg font-semibold text-white mb-4">Authentication</h3>
          <p class="text-gray-400 mb-4">
            Secure your API access with multiple authentication methods including
            API keys, OAuth 2.0, and JWT tokens.
          </p>
          <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
            <div class="p-4 bg-white/[0.02] rounded-lg">
              <h4 class="font-medium text-white mb-2">API Keys</h4>
              <p class="text-sm text-gray-400">Simple authentication for server-to-server</p>
            </div>
            <div class="p-4 bg-white/[0.02] rounded-lg">
              <h4 class="font-medium text-white mb-2">OAuth 2.0</h4>
              <p class="text-sm text-gray-400">Secure user authentication and authorization</p>
            </div>
          </div>
        </div>

        <div class="bg-white/[0.03] rounded-lg p-6">
          <h3 class="text-lg font-semibold text-white mb-4">Compliance Frameworks</h3>
          <p class="text-gray-400 mb-4">
            Built-in compliance monitoring for major regulatory frameworks.
          </p>
          <div class="grid grid-cols-1 lg:grid-cols-3 gap-4">
            <div class="p-4 bg-white/[0.02] rounded-lg text-center">
              <h4 class="font-medium text-white mb-2">GDPR</h4>
              <p class="text-sm text-gray-400">EU privacy regulation</p>
            </div>
            <div class="p-4 bg-white/[0.02] rounded-lg text-center">
              <h4 class="font-medium text-white mb-2">SOC 2</h4>
              <p class="text-sm text-gray-400">Security controls</p>
            </div>
            <div class="p-4 bg-white/[0.02] rounded-lg text-center">
              <h4 class="font-medium text-white mb-2">ISO 27001</h4>
              <p class="text-sm text-gray-400">Information security</p>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Private functions

  defp build_developer_resources do
    [
      %{
        category: "APIs & SDKs",
        items: [
          %{name: "REST API", description: "Comprehensive REST API documentation", link: "/api/docs"},
          %{name: "TypeScript SDK", description: "Full-featured TypeScript client", link: "/sdk"},
          %{name: "Python SDK", description: "Pythonic async/await API", link: "/sdk"},
          %{name: "Elixir SDK", description: "OTP-compliant GenServer client", link: "/sdk"},
          %{name: "Go SDK", description: "Concurrent client with context support", link: "/sdk"}
        ]
      },
      %{
        category: "Development Tools",
        items: [
          %{name: "Plugin Kit", description: "Build custom intelligence adapters", link: "/plugin-kit"},
          %{name: "UI Components", description: "React, Vue, and Web Components", link: "/ui-components"},
          %{name: "CLI Tools", description: "Command-line development utilities", link: "/cli"},
          %{name: "Testing Framework", description: "Comprehensive testing tools", link: "/testing"}
        ]
      },
      %{
        category: "Security & Compliance",
        items: [
          %{name: "Security Framework", description: "Enterprise security suite", link: "/security"},
          %{name: "API Authentication", description: "Authentication and authorization", link: "/auth"},
          %{name: "Compliance Guides", description: "GDPR, SOC2, ISO27001 compliance", link: "/compliance"},
          %{name: "Best Practices", description: "Security and development guidelines", link: "/best-practices"}
        ]
      }
    ]
  end

  defp build_api_stats do
    %{
      total_endpoints: 127,
      response_time: "45ms",
      uptime: "99.9%",
      requests_today: 15_847
    }
  end

  defp build_recent_updates do
    [
      %{date: "2024-03-15", title: "SDK v0.8.0 Released", description: "New TypeScript and Go client libraries"},
      %{date: "2024-03-12", title: "Plugin Kit v0.3.0", description: "Enhanced scaffolding and testing tools"},
      %{date: "2024-03-08", title: "UI Components v0.6.0", description: "New chart components and theming system"},
      %{date: "2024-03-05", title: "Security Framework Updates", description: "Enhanced compliance monitoring"},
      %{
        date: "2024-03-01",
        title: "API Rate Limits Increased",
        description: "Higher rate limits for enterprise accounts"
      }
    ]
  end
end
