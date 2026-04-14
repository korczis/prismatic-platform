# TACH:INTEGRATION_OK - Cross-app integration tested
# DOCS:EXEMPT - LiveView callbacks documented via @moduledoc
# OTEL:NO_LOGGING_OK - UI display LiveView, logging handled at domain layer
defmodule PrismaticWeb.DD.ReportLive do
  @moduledoc """
  No Bullshit Report LiveView for Due Diligence decisions.

  Renders a full-page dark tactical report for a DecisionCase.
  Data transformation is delegated to `PrismaticDd.Report.Transformer`,
  keeping this module focused on mount/render only.

  ## Routes

  - `/hub/dd/decisions/:id/report` - Full NBS report for a decision case
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.DD.NbsReport.Core
  import PrismaticWeb.Components.DD.NbsReport.Evidence
  import PrismaticWeb.Components.DD.NbsReport.Scoring

  alias PrismaticDd.DecisionEngine
  alias PrismaticDd.Report.Transformer

  require Logger

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    socket =
      try do
        dc = DecisionEngine.get_case(id)

        case Transformer.to_report_assigns(dc) do
          {:ok, data} ->
            socket
            |> assign(:page_title, "NBS Report: #{data.subject}")
            |> assign(data)

          {:error, :not_found} ->
            socket
            |> assign(:page_title, "Not Found")
            |> assign(:error, "Decision case not found")
        end
      rescue
        e in [RuntimeError, ArgumentError, DBConnection.ConnectionError] ->
          Logger.warning("#{__MODULE__} mount failed: #{Exception.message(e)}")

          socket
          |> assign(:page_title, "Error")
          |> assign(:error, "Failed to load report data")
      end

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    if Map.get(assigns, :error) do
      render_error(assigns)
    else
      render_report(assigns)
    end
  end

  defp render_error(assigns) do
    ~H"""
    <div class="flex min-h-screen items-center justify-center bg-gray-950">
      <div class="text-center">
        <p class="text-lg font-bold text-red-500">{@error}</p>
        <.link navigate="/hub/dd/decisions" class="mt-4 inline-block text-sm text-gray-400 hover:text-white">
          Back to Decisions
        </.link>
      </div>
    </div>
    """
  end

  defp render_report(assigns) do
    ~H"""
    <.nbs_report_shell>
      <.nbs_header
        title={@report_title}
        subtitle={@report_subtitle}
        score={@overall_score}
        confidence={@confidence}
      />

      <.nbs_subject
        subject={@subject}
        type={@subject_type}
        categories={@categories}
        overall_pct={@overall_pct}
      />

      <.nbs_dimension_scores dimensions={@dimensions} />

      <.nbs_core_findings findings={@top_drivers} />

      <.nbs_hypothesis_competition :if={@hypotheses != []} hypotheses={@hypotheses} />

      <.nbs_archetype_cards :if={@archetypes != []} archetypes={@archetypes} />

      <.nbs_evidence_grid
        strengths={@strengths}
        weaknesses={@weaknesses}
        patterns={@patterns}
      />

      <.nbs_missing_evidence items={@missing_evidence} />

      <.nbs_stats_bar stats={@stats} />

      <.nbs_verdict_footer verdict={@verdict} tagline={@verdict_tagline} />

      <div class="mt-6 flex justify-center gap-4">
        <.link
          navigate={"/hub/dd/decisions/#{@case_id}"}
          class="rounded-lg border border-gray-700 bg-gray-900 px-4 py-2 text-xs font-medium text-gray-300 hover:bg-gray-800 hover:text-white"
        >
          Back to Decision Detail
        </.link>
        <.link
          navigate="/hub/dd/decisions"
          class="rounded-lg border border-gray-700 bg-gray-900 px-4 py-2 text-xs font-medium text-gray-300 hover:bg-gray-800 hover:text-white"
        >
          All Decisions
        </.link>
      </div>
    </.nbs_report_shell>
    """
  end
end
