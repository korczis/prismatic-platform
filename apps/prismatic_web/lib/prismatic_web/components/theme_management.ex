defmodule PrismaticWeb.Components.ThemeManagement do
  @moduledoc """
  Comprehensive theme management system for the Prismatic Web interface.

  This module provides advanced dark mode functionality and theme management capabilities
  that go beyond basic light/dark toggle, including:
  - System theme detection and automatic switching
  - Theme persistence across sessions
  - Advanced theme customization options
  - Accessibility features for theme switching
  - Integration with Flowbite design system

  Built with modern web standards and best practices for user experience.
  """

  use PrismaticWeb, :html

  @doc """
  Renders an advanced theme toggle with system detection and accessibility features.

  This enhanced toggle includes:
  - Automatic system theme detection
  - Smooth transitions between themes
  - Accessibility labels and keyboard support
  - Visual feedback for current theme state
  - Integration with localStorage for persistence

  ## Examples

      <.advanced_theme_toggle id="main-theme-toggle" />

  ## Attributes

    * `id` (string) - Unique identifier for the toggle button
    * `class` (string) - Additional CSS classes for customization
    * `show_label` (boolean) - Whether to show text label (default: false)
    * `size` (atom) - Size variant (:sm, :md, :lg) (default: :md)
  """
  attr :id, :string, required: true
  attr :class, :string, default: ""
  attr :show_label, :boolean, default: false
  attr :size, :atom, default: :md, values: [:sm, :md, :lg]

  @spec advanced_theme_toggle(term()) :: term()
  def advanced_theme_toggle(assigns) do
    size_classes =
      case assigns.size do
        :sm -> "p-1.5 text-xs"
        :md -> "p-2.5 text-sm"
        :lg -> "p-3 text-base"
      end

    icon_classes =
      case assigns.size do
        :sm -> "w-4 h-4"
        :md -> "w-5 h-5"
        :lg -> "w-6 h-6"
      end

    assigns = assign(assigns, size_classes: size_classes, icon_classes: icon_classes)

    ~H"""
    <div class={["flex items-center gap-2", @class]}>
      <%= if @show_label do %>
        <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Theme</span>
      <% end %>

      <button
        id={@id}
        phx-hook="AdvancedThemeToggle"
        type="button"
        class={[
          "relative inline-flex items-center justify-center transition-all duration-200 rounded-lg",
          "text-gray-500 dark:text-gray-400",
          "hover:bg-gray-100 dark:hover:bg-gray-700",
          "focus:outline-none focus:ring-4 focus:ring-gray-200 dark:focus:ring-gray-700",
          "group",
          @size_classes
        ]}
        aria-label="Toggle theme"
        title="Toggle between light and dark themes"
      >
        <!-- Light mode icon (moon) - shown in light mode -->
        <svg
          id={"#{@id}-light-icon"}
          class={["transition-all duration-300", @icon_classes]}
          fill="currentColor"
          viewBox="0 0 20 20"
          xmlns="http://www.w3.org/2000/svg"
        >
          <path d="M17.293 13.293A8 8 0 016.707 2.707a8.001 8.001 0 1010.586 10.586z"></path>
        </svg>
        
    <!-- Dark mode icon (sun) - shown in dark mode -->
        <svg
          id={"#{@id}-dark-icon"}
          class={["hidden transition-all duration-300", @icon_classes]}
          fill="currentColor"
          viewBox="0 0 20 20"
          xmlns="http://www.w3.org/2000/svg"
        >
          <path
            d="M10 2a1 1 0 011 1v1a1 1 0 11-2 0V3a1 1 0 011-1zm4 8a4 4 0 11-8 0 4 4 0 018 0zm-.464 4.95l.707.707a1 1 0 001.414-1.414l-.707-.707a1 1 0 00-1.414 1.414zm2.12-10.607a1 1 0 010 1.414l-.706.707a1 1 0 11-1.414-1.414l.707-.707a1 1 0 011.414 0zM17 11a1 1 0 100-2h-1a1 1 0 100 2h1zm-7 4a1 1 0 011 1v1a1 1 0 11-2 0v-1a1 1 0 011-1zM5.05 6.464A1 1 0 106.465 5.05l-.708-.707a1 1 0 00-1.414 1.414l.707.707zm1.414 8.486l-.707.707a1 1 0 01-1.414-1.414l.707-.707a1 1 0 011.414 1.414zM4 11a1 1 0 100-2H3a1 1 0 000 2h1z"
            fill-rule="evenodd"
            clip-rule="evenodd"
          >
          </path>
        </svg>
        
    <!-- System theme icon (computer) - shown when system preference is active -->
        <svg
          id={"#{@id}-system-icon"}
          class={["hidden transition-all duration-300", @icon_classes]}
          fill="none"
          viewBox="0 0 24 24"
          stroke="currentColor"
          stroke-width="2"
        >
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            d="M9.75 17L9 20l-1 1h8l-1-1-.75-3M3 13h18M5 17h14a2 2 0 002-2V5a2 2 0 00-2-2H5a2 2 0 00-2 2v10a2 2 0 002 2z"
          />
        </svg>
      </button>
    </div>
    """
  end

  @doc """
  Renders a comprehensive theme settings panel with advanced options.

  This panel provides full theme customization including:
  - Theme mode selection (light, dark, system)
  - Color scheme preferences
  - Accessibility options
  - Custom theme creation tools

  ## Examples

      <.theme_settings_panel />

  ## Attributes

    * `class` (string) - Additional CSS classes for customization
    * `show_advanced` (boolean) - Whether to show advanced options (default: false)
  """
  attr :class, :string, default: ""
  attr :show_advanced, :boolean, default: false

  @spec theme_settings_panel(term()) :: term()
  def theme_settings_panel(assigns) do
    ~H"""
    <div class={[
      "bg-white dark:bg-gray-900 rounded-xl shadow-xl border border-gray-200 dark:border-gray-700 p-6",
      @class
    ]}>
      <div class="flex items-center justify-between mb-6">
        <div>
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Theme Settings</h3>
          <p class="text-sm text-gray-500 dark:text-gray-400">Customize your interface appearance</p>
        </div>
        <div class="flex items-center space-x-2">
          <.advanced_theme_toggle id="settings-theme-toggle" size={:sm} />
        </div>
      </div>
      
    <!-- Theme Mode Selection -->
      <div class="mb-6">
        <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
          Theme Mode
        </label>
        <div class="grid grid-cols-3 gap-3">
          <.theme_mode_option
            id="theme-light"
            name="theme-mode"
            value="light"
            icon="sun"
            label="Light"
            description="Always light theme"
          />
          <.theme_mode_option
            id="theme-dark"
            name="theme-mode"
            value="dark"
            icon="moon"
            label="Dark"
            description="Always dark theme"
          />
          <.theme_mode_option
            id="theme-system"
            name="theme-mode"
            value="system"
            icon="computer"
            label="System"
            description="Follow system preference"
            checked={true}
          />
        </div>
      </div>
      
    <!-- Color Scheme Preferences -->
      <div class="mb-6">
        <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
          Accent Color
        </label>
        <div class="flex flex-wrap gap-3">
          <.color_swatch color="indigo" selected={true} />
          <.color_swatch color="blue" />
          <.color_swatch color="purple" />
          <.color_swatch color="emerald" />
          <.color_swatch color="orange" />
          <.color_swatch color="red" />
        </div>
      </div>
      
    <!-- Accessibility Options -->
      <div class="mb-6">
        <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
          Accessibility
        </label>
        <div class="space-y-3">
          <.theme_checkbox
            id="reduce-motion"
            label="Reduce motion"
            description="Minimize animations and transitions"
          />
          <.theme_checkbox
            id="high-contrast"
            label="High contrast"
            description="Increase contrast for better visibility"
          />
          <.theme_checkbox
            id="large-text"
            label="Large text"
            description="Increase text size for better readability"
          />
        </div>
      </div>

      <%= if @show_advanced do %>
        <!-- Advanced Options -->
        <div class="border-t border-gray-200 dark:border-gray-700 pt-6">
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
            Advanced Options
          </label>
          <div class="space-y-4">
            <.theme_slider
              id="border-radius"
              label="Border Radius"
              min="0"
              max="16"
              value="8"
              unit="px"
            />
            <.theme_slider
              id="spacing-scale"
              label="Spacing Scale"
              min="0.8"
              max="1.4"
              step="0.1"
              value="1.0"
              unit="x"
            />
            <.theme_checkbox
              id="custom-shadows"
              label="Enhanced shadows"
              description="Use custom shadow system for depth"
              checked={true}
            />
          </div>
        </div>
        
    <!-- Theme Export/Import -->
        <div class="border-t border-gray-200 dark:border-gray-700 pt-6 mt-6">
          <div class="flex items-center justify-between">
            <div>
              <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300">Custom Themes</h4>
              <p class="text-xs text-gray-500 dark:text-gray-400">
                Export or import theme configurations
              </p>
            </div>
            <div class="flex space-x-2">
              <button
                type="button"
                class="px-3 py-1.5 text-xs font-medium text-gray-700 dark:text-gray-300 bg-gray-100 dark:bg-gray-700 hover:bg-gray-200 dark:hover:bg-gray-600 rounded-lg transition-colors duration-200"
              >
                Export
              </button>
              <button
                type="button"
                class="px-3 py-1.5 text-xs font-medium text-white bg-indigo-600 hover:bg-indigo-700 rounded-lg transition-colors duration-200"
              >
                Import
              </button>
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- Reset to Defaults -->
      <div class="border-t border-gray-200 dark:border-gray-700 pt-6 mt-6">
        <button
          type="button"
          class="w-full px-4 py-2 text-sm font-medium text-gray-700 dark:text-gray-300 bg-gray-100 dark:bg-gray-700 hover:bg-gray-200 dark:hover:bg-gray-600 rounded-lg transition-colors duration-200"
        >
          Reset to Defaults
        </button>
      </div>
    </div>
    """
  end

  # Helper components for theme settings

  attr :id, :string, required: true
  attr :name, :string, required: true
  attr :value, :string, required: true
  attr :icon, :string, required: true
  attr :label, :string, required: true
  attr :description, :string, required: true
  attr :checked, :boolean, default: false

  defp theme_mode_option(assigns) do
    ~H"""
    <label class="relative cursor-pointer">
      <input
        type="radio"
        id={@id}
        name={@name}
        value={@value}
        checked={@checked}
        class="sr-only peer"
      />
      <div class="flex flex-col items-center p-4 border-2 border-gray-200 dark:border-gray-700 rounded-lg transition-all duration-200 peer-checked:border-indigo-500 peer-checked:bg-indigo-50 dark:peer-checked:bg-indigo-900/30 hover:border-gray-300 dark:hover:border-gray-600">
        <.theme_icon icon={@icon} class="w-6 h-6 mb-2 text-gray-400 peer-checked:text-indigo-500" />
        <span class="text-sm font-medium text-gray-900 dark:text-white">{@label}</span>
        <span class="text-xs text-gray-500 dark:text-gray-400 text-center mt-1">{@description}</span>
      </div>
    </label>
    """
  end

  attr :icon, :string, required: true
  attr :class, :string, default: ""

  defp theme_icon(%{icon: "sun"} = assigns) do
    ~H"""
    <svg class={@class} fill="currentColor" viewBox="0 0 20 20">
      <path
        d="M10 2a1 1 0 011 1v1a1 1 0 11-2 0V3a1 1 0 011-1zm4 8a4 4 0 11-8 0 4 4 0 018 0zm-.464 4.95l.707.707a1 1 0 001.414-1.414l-.707-.707a1 1 0 00-1.414 1.414zm2.12-10.607a1 1 0 010 1.414l-.706.707a1 1 0 11-1.414-1.414l.707-.707a1 1 0 011.414 0zM17 11a1 1 0 100-2h-1a1 1 0 100 2h1zm-7 4a1 1 0 011 1v1a1 1 0 11-2 0v-1a1 1 0 011-1zM5.05 6.464A1 1 0 106.465 5.05l-.708-.707a1 1 0 00-1.414 1.414l.707.707zm1.414 8.486l-.707.707a1 1 0 01-1.414-1.414l.707-.707a1 1 0 011.414 1.414zM4 11a1 1 0 100-2H3a1 1 0 000 2h1z"
        fill-rule="evenodd"
        clip-rule="evenodd"
      />
    </svg>
    """
  end

  defp theme_icon(%{icon: "moon"} = assigns) do
    ~H"""
    <svg class={@class} fill="currentColor" viewBox="0 0 20 20">
      <path d="M17.293 13.293A8 8 0 016.707 2.707a8.001 8.001 0 1010.586 10.586z"></path>
    </svg>
    """
  end

  defp theme_icon(%{icon: "computer"} = assigns) do
    ~H"""
    <svg class={@class} fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        d="M9.75 17L9 20l-1 1h8l-1-1-.75-3M3 13h18M5 17h14a2 2 0 002-2V5a2 2 0 00-2-2H5a2 2 0 00-2 2v10a2 2 0 002 2z"
      />
    </svg>
    """
  end

  attr :color, :string, required: true
  attr :selected, :boolean, default: false

  defp color_swatch(assigns) do
    color_classes =
      case assigns.color do
        "indigo" -> "bg-indigo-500"
        "blue" -> "bg-blue-500"
        "purple" -> "bg-purple-500"
        "emerald" -> "bg-green-500"
        "orange" -> "bg-orange-500"
        "red" -> "bg-red-500"
        _ -> "bg-gray-500"
      end

    assigns = assign(assigns, color_classes: color_classes)

    ~H"""
    <button
      type="button"
      class={[
        "w-8 h-8 rounded-full transition-all duration-200 ring-2 ring-offset-2 dark:ring-offset-gray-900",
        @color_classes,
        if(@selected,
          do: "ring-gray-400 dark:ring-gray-500 scale-110",
          else: "ring-transparent hover:ring-gray-300 dark:hover:ring-gray-600"
        )
      ]}
      aria-label={"Select #{@color} color scheme"}
    >
      <%= if @selected do %>
        <svg class="w-4 h-4 text-white mx-auto" fill="currentColor" viewBox="0 0 20 20">
          <path
            fill-rule="evenodd"
            d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
            clip-rule="evenodd"
          >
          </path>
        </svg>
      <% end %>
    </button>
    """
  end

  attr :id, :string, required: true
  attr :label, :string, required: true
  attr :description, :string, required: true
  attr :checked, :boolean, default: false

  defp theme_checkbox(assigns) do
    ~H"""
    <label class="flex items-start space-x-3 cursor-pointer">
      <input
        type="checkbox"
        id={@id}
        checked={@checked}
        class="mt-0.5 w-4 h-4 text-indigo-600 bg-gray-100 dark:bg-gray-700 border-gray-300 dark:border-gray-600 rounded focus:ring-indigo-500 dark:focus:ring-indigo-600 focus:ring-2"
      />
      <div class="flex-1">
        <span class="text-sm font-medium text-gray-700 dark:text-gray-300">{@label}</span>
        <p class="text-xs text-gray-500 dark:text-gray-400">{@description}</p>
      </div>
    </label>
    """
  end

  attr :id, :string, required: true
  attr :label, :string, required: true
  attr :min, :string, required: true
  attr :max, :string, required: true
  attr :step, :string, default: "1"
  attr :value, :string, required: true
  attr :unit, :string, required: true

  defp theme_slider(assigns) do
    ~H"""
    <div class="space-y-2">
      <div class="flex items-center justify-between">
        <label class="text-sm font-medium text-gray-700 dark:text-gray-300">{@label}</label>
        <span class="text-sm text-gray-500 dark:text-gray-400">{@value}{@unit}</span>
      </div>
      <input
        type="range"
        id={@id}
        min={@min}
        max={@max}
        step={@step}
        value={@value}
        class="w-full h-2 bg-gray-200 dark:bg-gray-700 rounded-lg appearance-none cursor-pointer slider"
      />
    </div>
    """
  end

  @doc """
  Renders a compact theme selector dropdown for use in navigation or toolbars.

  This component provides a space-efficient way to switch themes without
  opening a full settings panel.

  ## Examples

      <.theme_dropdown id="nav-theme-dropdown" />

  ## Attributes

    * `id` (string) - Unique identifier for the dropdown
    * `placement` (string) - Dropdown placement (default: "bottom-end")
  """
  attr :id, :string, required: true
  attr :placement, :string, default: "bottom-end"

  @spec theme_dropdown(term()) :: term()
  def theme_dropdown(assigns) do
    ~H"""
    <div class="relative">
      <button
        type="button"
        id={"#{@id}-button"}
        data-dropdown-toggle={@id}
        data-dropdown-placement={@placement}
        class="flex items-center p-2.5 text-gray-500 dark:text-gray-400 hover:bg-gray-100 dark:hover:bg-gray-700 focus:outline-none focus:ring-4 focus:ring-gray-200 dark:focus:ring-gray-700 rounded-lg transition-all duration-200"
        aria-label="Theme options"
      >
        <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
          <path
            fill-rule="evenodd"
            d="M4 2a1 1 0 011 1v2.101a7.002 7.002 0 0111.601 2.566 1 1 0 11-1.885.666A5.002 5.002 0 005.999 7H9a1 1 0 010 2H4a1 1 0 01-1-1V3a1 1 0 011-1zm.008 9.057a1 1 0 011.276.61A5.002 5.002 0 0014.001 13H11a1 1 0 110-2h5a1 1 0 011 1v5a1 1 0 11-2 0v-2.101a7.002 7.002 0 01-11.601-2.566 1 1 0 01.61-1.276z"
            clip-rule="evenodd"
          >
          </path>
        </svg>
      </button>
      
    <!-- Dropdown menu -->
      <div
        id={@id}
        class="z-20 hidden bg-white divide-y divide-gray-100 rounded-xl shadow-xl w-48 dark:bg-gray-800 dark:divide-gray-600 border border-gray-200 dark:border-gray-600"
        data-popper-placement={@placement}
      >
        <div class="px-4 py-3">
          <span class="block text-sm font-semibold text-gray-900 dark:text-white">Theme</span>
        </div>
        <ul class="py-2 text-sm text-gray-700 dark:text-gray-200">
          <li>
            <button
              type="button"
              data-theme="light"
              class="flex items-center w-full px-4 py-2 hover:bg-gray-100 dark:hover:bg-gray-600 transition-colors duration-200"
            >
              <svg class="w-4 h-4 mr-3 text-yellow-500" fill="currentColor" viewBox="0 0 20 20">
                <path
                  d="M10 2a1 1 0 011 1v1a1 1 0 11-2 0V3a1 1 0 011-1zm4 8a4 4 0 11-8 0 4 4 0 018 0zm-.464 4.95l.707.707a1 1 0 001.414-1.414l-.707-.707a1 1 0 00-1.414 1.414zm2.12-10.607a1 1 0 010 1.414l-.706.707a1 1 0 11-1.414-1.414l.707-.707a1 1 0 011.414 0zM17 11a1 1 0 100-2h-1a1 1 0 100 2h1zm-7 4a1 1 0 011 1v1a1 1 0 11-2 0v-1a1 1 0 011-1zM5.05 6.464A1 1 0 106.465 5.05l-.708-.707a1 1 0 00-1.414 1.414l.707.707zm1.414 8.486l-.707.707a1 1 0 01-1.414-1.414l.707-.707a1 1 0 011.414 1.414zM4 11a1 1 0 100-2H3a1 1 0 000 2h1z"
                  fill-rule="evenodd"
                  clip-rule="evenodd"
                />
              </svg>
              Light Theme
            </button>
          </li>
          <li>
            <button
              type="button"
              data-theme="dark"
              class="flex items-center w-full px-4 py-2 hover:bg-gray-100 dark:hover:bg-gray-600 transition-colors duration-200"
            >
              <svg class="w-4 h-4 mr-3 text-blue-500" fill="currentColor" viewBox="0 0 20 20">
                <path d="M17.293 13.293A8 8 0 016.707 2.707a8.001 8.001 0 1010.586 10.586z"></path>
              </svg>
              Dark Theme
            </button>
          </li>
          <li>
            <button
              type="button"
              data-theme="system"
              class="flex items-center w-full px-4 py-2 hover:bg-gray-100 dark:hover:bg-gray-600 transition-colors duration-200"
            >
              <svg
                class="w-4 h-4 mr-3 text-gray-500"
                fill="none"
                viewBox="0 0 24 24"
                stroke="currentColor"
                stroke-width="2"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M9.75 17L9 20l-1 1h8l-1-1-.75-3M3 13h18M5 17h14a2 2 0 002-2V5a2 2 0 00-2-2H5a2 2 0 00-2 2v10a2 2 0 002 2z"
                />
              </svg>
              System Default
            </button>
          </li>
        </ul>
        <div class="py-1">
          <button
            type="button"
            class="flex items-center w-full px-4 py-2 text-sm text-gray-700 hover:bg-gray-100 dark:text-gray-200 dark:hover:bg-gray-600 transition-colors duration-200"
          >
            <svg class="w-4 h-4 mr-3 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M11.49 3.17c-.38-1.56-2.6-1.56-2.98 0a1.532 1.532 0 01-2.286.948c-1.372-.836-2.942.734-2.106 2.106.54.886.061 2.042-.947 2.287-1.561.379-1.561 2.6 0 2.978a1.532 1.532 0 01.947 2.287c-.836 1.372.734 2.942 2.106 2.106a1.532 1.532 0 012.287.947c.379 1.561 2.6 1.561 2.978 0a1.533 1.533 0 012.287-.947c1.372.836 2.942-.734 2.106-2.106a1.533 1.533 0 01.947-2.287c1.561-.379 1.561-2.6 0-2.978a1.532 1.532 0 01-.947-2.287c.836-1.372-.734-2.942-2.106-2.106a1.532 1.532 0 01-2.287-.947zM10 13a3 3 0 100-6 3 3 0 000 6z"
                clip-rule="evenodd"
              >
              </path>
            </svg>
            Theme Settings
          </button>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders a theme preview card showing how the interface looks in different themes.

  This component is useful for theme selection interfaces and settings panels.

  ## Examples

      <.theme_preview theme="dark" />

  ## Attributes

    * `theme` (string) - Theme to preview (light, dark, system)
    * `class` (string) - Additional CSS classes
    * `interactive` (boolean) - Whether the preview is clickable (default: true)
  """
  attr :theme, :string, required: true, values: ["light", "dark", "system"]
  attr :class, :string, default: ""
  attr :interactive, :boolean, default: true

  @spec theme_preview(term()) :: term()
  def theme_preview(assigns) do
    theme_classes =
      case assigns.theme do
        "light" -> "bg-white border-gray-200"
        "dark" -> "bg-gray-900 border-gray-700"
        "system" -> "bg-gradient-to-br from-white to-gray-900 border-gray-400"
      end

    text_classes =
      case assigns.theme do
        "light" -> "text-gray-900"
        "dark" -> "text-white"
        "system" -> "text-gray-700"
      end

    assigns = assign(assigns, theme_classes: theme_classes, text_classes: text_classes)

    ~H"""
    <div class={[
      "relative rounded-lg border-2 transition-all duration-200 p-4",
      @theme_classes,
      if(@interactive, do: "cursor-pointer hover:scale-105 hover:shadow-lg", else: ""),
      @class
    ]}>
      <!-- Mini interface preview -->
      <div class="space-y-2">
        <!-- Header -->
        <div class="flex items-center justify-between">
          <div class={[
            "w-16 h-2 rounded",
            if(@theme == "dark", do: "bg-gray-700", else: "bg-gray-200")
          ]}>
          </div>
          <div class={[
            "w-6 h-6 rounded-full",
            if(@theme == "dark", do: "bg-indigo-400", else: "bg-indigo-500")
          ]}>
          </div>
        </div>
        
    <!-- Content area -->
        <div class="space-y-1">
          <div class={[
            "w-full h-1.5 rounded",
            if(@theme == "dark", do: "bg-gray-700", else: "bg-gray-200")
          ]}>
          </div>
          <div class={[
            "w-3/4 h-1.5 rounded",
            if(@theme == "dark", do: "bg-gray-800", else: "bg-gray-100")
          ]}>
          </div>
          <div class={[
            "w-1/2 h-1.5 rounded",
            if(@theme == "dark", do: "bg-gray-700", else: "bg-gray-200")
          ]}>
          </div>
        </div>
        
    <!-- Theme label -->
        <div class="pt-2">
          <span class={["text-xs font-medium capitalize", @text_classes]}>{@theme}</span>
        </div>
      </div>
      
    <!-- Selection indicator -->
      <%= if @interactive do %>
        <div class="absolute top-2 right-2">
          <div class={[
            "w-3 h-3 rounded-full border-2",
            if(@theme == "dark", do: "border-gray-600", else: "border-gray-300")
          ]}>
          </div>
        </div>
      <% end %>
    </div>
    """
  end
end
