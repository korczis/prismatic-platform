defmodule PrismaticWeb.Components.Ops.PlaybookRunRow do
  @moduledoc """
  Playbook run row component for displaying run history.
  """

  use Phoenix.Component

  attr :run, :map, required: true

  @spec playbook_run_row(term()) :: term()
  def playbook_run_row(assigns) do
    ~H"""
    <tr class="hover:bg-white/5">
      <td class="px-6 py-4 whitespace-nowrap">
        <div class="flex items-center">
          <div class={"h-2 w-2 rounded-full mr-2 #{status_color(@run["status"])}"}></div>
          <span class="text-sm font-medium text-white">
            {@run["playbook"]}
          </span>
        </div>
      </td>

      <td class="px-6 py-4 whitespace-nowrap">
        <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{status_badge(@run["status"])}"}>
          {@run["status"]}
        </span>
      </td>

      <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-400">
        {format_duration(@run["duration_ms"])}
      </td>

      <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-400">
        {format_time(@run["started_at"])}
      </td>

      <td class="px-6 py-4 whitespace-nowrap text-sm">
        <div :if={@run["error"]} class="text-red-400">
          {@run["error"]}
        </div>
        <div :if={@run["metrics"]} class="text-gray-300">
          {format_metrics(@run["metrics"])}
        </div>
      </td>

      <td class="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
        <button
          :if={@run["artifacts"]}
          class="text-blue-600 hover:text-blue-900 text-blue-400 hover:text-blue-300"
        >
          View
        </button>
      </td>
    </tr>
    """
  end

  defp status_color("completed"), do: "bg-green-500"
  defp status_color("running"), do: "bg-yellow-500"
  defp status_color("failed"), do: "bg-red-500"
  defp status_color(_), do: "bg-gray-500"

  defp status_badge("completed"), do: "bg-green-500/10 text-green-300"
  defp status_badge("running"), do: "bg-yellow-500/10 text-yellow-300"
  defp status_badge("failed"), do: "bg-red-500/10 text-red-300"
  defp status_badge(_), do: "bg-gray-500/10 text-gray-300"

  defp format_duration(nil), do: "-"

  defp format_duration(ms) when is_number(ms) do
    seconds = div(ms, 1000)
    minutes = div(seconds, 60)
    remaining_seconds = rem(seconds, 60)

    if minutes > 0 do
      "#{minutes}m #{remaining_seconds}s"
    else
      "#{seconds}s"
    end
  end

  defp format_time(nil), do: "-"

  defp format_time(iso_string) when is_binary(iso_string) do
    case DateTime.from_iso8601(iso_string) do
      {:ok, dt, _} ->
        Calendar.strftime(dt, "%Y-%m-%d %H:%M")

      _ ->
        iso_string
    end
  end

  defp format_metrics(nil), do: ""

  defp format_metrics(metrics) when is_map(metrics) do
    Enum.map_join(metrics, ", ", fn {key, value} -> "#{key}: #{value}" end)
  end
end
