defmodule PrismaticWeb.DD.IntakeCaseShowLive do
  @moduledoc """
  Executive frame output for a DD intake case.

  Displays risk rating, scenarios, red flags, and next steps
  derived from the deterministic executive frame generator.

  Route: /dd/intake/:id
  """

  use PrismaticWeb, :live_view

  alias PrismaticDd.ExecutiveFrame
  alias PrismaticDd.Intake
  alias PrismaticDd.IntakeCase

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    case IntakeCase.get(id) do
      {:ok, intake_case} ->
        socket =
          socket
          |> assign(:page_title, "DD Case: #{Map.get(intake_case.intake, :target_entity) || id}")
          |> assign(:intake_case, intake_case)
          |> assign(:frame, intake_case.executive_frame)

        {:ok, socket}

      {:error, :not_found} ->
        {:ok,
         socket
         |> put_flash(:error, "Case not found.")
         |> push_navigate(to: ~p"/hub/dd/capital")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-6xl mx-auto py-8 px-4">
      <!-- Header with Risk Badge -->
      <div class="flex items-center justify-between mb-8">
        <div>
          <h1 class="text-2xl font-bold text-gray-900">
            {Map.get(@intake_case.intake, :target_entity) || "DD Case"}
          </h1>
          <p class="text-sm text-gray-500 mt-1">
            Case ID: <span class="font-mono">{@intake_case.id}</span> · Created: {format_datetime(@intake_case.created_at)}
          </p>
        </div>
        <div class="text-center">
          <div class={"inline-flex items-center justify-center w-16 h-16 rounded-full text-2xl font-bold #{risk_badge_class(@frame.risk_rating.score)}"}>
            {@frame.risk_rating.label}
          </div>
          <p class="text-xs text-gray-500 mt-1">
            Score: {@frame.risk_rating.score}/100
          </p>
        </div>
      </div>
      
    <!-- Status Bar -->
      <div class="mb-6 flex items-center gap-3">
        <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{status_class(@intake_case.status)}"}>
          {String.upcase(to_string(@intake_case.status))}
        </span>
        <span class="text-sm text-gray-500">
          {ExecutiveFrame.score_description(@frame.risk_rating.score)}
        </span>
        <span class="text-sm text-gray-400">·</span>
        <span class="text-sm text-gray-500">
          {@frame.risk_rating.rationale}
        </span>
      </div>
      
    <!-- Main Grid: Scenarios + Red Flags -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-6">
        <!-- Scenarios -->
        <div class="bg-white border border-gray-200 rounded-lg p-5">
          <h2 class="text-lg font-semibold text-gray-900 mb-4">Scenarios</h2>
          <div class="space-y-4">
            <%= for scenario <- @frame.scenarios do %>
              <div class="border-l-4 border-gray-300 pl-4">
                <h3 class="font-medium text-gray-900">{scenario.title}</h3>
                <p class="text-xs text-gray-500 mb-2">{scenario.probability_hint}</p>
                <ul class="text-sm text-gray-600 space-y-1">
                  <%= for bullet <- scenario.bullets do %>
                    <li class="flex items-start">
                      <span class="mr-2 text-gray-400">·</span>
                      <span>{bullet}</span>
                    </li>
                  <% end %>
                </ul>
              </div>
            <% end %>
          </div>
        </div>
        
    <!-- Red Flags -->
        <div class="bg-white border border-gray-200 rounded-lg p-5">
          <h2 class="text-lg font-semibold text-gray-900 mb-4">
            Red Flags <span class="text-sm font-normal text-gray-500">({length(@frame.red_flags)})</span>
          </h2>
          <%= if @frame.red_flags == [] do %>
            <p class="text-sm text-gray-500">No red flags identified based on intake data.</p>
          <% else %>
            <div class="space-y-3">
              <%= for flag <- @frame.red_flags do %>
                <div class={"p-3 rounded-lg border #{flag_class(flag.severity)}"}>
                  <div class="flex items-center justify-between mb-1">
                    <span class="font-medium text-sm text-gray-900">{flag.name}</span>
                    <span class={"text-xs font-medium px-2 py-0.5 rounded #{severity_badge(flag.severity)}"}>
                      {String.upcase(to_string(flag.severity))}
                    </span>
                  </div>
                  <p class="text-xs text-gray-600">{flag.evidence}</p>
                </div>
              <% end %>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Next Steps -->
      <div class="bg-white border border-gray-200 rounded-lg p-5 mb-6">
        <h2 class="text-lg font-semibold text-gray-900 mb-4">Next Steps</h2>
        <div class="overflow-x-auto">
          <table class="w-full text-sm text-left text-gray-500">
            <thead class="text-xs text-gray-700 uppercase bg-gray-50">
              <tr>
                <th scope="col" class="px-4 py-3">Action</th>
                <th scope="col" class="px-4 py-3">Owner</th>
                <th scope="col" class="px-4 py-3">Rationale</th>
              </tr>
            </thead>
            <tbody>
              <%= for step <- @frame.next_steps do %>
                <tr class="bg-white border-b">
                  <td class="px-4 py-3 font-medium text-gray-900">{step.action}</td>
                  <td class="px-4 py-3">{step.owner}</td>
                  <td class="px-4 py-3">{step.why}</td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
      
    <!-- Intake Summary -->
      <div class="bg-gray-50 border border-gray-200 rounded-lg p-5">
        <h2 class="text-lg font-semibold text-gray-900 mb-4">Intake Summary</h2>
        <div class="grid grid-cols-2 lg:grid-cols-3 gap-4 text-sm">
          <div>
            <span class="font-medium text-gray-500">Deal Type</span>
            <p class="text-gray-900">{Intake.deal_type_label(Map.get(@intake_case.intake, :deal_type))}</p>
          </div>
          <div>
            <span class="font-medium text-gray-500">Deal Size</span>
            <p class="text-gray-900">{Intake.deal_size_label(Map.get(@intake_case.intake, :deal_size_range))}</p>
          </div>
          <div>
            <span class="font-medium text-gray-500">Jurisdiction</span>
            <p class="text-gray-900">{Map.get(@intake_case.intake, :jurisdiction)}</p>
          </div>
          <div>
            <span class="font-medium text-gray-500">Target</span>
            <p class="text-gray-900">{Map.get(@intake_case.intake, :target_entity)}</p>
          </div>
          <div>
            <span class="font-medium text-gray-500">Urgency</span>
            <p class="text-gray-900">{Intake.urgency_label(Map.get(@intake_case.intake, :urgency) || :standard)}</p>
          </div>
          <div>
            <span class="font-medium text-gray-500">Contact</span>
            <p class="text-gray-900">{Map.get(@intake_case.intake, :contact_email)}</p>
          </div>
        </div>
        <%= if Map.get(@intake_case.intake, :key_people) && Map.get(@intake_case.intake, :key_people) != "" do %>
          <div class="mt-4 text-sm">
            <span class="font-medium text-gray-500">Key People</span>
            <p class="text-gray-900 whitespace-pre-line">{Map.get(@intake_case.intake, :key_people)}</p>
          </div>
        <% end %>
        <div class="mt-4 text-sm">
          <span class="font-medium text-gray-500">Risk Hypothesis</span>
          <p class="text-gray-900">{Map.get(@intake_case.intake, :risk_hypothesis)}</p>
        </div>
      </div>
      
    <!-- Navigation -->
      <div class="mt-6 flex justify-between">
        <.link navigate={~p"/hub/dd/capital"} class="text-sm text-blue-600 hover:text-blue-800">
          New Intake
        </.link>
        <.link navigate={~p"/hub/dd"} class="text-sm text-gray-500 hover:text-gray-700">
          Back to DD Dashboard
        </.link>
      </div>
    </div>
    """
  end

  defp format_datetime(nil), do: "N/A"

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M UTC")
  end

  defp risk_badge_class(score) when score <= 20, do: "bg-green-500/10 text-green-300 border-2 border-green-300"

  defp risk_badge_class(score) when score <= 40, do: "bg-blue-500/10 text-blue-300 border-2 border-blue-300"

  defp risk_badge_class(score) when score <= 60, do: "bg-yellow-500/10 text-yellow-300 border-2 border-yellow-300"

  defp risk_badge_class(score) when score <= 80, do: "bg-orange-500/10 text-orange-300 border-2 border-orange-300"

  defp risk_badge_class(_score), do: "bg-red-500/10 text-red-300 border-2 border-red-300"

  defp status_class(:new), do: "bg-blue-500/10 text-blue-300"
  defp status_class(:triage), do: "bg-yellow-500/10 text-yellow-300"
  defp status_class(:active), do: "bg-green-500/10 text-green-300"
  defp status_class(:closed), do: "bg-gray-500/10 text-gray-300"
  defp status_class(_), do: "bg-gray-500/10 text-gray-300"

  defp flag_class(:critical), do: "bg-red-50 border-red-200"
  defp flag_class(:high), do: "bg-orange-50 border-orange-200"
  defp flag_class(:medium), do: "bg-yellow-50 border-yellow-200"
  defp flag_class(:low), do: "bg-gray-50 border-gray-200"
  defp flag_class(_), do: "bg-gray-50 border-gray-200"

  defp severity_badge(:critical), do: "bg-red-500/10 text-red-300"
  defp severity_badge(:high), do: "bg-orange-500/10 text-orange-300"
  defp severity_badge(:medium), do: "bg-yellow-500/10 text-yellow-300"
  defp severity_badge(:low), do: "bg-gray-500/10 text-gray-300"
  defp severity_badge(_), do: "bg-gray-500/10 text-gray-300"
end
