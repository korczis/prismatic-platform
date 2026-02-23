defmodule PrismaticWeb.DevToolsComponents do
  @moduledoc """
  Shared Phoenix components for the Developer Tools section.
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents, only: [icon: 1]

  attr :tools, :list, required: true

  def tool_card(assigns) do
    ~H"""
    <div
      :for={tool <- @tools}
      class="bg-gray-800 rounded-lg border border-gray-700 p-6 hover:border-indigo-500/50 transition-colors"
    >
      <div class="flex items-center gap-3 mb-3">
        <div class="p-2 bg-indigo-500/10 rounded-lg">
          <.icon name={tool.icon} class="w-6 h-6 text-indigo-400" />
        </div>
        <h3 class="text-lg font-semibold text-white">{tool.title}</h3>
      </div>
      <p class="text-gray-400 text-sm mb-4">{tool.description}</p>
      <.link
        :if={Map.has_key?(tool, :route)}
        navigate={tool.route}
        class="inline-flex items-center text-sm font-medium text-indigo-400 hover:text-indigo-300"
      >
        Open <.icon name="hero-arrow-right-mini" class="w-4 h-4 ml-1" />
      </.link>
    </div>
    """
  end

  attr :items, :list, required: true

  def dev_breadcrumb(assigns) do
    ~H"""
    <nav class="flex mb-6" aria-label="Breadcrumb">
      <ol class="inline-flex items-center space-x-1 text-sm">
        <li :for={{label, path, is_last} <- with_last(@items)}>
          <div class="flex items-center">
            <span :if={path != hd(@items) |> elem(1)} class="mx-2 text-gray-500">/</span>
            <.link
              :if={not is_last}
              navigate={path}
              class="text-gray-400 hover:text-white transition-colors"
            >
              {label}
            </.link>
            <span :if={is_last} class="text-white font-medium">{label}</span>
          </div>
        </li>
      </ol>
    </nav>
    """
  end

  defp with_last([]), do: []

  defp with_last(items) do
    last_idx = length(items) - 1

    items
    |> Enum.with_index()
    |> Enum.map(fn {{label, path}, idx} -> {label, path, idx == last_idx} end)
  end

  attr :percentage, :float, required: true
  attr :class, :string, default: ""

  def coverage_bar(assigns) do
    ~H"""
    <div class={"flex items-center gap-3 #{@class}"}>
      <div class="flex-1 h-2.5 bg-gray-700 rounded-full overflow-hidden">
        <div
          class={"h-full rounded-full #{coverage_color_class(@percentage)}"}
          style={"width: #{min(@percentage, 100)}%"}
        >
        </div>
      </div>
      <span class={"text-sm font-medium #{coverage_text_class(@percentage)}"}>{@percentage}%</span>
    </div>
    """
  end

  attr :source, :string, required: true
  attr :line_data, :map, default: %{}
  attr :start_line, :integer, default: 1

  def source_viewer(assigns) do
    lines = String.split(assigns.source, "\n")

    assigns = assign(assigns, :lines, lines)

    ~H"""
    <div class="font-mono text-xs overflow-x-auto rounded-lg border border-gray-700">
      <table class="w-full">
        <tbody>
          <tr :for={{line, idx} <- Enum.with_index(@lines, @start_line)} class={line_bg_class(@line_data, idx)}>
            <td class="select-none text-right pr-3 pl-2 py-0 text-gray-500 border-r border-gray-700/50 w-12 align-top">
              {idx}
            </td>
            <td class="select-none text-center px-1.5 py-0 w-10 align-top">
              <span :if={line_hits(@line_data, idx) != nil} class={hits_class(@line_data, idx)}>
                {line_hits(@line_data, idx)}
              </span>
            </td>
            <td class="pl-3 pr-4 py-0 whitespace-pre">{line}</td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  attr :label, :string, required: true
  attr :value, :string, required: true
  attr :icon, :string, default: nil
  attr :class, :string, default: ""
  attr :color, :string, default: "blue"

  def dev_stat_card(assigns) do
    assigns =
      assign_new(assigns, :color_classes, fn ->
        case assigns.color do
          "blue" -> "border-blue-500/50 bg-blue-500/10"
          "green" -> "border-green-500/50 bg-green-500/10"
          "red" -> "border-red-500/50 bg-red-500/10"
          "yellow" -> "border-yellow-500/50 bg-yellow-500/10"
          "indigo" -> "border-indigo-500/50 bg-indigo-500/10"
          "gray" -> "border-gray-500/50 bg-gray-500/10"
          _ -> "border-gray-500/50 bg-gray-500/10"
        end
      end)

    ~H"""
    <div class={"bg-gray-800 rounded-lg border #{@color_classes} p-4 #{@class}"}>
      <div class="flex items-center gap-2 mb-1">
        <.icon :if={@icon} name={@icon} class="w-4 h-4 text-gray-400" />
        <span class="text-xs text-gray-400 uppercase tracking-wide">{@label}</span>
      </div>
      <p class="text-2xl font-bold text-white">{@value}</p>
    </div>
    """
  end

  @doc "Returns a TailwindCSS color class based on coverage percentage."
  @spec coverage_color_class(number()) :: String.t()
  def coverage_color_class(pct) when pct >= 80, do: "bg-green-500"
  def coverage_color_class(pct) when pct >= 60, do: "bg-yellow-500"
  def coverage_color_class(pct) when pct >= 40, do: "bg-orange-500"
  def coverage_color_class(_pct), do: "bg-red-500"

  defp coverage_text_class(pct) when pct >= 80, do: "text-green-400"
  defp coverage_text_class(pct) when pct >= 60, do: "text-yellow-400"
  defp coverage_text_class(pct) when pct >= 40, do: "text-orange-400"
  defp coverage_text_class(_pct), do: "text-red-400"

  defp line_bg_class(line_data, line_num) do
    case Map.get(line_data, line_num) do
      %{status: :covered} -> "bg-green-900/20"
      %{status: :not_covered} -> "bg-red-900/20"
      _ -> ""
    end
  end

  defp line_hits(line_data, line_num) do
    case Map.get(line_data, line_num) do
      %{hits: hits} -> hits
      _ -> nil
    end
  end

  defp hits_class(line_data, line_num) do
    case Map.get(line_data, line_num) do
      %{status: :covered} -> "text-green-400"
      %{status: :not_covered} -> "text-red-400"
      _ -> "text-gray-600"
    end
  end
end
