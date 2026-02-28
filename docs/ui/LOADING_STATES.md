# Loading States Component Library

**Version**: 1.0.0
**Last Updated**: 2025-10-26
**Maintainer**: Web Interface Supreme
**Status**: Production-Ready

---

## Table of Contents

1. [Overview](#overview)
2. [Standard Loading State Pattern](#standard-loading-state-pattern)
3. [Spinner Components](#spinner-components)
4. [Skeleton Screens](#skeleton-screens)
5. [Progressive Enhancement](#progressive-enhancement)
6. [Accessibility](#accessibility)
7. [Real-World Examples](#real-world-examples)
8. [Best Practices](#best-practices)

---

## Overview

Loading states provide **visual feedback** during async operations, improving user experience and preventing duplicate requests. The Prismatic Platform uses **Flowbite-compatible** loading components with TailwindCSS.

### Why Loading States Matter

**User Experience**:
- Clear feedback that operation is in progress
- Prevents confusion ("did my click work?")
- Professional, polished interface

**Technical Benefits**:
- Prevents duplicate form submissions
- Disables buttons during async operations
- Reduces server load from impatient users

### Loading State Philosophy

1. **Immediate Feedback**: Show loading state within 100ms of action
2. **Granular States**: One loading state per independent operation
3. **Accessibility First**: Screen reader compatible, keyboard navigable
4. **Consistent Design**: Use Flowbite components for visual consistency

---

## Standard Loading State Pattern

### Implementation Steps

#### 1. Add Loading Assign in `mount/3`

```elixir
@impl true
def mount(_params, _session, socket) do
  {:ok,
   socket
   |> assign(:loading_data, false)
   |> assign(:loading_export, false)
   |> assign(:phase_loading, %{})  # For multiple phases
   |> load_initial_data()}
end
```

#### 2. Set Loading Before Async Operation

```elixir
@impl true
def handle_event("export_data", params, socket) do
  # Set loading state
  socket = assign(socket, :loading_export, true)

  try do
    # Perform async operation
    result = export_data(params)

    # Clear loading state on success
    {:noreply,
     socket
     |> assign(:loading_export, false)
     |> put_flash(:info, "Export completed")}
  rescue
    error ->
      # CRITICAL: Clear loading state on error too!
      {:noreply,
       socket
       |> assign(:loading_export, false)
       |> put_flash(:error, "Export failed: #{Exception.message(error)}")}
  end
end
```

#### 3. Update Template with Loading UI

```heex
<button
  id="export-button"
  phx-click="export_data"
  disabled={@loading_export}
  class={[
    "px-4 py-2 rounded-lg text-white transition-colors",
    if @loading_export do
      "bg-gray-400 cursor-not-allowed"
    else
      "bg-blue-700 hover:bg-blue-800"
    end
  ]}
>
  <%= if @loading_export do %>
    <span class="flex items-center gap-2">
      <.spinner size="sm" />
      Exporting...
    </span>
  <% else %>
    Export Data
  <% end %>
</button>
```

---

## Spinner Components

### Basic Spinner (Inline SVG)

```heex
<svg
  class="animate-spin h-5 w-5 text-white"
  xmlns="http://www.w3.org/2000/svg"
  fill="none"
  viewBox="0 0 24 24"
>
  <circle
    class="opacity-25"
    cx="12"
    cy="12"
    r="10"
    stroke="currentColor"
    stroke-width="4"
  >
  </circle>
  <path
    class="opacity-75"
    fill="currentColor"
    d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
  >
  </path>
</svg>
```

### Reusable Spinner Component

Create in `apps/prismatic_web/lib/prismatic_web/components/core_components.ex`:

```elixir
defmodule PrismaticWeb.CoreComponents do
  use Phoenix.Component

  @doc """
  Renders a loading spinner.

  ## Examples

      <.spinner />
      <.spinner size="sm" />
      <.spinner size="lg" color="blue" />
  """
  attr :size, :string, default: "md", values: ["xs", "sm", "md", "lg", "xl"]
  attr :color, :string, default: "current"
  attr :class, :string, default: ""

  def spinner(assigns) do
    assigns =
      assigns
      |> assign(:size_class, spinner_size_class(assigns.size))
      |> assign(:color_class, spinner_color_class(assigns.color))

    ~H"""
    <svg
      class={[
        "animate-spin",
        @size_class,
        @color_class,
        @class
      ]}
      xmlns="http://www.w3.org/2000/svg"
      fill="none"
      viewBox="0 0 24 24"
    >
      <circle
        class="opacity-25"
        cx="12"
        cy="12"
        r="10"
        stroke="currentColor"
        stroke-width="4"
      >
      </circle>
      <path
        class="opacity-75"
        fill="currentColor"
        d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
      >
      </path>
    </svg>
    """
  end

  defp spinner_size_class("xs"), do: "h-3 w-3"
  defp spinner_size_class("sm"), do: "h-4 w-4"
  defp spinner_size_class("md"), do: "h-5 w-5"
  defp spinner_size_class("lg"), do: "h-8 w-8"
  defp spinner_size_class("xl"), do: "h-12 w-12"

  defp spinner_color_class("current"), do: "text-current"
  defp spinner_color_class("white"), do: "text-white"
  defp spinner_color_class("blue"), do: "text-blue-600"
  defp spinner_color_class("gray"), do: "text-gray-600"
  defp spinner_color_class(color), do: "text-#{color}-600"
end
```

### Usage Examples

```heex
<!-- Small spinner in button -->
<button disabled={@loading}>
  <.spinner size="sm" /> Loading...
</button>

<!-- Large spinner for full-page loading -->
<div class="flex justify-center items-center h-screen">
  <.spinner size="xl" color="blue" />
</div>

<!-- Inline spinner with text -->
<span class="flex items-center gap-2">
  <.spinner size="sm" />
  Processing...
</span>
```

### Flowbite Spinner Variants

#### Border Spinner (Flowbite Default)

```heex
<div
  role="status"
  class="inline-block h-8 w-8 animate-spin rounded-full border-4 border-solid border-current border-r-transparent align-[-0.125em] motion-reduce:animate-[spin_1.5s_linear_infinite]"
>
  <span class="sr-only">Loading...</span>
</div>
```

#### Dots Spinner

```heex
<div class="flex items-center gap-2">
  <div class="h-2 w-2 bg-blue-600 rounded-full animate-bounce"></div>
  <div class="h-2 w-2 bg-blue-600 rounded-full animate-bounce [animation-delay:0.2s]"></div>
  <div class="h-2 w-2 bg-blue-600 rounded-full animate-bounce [animation-delay:0.4s]"></div>
</div>
```

---

## Skeleton Screens

Skeleton screens provide **content placeholders** during data loading, creating a smoother perceived performance.

### Simple Skeleton

```heex
<div class="animate-pulse">
  <div class="h-4 bg-gray-300 dark:bg-gray-700 rounded w-3/4 mb-4"></div>
  <div class="h-4 bg-gray-300 dark:bg-gray-700 rounded w-1/2 mb-4"></div>
  <div class="h-4 bg-gray-300 dark:bg-gray-700 rounded w-5/6"></div>
</div>
```

### Card Skeleton

```heex
<div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4 animate-pulse">
  <!-- Header -->
  <div class="flex items-center mb-4">
    <div class="h-12 w-12 bg-gray-300 dark:bg-gray-700 rounded-full"></div>
    <div class="ml-4 flex-1">
      <div class="h-4 bg-gray-300 dark:bg-gray-700 rounded w-1/4 mb-2"></div>
      <div class="h-3 bg-gray-300 dark:bg-gray-700 rounded w-1/3"></div>
    </div>
  </div>

  <!-- Content -->
  <div class="space-y-3">
    <div class="h-3 bg-gray-300 dark:bg-gray-700 rounded"></div>
    <div class="h-3 bg-gray-300 dark:bg-gray-700 rounded w-5/6"></div>
    <div class="h-3 bg-gray-300 dark:bg-gray-700 rounded w-4/6"></div>
  </div>
</div>
```

### Table Skeleton

```heex
<div class="animate-pulse">
  <table class="w-full text-sm text-left">
    <thead>
      <tr>
        <%= for _ <- 1..4 do %>
          <th class="px-6 py-3">
            <div class="h-4 bg-gray-300 dark:bg-gray-700 rounded w-24"></div>
          </th>
        <% end %>
      </tr>
    </thead>
    <tbody>
      <%= for _ <- 1..5 do %>
        <tr>
          <%= for _ <- 1..4 do %>
            <td class="px-6 py-4">
              <div class="h-4 bg-gray-200 dark:bg-gray-800 rounded w-32"></div>
            </td>
          <% end %>
        </tr>
      <% end %>
    </tbody>
  </table>
</div>
```

### Reusable Skeleton Component

```elixir
@doc """
Renders a skeleton loader.

## Examples

    <.skeleton type="text" />
    <.skeleton type="card" />
    <.skeleton type="table" rows={5} />
"""
attr :type, :string, default: "text", values: ["text", "card", "table", "avatar"]
attr :rows, :integer, default: 3
attr :class, :string, default: ""

def skeleton(%{type: "text"} = assigns) do
  ~H"""
  <div class={["animate-pulse space-y-3", @class]}>
    <%= for _ <- 1..@rows do %>
      <div class="h-4 bg-gray-300 dark:bg-gray-700 rounded"></div>
    <% end %>
  </div>
  """
end

def skeleton(%{type: "card"} = assigns) do
  ~H"""
  <div class={["border border-gray-200 dark:border-gray-700 rounded-lg p-4 animate-pulse", @class]}>
    <div class="h-12 w-12 bg-gray-300 dark:bg-gray-700 rounded-full mb-4"></div>
    <div class="space-y-3">
      <div class="h-4 bg-gray-300 dark:bg-gray-700 rounded"></div>
      <div class="h-4 bg-gray-300 dark:bg-gray-700 rounded w-5/6"></div>
      <div class="h-4 bg-gray-300 dark:bg-gray-700 rounded w-4/6"></div>
    </div>
  </div>
  """
end

def skeleton(%{type: "avatar"} = assigns) do
  ~H"""
  <div class="h-12 w-12 bg-gray-300 dark:bg-gray-700 rounded-full animate-pulse"></div>
  """
end
```

---

## Progressive Enhancement

### Loading State Hierarchy

Show increasingly detailed loading states as data arrives:

#### Level 1: Spinner (Immediate)

```heex
<%= if @loading_data do %>
  <div class="flex justify-center items-center h-64">
    <.spinner size="lg" color="blue" />
  </div>
<% else %>
  <!-- Show data -->
<% end %>
```

#### Level 2: Skeleton (After 200ms)

```heex
<%= cond do %>
  <% @loading_data and @loading_duration_ms < 200 -> %>
    <.spinner size="lg" />

  <% @loading_data -> %>
    <.skeleton type="table" rows={10} />

  <% true -> %>
    <!-- Show actual data -->
<% end %>
```

#### Level 3: Partial Data (Stream As Available)

```heex
<%= if @loading_data and Enum.any?(@partial_results) do %>
  <div class="space-y-4">
    <%= for item <- @partial_results do %>
      <.card data={item} />
    <% end %>
    <div class="flex justify-center">
      <.spinner size="md" /> Loading more...
    </div>
  </div>
<% end %>
```

---

## Accessibility

### Screen Reader Support

**Always include `sr-only` text** for screen readers:

```heex
<button disabled={@loading}>
  <%= if @loading do %>
    <.spinner size="sm" />
    <span class="sr-only">Loading, please wait</span>
  <% else %>
    Submit
  <% end %>
</button>
```

### ARIA Attributes

Use `aria-busy` and `aria-live` for dynamic content:

```heex
<div aria-busy={@loading_data} aria-live="polite">
  <%= if @loading_data do %>
    <.skeleton type="table" />
  <% else %>
    <table>
      <!-- Data table -->
    </table>
  <% end %>
</div>
```

### Reduced Motion Support

Respect user's motion preferences:

```heex
<div class="motion-reduce:animate-none">
  <.spinner size="lg" />
</div>
```

Or use CSS:

```css
@media (prefers-reduced-motion: reduce) {
  .animate-spin {
    animation: none;
  }
}
```

---

## Real-World Examples

### Dashboard Export Button

```heex
<button
  id="export-data-button"
  phx-click="export_data"
  phx-value-format="csv"
  disabled={@loading_export}
  class={[
    "inline-flex items-center gap-2 px-4 py-2 rounded-lg font-medium transition-colors",
    if @loading_export do
      "bg-gray-400 dark:bg-gray-600 cursor-not-allowed text-gray-100"
    else
      "bg-blue-700 hover:bg-blue-800 text-white"
    end
  ]}
>
  <%= if @loading_export do %>
    <.spinner size="sm" color="white" />
    <span>Exporting...</span>
  <% else %>
    <Heroicons.arrow_down_tray class="h-5 w-5" />
    <span>Export CSV</span>
  <% end %>
</button>
```

### Investigation Phase Buttons

```heex
<%= for phase <- ["initialization", "ingest_normalization", "linkage_analysis", "anomaly_detection"] do %>
  <button
    id={"phase-#{phase}-button"}
    phx-click="execute_phase"
    phx-value-phase={phase}
    disabled={Map.get(@phase_loading, phase, false)}
    class={[
      "px-4 py-2 rounded-lg font-medium transition-colors",
      if Map.get(@phase_loading, phase, false) do
        "bg-gray-400 cursor-not-allowed text-gray-100"
      else
        "bg-green-600 hover:bg-green-700 text-white"
      end
    ]}
  >
    <%= if Map.get(@phase_loading, phase, false) do %>
      <span class="flex items-center gap-2">
        <.spinner size="sm" color="white" />
        Executing...
      </span>
    <% else %>
      Run <%= Phoenix.Naming.humanize(phase) %>
    <% end %>
  </button>
<% end %>
```

### Agent Registry Search

```heex
<form id="search-form" phx-change="search">
  <div class="relative">
    <input
      type="text"
      name="search[query]"
      value={@search_query}
      placeholder="Search agents..."
      class="w-full px-4 py-2 pr-10 border border-gray-300 rounded-lg"
    />
    <%= if @loading_search do %>
      <div class="absolute right-3 top-1/2 transform -translate-y-1/2">
        <.spinner size="sm" color="gray" />
      </div>
    <% end %>
  </div>
</form>
```

### Full-Page Loading

```heex
<%= if @loading_page do %>
  <div class="flex flex-col justify-center items-center h-screen bg-gray-50 dark:bg-gray-900">
    <.spinner size="xl" color="blue" />
    <p class="mt-4 text-gray-600 dark:text-gray-400">Loading dashboard...</p>
  </div>
<% else %>
  <!-- Main dashboard content -->
<% end %>
```

### Inline Loading in Lists

```heex
<ul class="space-y-2">
  <%= for item <- @items do %>
    <li class="flex items-center justify-between p-4 border rounded-lg">
      <span><%= item.name %></span>
      <button
        phx-click="delete_item"
        phx-value-id={item.id}
        disabled={Map.get(@deleting, item.id, false)}
        class="text-red-600 hover:text-red-700"
      >
        <%= if Map.get(@deleting, item.id, false) do %>
          <.spinner size="xs" color="red" />
        <% else %>
          Delete
        <% end %>
      </button>
    </li>
  <% end %>
</ul>
```

---

## Best Practices

### 1. Granular Loading States

**✅ DO**: Use specific loading states per operation

```elixir
assign(:loading_export, false)
assign(:loading_refresh, false)
assign(:loading_delete, %{})  # Map of item_id => boolean
```

**❌ DON'T**: Use single global loading state

```elixir
assign(:loading, false)  # Too coarse-grained
```

### 2. Always Clear Loading States

**✅ DO**: Clear loading in ALL code paths (success, error, timeout)

```elixir
try do
  result = operation()
  {:noreply, assign(socket, :loading, false)}
rescue
  error ->
    {:noreply, assign(socket, :loading, false)}  # CRITICAL!
end
```

**❌ DON'T**: Forget error paths

```elixir
case operation() do
  {:ok, result} -> {:noreply, assign(socket, :loading, false)}
  {:error, _} -> {:noreply, socket}  # ❌ Loading still true!
end
```

### 3. Disable Buttons During Loading

**✅ DO**: Disable buttons to prevent duplicate requests

```heex
<button disabled={@loading}>Submit</button>
```

**❌ DON'T**: Leave buttons enabled

```heex
<button phx-click="submit">Submit</button>  <!-- Can be clicked multiple times -->
```

### 4. Provide Visual Feedback Immediately

**✅ DO**: Show loading state within 100ms

```elixir
def handle_event("submit", params, socket) do
  socket = assign(socket, :loading, true)  # Immediate feedback
  # ... async operation
end
```

**❌ DON'T**: Delay loading state

```elixir
def handle_event("submit", params, socket) do
  result = slow_operation()  # No feedback during operation
  {:noreply, socket}
end
```

### 5. Use Skeleton Screens for Slow Operations

**✅ DO**: Show skeleton for operations > 200ms

```heex
<%= if @loading_data do %>
  <.skeleton type="table" rows={10} />
<% else %>
  <table>...</table>
<% end %>
```

**❌ DON'T**: Show blank screen during loading

```heex
<%= unless @loading_data do %>
  <table>...</table>
<% end %>
<!-- Blank screen while loading! -->
```

### 6. Accessibility First

**✅ DO**: Include screen reader text

```heex
<.spinner size="sm" />
<span class="sr-only">Loading data, please wait</span>
```

**❌ DON'T**: Skip accessibility

```heex
<.spinner size="sm" />
<!-- No context for screen readers -->
```

---

## Summary

The **Loading States Component Library** provides:

✅ **Consistent Patterns**: Standard loading state assigns and templates
✅ **Flowbite Compatible**: Spinners and skeletons match design system
✅ **Accessible**: Screen reader support and ARIA attributes
✅ **Performant**: Minimal overhead, efficient DOM updates
✅ **Production-Tested**: Based on real implementations (Routes 5, 9, 12)

**Related Documentation**:
- [Alpine-Mycelial Integration Guide](../MYCELIAL_INTEGRATION.md)
- [Telemetry Event Schema](../telemetry/EVENT_SCHEMA.md)
- [PubSub Topic Conventions](../pubsub/TOPIC_CONVENTIONS.md)
- [Blackboard Integration Patterns](../blackboard/INTEGRATION_PATTERNS.md)

---

**Generated**: 2025-10-26
**Maintainer**: Web Interface Supreme
**Version**: 1.0.0
**License**: Internal Use Only - Prismatic Platform

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
