defmodule PrismaticWeb.DevTools.Coverage.ModuleLive do
  @moduledoc """
  LiveView for line-level coverage of a specific module.

  Shows which lines are covered/uncovered with source code highlighting.
  """

  use PrismaticWeb, :live_view

  @impl Phoenix.LiveView
  def mount(%{"app" => app_name, "module" => module_name}, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Coverage: #{module_name}")
      |> assign(:app_name, app_name)
      |> assign(:module_name, module_name)
      |> assign(:lines, [])
      |> assign(:coverage_percentage, 0.0)

    {:ok, socket}
  end

  @impl Phoenix.LiveView
  def render(assigns) do
    ~H"""
    <div class="container mx-auto px-4 py-8">
      <h1 class="text-2xl font-bold mb-6">
        <%= @module_name %>
        <span class="text-sm font-normal text-gray-500">(<%= @app_name %>)</span>
      </h1>

      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 mb-6">
        <div class="flex items-center justify-between">
          <p class="text-xl">Coverage: <span class="font-bold text-blue-600"><%= @coverage_percentage %>%</span></p>
          <.link navigate={~p"/dev/coverage/#{@app_name}"} class="text-blue-600 hover:underline">
            Back to <%= @app_name %>
          </.link>
        </div>
      </div>

      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h2 class="text-xl font-semibold mb-4">Source Code</h2>
        <%= if Enum.empty?(@lines) do %>
          <p class="text-gray-500">No coverage data available for this module.</p>
        <% else %>
          <pre class="bg-gray-100 dark:bg-gray-900 p-4 rounded overflow-x-auto text-sm"><%= render_lines(@lines) %></pre>
        <% end %>
      </div>
    </div>
    """
  end

  defp render_lines(lines) do
    lines
    |> Enum.with_index(1)
    |> Enum.map(fn {line, index} ->
      class = line_class(line.covered)
      line_num = String.pad_leading(to_string(index), 4)
      "<span class=\"#{class}\">#{line_num} | #{line.content}</span>\n"
    end)
    |> Enum.join()
    |> Phoenix.HTML.raw()
  end

  defp line_class(true), do: "text-green-600"
  defp line_class(false), do: "text-red-600"
  defp line_class(nil), do: "text-gray-400"
end
