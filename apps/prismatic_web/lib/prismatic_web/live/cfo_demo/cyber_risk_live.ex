defmodule PrismaticWeb.CfoDemo.CyberRiskLive do
  @moduledoc """
  LiveView for the CFO-grade Cyber Risk demo flow.

  Two actions on a single module:

  - `:new` — input form (`/cfo-demo/cyber-risk/new`)
  - `:show` — result page (`/cfo-demo/cyber-risk/:id`)

  The LiveView reuses existing decision components and the
  `PrismaticDd.CfoDemo` context. No new design system is introduced.
  """

  use PrismaticWeb, :live_view

  alias PrismaticDd.CfoDemo
  alias PrismaticDd.CfoDemo.{Exporter, Summarizer}
  alias PrismaticDd.Schemas.CfoAssessment

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "CFO Cyber-Risk Assessment")
     |> assign(:flash_export_uri, nil)}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    socket =
      try do
        load_for_action(socket, socket.assigns.live_action, params)
      rescue
        # ZERO:RESCUE_OK — Defensive boundary so a missing/corrupt assessment
        # row does not 500 the LiveView. Render an empty state instead.
        e ->
          Logger.warning("[CyberRiskLive] handle_params failure: #{inspect(e)}")
          assign_safe_defaults(socket)
      end

    {:noreply, socket}
  end

  defp load_for_action(socket, :new, _params) do
    socket
    |> assign(:assessment, nil)
    |> assign(:summary, nil)
    |> assign(:form, build_form())
    |> assign(:recent, CfoDemo.list_recent(5))
  end

  defp load_for_action(socket, :show, %{"id" => id}) do
    case CfoDemo.get_assessment(id) do
      nil ->
        socket
        |> put_flash(:error, "Assessment #{id} was not found.")
        |> push_navigate(to: ~p"/cfo-demo/cyber-risk/new")

      %CfoAssessment{} = assessment ->
        if connected?(socket) and assessment.status == "running" do
          Phoenix.PubSub.subscribe(Prismatic.PubSub, CfoDemo.topic(assessment.id))
        end

        socket
        |> assign(:assessment, assessment)
        |> assign(:summary, build_summary(assessment))
    end
  end

  defp load_for_action(socket, _action, _params), do: assign_safe_defaults(socket)

  defp assign_safe_defaults(socket) do
    socket
    |> assign(:assessment, nil)
    |> assign(:summary, nil)
    |> assign(:form, build_form())
    |> assign(:recent, [])
  end

  defp build_form(attrs \\ %{}) do
    to_form(
      %{
        "company_name" => Map.get(attrs, "company_name", ""),
        "domain" => Map.get(attrs, "domain", ""),
        "notes" => Map.get(attrs, "notes", "")
      },
      as: "assessment"
    )
  end

  defp build_summary(%CfoAssessment{envelope_snapshot: snapshot} = a)
       when is_map(snapshot) and map_size(snapshot) > 0 do
    Summarizer.summarize(snapshot, company_name: a.company_name, domain: a.domain)
  end

  defp build_summary(%CfoAssessment{} = a) do
    Summarizer.summarize(%{}, company_name: a.company_name, domain: a.domain)
  end

  # ---------------------------------------------------------------------------
  # Events
  # ---------------------------------------------------------------------------

  @impl true
  def handle_event("validate", %{"assessment" => params}, socket) do
    {:noreply, assign(socket, :form, build_form(params))}
  end

  def handle_event("submit", %{"assessment" => params}, socket) do
    attrs = %{
      company_name: String.trim(Map.get(params, "company_name", "")),
      domain: nilify(Map.get(params, "domain", "")),
      notes: nilify(Map.get(params, "notes", ""))
    }

    case CfoDemo.create_assessment(attrs) do
      {:ok, %CfoAssessment{id: id}} ->
        {:noreply,
         socket
         |> put_flash(:info, "Assessment started. Pipeline running…")
         |> push_navigate(to: ~p"/cfo-demo/cyber-risk/#{id}")}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply,
         socket
         |> assign(:form, to_form(changeset, as: "assessment"))
         |> put_flash(:error, "Please correct the highlighted fields.")}
    end
  end

  def handle_event("export", %{"format" => format}, socket) do
    with %CfoAssessment{} = assessment <- socket.assigns[:assessment],
         {:ok, %{content: content, content_type: content_type, filename: filename}} <-
           Exporter.export(assessment, parse_format(format)) do
      payload = %{
        filename: filename,
        content_type: content_type,
        data: Base.encode64(content)
      }

      {:noreply, push_event(socket, "cfo_demo:download", payload)}
    else
      nil ->
        {:noreply, put_flash(socket, :error, "Open a completed assessment before exporting.")}

      {:error, :not_implemented} ->
        {:noreply, put_flash(socket, :info, "PDF export is planned for V2. Use HTML or Markdown for now.")}

      {:error, reason} ->
        Logger.warning("[CyberRiskLive] export failed: #{inspect(reason)}")
        {:noreply, put_flash(socket, :error, "Export failed: #{inspect(reason)}")}
    end
  end

  # The unhandled-event fallback (for global JS hooks like PagePerformance)
  # is injected centrally by `PrismaticWeb.__inject_unhandled_event_fallback__/1`
  # via `use PrismaticWeb, :live_view`.

  # ---------------------------------------------------------------------------
  # PubSub-driven progress updates
  # ---------------------------------------------------------------------------

  @impl true
  def handle_info({:cfo_demo_updated, %CfoAssessment{id: id} = assessment}, socket) do
    case socket.assigns[:assessment] do
      %CfoAssessment{id: ^id} ->
        {:noreply,
         socket
         |> assign(:assessment, assessment)
         |> assign(:summary, build_summary(assessment))}

      _ ->
        {:noreply, socket}
    end
  end

  def handle_info(_other, socket), do: {:noreply, socket}

  # ---------------------------------------------------------------------------
  # Render
  # ---------------------------------------------------------------------------

  @impl true
  def render(assigns) do
    ~H"""
    <div class="mx-auto max-w-5xl p-6 space-y-8">
      <header class="flex items-start justify-between gap-4">
        <div>
          <h1 class="text-2xl font-semibold text-white">CFO Cyber-Risk Assessment</h1>
          <p class="text-sm text-gray-400 mt-1">
            From a company name and domain to a quantified, evidence-backed verdict the CFO can sign off on.
          </p>
        </div>
        <.link
          :if={@live_action == :show}
          navigate={~p"/cfo-demo/cyber-risk/new"}
          class="text-sm text-blue-400 hover:text-blue-300"
        >
          + New assessment
        </.link>
      </header>

      <%= if @live_action == :new do %>
        {form_panel(assigns)}
      <% else %>
        {result_panel(assigns)}
      <% end %>
    </div>
    """
  end

  defp form_panel(assigns) do
    ~H"""
    <section class="rounded-xl border border-white/10 bg-white/[0.03] p-6 space-y-6">
      <div>
        <h2 class="text-lg font-semibold text-white">Run an assessment</h2>
        <p class="text-sm text-gray-400 mt-1">
          Enter a company name and (optionally) a domain. We will run the existing DD pipeline
          (Czech registries by default) and produce a CFO-readable report.
        </p>
      </div>

      <.simple_form for={@form} phx-change="validate" phx-submit="submit" id="cfo-cyber-risk-form">
        <.input
          field={@form[:company_name]}
          type="text"
          label="Company name"
          placeholder="Acme s.r.o."
          required
        />
        <.input
          field={@form[:domain]}
          type="text"
          label="Domain (optional)"
          placeholder="acme.com"
        />
        <.input
          field={@form[:notes]}
          type="textarea"
          label="Notes (optional)"
          placeholder="Context the analyst should know."
        />
        <:actions>
          <.button phx-disable-with="Running pipeline…">Run assessment</.button>
        </:actions>
      </.simple_form>

      <%= if @recent != [] do %>
        <div class="border-t border-white/10 pt-4">
          <h3 class="text-sm font-semibold text-gray-300 mb-2">Recent assessments</h3>
          <ul class="space-y-1">
            <%= for a <- @recent do %>
              <li>
                <.link
                  navigate={~p"/cfo-demo/cyber-risk/#{a.id}"}
                  class="text-sm text-blue-400 hover:text-blue-300"
                >
                  {a.company_name}
                </.link>
                <span class="text-xs text-gray-500">
                  · {a.status} · {Calendar.strftime(a.inserted_at, "%Y-%m-%d %H:%M")}
                </span>
              </li>
            <% end %>
          </ul>
        </div>
      <% end %>
    </section>
    """
  end

  defp result_panel(assigns) do
    ~H"""
    <section class="space-y-6" id="cfo-cyber-risk-result" phx-hook="CfoDemoDownload">
      <%= if @assessment do %>
        <div class="rounded-xl border border-white/10 bg-white/[0.03] p-6 space-y-2">
          <div class="flex items-center justify-between gap-4">
            <div>
              <h2 class="text-xl font-semibold text-white">
                {@assessment.company_name}
              </h2>
              <p :if={@assessment.domain} class="text-sm text-gray-400">
                <code>{@assessment.domain}</code>
              </p>
            </div>
            <span class={"text-xs uppercase tracking-wide px-2 py-1 rounded #{status_classes(@assessment.status)}"}>
              {@assessment.status}
            </span>
          </div>
          <p :if={@assessment.notes} class="text-sm text-gray-400 italic">
            “{@assessment.notes}”
          </p>
          <div class="flex flex-wrap gap-3 text-xs text-gray-500 pt-2 border-t border-white/5">
            <span>
              Assessment id <code class="text-gray-400">{short_id(@assessment.id)}</code>
            </span>
            <span :if={@assessment.case_id}>
              · DD case id <code class="text-gray-400">{short_id(@assessment.case_id)}</code>
              <span class="text-gray-600">(internal — DD case detail requires authenticated session)</span>
            </span>
          </div>
        </div>

        <%= if @assessment.status == "running" do %>
          <div class="rounded-lg border border-blue-500/30 bg-blue-500/10 p-4 text-sm text-blue-200">
            Running OSINT collection and decision pipeline. This page updates automatically when the
            assessment completes.
          </div>
        <% end %>

        <%= if @assessment.status == "failed" do %>
          <div class="rounded-lg border border-red-500/30 bg-red-500/10 p-4 text-sm text-red-200">
            <strong>Assessment failed.</strong>
            <span :if={@assessment.error}>{@assessment.error}</span>
          </div>
        <% end %>

        <%= if @summary do %>
          {board_outcome_block(assigns)}
          {score_summary_block(assigns)}
          {executive_block(assigns)}
          {findings_block(assigns)}
          {unknowns_block(assigns)}
          {action_block(assigns)}
          {capability_block(assigns)}
          {export_block(assigns)}
          {raw_pipeline_block(assigns)}
        <% end %>
      <% else %>
        <p class="text-sm text-gray-400">Assessment not available.</p>
      <% end %>
    </section>
    """
  end

  defp score_summary_block(assigns) do
    ~H"""
    <div class="rounded-xl border border-white/10 bg-white/[0.03] p-6">
      <h3 class="text-sm font-semibold text-gray-300 mb-4 uppercase tracking-wide">
        Quantified outcome
      </h3>
      <dl class="grid grid-cols-1 md:grid-cols-3 gap-4">
        <div class="rounded-lg bg-white/5 p-4">
          <dt class="text-xs text-gray-400 uppercase tracking-wide">Overall risk score</dt>
          <dd class="text-2xl font-semibold text-white mt-1">
            {score_text(@summary.overall_score)}
          </dd>
        </div>
        <div class="rounded-lg bg-white/5 p-4">
          <dt class="text-xs text-gray-400 uppercase tracking-wide">Confidence</dt>
          <dd class="text-2xl font-semibold text-white mt-1">
            {confidence_text(@summary.confidence)}
          </dd>
        </div>
        <div class="rounded-lg bg-white/5 p-4">
          <dt class="text-xs text-gray-400 uppercase tracking-wide">CFO severity</dt>
          <dd class={"text-2xl font-semibold mt-1 #{severity_color(@summary.cfo_severity_level)}"}>
            {@summary.cfo_severity_level}
          </dd>
        </div>
      </dl>
    </div>
    """
  end

  defp executive_block(assigns) do
    ~H"""
    <div class="rounded-xl border border-white/10 bg-white/[0.03] p-6 space-y-4">
      <div>
        <h3 class="text-sm font-semibold text-gray-300 uppercase tracking-wide">Executive summary</h3>
        <p class="text-sm text-gray-200 mt-2 whitespace-pre-line">
          {@assessment.executive_summary || @summary.executive_summary}
        </p>
      </div>
      <div>
        <h3 class="text-sm font-semibold text-gray-300 uppercase tracking-wide">Recommendation</h3>
        <p class="text-sm text-gray-200 mt-2">
          {@assessment.cfo_recommendation || @summary.cfo_recommendation}
        </p>
      </div>
    </div>
    """
  end

  defp findings_block(assigns) do
    ~H"""
    <div class="rounded-xl border border-white/10 bg-white/[0.03] p-6">
      <h3 class="text-sm font-semibold text-gray-300 uppercase tracking-wide mb-4">Top findings</h3>
      <%= if @summary.top_findings == [] do %>
        <p class="text-sm text-gray-500 italic">No material findings recorded.</p>
      <% else %>
        <ol class="space-y-3">
          <%= for {f, idx} <- Enum.with_index(@summary.top_findings, 1) do %>
            <li class="rounded-lg bg-white/5 p-4">
              <div class="flex items-center justify-between gap-2">
                <span class="text-sm font-medium text-white">
                  {idx}. {f.title}
                </span>
                <span class={"text-xs uppercase tracking-wide px-2 py-1 rounded #{severity_pill(f.severity)}"}>
                  {f.severity}
                </span>
              </div>
              <p class="text-xs text-gray-400 mt-1">
                {f.category}<span :if={f.confidence}> · confidence <%= percent_text(f.confidence) %></span>
              </p>
              <p :if={f.summary && f.summary != ""} class="text-sm text-gray-300 mt-2">{f.summary}</p>
            </li>
          <% end %>
        </ol>
      <% end %>
    </div>
    """
  end

  defp unknowns_block(assigns) do
    ~H"""
    <div class="rounded-xl border border-yellow-500/20 bg-yellow-500/5 p-6">
      <h3 class="text-sm font-semibold text-yellow-200 uppercase tracking-wide mb-3">
        What is unknown
      </h3>
      <%= if @summary.what_is_unknown == [] do %>
        <p class="text-sm text-gray-500 italic">No explicit unknowns identified.</p>
      <% else %>
        <ul class="list-disc list-inside text-sm text-yellow-100 space-y-1">
          <%= for u <- @summary.what_is_unknown do %>
            <li>{u}</li>
          <% end %>
        </ul>
      <% end %>
    </div>
    """
  end

  defp action_block(assigns) do
    ~H"""
    <div class="rounded-xl border border-blue-500/30 bg-blue-500/5 p-6">
      <h3 class="text-sm font-semibold text-blue-200 uppercase tracking-wide mb-2">
        Recommended next action
      </h3>
      <p class="text-sm text-blue-100">{@summary.recommended_next_action}</p>
    </div>
    """
  end

  defp capability_block(assigns) do
    ~H"""
    <div class="rounded-xl border border-white/10 bg-white/[0.03] p-6">
      <h3 class="text-sm font-semibold text-gray-300 uppercase tracking-wide mb-3">
        Why trust this — capability trace
      </h3>
      <%= if @summary.capability_trace == [] do %>
        <p class="text-sm text-gray-500 italic">No capability trace captured.</p>
      <% else %>
        <table class="min-w-full text-sm">
          <thead>
            <tr class="text-xs uppercase tracking-wide text-gray-400">
              <th class="text-left pb-2">Stage</th>
              <th class="text-left pb-2">Module</th>
              <th class="text-right pb-2">Duration</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-white/5">
            <%= for stage <- @summary.capability_trace do %>
              <tr>
                <td class="py-2 text-gray-200">{stage.stage}</td>
                <td class="py-2 text-gray-400">{stage.module}</td>
                <td class="py-2 text-right text-gray-400">
                  {duration_text(stage.duration_ms)}
                </td>
              </tr>
            <% end %>
          </tbody>
        </table>
      <% end %>
    </div>
    """
  end

  defp board_outcome_block(assigns) do
    ~H"""
    <div class={"rounded-xl border p-6 #{board_card_classes(@summary.board_verdict)}"}>
      <p class="text-xs uppercase tracking-wide opacity-70">Board outcome</p>
      <p class="text-3xl font-semibold mt-1">{@summary.board_verdict}</p>
      <p class="text-sm opacity-80 mt-2">
        {@assessment.cfo_recommendation || @summary.cfo_recommendation}
      </p>
    </div>
    """
  end

  defp raw_pipeline_block(assigns) do
    ~H"""
    <details class="rounded-xl border border-white/10 bg-white/[0.02] p-4 text-xs text-gray-400">
      <summary class="cursor-pointer text-gray-300 select-none">
        Raw pipeline trace (engineer view)
      </summary>
      <pre class="mt-3 max-h-96 overflow-auto whitespace-pre-wrap break-all"><code>{raw_snapshot_json(@assessment)}</code></pre>
    </details>
    """
  end

  defp export_block(assigns) do
    ~H"""
    <div class="rounded-xl border border-white/10 bg-white/[0.03] p-6">
      <h3 class="text-sm font-semibold text-gray-300 uppercase tracking-wide mb-3">Export</h3>
      <div class="flex flex-wrap gap-2">
        <button
          type="button"
          phx-click="export"
          phx-value-format="html"
          class="rounded-md bg-blue-600 hover:bg-blue-500 px-3 py-2 text-sm font-medium text-white"
        >
          Download HTML
        </button>
        <button
          type="button"
          phx-click="export"
          phx-value-format="markdown"
          class="rounded-md bg-white/10 hover:bg-white/20 px-3 py-2 text-sm font-medium text-white"
        >
          Download Markdown
        </button>
        <button
          type="button"
          phx-click="export"
          phx-value-format="pdf"
          class="rounded-md bg-white/5 px-3 py-2 text-sm font-medium text-gray-400 cursor-not-allowed"
          title="PDF export is planned for V2"
        >
          PDF (V2)
        </button>
      </div>
    </div>
    """
  end

  # --- formatting helpers ----------------------------------------------------

  defp score_text(nil), do: "—"
  defp score_text(score) when is_number(score), do: "#{Float.round(score / 1.0, 1)}/100"

  defp confidence_text(nil), do: "—"
  defp confidence_text(c) when is_number(c), do: "#{trunc(Float.round(c * 100, 0))}%"

  defp percent_text(nil), do: "—"
  defp percent_text(c) when is_number(c), do: "#{trunc(Float.round(c * 100, 0))}%"

  defp duration_text(nil), do: "—"
  defp duration_text(ms) when is_number(ms), do: "#{trunc(ms)} ms"

  defp severity_color("informational"), do: "text-green-300"
  defp severity_color("watch"), do: "text-yellow-300"
  defp severity_color("actionable"), do: "text-orange-300"
  defp severity_color("urgent"), do: "text-red-300"
  defp severity_color("critical"), do: "text-red-400"
  defp severity_color(_), do: "text-gray-300"

  defp board_card_classes("Proceed"), do: "border-green-500/30 bg-green-500/5 text-green-100"

  defp board_card_classes("Proceed with conditions"), do: "border-yellow-500/30 bg-yellow-500/5 text-yellow-100"

  defp board_card_classes("Pause"), do: "border-orange-500/30 bg-orange-500/5 text-orange-100"

  defp board_card_classes("Reject"), do: "border-red-500/30 bg-red-500/5 text-red-100"

  defp board_card_classes(_), do: "border-white/10 bg-white/[0.03] text-gray-200"

  defp short_id(nil), do: "—"

  defp short_id(id) when is_binary(id) do
    case String.length(id) do
      n when n > 8 -> String.slice(id, 0, 8) <> "…"
      _ -> id
    end
  end

  defp short_id(other), do: to_string(other)

  defp raw_snapshot_json(assessment) do
    snapshot = Map.get(assessment, :envelope_snapshot) || %{}

    case Jason.encode(snapshot, pretty: true) do
      {:ok, encoded} -> encoded
      {:error, _} -> inspect(snapshot, pretty: true, limit: :infinity)
    end
  end

  defp severity_pill(level) do
    case to_string(level) do
      "low" -> "bg-green-500/10 text-green-300"
      "medium" -> "bg-yellow-500/10 text-yellow-300"
      "high" -> "bg-orange-500/10 text-orange-300"
      "critical" -> "bg-red-500/10 text-red-300"
      _ -> "bg-white/5 text-gray-300"
    end
  end

  defp status_classes("completed"), do: "bg-green-500/10 text-green-300"
  defp status_classes("running"), do: "bg-blue-500/10 text-blue-300"
  defp status_classes("failed"), do: "bg-red-500/10 text-red-300"
  defp status_classes(_), do: "bg-white/5 text-gray-300"

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp nilify(""), do: nil
  defp nilify(nil), do: nil

  defp nilify(value) when is_binary(value) do
    case String.trim(value) do
      "" -> nil
      other -> other
    end
  end

  defp parse_format("html"), do: :html
  defp parse_format("markdown"), do: :markdown
  defp parse_format("md"), do: :markdown
  defp parse_format("pdf"), do: :pdf
  defp parse_format(_), do: :markdown
end
