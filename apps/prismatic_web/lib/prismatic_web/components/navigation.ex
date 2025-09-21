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
    <header class={["bg-white dark:bg-gray-900 shadow-lg border-b border-gray-200 dark:border-gray-700 sticky top-0 z-50 backdrop-blur-sm bg-white/95 dark:bg-gray-900/95", @class]}>
      <nav class="mx-auto flex max-w-7xl items-center justify-between p-4 lg:px-8" aria-label="Global">
        <!-- Logo and Brand -->
        <div class="flex lg:flex-1">
          <.link navigate={~p"/"} class="-m-1.5 p-1.5 flex items-center space-x-3 hover:opacity-90 focus:opacity-90 focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:ring-offset-2 rounded-lg transition-all duration-200">
            <div class="h-10 w-10 bg-gradient-to-br from-indigo-500 via-purple-500 to-indigo-600 rounded-xl flex items-center justify-center shadow-lg hover:shadow-xl transition-shadow duration-200">
              <svg class="h-6 w-6 text-white" fill="none" viewBox="0 0 24 24" stroke-width="1.5" stroke="currentColor">
                <path stroke-linecap="round" stroke-linejoin="round" d="M20.25 6.375c0 2.278-3.694 4.125-8.25 4.125S3.75 8.653 3.75 6.375m16.5 0c0-2.278-3.694-4.125-8.25-4.125S3.75 4.097 3.75 6.375m16.5 0v11.25c0 2.278-3.694 4.125-8.25 4.125S3.75 19.903 3.75 17.625V6.375" />
              </svg>
            </div>
            <div class="hidden sm:block">
              <div class="flex flex-col">
                <span class="text-lg font-bold text-gray-900 dark:text-white leading-tight tracking-tight">Prismatic</span>
                <span class="text-xs font-medium text-gray-500 dark:text-gray-400 leading-tight uppercase tracking-wide">Storage Platform</span>
              </div>
            </div>
          </.link>
        </div>

        <!-- Mobile menu button -->
        <div class="flex lg:hidden">
          <button type="button"
                  data-drawer-target="drawer-navigation"
                  data-drawer-show="drawer-navigation"
                  class="-m-2.5 inline-flex items-center justify-center rounded-md p-2.5 text-gray-700 dark:text-gray-300 hover:text-indigo-600 dark:hover:text-indigo-400 hover:bg-gray-50 dark:hover:bg-gray-800 transition-all duration-200">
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
          <.nav_link href={~p"/system/cpu"} current_page={@current_page} page={:system}>
            System Health
          </.nav_link>
          <.nav_link href={~p"/analytics/operations"} current_page={@current_page} page={:analytics}>
            Analytics
          </.nav_link>
          <.nav_link href={~p"/flowbite-ai"} current_page={@current_page} page={:ai_assistant}>
            <span class="inline-flex items-center">
              <svg class="w-4 h-4 mr-1.5 text-indigo-500 dark:text-indigo-400" fill="currentColor" viewBox="0 0 20 20">
                <path d="M9.813 15.904L9 18.75l-.813-2.846a4.5 4.5 0 00-3.09-3.09L2.25 12l2.846-.813a4.5 4.5 0 003.09-3.09L9 5.25l.813 2.846a4.5 4.5 0 003.09 3.09L15.75 12l-2.846.813a4.5 4.5 0 00-3.09 3.09z"/>
              </svg>
              AI Assistant
            </span>
          </.nav_link>
        </div>

        <!-- Right side actions -->
        <div class="hidden lg:flex lg:flex-1 lg:justify-end lg:items-center lg:space-x-3">
          <!-- Dark Mode Toggle -->
          <.dark_mode_toggle />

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
      if(is_active_page?(@current_page, @page),
         do: "text-indigo-600 dark:text-indigo-400 bg-indigo-50 dark:bg-indigo-900/50 border border-indigo-200 dark:border-indigo-700",
         else: "text-gray-700 dark:text-gray-300 hover:text-indigo-600 dark:hover:text-indigo-400 hover:bg-gray-50 dark:hover:bg-gray-800")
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
            class="p-2.5 text-gray-500 dark:text-gray-400 rounded-lg hover:text-indigo-600 dark:hover:text-indigo-400 hover:bg-gray-100 dark:hover:bg-gray-800 focus:ring-4 focus:ring-indigo-200 dark:focus:ring-indigo-800 transition-all duration-200">
      <span class="sr-only">View notifications</span>
      <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
        <path d="M10 2a6 6 0 00-6 6v3.586l-.707.707A1 1 0 004 14h12a1 1 0 00.707-1.707L16 11.586V8a6 6 0 00-6-6zM10 18a3 3 0 01-3-3h6a3 3 0 01-3 3z"></path>
      </svg>
    </button>
    """
  end

  def profile_dropdown(assigns) do
    ~H"""
    <div class="relative">
      <button type="button"
              data-dropdown-toggle="user-dropdown"
              data-dropdown-placement="bottom-end"
              class="flex text-sm rounded-full md:mr-0 focus:ring-4 focus:ring-indigo-300 dark:focus:ring-indigo-600 hover:bg-gray-50 dark:hover:bg-gray-800 p-1 transition-all duration-200">
        <span class="sr-only">Open user menu</span>
        <div class="w-9 h-9 bg-gradient-to-br from-indigo-500 via-purple-500 to-indigo-600 rounded-full flex items-center justify-center shadow-lg hover:shadow-xl transition-shadow duration-200 ring-2 ring-white dark:ring-gray-800">
          <span class="text-sm font-bold text-white">A</span>
        </div>
      </button>

      <!-- Dropdown menu -->
      <div id="user-dropdown" class="z-50 hidden my-4 text-base list-none bg-white divide-y divide-gray-100 rounded-lg shadow-lg dark:bg-gray-700 dark:divide-gray-600" data-popper-placement="bottom">
        <div class="px-4 py-3">
          <span class="block text-sm text-gray-900 dark:text-white font-semibold">Admin User</span>
          <span class="block text-sm text-gray-500 dark:text-gray-400 truncate">admin@prismatic.storage</span>
        </div>
        <ul class="py-2" aria-labelledby="user-menu-button">
          <li>
            <a href="#" class="block px-4 py-2 text-sm text-gray-700 hover:bg-gray-100 dark:hover:bg-gray-600 dark:text-gray-200 dark:hover:text-white transition-colors duration-200">
              <div class="flex items-center">
                <svg class="w-4 h-4 mr-2 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                  <path fill-rule="evenodd" d="M10 9a3 3 0 100-6 3 3 0 000 6zm-7 9a7 7 0 1114 0H3z" clip-rule="evenodd"></path>
                </svg>
                Profile Settings
              </div>
            </a>
          </li>
          <li>
            <a href="#" class="block px-4 py-2 text-sm text-gray-700 hover:bg-gray-100 dark:hover:bg-gray-600 dark:text-gray-200 dark:hover:text-white transition-colors duration-200">
              <div class="flex items-center">
                <svg class="w-4 h-4 mr-2 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                  <path fill-rule="evenodd" d="M11.49 3.17c-.38-1.56-2.6-1.56-2.98 0a1.532 1.532 0 01-2.286.948c-1.372-.836-2.942.734-2.106 2.106.54.886.061 2.042-.947 2.287-1.561.379-1.561 2.6 0 2.978a1.532 1.532 0 01.947 2.287c-.836 1.372.734 2.942 2.106 2.106a1.532 1.532 0 012.287.947c.379 1.561 2.6 1.561 2.978 0a1.533 1.533 0 012.287-.947c1.372.836 2.942-.734 2.106-2.106a1.533 1.533 0 01.947-2.287c1.561-.379 1.561-2.6 0-2.978a1.532 1.532 0 01-.947-2.287c.836-1.372-.734-2.942-2.106-2.106a1.532 1.532 0 01-2.287-.947zM10 13a3 3 0 100-6 3 3 0 000 6z" clip-rule="evenodd"></path>
                </svg>
                Preferences
              </div>
            </a>
          </li>
          <li>
            <a href="#" class="block px-4 py-2 text-sm text-gray-700 hover:bg-gray-100 dark:hover:bg-gray-600 dark:text-gray-200 dark:hover:text-white transition-colors duration-200">
              <div class="flex items-center">
                <svg class="w-4 h-4 mr-2 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                  <path fill-rule="evenodd" d="M3 3a1 1 0 000 2v8a2 2 0 002 2h2.586l-1.293 1.293a1 1 0 101.414 1.414L10 15.414l2.293 2.293a1 1 0 001.414-1.414L12.414 15H15a2 2 0 002-2V5a1 1 0 100-2H3zm11.707 4.707a1 1 0 00-1.414-1.414L10 9.586 8.707 8.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z" clip-rule="evenodd"></path>
                </svg>
                Activity Log
              </div>
            </a>
          </li>
        </ul>
        <div class="py-1">
          <a href="#" class="block px-4 py-2 text-sm text-gray-700 hover:bg-gray-100 dark:hover:bg-gray-600 dark:text-gray-200 dark:hover:text-white transition-colors duration-200">
            <div class="flex items-center">
              <svg class="w-4 h-4 mr-2 text-red-400" fill="currentColor" viewBox="0 0 20 20">
                <path fill-rule="evenodd" d="M3 3a1 1 0 00-1 1v12a1 1 0 102 0V4a1 1 0 00-1-1zm10.293 9.293a1 1 0 001.414 1.414l3-3a1 1 0 000-1.414l-3-3a1 1 0 10-1.414 1.414L14.586 9H7a1 1 0 100 2h7.586l-1.293 1.293z" clip-rule="evenodd"></path>
              </svg>
              Sign out
            </div>
          </a>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders the dark mode toggle button with proper Flowbite styling.
  """
  def dark_mode_toggle(assigns) do
    ~H"""
    <button
      id="theme-toggle"
      type="button"
      class="text-gray-500 dark:text-gray-400 hover:bg-gray-100 dark:hover:bg-gray-700 focus:outline-none focus:ring-4 focus:ring-gray-200 dark:focus:ring-gray-700 rounded-lg text-sm p-2.5 transition-all duration-200"
    >
      <svg
        id="theme-toggle-dark-icon"
        class="hidden w-5 h-5"
        fill="currentColor"
        viewBox="0 0 20 20"
        xmlns="http://www.w3.org/2000/svg"
      >
        <path d="M17.293 13.293A8 8 0 016.707 2.707a8.001 8.001 0 1010.586 10.586z"></path>
      </svg>
      <svg
        id="theme-toggle-light-icon"
        class="hidden w-5 h-5"
        fill="currentColor"
        viewBox="0 0 20 20"
        xmlns="http://www.w3.org/2000/svg"
      >
        <path
          d="M10 2a1 1 0 011 1v1a1 1 0 11-2 0V3a1 1 0 011-1zm4 8a4 4 0 11-8 0 4 4 0 018 0zm-.464 4.95l.707.707a1 1 0 001.414-1.414l-.707-.707a1 1 0 00-1.414 1.414zm2.12-10.607a1 1 0 010 1.414l-.706.707a1 1 0 11-1.414-1.414l.707-.707a1 1 0 011.414 0zM17 11a1 1 0 100-2h-1a1 1 0 100 2h1zm-7 4a1 1 0 011 1v1a1 1 0 11-2 0v-1a1 1 0 011-1zM5.05 6.464A1 1 0 106.465 5.05l-.708-.707a1 1 0 00-1.414 1.414l.707.707zm1.414 8.486l-.707.707a1 1 0 01-1.414-1.414l.707-.707a1 1 0 011.414 1.414zM4 11a1 1 0 100-2H3a1 1 0 000 2h1z"
          fill-rule="evenodd"
          clip-rule="evenodd"
        ></path>
      </svg>
    </button>
    """
  end

  attr :current_page, :atom, default: nil

  defp mobile_drawer(assigns) do
    ~H"""
    <div id="drawer-navigation"
         class="fixed top-0 left-0 z-40 w-64 h-screen p-4 overflow-y-auto transition-transform -translate-x-full bg-white dark:bg-gray-900 border-r border-gray-200 dark:border-gray-700"
         tabindex="-1">
      <div class="flex items-center justify-between mb-5">
        <div class="flex items-center space-x-3">
          <div class="h-9 w-9 bg-gradient-to-br from-indigo-500 via-purple-500 to-indigo-600 rounded-xl flex items-center justify-center shadow-lg">
            <svg class="h-5 w-5 text-white" fill="none" viewBox="0 0 24 24" stroke-width="1.5" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" d="M20.25 6.375c0 2.278-3.694 4.125-8.25 4.125S3.75 8.653 3.75 6.375m16.5 0c0-2.278-3.694-4.125-8.25-4.125S3.75 4.097 3.75 6.375m16.5 0v11.25c0 2.278-3.694 4.125-8.25 4.125S3.75 19.903 3.75 17.625V6.375" />
            </svg>
          </div>
          <div class="flex flex-col">
            <span class="text-lg font-bold text-gray-900 dark:text-white leading-tight tracking-tight">Prismatic</span>
            <span class="text-xs font-medium text-gray-500 dark:text-gray-400 leading-tight uppercase tracking-wide">Storage Platform</span>
          </div>
        </div>
        <button type="button"
                data-drawer-hide="drawer-navigation"
                class="text-gray-400 dark:text-gray-500 bg-transparent hover:bg-gray-200 dark:hover:bg-gray-700 hover:text-gray-900 dark:hover:text-white rounded-lg text-sm p-1.5 ml-auto inline-flex items-center transition-all duration-200">
          <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
            <path fill-rule="evenodd" d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z" clip-rule="evenodd"></path>
          </svg>
        </button>
      </div>

      <!-- Mobile Dark Mode Toggle -->
      <div class="mb-4 p-3 bg-gray-50 dark:bg-gray-800 rounded-lg">
        <div class="flex items-center justify-between">
          <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Theme</span>
          <.dark_mode_toggle />
        </div>
      </div>

      <div class="py-4 space-y-2">
        <.mobile_nav_link href={~p"/dashboard"} current_page={@current_page} page={:dashboard}>
          <svg class="w-5 h-5 text-gray-500 dark:text-gray-400 group-hover:text-gray-900 dark:group-hover:text-white" fill="currentColor" viewBox="0 0 20 20">
            <path d="M2 10a8 8 0 018-8v8h8a8 8 0 11-16 0z"></path>
            <path d="M12 2.252A8.014 8.014 0 0117.748 8H12V2.252z"></path>
          </svg>
          Dashboard
        </.mobile_nav_link>
        <.mobile_nav_link href={~p"/adapters"} current_page={@current_page} page={:adapters}>
          <svg class="w-5 h-5 text-gray-500 dark:text-gray-400 group-hover:text-gray-900 dark:group-hover:text-white" fill="currentColor" viewBox="0 0 20 20">
            <path d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z"/>
          </svg>
          Adapters
        </.mobile_nav_link>
        <.mobile_nav_link href={~p"/migrations"} current_page={@current_page} page={:migrations}>
          <svg class="w-5 h-5 text-gray-500 dark:text-gray-400 group-hover:text-gray-900 dark:group-hover:text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8 7h12m0 0l-4-4m4 4l-4 4m0 6H4m0 0l4 4m-4-4l4-4"/>
          </svg>
          Migrations
        </.mobile_nav_link>
        <.mobile_nav_link href={~p"/system/cpu"} current_page={@current_page} page={:system}>
          <svg class="w-5 h-5 text-gray-500 dark:text-gray-400 group-hover:text-gray-900 dark:group-hover:text-white" fill="currentColor" viewBox="0 0 20 20">
            <path d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z"/>
          </svg>
          System Health
        </.mobile_nav_link>
        <.mobile_nav_link href={~p"/analytics/operations"} current_page={@current_page} page={:analytics}>
          <svg class="w-5 h-5 text-gray-500 dark:text-gray-400 group-hover:text-gray-900 dark:group-hover:text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"/>
          </svg>
          Analytics
        </.mobile_nav_link>
        <.mobile_nav_link href={~p"/flowbite-ai"} current_page={@current_page} page={:ai_assistant}>
          <svg class="w-5 h-5 text-gray-500 dark:text-gray-400 group-hover:text-gray-900 dark:group-hover:text-white" fill="currentColor" viewBox="0 0 20 20">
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
      "flex items-center p-2 text-gray-900 dark:text-white rounded-lg hover:bg-gray-100 dark:hover:bg-gray-700 group transition-colors duration-200",
      if(is_active_page?(@current_page, @page), do: "bg-indigo-50 dark:bg-indigo-900/50 text-indigo-600 dark:text-indigo-400 border border-indigo-200 dark:border-indigo-700", else: "")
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
                  class="inline-flex items-center text-sm font-medium text-gray-700 dark:text-gray-300 hover:text-indigo-600 dark:hover:text-indigo-400 transition-colors duration-200"
                >
                  <svg class="w-3 h-3 mr-2.5 text-gray-600 dark:text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                    <path d="m19.707 9.293-2-2-7-7a1 1 0 0 0-1.414 0l-7 7-2 2a1 1 0 0 0 1.414 1.414L9 3.414V19a1 1 0 0 0 2 0V3.414l7.293 7.293a1 1 0 0 0 1.414-1.414Z"/>
                  </svg>
                  <%= item.label %>
                </.link>
              <% else %>
                <span class="inline-flex items-center text-sm font-medium text-gray-500 dark:text-gray-400">
                  <svg class="w-3 h-3 mr-2.5 text-gray-600 dark:text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                    <path d="m19.707 9.293-2-2-7-7a1 1 0 0 0-1.414 0l-7 7-2 2a1 1 0 0 0 1.414 1.414L9 3.414V19a1 1 0 0 0 2 0V3.414l7.293 7.293a1 1 0 0 0 1.414-1.414Z"/>
                  </svg>
                  <%= item.label %>
                </span>
              <% end %>
            <% else %>
              <!-- Separator -->
              <div class="flex items-center">
                <svg class="w-3 h-3 text-gray-400 dark:text-gray-500 mx-1" fill="none" viewBox="0 0 6 10">
                  <path stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="m1 9 4-4-4-4"/>
                </svg>
                <%= if item.href do %>
                  <.link
                    navigate={item.href}
                    class="text-sm font-medium text-gray-700 dark:text-gray-300 hover:text-indigo-600 dark:hover:text-indigo-400 transition-colors duration-200"
                  >
                    <%= item.label %>
                  </.link>
                <% else %>
                  <!-- Last item (current page) -->
                  <span class="text-sm font-medium text-gray-500 dark:text-gray-400">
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

  # Determines if a navigation item should be highlighted as active.
  # This function handles both exact page matches and hierarchical page matching
  # for better navigation highlighting.
  defp is_active_page?(current_page, target_page) when current_page == target_page, do: true

  # Handle hierarchical page matching for sub-routes
  defp is_active_page?(:system, :system), do: true
  defp is_active_page?(:analytics, :analytics), do: true
  defp is_active_page?(:dashboard, :dashboard), do: true
  defp is_active_page?(:adapters, :adapters), do: true
  defp is_active_page?(:migrations, :migrations), do: true
  defp is_active_page?(:ai_assistant, :ai_assistant), do: true
  defp is_active_page?(:home, :home), do: true

  # Default case
  defp is_active_page?(_, _), do: false

  @doc """
  Generates breadcrumbs automatically based on the current route.

  This function provides a unified way to generate breadcrumbs across all pages.
  """
  attr :current_page, :atom, required: true
  attr :current_path, :string, default: ""
  attr :page_title, :string, default: nil
  attr :class, :string, default: ""

  def auto_breadcrumb(assigns) do
    breadcrumb_items = generate_breadcrumb_items(assigns.current_page, assigns.current_path, assigns.page_title)
    assigns = assign(assigns, :items, breadcrumb_items)

    ~H"""
    <.breadcrumb items={@items} class={@class} />
    """
  end

  defp generate_breadcrumb_items(current_page, current_path, page_title) do
    base_items = [%{label: "Home", href: "/"}]

    case current_page do
      :home ->
        [%{label: "Home", href: nil}]

      :dashboard ->
        base_items ++ [%{label: "Dashboard", href: nil}]

      :adapters ->
        if String.contains?(current_path, "/adapters/") do
          adapter_name = extract_adapter_name(current_path)
          base_items ++ [
            %{label: "Adapters", href: "/adapters"},
            %{label: adapter_name || page_title || "Details", href: nil}
          ]
        else
          base_items ++ [%{label: "Adapters", href: nil}]
        end

      :migrations ->
        if String.contains?(current_path, "/migrations/") do
          migration_name = extract_migration_name(current_path)
          base_items ++ [
            %{label: "Migrations", href: "/migrations"},
            %{label: migration_name || page_title || "Details", href: nil}
          ]
        else
          base_items ++ [%{label: "Migrations", href: nil}]
        end

      :system ->
        section = extract_system_section(current_path)
        base_items ++ [
          %{label: "System Health", href: "/system/cpu"},
          %{label: String.capitalize(section || "Overview"), href: nil}
        ]

      :analytics ->
        section = extract_analytics_section(current_path)
        base_items ++ [
          %{label: "Analytics", href: "/analytics/operations"},
          %{label: String.capitalize(section || "Overview"), href: nil}
        ]

      :ai_assistant ->
        base_items ++ [%{label: "AI Assistant", href: nil}]

      _ ->
        base_items ++ [%{label: page_title || "Page", href: nil}]
    end
  end

  defp extract_adapter_name(path) do
    case String.split(path, "/") do
      ["", "adapters", id | _] when id != "" -> String.capitalize(id)
      _ -> nil
    end
  end

  defp extract_migration_name(path) do
    case String.split(path, "/") do
      ["", "migrations", id | _] when id != "" -> String.capitalize(id)
      _ -> nil
    end
  end

  defp extract_system_section(path) do
    case String.split(path, "/") do
      ["", "system", section | _] when section != "" -> section
      _ -> "overview"
    end
  end

  defp extract_analytics_section(path) do
    case String.split(path, "/") do
      ["", "analytics", section | _] when section != "" -> section
      _ -> "overview"
    end
  end
end