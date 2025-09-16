defmodule PrismaticWeb.Components.Navigation do
  @moduledoc """
  Navigation components for the Prismatic Web interface.

  This module provides consistent navigation components that follow Flowbite
  design patterns and ensure uniform user experience across all pages.
  """

  use PrismaticWeb, :html

  @doc """
  Renders the main application navigation header.

  This component provides a sticky top navigation bar with:
  - Brand logo and name
  - Main navigation links
  - User profile and notifications
  - Mobile-responsive drawer navigation

  ## Examples

      <.main_navbar current_page={@current_page} />

  ## Attributes

    * `current_page` (atom) - The current page for highlighting active nav items
    * `class` (string) - Additional CSS classes for customization
  """
  attr :current_page, :atom, default: nil
  attr :class, :string, default: ""

  def main_navbar(assigns) do
    ~H"""
    <header class={["bg-white shadow-lg border-b border-gray-200 sticky top-0 z-50 backdrop-blur-sm bg-white/95", @class]}>
      <nav class="mx-auto flex max-w-7xl items-center justify-between p-4 lg:px-8" aria-label="Global">
        <!-- Logo and Brand -->
        <div class="flex lg:flex-1">
          <.link navigate={~p"/"} class="-m-1.5 p-1.5 flex items-center space-x-3 hover:opacity-80 transition-opacity duration-200">
            <div class="h-9 w-9 bg-gradient-to-br from-indigo-500 to-purple-600 rounded-lg flex items-center justify-center shadow-md">
              <svg class="h-5 w-5 text-white" fill="none" viewBox="0 0 24 24" stroke-width="1.5" stroke="currentColor">
                <path stroke-linecap="round" stroke-linejoin="round" d="M20.25 6.375c0 2.278-3.694 4.125-8.25 4.125S3.75 8.653 3.75 6.375m16.5 0c0-2.278-3.694-4.125-8.25-4.125S3.75 4.097 3.75 6.375m16.5 0v11.25c0 2.278-3.694 4.125-8.25 4.125S3.75 19.903 3.75 17.625V6.375" />
              </svg>
            </div>
            <div class="hidden sm:block">
              <div class="flex flex-col">
                <span class="text-lg font-semibold text-gray-900 leading-tight">Prismatic</span>
                <span class="text-xs text-gray-500 leading-tight">Storage Platform</span>
              </div>
            </div>
          </.link>
        </div>

        <!-- Mobile menu button -->
        <div class="flex lg:hidden">
          <button type="button"
                  data-drawer-target="drawer-navigation"
                  data-drawer-show="drawer-navigation"
                  class="-m-2.5 inline-flex items-center justify-center rounded-md p-2.5 text-gray-700 hover:text-indigo-600 hover:bg-gray-50 transition-all duration-200">
            <span class="sr-only">Open main menu</span>
            <svg class="h-6 w-6" fill="none" viewBox="0 0 24 24" stroke-width="1.5" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" d="M3.75 6.75h16.5M3.75 12h16.5m-16.5 5.25h16.5" />
            </svg>
          </button>
        </div>

        <!-- Desktop Navigation -->
        <div class="hidden lg:flex lg:gap-x-8">
          <.nav_link href={~p"/dashboard"} current_page={@current_page} page={:dashboard}>
            Dashboard
          </.nav_link>
          <.nav_link href={~p"/adapters"} current_page={@current_page} page={:adapters}>
            Adapters
          </.nav_link>
          <.nav_link href={~p"/migrations"} current_page={@current_page} page={:migrations}>
            Migrations
          </.nav_link>
          <.nav_link href={~p"/flowbite-ai"} current_page={@current_page} page={:ai_assistant}>
            <span class="inline-flex items-center">
              <svg class="w-4 h-4 mr-1.5 text-indigo-500" fill="currentColor" viewBox="0 0 20 20">
                <path d="M9.813 15.904L9 18.75l-.813-2.846a4.5 4.5 0 00-3.09-3.09L2.25 12l2.846-.813a4.5 4.5 0 003.09-3.09L9 5.25l.813 2.846a4.5 4.5 0 003.09 3.09L15.75 12l-2.846.813a4.5 4.5 0 00-3.09 3.09z"/>
              </svg>
              AI Assistant
            </span>
          </.nav_link>
        </div>

        <!-- Right side actions -->
        <div class="hidden lg:flex lg:flex-1 lg:justify-end lg:items-center lg:space-x-3">
          <!-- Notifications -->
          <.notification_button />

          <!-- Profile Dropdown -->
          <.profile_dropdown />
        </div>
      </nav>

      <!-- Mobile Drawer Navigation -->
      <.mobile_drawer current_page={@current_page} />
    </header>
    """
  end

  attr :href, :string, required: true
  attr :current_page, :atom, default: nil
  attr :page, :atom, required: true
  slot :inner_block, required: true

  defp nav_link(assigns) do
    ~H"""
    <.link navigate={@href} class={[
      "text-sm font-medium leading-6 px-3 py-2 rounded-md transition-all duration-200",
      if(@current_page == @page,
         do: "text-indigo-600 bg-indigo-50",
         else: "text-gray-700 hover:text-indigo-600 hover:bg-gray-50")
    ]}>
      <%= render_slot(@inner_block) %>
    </.link>
    """
  end

  @doc """
  Renders the notification button with dropdown toggle.
  """
  def notification_button(assigns) do
    ~H"""
    <button type="button"
            data-dropdown-toggle="notification-dropdown"
            class="p-2.5 text-gray-500 rounded-lg hover:text-indigo-600 hover:bg-gray-100 focus:ring-4 focus:ring-indigo-200 transition-all duration-200">
      <span class="sr-only">View notifications</span>
      <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
        <path d="M10 2a6 6 0 00-6 6v3.586l-.707.707A1 1 0 004 14h12a1 1 0 00.707-1.707L16 11.586V8a6 6 0 00-6-6zM10 18a3 3 0 01-3-3h6a3 3 0 01-3 3z"></path>
      </svg>
    </button>
    """
  end

  @doc """
  Renders the user profile dropdown button.
  """
  def profile_dropdown(assigns) do
    ~H"""
    <div class="relative">
      <button type="button"
              data-dropdown-toggle="user-dropdown"
              class="flex text-sm rounded-full focus:ring-4 focus:ring-indigo-200 transition-all duration-200">
        <span class="sr-only">Open user menu</span>
        <div class="w-8 h-8 bg-gradient-to-br from-indigo-500 to-purple-600 rounded-full flex items-center justify-center shadow-md">
          <span class="text-xs font-medium text-white">A</span>
        </div>
      </button>
    </div>
    """
  end

  attr :current_page, :atom, default: nil

  defp mobile_drawer(assigns) do
    ~H"""
    <div id="drawer-navigation"
         class="fixed top-0 left-0 z-40 w-64 h-screen p-4 overflow-y-auto transition-transform -translate-x-full bg-white border-r border-gray-200"
         tabindex="-1">
      <div class="flex items-center justify-between mb-5">
        <div class="flex items-center space-x-2">
          <div class="h-8 w-8 bg-gradient-to-br from-indigo-500 to-purple-600 rounded-lg flex items-center justify-center">
            <svg class="h-5 w-5 text-white" fill="none" viewBox="0 0 24 24" stroke-width="1.5" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" d="M20.25 6.375c0 2.278-3.694 4.125-8.25 4.125S3.75 8.653 3.75 6.375m16.5 0c0-2.278-3.694-4.125-8.25-4.125S3.75 4.097 3.75 6.375m16.5 0v11.25c0 2.278-3.694 4.125-8.25 4.125S3.75 19.903 3.75 17.625V6.375" />
            </svg>
          </div>
          <span class="text-lg font-semibold text-gray-900">Prismatic</span>
        </div>
        <button type="button"
                data-drawer-hide="drawer-navigation"
                class="text-gray-400 bg-transparent hover:bg-gray-200 hover:text-gray-900 rounded-lg text-sm p-1.5 ml-auto inline-flex items-center">
          <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
            <path fill-rule="evenodd" d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z" clip-rule="evenodd"></path>
          </svg>
        </button>
      </div>
      <div class="py-4 space-y-2">
        <.mobile_nav_link href={~p"/dashboard"} current_page={@current_page} page={:dashboard}>
          <svg class="w-5 h-5 text-gray-500 group-hover:text-gray-900" fill="currentColor" viewBox="0 0 20 20">
            <path d="M2 10a8 8 0 018-8v8h8a8 8 0 11-16 0z"></path>
            <path d="M12 2.252A8.014 8.014 0 0117.748 8H12V2.252z"></path>
          </svg>
          Dashboard
        </.mobile_nav_link>
        <.mobile_nav_link href={~p"/adapters"} current_page={@current_page} page={:adapters}>
          <svg class="w-5 h-5 text-gray-500 group-hover:text-gray-900" fill="currentColor" viewBox="0 0 20 20">
            <path d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z"/>
          </svg>
          Adapters
        </.mobile_nav_link>
        <.mobile_nav_link href={~p"/migrations"} current_page={@current_page} page={:migrations}>
          <svg class="w-5 h-5 text-gray-500 group-hover:text-gray-900" fill="none" viewBox="0 0 24 24" stroke="currentColor">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8 7h12m0 0l-4-4m4 4l-4 4m0 6H4m0 0l4 4m-4-4l4-4"/>
          </svg>
          Migrations
        </.mobile_nav_link>
        <.mobile_nav_link href={~p"/flowbite-ai"} current_page={@current_page} page={:ai_assistant}>
          <svg class="w-5 h-5 text-gray-500 group-hover:text-gray-900" fill="currentColor" viewBox="0 0 20 20">
            <path d="M9.813 15.904L9 18.75l-.813-2.846a4.5 4.5 0 00-3.09-3.09L2.25 12l2.846-.813a4.5 4.5 0 003.09-3.09L9 5.25l.813 2.846a4.5 4.5 0 003.09 3.09L15.75 12l-2.846.813a4.5 4.5 0 00-3.09 3.09z"/>
          </svg>
          AI Assistant
        </.mobile_nav_link>
      </div>
    </div>
    """
  end

  attr :href, :string, required: true
  attr :current_page, :atom, default: nil
  attr :page, :atom, required: true
  slot :inner_block, required: true

  defp mobile_nav_link(assigns) do
    ~H"""
    <.link navigate={@href} class={[
      "flex items-center p-2 text-gray-900 rounded-lg hover:bg-gray-100 group transition-colors duration-200",
      if(@current_page == @page, do: "bg-indigo-50 text-indigo-600", else: "")
    ]}>
      <%= render_slot(@inner_block) %>
    </.link>
    """
  end

  @doc """
  Renders a reusable breadcrumb navigation component.

  This component provides consistent breadcrumb navigation across all pages
  with proper accessibility and visual hierarchy.

  ## Examples

      <.breadcrumb items={[
        %{label: "Home", href: "/"},
        %{label: "Dashboard", href: "/dashboard"},
        %{label: "Current Page", href: nil}
      ]} />

  ## Attributes

    * `items` (list) - List of breadcrumb items with label and href
    * `class` (string) - Additional CSS classes for customization
  """
  attr :items, :list, required: true
  attr :class, :string, default: ""

  def breadcrumb(assigns) do
    ~H"""
    <nav class={["flex mb-4", @class]} aria-label="Breadcrumb">
      <ol class="inline-flex items-center space-x-1 md:space-x-3">
        <%= for {item, index} <- Enum.with_index(@items) do %>
          <li class="inline-flex items-center">
            <%= if index == 0 do %>
              <!-- First item (Home) with home icon -->
              <%= if item.href do %>
                <.link
                  navigate={item.href}
                  class="inline-flex items-center text-sm font-medium text-gray-700 hover:text-indigo-600 transition-colors duration-200"
                >
                  <svg class="w-3 h-3 mr-2.5" fill="currentColor" viewBox="0 0 20 20">
                    <path d="m19.707 9.293-2-2-7-7a1 1 0 0 0-1.414 0l-7 7-2 2a1 1 0 0 0 1.414 1.414L9 3.414V19a1 1 0 0 0 2 0V3.414l7.293 7.293a1 1 0 0 0 1.414-1.414Z"/>
                  </svg>
                  <%= item.label %>
                </.link>
              <% else %>
                <span class="inline-flex items-center text-sm font-medium text-gray-500">
                  <svg class="w-3 h-3 mr-2.5" fill="currentColor" viewBox="0 0 20 20">
                    <path d="m19.707 9.293-2-2-7-7a1 1 0 0 0-1.414 0l-7 7-2 2a1 1 0 0 0 1.414 1.414L9 3.414V19a1 1 0 0 0 2 0V3.414l7.293 7.293a1 1 0 0 0 1.414-1.414Z"/>
                  </svg>
                  <%= item.label %>
                </span>
              <% end %>
            <% else %>
              <!-- Separator -->
              <div class="flex items-center">
                <svg class="w-3 h-3 text-gray-400 mx-1" fill="none" viewBox="0 0 6 10">
                  <path stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="m1 9 4-4-4-4"/>
                </svg>
                <%= if item.href do %>
                  <.link
                    navigate={item.href}
                    class="text-sm font-medium text-gray-700 hover:text-indigo-600 transition-colors duration-200"
                  >
                    <%= item.label %>
                  </.link>
                <% else %>
                  <!-- Last item (current page) -->
                  <span class="text-sm font-medium text-gray-500">
                    <%= item.label %>
                  </span>
                <% end %>
              </div>
            <% end %>
          </li>
        <% end %>
      </ol>
    </nav>
    """
  end
end