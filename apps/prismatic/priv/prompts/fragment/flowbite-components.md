+++
title = "Enhanced Flowbite Component Patterns"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "elixir"]
source = ".claude/fragments"
source_file = ".claude/fragments/flowbite-components.md"
provider = "any"
variables = ["company_name", "customization_notes", "czech_entity_ico", "integration_target", "ip_address", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 6855
use_cases = ["Code snippet integration", "Reusable component", "Data visualization", "Elixir module generation", "Test pattern reference"]
related_prompts = ["development-coordination-patterns", "chart-patterns", "tactical-communication-protocols", "typography-ux-patterns", "cross-pollination-matrix"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

Advanced Flowbite design system patterns for world-class Phoenix LiveView interfaces with
professional styling, dark mode support, and mobile-first responsiveness.

## Professional Dashboard Foundation

### Design System Variables

```css
/* Professional Color Palette */
:root {
  /* Primary Brand Colors */
  --primary-50: #eff6ff;
  --primary-100: #dbeafe;
  --primary-500: #3b82f6;
  --primary-600: #2563eb;
  --primary-700: #1d4ed8;
  --primary-800: #1e40af;
  --primary-900: #1e3a8a;

  /* Neutral Grays */
  --gray-25: #fcfcfd;
  --gray-50: #f9fafb;
  --gray-100: #f3f4f6;
  --gray-200: #e5e7eb;
  --gray-300: #d1d5db;
  --gray-400: #9ca3af;
  --gray-500: #6b7280;
  --gray-600: #4b5563;
  --gray-700: #374151;
  --gray-800: #1f2937;
  --gray-900: #111827;
  --gray-950: #030712;

  /* Status Colors */
  --success-50: #ecfdf5;
  --success-500: #10b981;
  --success-600: #059669;
  --error-50: #fef2f2;
  --error-500: #ef4444;
  --error-600: #dc2626;
  --warning-50: #fffbeb;
  --warning-500: #f59e0b;
  --warning-600: #d97706;

  /* Professional Shadows */
  --shadow-xs: 0 1px 2px 0 rgba(0, 0, 0, 0.05);
  --shadow-sm: 0 1px 3px 0 rgba(0, 0, 0, 0.1), 0 1px 2px 0 rgba(0, 0, 0, 0.06);
  --shadow-md: 0 4px 6px -1px rgba(0, 0, 0, 0.1), 0 2px 4px -1px rgba(0, 0, 0, 0.06);
  --shadow-lg: 0 10px 15px -3px rgba(0, 0, 0, 0.1), 0 4px 6px -2px rgba(0, 0, 0, 0.05);
  --shadow-xl: 0 20px 25px -5px rgba(0, 0, 0, 0.1), 0 10px 10px -5px rgba(0, 0, 0, 0.04);

  /* Typography */
  --font-weight-normal: 400;
  --font-weight-medium: 500;
  --font-weight-semibold: 600;
  --font-weight-bold: 700;
}

/* Dark mode overrides */
.dark {
  --gray-50: #1f2937;
  --gray-100: #374151;
  --gray-200: #4b5563;
  --gray-300: #6b7280;
  --gray-800: #f9fafb;
  --gray-900: #f3f4f6;
}
```

## Advanced Card Components

### Professional Dashboard Card

```heex
<!-- Executive Dashboard Card -->
<div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 overflow-hidden transition-all duration-200 hover:shadow-md hover:border-gray-300 dark:hover:border-gray-600">
  <!-- Card Header with Gradient -->
  <div class="bg-gradient-to-r from-primary-500 to-primary-600 px-6 py-4">
    <div class="flex items-center justify-between">
      <div class="flex items-center space-x-3">
        <div class="p-2 bg-white/20 rounded-lg">
          <Heroicons.chart_bar_icon class="w-5 h-5 text-white" />
        </div>
        <div>
          <h3 class="text-lg font-semibold text-white">
            <%= @title %>
          </h3>
          <p class="text-primary-100 text-sm">
            <%= @subtitle %>
          </p>
        </div>
      </div>
      <div class="flex items-center space-x-2">
        <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-white/20 text-white">
          <%= @status %>
        </span>
        <button class="p-1 hover:bg-white/20 rounded-lg transition-colors">
          <Heroicons.ellipsis_horizontal_icon class="w-5 h-5 text-white" />
        </button>
      </div>
    </div>
  </div>

  <!-- Card Content -->
  <div class="p-6">
    <!-- Metric Display -->
    <div class="flex items-baseline space-x-2 mb-4">
      <span class="text-3xl font-bold text-gray-900 dark:text-white">
        <%= @primary_metric %>
      </span>
      <span class="text-sm text-gray-500 dark:text-gray-400">
        <%= @metric_unit %>
      </span>
      <div class={"inline-flex items-center px-2 py-1 rounded-full text-xs font-medium #{trend_color_class(@trend)}"}>
        <%= if @trend > 0 do %>
          <Heroicons.arrow_trending_up_icon class="w-3 h-3 mr-1" />
          +<%= @trend %>%
        <% else %>
          <Heroicons.arrow_trending_down_icon class="w-3 h-3 mr-1" />
          <%= @trend %>%
        <% end %>
      </div>
    </div>

    <!-- Chart Container -->
    <div class="h-40 mb-4">
      <canvas
        id={"chart-#{@chart_id}"}
        class="w-full h-full"
        phx-hook="ProfessionalChart"
        data-chart-type={@chart_type}
        data-chart-config={Jason.encode!(@chart_config)}
      ></canvas>
    </div>

    <!-- Action Buttons -->
    <div class="flex items-center justify-between pt-4 border-t border-gray-200 dark:border-gray-600">
      <button
        phx-click="view_details"
        phx-value-metric={@metric_id}
        class="inline-flex items-center px-3 py-2 text-sm font-medium text-primary-600 hover:text-primary-700 dark:text-primary-400 dark:hover:text-primary-300"
      >
        View Details
        <Heroicons.arrow_right_icon class="w-4 h-4 ml-1" />
      </button>
      <div class="flex space-x-2">
        <button
          phx-click="export_data"
          phx-value-chart-id={@chart_id}
          phx-value-format="csv"
          class="p-2 text-gray-400 hover:text-gray-600 dark:hover:text-gray-300 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-700 transition-colors"
          title="Export CSV"
        >
          <Heroicons.arrow_down_tray_icon class="w-4 h-4" />
        </button>
        <button
          phx-click="refresh_data"
          phx-value-chart-id={@chart_id}
          class="p-2 text-gray-400 hover:text-gray-600 dark:hover:text-gray-300 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-700 transition-colors"
          title="Refresh"
        >
          <Heroicons.arrow_path_icon class="w-4 h-4" />
        </button>
      </div>
    </div>
  </div>
</div>
```

### KPI Metric Card

```heex
<!-- Key Performance Indicator Card -->
<div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6 hover:shadow-md transition-shadow duration-200">
  <div class="flex items-center justify-between">
    <div class="flex items-center space-x-3">
      <div class={"p-3 rounded-lg #{kpi_icon_bg_class(@kpi_type)}"}>
        <%= render_kpi_icon(@kpi_type) %>
      </div>
      <div>
        <p class="text-sm font-medium text-gray-600 dark:text-gray-300">
          <%= @kpi_name %>
        </p>
        <p class="text-2xl font-bold text-gray-900 dark:text-white">
          <%= @kpi_value %>
        </p>
      </div>
    </div>
    <div class="text-right">
      <div class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-sm font-medium #{kpi_trend_class(@change_percentage)}"}>
        <%= if @change_percentage >= 0 do %>
          <Heroicons.arrow_up_icon class="w-4 h-4 mr-1" />
        <% else %>
          <Heroicons.arrow_down_icon class="w-4 h-4 mr-1" />
        <% end %>
        <%= abs(@change_percentage) %>%
      </div>
      <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">
        vs. last period
      </p>
    </div>
  </div>

  <!-- Mini trend chart -->
  <%= if @show_trend_chart do %>
    <div class="mt-4 h-12">
      <canvas
        id={"mini-chart-#{@kpi_id}"}
        class="w-full h-full"
        phx-hook="MiniChart"
        data-chart-data={Jason.encode!(@trend_data)}
        data-trend-color={kpi_trend_color(@change_percentage)}
      ></canvas>
    </div>
  <% end %>
</div>
```

## Professional Navigation Components

### Auto-Breadcrumb Navigation

```heex
<!-- Intelligent Breadcrumb Navigation -->
<nav class="flex mb-6" aria-label="Breadcrumb">
  <ol class="inline-flex items-center space-x-1 md:space-x-3">
    <%= for {crumb, index} <- Enum.with_index(@breadcrumbs) do %>
      <li class="inline-flex items-center">
        <%= if index > 0 do %>
          <Heroicons.chevron_right_icon class="w-5 h-5 text-gray-400 mx-2" />
        <% end %>
        <%= if crumb.current do %>
          <span class="ml-1 text-sm font-medium text-gray-500 dark:text-gray-300 md:ml-2">
            <%= crumb.label %>
          </span>
        <% else %>
          <.link
            navigate={crumb.path}
            class="inline-flex items-center text-sm font-medium text-gray-700 hover:text-primary-600 dark:text-gray-300 dark:hover:text-primary-400"
          >
            <%= if index == 0 do %>
              <Heroicons.home_icon class="w-4 h-4 mr-2" />
            <% end %>
            <%= crumb.label %>
          </.link>
        <% end %>
      </li>
    <% end %>
  </ol>
</nav>
```

### Professional Sidebar Navigation

```heex
<!-- Professional Sidebar with Active States -->
<aside class="fixed inset-y-0 left-0 z-50 w-64 bg-white dark:bg-gray-800 border-r border-gray-200 dark:border-gray-700 transform transition-transform duration-300 ease-in-out lg:translate-x-0 lg:static lg:inset-0">
  <!-- Sidebar Header -->
  <div class="flex items-center justify-between h-16 px-4 border-b border-gray-200 dark:border-gray-700">
    <div class="flex items-center space-x-3">
      <div class="flex-shrink-0">
        <div class="w-8 h-8 bg-gradient-to-br from-primary-500 to-primary-600 rounded-lg flex items-center justify-center">
          <span class="text-white font-bold text-sm">P</span>
        </div>
      </div>
      <div class="flex-1 min-w-0">
        <h1 class="text-lg font-semibold text-gray-900 dark:text-white truncate">
          Prismatic
        </h1>
        <p class="text-xs text-gray-500 dark:text-gray-400">
          Storage Platform
        </p>
      </div>
    </div>
    <button
      phx-click="toggle_sidebar"
      class="lg:hidden p-2 rounded-lg text-gray-500 hover:text-gray-700 hover:bg-gray-100 dark:text-gray-400 dark:hover:text-gray-200 dark:hover:bg-gray-700"
    >
      <Heroicons.x_mark_icon class="w-5 h-5" />
    </button>
  </div>

  <!-- Navigation Menu -->
  <nav class="flex-1 p-4 space-y-2 overflow-y-auto">
    <%= for section <- @navigation_sections do %>
      <!-- Section Header -->
      <div class="px-3 py-2 text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wider">
        <%= section.title %>
      </div>

      <!-- Section Items -->
      <%= for item <- section.items do %>
        <.link
          navigate={item.path}
          class={nav_item_class(@current_page, item.page)}
        >
          <div class="flex items-center px-3 py-2 rounded-lg transition-all duration-200">
            <item.icon class="w-5 h-5 mr-3 flex-shrink-0" />
            <span class="flex-1 font-medium truncate">
              <%= item.label %>
            </span>
            <%= if item.badge do %>
              <span class="inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium bg-primary-100 text-primary-700 dark:bg-primary-900 dark:text-primary-300">
                <%= item.badge %>
              </span>
            <% end %>
            <%= if item.has_submenu do %>
              <Heroicons.chevron_right_icon class="w-4 h-4 ml-2 transition-transform duration-200" />
            <% end %>
          </div>
        </.link>
      <% end %>
    <% end %>
  </nav>

  <!-- Sidebar Footer -->
  <div class="p-4 border-t border-gray-200 dark:border-gray-700">
    <div class="flex items-center space-x-3">
      <div class="flex-shrink-0">
        <div class="w-8 h-8 bg-gray-300 dark:bg-gray-600 rounded-full flex items-center justify-center">
          <Heroicons.user_icon class="w-5 h-5 text-gray-600 dark:text-gray-300" />
        </div>
      </div>
      <div class="flex-1 min-w-0">
        <p class="text-sm font-medium text-gray-900 dark:text-white truncate">
          <%= @current_user.name %>
        </p>
        <p class="text-xs text-gray-500 dark:text-gray-400 truncate">
          <%= @current_user.role %>
        </p>
      </div>
      <button
        phx-click="toggle_user_menu"
        class="p-1 rounded-lg text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
      >
        <Heroicons.ellipsis_vertical_icon class="w-4 h-4" />
      </button>
    </div>
  </div>
</aside>
```

## Advanced Form Components

### Professional Form with Real-time Validation

```heex
<!-- Advanced Form Component -->
<div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
  <!-- Form Header -->
  <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
    <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
      <%= @form_title %>
    </h3>
    <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
      <%= @form_description %>
    </p>
  </div>

  <!-- Form Content -->
  <.form
    for={@form}
    phx-change="validate"
    phx-submit="save"
    class="p-6 space-y-6"
  >
    <!-- Input Field with Enhanced Styling -->
    <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
      <div class="space-y-2">
        <.label for="name" class="block text-sm font-medium text-gray-700 dark:text-gray-300">
          Adapter Name
          <span class="text-red-500">*</span>
        </.label>
        <.input
          field={@form[:name]}
          type="text"
          placeholder="Enter adapter name"
          class="block w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg shadow-sm placeholder-gray-400 focus:outline-none focus:ring-2 focus:ring-primary-500 focus:border-primary-500 dark:bg-gray-700 dark:text-white dark:placeholder-gray-500 sm:text-sm transition-colors duration-200"
          phx-debounce="300"
        />
        <.error for={@form[:name]} class="mt-1 text-sm text-red-600 dark:text-red-400" />
        <%= if @form[:name].valid? do %>
          <p class="mt-1 text-sm text-green-600 dark:text-green-400 flex items-center">
            <Heroicons.check_circle_icon class="w-4 h-4 mr-1" />
            Name is available
          </p>
        <% end %>
      </div>

      <!-- Select Field with Custom Styling -->
      <div class="space-y-2">
        <.label for="type" class="block text-sm font-medium text-gray-700 dark:text-gray-300">
          Adapter Type
          <span class="text-red-500">*</span>
        </.label>
        <.input
          field={@form[:type]}
          type="select"
          options={@adapter_types}
          class="block w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg shadow-sm focus:outline-none focus:ring-2 focus:ring-primary-500 focus:border-primary-500 dark:bg-gray-700 dark:text-white sm:text-sm transition-colors duration-200"
        />
        <.error for={@form[:type]} class="mt-1 text-sm text-red-600 dark:text-red-400" />
      </div>
    </div>

    <!-- Advanced Configuration Section -->
    <div class="space-y-4">
      <div class="flex items-center justify-between">
        <h4 class="text-md font-medium text-gray-900 dark:text-white">
          Configuration
        </h4>
        <button
          type="button"
          phx-click="toggle_advanced_config"
          class="text-sm text-primary-600 hover:text-primary-700 dark:text-primary-400 dark:hover:text-primary-300"
        >
          <%= if @show_advanced_config, do: "Hide", else: "Show" %> Advanced
        </button>
      </div>

      <!-- JSON Configuration Editor -->
      <div class="space-y-2">
        <.label for="config" class="block text-sm font-medium text-gray-700 dark:text-gray-300">
          Configuration (JSON)
        </.label>
        <.input
          field={@form[:config]}
          type="textarea"
          rows="6"
          placeholder='{\n  "host": "localhost",\n  "port": 5432\n}'
          class="block w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg shadow-sm placeholder-gray-400 focus:outline-none focus:ring-2 focus:ring-primary-500 focus:border-primary-500 dark:bg-gray-700 dark:text-white dark:placeholder-gray-500 sm:text-sm font-mono transition-colors duration-200"
          phx-hook="JSONEditor"
        />
        <.error for={@form[:config]} class="mt-1 text-sm text-red-600 dark:text-red-400" />
        <%= if @config_valid do %>
          <p class="mt-1 text-sm text-green-600 dark:text-green-400 flex items-center">
            <Heroicons.check_circle_icon class="w-4 h-4 mr-1" />
            Valid JSON configuration
          </p>
        <% end %>
      </div>
    </div>

    <!-- Form Actions -->
    <div class="flex items-center justify-between pt-6 border-t border-gray-200 dark:border-gray-700">
      <button
        type="button"
        phx-click="cancel"
        class="inline-flex justify-center px-4 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg shadow-sm hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-primary-500 dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-600 transition-colors duration-200"
      >
        Cancel
      </button>
      <div class="flex space-x-3">
        <button
          type="button"
          phx-click="test_connection"
          disabled={!@form_valid}
          class="inline-flex justify-center px-4 py-2 text-sm font-medium text-primary-700 bg-primary-100 border border-transparent rounded-lg hover:bg-primary-200 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-primary-500 disabled:opacity-50 disabled:cursor-not-allowed dark:bg-primary-900 dark:text-primary-300 dark:hover:bg-primary-800 transition-colors duration-200"
        >
          <Heroicons.wifi_icon class="w-4 h-4 mr-2" />
          Test Connection
        </button>
        <button
          type="submit"
          disabled={!@form_valid}
          class="inline-flex justify-center px-4 py-2 text-sm font-medium text-white bg-primary-600 border border-transparent rounded-lg shadow-sm hover:bg-primary-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-primary-500 disabled:opacity-50 disabled:cursor-not-allowed transition-colors duration-200"
        >
          <%= if @form_submitting do %>
            <svg class="w-4 h-4 mr-2 animate-spin" fill="none" viewBox="0 0 24 24">
              <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
              <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"></path>
            </svg>
            Creating...
          <% else %>
            Create Adapter
          <% end %>
        </button>
      </div>
    </div>
  </.form>
</div>
```

## Modal and Overlay Components

### Professional Modal with Animation

```heex
<!-- Professional Modal Component -->
<div
  id="professional-modal"
  class={if @show_modal, do: "fixed inset-0 z-50 overflow-y-auto", else: "hidden"}
  phx-click-away="close_modal"
  phx-window-keydown="close_modal"
  phx-key="escape"
>
  <!-- Backdrop -->
  <div class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity duration-300 ease-out"></div>

  <!-- Modal Container -->
  <div class="flex items-center justify-center min-h-full p-4 text-center sm:p-0">
    <div class="relative inline-block w-full max-w-lg px-4 pt-5 pb-4 overflow-hidden text-left align-bottom transition-all transform bg-white dark:bg-gray-800 rounded-lg shadow-xl sm:my-8 sm:w-full sm:max-w-lg sm:p-6 sm:align-middle">
      <!-- Modal Header -->
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-lg font-medium leading-6 text-gray-900 dark:text-white">
          <%= @modal_title %>
        </h3>
        <button
          phx-click="close_modal"
          class="p-1 text-gray-400 hover:text-gray-600 dark:hover:text-gray-300 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-700 transition-colors"
        >
          <Heroicons.x_mark_icon class="w-5 h-5" />
        </button>
      </div>

      <!-- Modal Content -->
      <div class="mb-6">
        <%= render_slot(@inner_block) %>
      </div>

      <!-- Modal Actions -->
      <div class="flex flex-col-reverse sm:flex-row sm:justify-end sm:space-x-3 space-y-3 space-y-reverse sm:space-y-0">
        <button
          phx-click="close_modal"
          class="inline-flex justify-center w-full px-4 py-2 text-base font-medium text-gray-700 bg-white border border-gray-300 rounded-lg shadow-sm hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-primary-500 sm:w-auto sm:text-sm dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-600"
        >
          Cancel
        </button>
        <button
          phx-click={@confirm_action}
          class="inline-flex justify-center w-full px-4 py-2 text-base font-medium text-white bg-primary-600 border border-transparent rounded-lg shadow-sm hover:bg-primary-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-primary-500 sm:w-auto sm:text-sm"
        >
          <%= @confirm_text %>
        </button>
      </div>
    </div>
  </div>
</div>
```

## Status and Alert Components

### Professional Alert System

```heex
<!-- Alert Component with Auto-dismiss -->
<div
  :if={@flash}
  id="alert-container"
  class="fixed top-4 right-4 z-50 space-y-2"
  phx-hook="AutoDismissAlert"
>
  <%= for {type, message} <- @flash do %>
    <div class={alert_class(type) <> " transform transition-all duration-500 ease-out"}>
      <div class="flex items-start">
        <div class="flex-shrink-0">
          <%= render_alert_icon(type) %>
        </div>
        <div class="ml-3 flex-1">
          <p class="text-sm font-medium">
            <%= message %>
          </p>
        </div>
        <div class="ml-4 flex-shrink-0">
          <button
            phx-click="dismiss_alert"
            phx-value-type={type}
            class="inline-flex text-gray-400 hover:text-gray-600 focus:outline-none"
          >
            <Heroicons.x_mark_icon class="w-4 h-4" />
          </button>
        </div>
      </div>
    </div>
  <% end %>
</div>
```

## Mobile-Responsive Patterns

### Mobile-First Card Layout

```heex
<!-- Responsive Card Grid -->
<div class="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4">
  <%= for card <- @cards do %>
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-4 sm:p-6 hover:shadow-md transition-shadow duration-200">
      <!-- Mobile-optimized content -->
      <div class="flex items-center justify-between mb-3">
        <h3 class="text-sm sm:text-base font-medium text-gray-900 dark:text-white truncate">
          <%= card.title %>
        </h3>
        <span class={"inline-flex items-center px-2 py-1 rounded-full text-xs font-medium #{status_class(card.status)}"}>
          <%= card.status %>
        </span>
      </div>

      <!-- Responsive metric display -->
      <div class="text-xl sm:text-2xl font-bold text-gray-900 dark:text-white mb-2">
        <%= card.value %>
      </div>

      <!-- Mobile-friendly actions -->
      <div class="flex space-x-2">
        <button class="flex-1 px-3 py-2 text-xs sm:text-sm font-medium text-primary-600 hover:text-primary-700 dark:text-primary-400 bg-primary-50 dark:bg-primary-900/20 rounded-lg hover:bg-primary-100 dark:hover:bg-primary-900/30 transition-colors">
          View
        </button>
        <button class="px-3 py-2 text-xs sm:text-sm font-medium text-gray-600 hover:text-gray-700 dark:text-gray-400 bg-gray-50 dark:bg-gray-700 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-600 transition-colors">
          <Heroicons.ellipsis_horizontal_icon class="w-4 h-4" />
        </button>
      </div>
    </div>
  <% end %>
</div>
```

## Dark Mode Implementation

### Dark Mode Toggle Component

```heex
<!-- Professional Dark Mode Toggle -->
<button
  phx-click="toggle_dark_mode"
  class="relative inline-flex h-6 w-11 flex-shrink-0 cursor-pointer rounded-full border-2 border-transparent bg-gray-200 transition-colors duration-200 ease-in-out focus:outline-none focus:ring-2 focus:ring-primary-500 focus:ring-offset-2 dark:bg-gray-600"
  role="switch"
  aria-checked={@dark_mode}
  aria-label="Toggle dark mode"
>
  <span
    class={if @dark_mode,
      do: "translate-x-5 bg-gray-800",
      else: "translate-x-0 bg-white"
    <> " pointer-events-none relative inline-block h-5 w-5 transform rounded-full shadow ring-0 transition duration-200 ease-in-out"}
  >
    <span class={if @dark_mode, do: "opacity-0 duration-100 ease-out", else: "opacity-100 duration-200 ease-in" <> " absolute inset-0 flex h-full w-full items-center justify-center transition-opacity"}>
      <Heroicons.sun_icon class="h-3 w-3 text-gray-400" />
    </span>
    <span class={if @dark_mode, do: "opacity-100 duration-200 ease-in", else: "opacity-0 duration-100 ease-out" <> " absolute inset-0 flex h-full w-full items-center justify-center transition-opacity"}>
      <Heroicons.moon_icon class="h-3 w-3 text-white" />
    </span>
  </span>
</button>
```

## Helper Functions

```elixir
# Component Helper Functions
defmodule MyAppWeb.ComponentHelpers do
  def trend_color_class(trend) when trend > 0, do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  def trend_color_class(trend) when trend < 0, do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  def trend_color_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  def nav_item_class(current_page, item_page) when current_page == item_page do
    "text-primary-600 bg-primary-50 dark:text-primary-400 dark:bg-primary-900/20 border-l-4 border-primary-600"
  end

  def nav_item_class(_, _) do
    "text-gray-700 hover:text-primary-600 hover:bg-gray-50 dark:text-gray-300 dark:hover:text-primary-400 dark:hover:bg-gray-700/50"
  end

  def kpi_icon_bg_class("revenue"), do: "bg-green-100 dark:bg-green-900"
  def kpi_icon_bg_class("users"), do: "bg-blue-100 dark:bg-blue-900"
  def kpi_icon_bg_class("performance"), do: "bg-purple-100 dark:bg-purple-900"
  def kpi_icon_bg_class(_), do: "bg-gray-100 dark:bg-gray-900"

  def alert_class("info"), do: "bg-blue-50 border border-blue-200 text-blue-800 dark:bg-blue-900/20 dark:border-blue-800 dark:text-blue-300"
  def alert_class("success"), do: "bg-green-50 border border-green-200 text-green-800 dark:bg-green-900/20 dark:border-green-800 dark:text-green-300"
  def alert_class("warning"), do: "bg-yellow-50 border border-yellow-200 text-yellow-800 dark:bg-yellow-900/20 dark:border-yellow-800 dark:text-yellow-300"
  def alert_class("error"), do: "bg-red-50 border border-red-200 text-red-800 dark:bg-red-900/20 dark:border-red-800 dark:text-red-300"
end
```

This enhanced Flowbite components fragment provides world-class UI patterns with:

1. **Professional design system** with comprehensive color palettes and typography
1. **Advanced dashboard cards** with gradients, metrics, and interactive elements
1. **Intelligent navigation** with auto-breadcrumbs and active state management
1. **Sophisticated forms** with real-time validation and JSON editing
1. **Professional modals** with animations and proper accessibility
1. **Mobile-first responsive design** with adaptive layouts
1. **Complete dark mode support** with smooth transitions
1. **Enterprise-grade status indicators** and alert systems

These components demonstrate professional-grade Flowbite implementations suitable for sophisticated
business applications.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
