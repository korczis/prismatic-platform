# TACH:INTEGRATION_OK - Cross-app integration tested
# DOCS:EXEMPT - LiveView callbacks documented via @moduledoc
# OTEL:NO_LOGGING_OK - UI display LiveView, logging handled at domain layer
defmodule PrismaticWeb.DD.CalibrationLive do
  @moduledoc """
  LiveView for the decision engine calibration dashboard.

  Displays aggregate metrics from outcome tracking to assess
  how well the decision engine's recommendations match reality:
  - Overall accuracy
  - Per-verdict breakdown
  - Confidence drift
  - Recent outcomes timeline
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.DD.DDLayout

  alias PrismaticDd.DecisionEngine

  @impl true
  def mount(_params, _session, socket) do
    {calibration, recent_cases} = load_calibration_data()

    socket =
      socket
      |> assign(:page_title, "Calibration Dashboard")
      |> assign(:calibration, calibration)
      |> assign(:recent_cases, recent_cases)

    {:ok, socket}
  rescue
    e in [RuntimeError, ArgumentError, DBConnection.ConnectionError] ->
      require Logger

      Logger.warning("#{__MODULE__} mount failed: #{inspect(e)}")

      {:ok,
       assign(socket,
         page_title: "Calibration Dashboard",
         calibration: %{total: 0, accuracy: nil, avg_confidence_delta: nil, by_verdict: %{}},
         recent_cases: []
       )}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <.dd_layout current_tab="decisions" page_title="Calibration Dashboard">
      <div class="space-y-6">
        <div class="flex items-center justify-between">
          <div>
            <h2 class="text-lg font-semibold text-white">Calibration Dashboard</h2>
            <p class="text-sm text-gray-400">How well do recommendations match reality?</p>
          </div>
          <.link
            navigate={~p"/hub/dd/decisions"}
            class="px-3 py-1.5 bg-white/5 hover:bg-white/10 text-gray-300 text-sm rounded-lg"
          >
            Back to Cases
          </.link>
        </div>

        <%!-- Summary stats --%>
        <div class="grid grid-cols-1 sm:grid-cols-3 gap-4">
          <div class="bg-white/[0.03] rounded-lg p-4 border border-white/5 text-center">
            <p class="text-xs text-gray-400">Total Outcomes</p>
            <p class="text-3xl font-bold text-white">{@calibration.total}</p>
          </div>
          <div class="bg-white/[0.03] rounded-lg p-4 border border-white/5 text-center">
            <p class="text-xs text-gray-400">Accuracy</p>
            <p class={"text-3xl font-bold #{accuracy_color(@calibration.accuracy)}"}>
              {format_accuracy(@calibration.accuracy)}
            </p>
          </div>
          <div class="bg-white/[0.03] rounded-lg p-4 border border-white/5 text-center">
            <p class="text-xs text-gray-400">Avg Confidence Drift</p>
            <p class="text-3xl font-bold text-white">
              {format_delta(@calibration.avg_confidence_delta)}
            </p>
          </div>
        </div>

        <%!-- Per-verdict breakdown --%>
        <div :if={@calibration.by_verdict != %{}} class="bg-white/[0.03] rounded-lg p-4 border border-white/5">
          <h3 class="text-sm font-semibold text-white mb-3">Per-Verdict Breakdown</h3>
          <div class="space-y-2">
            <%= for {verdict, stats} <- @calibration.by_verdict do %>
              <div class="flex items-center justify-between text-sm">
                <span class={"px-2 py-0.5 rounded text-xs font-medium #{verdict_class(verdict)}"}>{verdict}</span>
                <div class="flex items-center gap-4">
                  <span class="text-gray-400">Total: {stats.total}</span>
                  <span class="text-emerald-400">Correct: {stats.correct}</span>
                  <span class="text-red-400">Incorrect: {stats.incorrect}</span>
                  <span class="text-white font-medium">
                    {if stats.total > 0, do: "#{round(stats.correct / stats.total * 100)}%", else: "N/A"}
                  </span>
                </div>
              </div>
            <% end %>
          </div>
        </div>

        <div
          :if={@calibration.by_verdict == %{}}
          class="bg-white/[0.03] rounded-lg p-8 border border-white/5 text-center text-gray-500"
        >
          <p>No outcomes recorded yet. Complete decision cases and record outcomes to see calibration data.</p>
        </div>

        <%!-- Recent decided cases --%>
        <div :if={@recent_cases != []} class="bg-white/[0.03] rounded-lg p-4 border border-white/5">
          <h3 class="text-sm font-semibold text-white mb-3">Recent Decided Cases</h3>
          <div class="space-y-2">
            <%= for dc <- @recent_cases do %>
              <.link
                navigate={~p"/hub/dd/decisions/#{dc.id}"}
                class="flex items-center justify-between p-2 rounded hover:bg-white/5 transition-colors"
              >
                <div>
                  <span class="text-sm text-white">{dc.title}</span>
                  <span class="text-xs text-gray-500 ml-2">{dc.subject_name}</span>
                </div>
                <div class="flex items-center gap-2">
                  <span class={"px-2 py-0.5 rounded text-xs font-medium #{status_class(dc.status)}"}>{dc.status}</span>
                  <%= if rec = latest_recommendation(dc) do %>
                    <span class={"px-2 py-0.5 rounded text-xs font-medium #{verdict_class(rec.verdict)}"}>
                      {rec.verdict}
                    </span>
                  <% end %>
                </div>
              </.link>
            <% end %>
          </div>
        </div>
      </div>
    </.dd_layout>
    """
  end

  defp load_calibration_data do
    calibration = DecisionEngine.calibration_summary()

    recent_cases =
      [limit: 20]
      |> DecisionEngine.list_cases()
      |> Enum.filter(&(&1.status in ["decided", "outcome_recorded", "closed"]))

    {calibration, recent_cases}
  rescue
    _ in [RuntimeError, ArgumentError, DBConnection.ConnectionError] ->
      {%{total: 0, accuracy: nil, avg_confidence_delta: nil, by_verdict: %{}}, []}
  end

  defp format_accuracy(nil), do: "N/A"
  defp format_accuracy(acc), do: "#{round(acc * 100)}%"

  defp format_delta(nil), do: "N/A"
  defp format_delta(delta), do: "#{Float.round(delta, 3)}"

  defp accuracy_color(nil), do: "text-gray-400"
  defp accuracy_color(acc) when acc >= 0.8, do: "text-emerald-400"
  defp accuracy_color(acc) when acc >= 0.6, do: "text-amber-400"
  defp accuracy_color(_), do: "text-red-400"

  defp status_class("decided"), do: "bg-emerald-900/30 text-emerald-300"
  defp status_class("outcome_recorded"), do: "bg-purple-900/30 text-purple-300"
  defp status_class("closed"), do: "bg-gray-900 text-gray-500"
  defp status_class(_), do: "bg-gray-800 text-gray-400"

  defp verdict_class("proceed"), do: "bg-emerald-900/50 text-emerald-200"
  defp verdict_class("proceed_with_conditions"), do: "bg-amber-900/50 text-amber-200"
  defp verdict_class("caution"), do: "bg-orange-900/50 text-orange-200"
  defp verdict_class("halt"), do: "bg-red-900/50 text-red-200"
  defp verdict_class(_), do: "bg-gray-800 text-gray-400"

  defp latest_recommendation(dc) do
    case Map.get(dc, :recommendations) do
      [rec | _] -> rec
      _ -> nil
    end
  end
end
