defmodule PrismaticWeb.Demo.OsintEmailDemoLive do
  @moduledoc """
  Simulated email OSINT investigation demo.

  Shows the complete email investigation pipeline with synthetic data:
  input -> validation -> breach check -> social discovery -> domain analysis -> risk scoring.
  All results are deterministic and synthetic.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Demo.SimulationEngine

  @sample_emails [
    "demo@example-corp.com",
    "analyst@techstartup.io",
    "cfo@manufacturing-gmbh.de",
    "admin@suspicious-domain.xyz"
  ]

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Email OSINT Demo")
      |> assign(:email_input, "")
      |> assign(:result, nil)
      |> assign(:running, false)
      |> assign(:sample_emails, @sample_emails)

    {:ok, socket}
  end

  @impl true
  def handle_event("investigate", %{"email" => email}, socket) when byte_size(email) > 0 do
    socket = assign(socket, :running, true)

    case SimulationEngine.simulate(:osint_email, %{email: email}) do
      {:ok, result} ->
        {:noreply,
         socket
         |> assign(:result, result)
         |> assign(:email_input, email)
         |> assign(:running, false)}

      {:error, _} ->
        {:noreply, assign(socket, :running, false)}
    end
  end

  def handle_event("investigate", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("use_sample", %{"email" => email}, socket) do
    handle_event("investigate", %{"email" => email}, socket)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-900">
      <div class="bg-yellow-600 px-4 py-2 text-center text-sm font-medium text-white">
        DEMO MODE - All data is synthetic. No real OSINT queries are executed.
      </div>

      <div class="container mx-auto px-4 py-8 max-w-5xl">
        <div class="mb-8">
          <.link navigate={~p"/demo"} class="text-blue-400 hover:text-blue-300 text-sm">
            &larr; Back to Demo Hub
          </.link>
          <h1 class="text-3xl font-bold text-white mt-2">Email OSINT Investigation</h1>
          <p class="text-gray-400 mt-1">
            Watch how the platform investigates an email address across multiple intelligence sources.
          </p>
        </div>
        
    <!-- Input Section -->
        <div class="bg-gray-800 rounded-xl border border-gray-700 p-6 mb-8">
          <form phx-submit="investigate" class="flex gap-4">
            <input
              type="email"
              name="email"
              value={@email_input}
              placeholder="Enter any email address..."
              class="flex-1 bg-gray-700 border-gray-600 text-white rounded-lg px-4 py-3 focus:ring-blue-500 focus:border-blue-500"
            />
            <button
              type="submit"
              disabled={@running}
              class="px-6 py-3 bg-blue-600 hover:bg-blue-700 disabled:bg-gray-600 text-white font-medium rounded-lg transition-colors"
            >
              {if @running, do: "Investigating...", else: "Investigate"}
            </button>
          </form>

          <div class="mt-4 flex flex-wrap gap-2">
            <span class="text-xs text-gray-500">Try:</span>
            <button
              :for={email <- @sample_emails}
              phx-click="use_sample"
              phx-value-email={email}
              class="text-xs bg-gray-700 hover:bg-gray-600 text-blue-400 px-3 py-1 rounded-full transition-colors"
            >
              {email}
            </button>
          </div>
        </div>
        
    <!-- Results -->
        <div :if={@result} class="space-y-6">
          <!-- Pipeline Steps -->
          <div class="bg-gray-800 rounded-xl border border-gray-700 p-6">
            <h2 class="text-lg font-bold text-white mb-4">Investigation Pipeline</h2>
            <div class="space-y-4">
              <div
                :for={{step, idx} <- Enum.with_index(@result._trace.decision_path)}
                class="flex items-start gap-4"
              >
                <div class="flex-shrink-0 flex flex-col items-center">
                  <div class="w-8 h-8 bg-green-600 rounded-full flex items-center justify-center text-white text-sm font-bold">
                    {idx + 1}
                  </div>
                  <div :if={idx < length(@result._trace.decision_path) - 1} class="w-0.5 h-6 bg-gray-600 mt-1"></div>
                </div>
                <div class="flex-1 pb-2">
                  <div class="flex items-center gap-2">
                    <code class="text-green-400 text-sm font-mono">{step}</code>
                    <span class="text-xs text-gray-500">
                      {if idx < 3, do: "completed", else: "analyzed"}
                    </span>
                  </div>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Key Findings -->
          <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
            <div class="bg-gray-800 rounded-xl border border-gray-700 p-5">
              <p class="text-gray-400 text-xs mb-1 uppercase tracking-wide">Breach Count</p>
              <p class="text-3xl font-bold text-red-400">
                {Map.get(@result.result, :breach_count, 0)}
              </p>
              <p class="text-xs text-gray-500 mt-1">synthetic breaches detected</p>
            </div>
            <div class="bg-gray-800 rounded-xl border border-gray-700 p-5">
              <p class="text-gray-400 text-xs mb-1 uppercase tracking-wide">Risk Assessment</p>
              <p class={"text-3xl font-bold #{risk_color(Map.get(@result.result, :risk_assessment, "low"))}"}>
                {Map.get(@result.result, :risk_assessment, "unknown")}
              </p>
              <p class="text-xs text-gray-500 mt-1">overall risk level</p>
            </div>
            <div class="bg-gray-800 rounded-xl border border-gray-700 p-5">
              <p class="text-gray-400 text-xs mb-1 uppercase tracking-wide">Confidence</p>
              <p class="text-3xl font-bold text-blue-400">
                {Float.round(@result._trace.confidence * 100, 1)}%
              </p>
              <p class="text-xs text-gray-500 mt-1">investigation confidence</p>
            </div>
          </div>
          
    <!-- Social Profiles -->
          <div class="bg-gray-800 rounded-xl border border-gray-700 p-6">
            <h2 class="text-lg font-bold text-white mb-3">Social Profiles Found</h2>
            <div class="flex gap-3">
              <span
                :for={profile <- Map.get(@result.result, :social_profiles, [])}
                class="px-4 py-2 bg-gray-700 rounded-lg text-gray-300 text-sm"
              >
                {profile}
              </span>
            </div>
          </div>
          
    <!-- Domain Info -->
          <div :if={Map.get(@result.result, :domain_info)} class="bg-gray-800 rounded-xl border border-gray-700 p-6">
            <h2 class="text-lg font-bold text-white mb-3">Domain Intelligence</h2>
            <div class="grid grid-cols-2 gap-4 text-sm">
              <div>
                <span class="text-gray-400">Registrar:</span>
                <span class="text-white ml-2">{get_in(@result.result, [:domain_info, :registrar]) || "N/A"}</span>
              </div>
              <div>
                <span class="text-gray-400">Created:</span>
                <span class="text-white ml-2">{get_in(@result.result, [:domain_info, :created]) || "N/A"}</span>
              </div>
            </div>
          </div>
          
    <!-- Trace Footer -->
          <div class="bg-gray-800/50 rounded-lg border border-gray-700/50 p-4 flex items-center justify-between text-xs text-gray-500">
            <span>
              Execution #{@result._trace.execution_id} | {length(@result._trace.decision_path)} steps | {@result._trace.duration_us}us
            </span>
            <span class="text-yellow-500 font-medium">SYNTHETIC DATA</span>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp risk_color("critical"), do: "text-red-500"
  defp risk_color("high"), do: "text-orange-400"
  defp risk_color("medium"), do: "text-yellow-400"
  defp risk_color("low"), do: "text-green-400"
  defp risk_color(_), do: "text-gray-400"
end
