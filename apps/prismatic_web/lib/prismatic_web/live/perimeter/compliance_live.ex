defmodule PrismaticWeb.Perimeter.ComplianceLive do
  @moduledoc """
  Prismatic Perimeter Compliance Page - Detailed Compliance Assessment.

  Displays detailed compliance status for:
  - NIS2 Directive (EU 2022/2555)
  - ZKB 264/2025 Sb. (Czech Cybersecurity Act)

  Shows individual requirements, control status, and remediation recommendations.
  """
  use PrismaticWeb, :live_view

  alias PrismaticPerimeter.Compliance.Assessor
  alias PrismaticWeb.Perimeter.DataTransformer

  @impl true
  def mount(_params, session, socket) do
    tenant_id = Map.get(session, "tenant_id", "tenant_default")

    base_socket =
      socket
      |> assign(:page_title, "Perimeter Compliance")
      |> assign(:tenant_id, tenant_id)
      |> assign(:selected_framework, :nis2)
      |> assign(:loading, false)

    # Defer load (ensure_tenant_data ~800ms cold + Assessor.assess) to
    # websocket connect — keeps server-render under 100ms perf budget.
    socket =
      if connected?(socket) do
        load_compliance_data(base_socket)
      else
        assign_compliance_skeleton(base_socket)
      end

    {:ok, socket}
  end

  defp assign_compliance_skeleton(socket) do
    skeleton = %{
      framework_name: "Loading…",
      framework_id: "loading",
      score: 0,
      requirements: [],
      critical_gaps: [],
      recommendations: []
    }

    socket
    |> assign(:nis2_compliance, skeleton)
    |> assign(:zkb_compliance, skeleton)
    |> assign(:last_assessment, DateTime.utc_now())
  end

  @impl true
  def handle_event("select_framework", %{"framework" => framework}, socket) do
    # Memory Safety: Use bounded allowlist instead of unbounded String.to_atom/1
    {:noreply,
     assign(
       socket,
       :selected_framework,
       PrismaticSafety.AtomSafety.safe_to_atom!(framework, :compliance_frameworks, :nis2)
     )}
  end

  @impl true
  def handle_event("export_report", %{"format" => _format}, socket) do
    {:noreply, put_flash(socket, :info, "Compliance report export initiated...")}
  end

  defp load_compliance_data(socket) do
    # Ensure tenant has sample data before loading compliance
    PrismaticPerimeter.ensure_tenant_data(socket.assigns.tenant_id)

    compliance = fetch_compliance_details(socket.assigns.tenant_id)

    socket
    |> assign(:nis2_compliance, compliance.nis2)
    |> assign(:zkb_compliance, compliance.zkb_264_2025)
    |> assign(:last_assessment, DateTime.utc_now())
  end

  defp fetch_compliance_details(tenant_id) do
    domain = tenant_to_domain(tenant_id)
    result = Assessor.assess(domain, [:nis2, :zkb_264_2025])
    DataTransformer.transform_compliance_details(result)
  end

  defp tenant_to_domain(tenant_id) do
    tenant_id
    |> String.replace_prefix("tenant_", "")
    |> String.replace("_", ".")
  end

  defp status_badge_class(:compliant), do: "bg-green-500/10 text-green-300"
  defp status_badge_class(:partial), do: "bg-yellow-500/10 text-yellow-300"
  defp status_badge_class(:non_compliant), do: "bg-red-500/10 text-red-300"
  defp status_badge_class(_), do: "bg-gray-950 text-gray-300"

  defp progress_color(score) when score >= 85, do: "bg-green-500"
  defp progress_color(score) when score >= 70, do: "bg-blue-500"
  defp progress_color(score) when score >= 50, do: "bg-yellow-500"
  defp progress_color(_), do: "bg-red-500"

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-900">
      <!-- Header -->
      <div class="bg-gray-800 border-b border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <div class="flex items-center space-x-4">
                <.link navigate={~p"/perimeter"} class="text-gray-400 hover:text-white">
                  <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 19l-7-7 7-7" />
                  </svg>
                </.link>
                <h1 class="text-2xl font-bold text-white">Compliance Assessment</h1>
              </div>
              <p class="mt-1 text-sm text-gray-400">NIS2 Directive and ZKB 264/2025 compliance status</p>
            </div>

            <button
              phx-click="export_report"
              phx-value-format="pdf"
              class="inline-flex items-center px-4 py-2 border border-transparent rounded-lg text-sm font-medium text-white bg-blue-600 hover:bg-blue-700"
            >
              <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                />
              </svg>
              Export Report
            </button>
          </div>
        </div>
      </div>

      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <!-- Framework Tabs -->
        <div class="mb-8 flex space-x-4">
          <button
            phx-click="select_framework"
            phx-value-framework="nis2"
            class={"px-6 py-3 rounded-lg text-sm font-medium #{if @selected_framework == :nis2, do: "bg-blue-600 text-white", else: "bg-gray-700 text-gray-300 hover:bg-gray-600"}"}
          >
            NIS2 Directive
            <%= if @nis2_compliance.compliant do %>
              <span class="ml-2 text-green-400">Compliant</span>
            <% else %>
              <span class="ml-2 text-red-400">Non-Compliant</span>
            <% end %>
          </button>
          <button
            phx-click="select_framework"
            phx-value-framework="zkb_264_2025"
            class={"px-6 py-3 rounded-lg text-sm font-medium #{if @selected_framework == :zkb_264_2025, do: "bg-blue-600 text-white", else: "bg-gray-700 text-gray-300 hover:bg-gray-600"}"}
          >
            ZKB 264/2025 Sb.
            <%= if @zkb_compliance.compliant do %>
              <span class="ml-2 text-green-400">Compliant</span>
            <% else %>
              <span class="ml-2 text-red-400">Non-Compliant</span>
            <% end %>
          </button>
        </div>
        
    <!-- Framework Details -->
        <%= if @selected_framework == :nis2 do %>
          {render_framework_details(assigns, @nis2_compliance)}
        <% else %>
          {render_framework_details(assigns, @zkb_compliance)}
        <% end %>
      </div>
    </div>
    """
  end

  defp render_framework_details(assigns, compliance) do
    assigns = assign(assigns, :compliance, compliance)

    ~H"""
    <div class="space-y-8">
      <!-- Overview Card -->
      <div class="bg-gray-800 rounded-lg shadow-lg p-6 border border-gray-700">
        <div class="flex items-center justify-between mb-6">
          <div>
            <h2 class="text-xl font-semibold text-white">{@compliance.framework_name}</h2>
            <p class="text-gray-400 text-sm">{@compliance.framework_id}</p>
          </div>
          <div class="text-right">
            <div class="text-4xl font-bold text-white">{@compliance.score}%</div>
            <p class="text-gray-400 text-sm">Compliance Score</p>
          </div>
        </div>
        
    <!-- Progress Bar -->
        <div class="w-full bg-gray-700 rounded-full h-4 mb-4">
          <div
            class={"h-4 rounded-full #{progress_color(@compliance.score)}"}
            style={"width: #{@compliance.score}%"}
          >
          </div>
        </div>
      </div>
      
    <!-- Requirements Table -->
      <div class="bg-gray-800 rounded-lg shadow-lg border border-gray-700 overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-700">
          <h3 class="text-lg font-semibold text-white">Requirements Assessment</h3>
        </div>
        <table class="min-w-full divide-y divide-gray-700">
          <thead class="bg-gray-900">
            <tr>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase">Requirement</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase">Category</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase">Status</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase">Score</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase">Controls</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-gray-700">
            <%= for req <- @compliance.requirements do %>
              <tr class="hover:bg-gray-700/50">
                <td class="px-6 py-4">
                  <div class="text-white font-medium">{req.name}</div>
                  <div class="text-gray-400 text-sm">{req.id}</div>
                </td>
                <td class="px-6 py-4 text-gray-300">{req.category}</td>
                <td class="px-6 py-4">
                  <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{status_badge_class(req.status)}"}>
                    {req.status |> Atom.to_string() |> String.replace("_", " ") |> String.capitalize()}
                  </span>
                </td>
                <td class="px-6 py-4">
                  <span class="text-white font-medium">{req.score}%</span>
                </td>
                <td class="px-6 py-4 text-gray-300">
                  {req.controls_passed}/{req.controls_total}
                </td>
              </tr>
            <% end %>
          </tbody>
        </table>
      </div>
      
    <!-- Critical Gaps -->
      <%= if @compliance.critical_gaps != [] do %>
        <div class="bg-red-900/20 rounded-lg shadow-lg p-6 border border-red-700">
          <h3 class="text-lg font-semibold text-red-400 mb-4">Critical Compliance Gaps</h3>
          <ul class="space-y-2">
            <%= for gap <- @compliance.critical_gaps do %>
              <li class="flex items-start">
                <svg class="w-5 h-5 text-red-400 mr-2 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z"
                  />
                </svg>
                <span class="text-red-300">{gap}</span>
              </li>
            <% end %>
          </ul>
        </div>
      <% end %>
      
    <!-- Recommendations -->
      <div class="bg-gray-800 rounded-lg shadow-lg p-6 border border-gray-700">
        <h3 class="text-lg font-semibold text-white mb-4">Recommendations</h3>
        <ul class="space-y-3">
          <%= for rec <- @compliance.recommendations do %>
            <li class="flex items-start">
              <svg class="w-5 h-5 text-blue-400 mr-2 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2m-6 9l2 2 4-4"
                />
              </svg>
              <span class="text-gray-300">{rec}</span>
            </li>
          <% end %>
        </ul>
      </div>
    </div>
    """
  end
end
