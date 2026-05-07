defmodule PrismaticWeb.Demo.DdDemoLive do
  @moduledoc """
  Simulated due diligence case walkthrough.

  Presents a pre-built DD case with synthetic company data showing:
  entity resolution, registry checks, financial analysis, risk assessment,
  compliance screening, and confidence aggregation.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Demo.SimulationEngine

  @impl true
  def mount(_params, _session, socket) do
    # Auto-run DD simulation on mount
    {:ok, result} = SimulationEngine.simulate(:dd_company, %{company: "Demo Technologies s.r.o.", ico: "12345678"})

    socket =
      socket
      |> assign(:page_title, "Due Diligence Demo")
      |> assign(:result, result)
      |> assign(:active_tab, "overview")

    {:ok, socket}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-900">
      <div class="bg-yellow-600 px-4 py-2 text-center text-sm font-medium text-white">
        DEMO MODE - All company data is synthetic. No real registry queries are executed.
      </div>

      <div class="container mx-auto px-4 py-8 max-w-5xl">
        <div class="mb-8">
          <.link navigate={~p"/demo"} class="text-blue-400 hover:text-blue-300 text-sm">
            &larr; Back to Demo Hub
          </.link>
          <h1 class="text-3xl font-bold text-white mt-2">Due Diligence Case</h1>
          <p class="text-gray-400 mt-1">
            Walkthrough of a complete company investigation with decision traces.
          </p>
        </div>
        
    <!-- Company Header -->
        <div class="bg-gray-800 rounded-xl border border-gray-700 p-6 mb-6">
          <div class="flex items-start justify-between">
            <div>
              <h2 class="text-2xl font-bold text-white">{Map.get(@result.result, :company, "N/A")}</h2>
              <p class="text-gray-400 mt-1">
                ICO: {Map.get(@result.result, :ico, "N/A")} |
                Status: <span class="text-green-400">{Map.get(@result.result, :status, "N/A")}</span> |
                Founded: {Map.get(@result.result, :founded, "N/A")}
              </p>
            </div>
            <div class="text-right">
              <div class="text-xs text-gray-400 uppercase tracking-wide">Risk Score</div>
              <div class={"text-3xl font-bold #{score_color(@result.risk_score)}"}>
                {@result.risk_score}/100
              </div>
            </div>
          </div>
        </div>
        
    <!-- Tabs -->
        <div class="flex gap-2 mb-6 border-b border-gray-700 pb-2">
          <button
            :for={
              {key, label} <- [
                {"overview", "Overview"},
                {"directors", "Directors"},
                {"financials", "Financials"},
                {"pipeline", "Decision Pipeline"},
                {"trace", "Full Trace"}
              ]
            }
            phx-click="switch_tab"
            phx-value-tab={key}
            class={[
              "px-4 py-2 rounded-t-lg text-sm font-medium transition-colors",
              if(@active_tab == key,
                do: "bg-gray-800 text-white border-b-2 border-blue-500",
                else: "text-gray-400 hover:text-gray-300"
              )
            ]}
          >
            {label}
          </button>
        </div>
        
    <!-- Tab Content -->
        <div class="bg-gray-800 rounded-xl border border-gray-700 p-6">
          <!-- Overview Tab -->
          <div :if={@active_tab == "overview"} class="space-y-6">
            <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
              <div class="text-center">
                <p class="text-gray-400 text-xs mb-1">Employees</p>
                <p class="text-2xl font-bold text-white">{get_in(@result.result, [:financials, :employees]) || 0}</p>
              </div>
              <div class="text-center">
                <p class="text-gray-400 text-xs mb-1">Revenue (CZK)</p>
                <p class="text-2xl font-bold text-white">
                  {format_czk(get_in(@result.result, [:financials, :revenue_czk]) || 0)}
                </p>
              </div>
              <div class="text-center">
                <p class="text-gray-400 text-xs mb-1">Profit Margin</p>
                <p class="text-2xl font-bold text-white">
                  {Float.round((get_in(@result.result, [:financials, :profit_margin]) || 0) * 100, 1)}%
                </p>
              </div>
              <div class="text-center">
                <p class="text-gray-400 text-xs mb-1">Compliance</p>
                <p class="text-2xl font-bold text-green-400">{Map.get(@result.result, :compliance_status, "N/A")}</p>
              </div>
            </div>

            <div>
              <h3 class="text-sm font-semibold text-gray-400 mb-2">Risk Flags</h3>
              <div :if={Map.get(@result.result, :risk_flags, []) == []} class="text-green-400 text-sm">
                No risk flags detected
              </div>
              <div
                :for={flag <- Map.get(@result.result, :risk_flags, [])}
                class="flex items-center gap-2 text-yellow-400 text-sm"
              >
                <span>&#9888;</span>
                <span>{flag}</span>
              </div>
            </div>

            <div class="flex items-center gap-4 pt-4 border-t border-gray-700">
              <span class="text-gray-400 text-sm">Confidence:</span>
              <div class="flex-1 bg-gray-700 rounded-full h-3">
                <div
                  class="bg-blue-500 rounded-full h-3"
                  style={"width: #{Float.round(@result.confidence * 100, 0)}%"}
                >
                </div>
              </div>
              <span class="text-white text-sm font-bold">{Float.round(@result.confidence * 100, 1)}%</span>
            </div>
          </div>
          
    <!-- Directors Tab -->
          <div :if={@active_tab == "directors"}>
            <div
              :for={dir <- Map.get(@result.result, :directors, [])}
              class="flex items-center justify-between py-3 border-b border-gray-700 last:border-0"
            >
              <div>
                <p class="text-white font-medium">{Map.get(dir, :name, "N/A")}</p>
                <p class="text-gray-400 text-sm">{Map.get(dir, :role, "N/A")}</p>
              </div>
              <p class="text-gray-500 text-sm">Since {Map.get(dir, :since, "N/A")}</p>
            </div>
          </div>
          
    <!-- Financials Tab -->
          <div :if={@active_tab == "financials"} class="space-y-4">
            <div
              :for={
                {label, key} <- [
                  {"Revenue (CZK)", [:financials, :revenue_czk]},
                  {"Employees", [:financials, :employees]},
                  {"Profit Margin", [:financials, :profit_margin]}
                ]
              }
              class="flex items-center justify-between py-3 border-b border-gray-700"
            >
              <span class="text-gray-400">{label}</span>
              <span class="text-white font-mono">{inspect(get_in(@result.result, key))}</span>
            </div>
          </div>
          
    <!-- Pipeline Tab -->
          <div :if={@active_tab == "pipeline"} class="space-y-3">
            <div
              :for={{step, idx} <- Enum.with_index(@result._trace.decision_path)}
              class="flex items-center gap-3"
            >
              <div class="flex-shrink-0 w-8 h-8 bg-blue-600 rounded-full flex items-center justify-center text-white text-sm font-bold">
                {idx + 1}
              </div>
              <div class="flex-1 bg-gray-700 rounded-lg px-4 py-2">
                <code class="text-green-400 text-sm">{step}</code>
              </div>
            </div>
          </div>
          
    <!-- Full Trace Tab -->
          <div :if={@active_tab == "trace"}>
            <pre class="text-xs text-gray-300 overflow-x-auto bg-gray-900 rounded-lg p-4"><code>{Jason.encode!(@result, pretty: true)}</code></pre>
          </div>
        </div>
        
    <!-- Trace Footer -->
        <div class="mt-4 bg-gray-800/50 rounded-lg border border-gray-700/50 p-4 flex items-center justify-between text-xs text-gray-500">
          <span>
            {length(@result._trace.decision_path)} pipeline steps | {@result._trace.duration_us}us | {DateTime.to_string(
              @result._trace.timestamp
            )}
          </span>
          <span class="text-yellow-500 font-medium">SYNTHETIC DATA</span>
        </div>
      </div>
    </div>
    """
  end

  defp score_color(score) when score < 30, do: "text-green-400"
  defp score_color(score) when score < 60, do: "text-yellow-400"
  defp score_color(score) when score < 80, do: "text-orange-400"
  defp score_color(_), do: "text-red-400"

  defp format_czk(amount) when is_number(amount) do
    amount
    |> round()
    |> Integer.to_string()
    |> String.graphemes()
    |> Enum.reverse()
    |> Enum.chunk_every(3)
    |> Enum.join(" ")
    |> String.reverse()
  end

  defp format_czk(_), do: "N/A"
end
