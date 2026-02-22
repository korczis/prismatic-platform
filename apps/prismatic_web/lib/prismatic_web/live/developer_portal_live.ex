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
    {:noreply, push_patch(socket, to: "/developers/#{tab}")}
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
