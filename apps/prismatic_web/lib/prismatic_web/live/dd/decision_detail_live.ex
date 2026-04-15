# TACH:INTEGRATION_OK - Cross-app integration tested
# DOCS:EXEMPT - LiveView callbacks documented via @moduledoc
# OTEL:NO_LOGGING_OK - UI display LiveView, logging handled at domain layer
defmodule PrismaticWeb.DD.DecisionDetailLive do
  @moduledoc """
  LiveView for viewing and interacting with a single decision case.

  This is the primary decision consumption screen, showing:
  - Case summary with recommendation badge
  - Evidence panel with provenance
  - Hypothesis competition with confidence scores
  - Multi-dimension scorecard breakdown
  - Recommendation with explanation
  - Outcome tracking for feedback loop
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.DD.DDLayout

  alias PrismaticDd.DecisionEngine
  alias PrismaticDd.Schemas.Recommendation

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    dc = load_case(id)

    socket =
      if dc do
        if connected?(socket) do
          try do
            Phoenix.PubSub.subscribe(Prismatic.PubSub, DecisionEngine.topic(id))
          rescue
            e in [ArgumentError, RuntimeError] ->
              require Logger

              Logger.warning("PubSub subscribe failed: #{inspect(e)}")
          end
        end

        socket
        |> assign(:dc, dc)
        |> assign(:page_title, dc.title)
        |> assign(:active_panel, "overview")
        |> assign(:show_add_evidence, false)
        |> assign(:show_outcome_form, false)
        |> assign(:processing, false)
      else
        socket
        |> assign(:dc, nil)
        |> assign(:page_title, "Not Found")
        |> assign(:active_panel, "overview")
        |> assign(:show_add_evidence, false)
        |> assign(:show_outcome_form, false)
        |> assign(:processing, false)
        |> put_flash(:error, "Decision case not found")
      end

    {:ok, socket}
  rescue
    e in [RuntimeError, ArgumentError, DBConnection.ConnectionError, KeyError, FunctionClauseError] ->
      require Logger

      Logger.warning("#{__MODULE__} mount failed: #{inspect(e)}")

      {:ok,
       assign(socket,
         dc: nil,
         page_title: "Error",
         active_panel: "overview",
         show_add_evidence: false,
         show_outcome_form: false,
         processing: false
       )}
  end

  @impl true
  def handle_event("switch_panel", %{"panel" => panel}, socket) do
    {:noreply, assign(socket, :active_panel, panel)}
  end

  @impl true
  def handle_event("toggle_add_evidence", _params, socket) do
    {:noreply, assign(socket, :show_add_evidence, !socket.assigns.show_add_evidence)}
  end

  @impl true
  def handle_event("add_evidence", params, socket) do
    attrs = %{
      title: Map.get(params, "title", ""),
      content: Map.get(params, "content", ""),
      category: Map.get(params, "category", "general"),
      direction: Map.get(params, "direction", "neutral"),
      reliability: parse_float(Map.get(params, "reliability", "0.5")),
      source_type: "manual"
    }

    case DecisionEngine.add_evidence(socket.assigns.dc.id, attrs) do
      {:ok, _} ->
        dc = load_case(socket.assigns.dc.id)
        {:noreply, socket |> assign(:dc, dc) |> assign(:show_add_evidence, false) |> put_flash(:info, "Evidence added")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Failed to add evidence")}
    end
  end

  @impl true
  def handle_event("import_findings", _params, socket) do
    case DecisionEngine.import_findings(socket.assigns.dc.id) do
      {:ok, count} ->
        dc = load_case(socket.assigns.dc.id)
        {:noreply, socket |> assign(:dc, dc) |> put_flash(:info, "Imported #{count} findings as evidence")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Failed to import findings")}
    end
  end

  @impl true
  def handle_event("generate_hypotheses", _params, socket) do
    case DecisionEngine.generate_hypotheses(socket.assigns.dc.id) do
      {:ok, hypotheses} ->
        dc = load_case(socket.assigns.dc.id)
        {:noreply, socket |> assign(:dc, dc) |> put_flash(:info, "Generated #{length(hypotheses)} hypotheses")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Failed to generate hypotheses")}
    end
  end

  @impl true
  def handle_event("run_pipeline", _params, socket) do
    socket = assign(socket, :processing, true)

    case DecisionEngine.run_pipeline(socket.assigns.dc.id) do
      {:ok, _result} ->
        dc = load_case(socket.assigns.dc.id)

        {:noreply,
         socket
         |> assign(:dc, dc)
         |> assign(:processing, false)
         |> put_flash(:info, "Scoring and recommendation complete")}

      {:error, reason} ->
        {:noreply, socket |> assign(:processing, false) |> put_flash(:error, "Pipeline failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("toggle_outcome_form", _params, socket) do
    {:noreply, assign(socket, :show_outcome_form, !socket.assigns.show_outcome_form)}
  end

  @impl true
  def handle_event("record_decision", params, socket) do
    attrs = %{
      decision_taken: Map.get(params, "decision_taken", "accepted"),
      hindsight_notes: Map.get(params, "hindsight_notes", "")
    }

    case DecisionEngine.record_decision(socket.assigns.dc.id, attrs) do
      {:ok, _} ->
        dc = load_case(socket.assigns.dc.id)

        {:noreply,
         socket |> assign(:dc, dc) |> assign(:show_outcome_form, false) |> put_flash(:info, "Decision recorded")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Failed to record decision")}
    end
  end

  @impl true
  def handle_event("record_outcome", params, socket) do
    outcome = List.first(socket.assigns.dc.outcome_records || [])

    if outcome do
      attrs = %{
        actual_outcome: Map.get(params, "actual_outcome", "pending"),
        correctness: Map.get(params, "correctness", "indeterminate"),
        outcome_date: Date.utc_today(),
        hindsight_notes: Map.get(params, "hindsight_notes", "")
      }

      case DecisionEngine.record_outcome(outcome.id, attrs) do
        {:ok, _} ->
          dc = load_case(socket.assigns.dc.id)
          {:noreply, socket |> assign(:dc, dc) |> put_flash(:info, "Outcome recorded")}

        {:error, _} ->
          {:noreply, put_flash(socket, :error, "Failed to record outcome")}
      end
    else
      {:noreply, put_flash(socket, :error, "No decision record found. Record decision first.")}
    end
  end

  # PubSub handlers - reload case on any change
  @impl true
  def handle_info({event, _data}, socket) when event in [:evidence_added, :scored, :recommended, :case_created] do
    dc = load_case(socket.assigns.dc && socket.assigns.dc.id)
    {:noreply, assign(socket, :dc, dc || socket.assigns.dc)}
  end

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <.dd_layout current_tab="decisions" page_title={@page_title}>
      <div :if={@dc == nil} class="text-center py-12 text-gray-400">
        <p>Decision case not found</p>
      </div>

      <div :if={@dc != nil} class="space-y-6">
        <%!-- Header with verdict badge --%>
        <div class="flex items-start justify-between">
          <div>
            <h2 class="text-lg font-semibold text-white">{@dc.title}</h2>
            <p class="text-sm text-gray-400 mt-1">
              <span class="font-medium text-gray-300">{@dc.subject_name}</span>
              · {@dc.subject_type} ·
              <span class={"px-2 py-0.5 rounded-full text-xs font-medium #{status_class(@dc.status)}"}>{@dc.status}</span>
            </p>
          </div>
          <%= if rec = latest_recommendation(@dc) do %>
            <div class={"px-4 py-2 rounded-lg text-center #{verdict_class(rec.verdict)}"}>
              <div class="text-xs uppercase tracking-wide opacity-75">Recommendation</div>
              <div class="text-lg font-bold">{Recommendation.verdict_label(rec.verdict)}</div>
              <div class="text-xs opacity-75">Confidence: {format_pct(rec.confidence)}</div>
            </div>
          <% end %>
        </div>

        <%!-- Action buttons --%>
        <div class="flex flex-wrap gap-2">
          <button
            :if={@dc.status in ["open", "evidence_gathering"]}
            phx-click="toggle_add_evidence"
            class="px-3 py-1.5 bg-white/5 hover:bg-white/10 text-gray-300 text-sm rounded-lg"
          >
            + Add Evidence
          </button>
          <button
            :if={@dc.case_id != nil}
            phx-click="import_findings"
            class="px-3 py-1.5 bg-white/5 hover:bg-white/10 text-gray-300 text-sm rounded-lg"
          >
            Import Findings
          </button>
          <button
            :if={@dc.hypotheses == []}
            phx-click="generate_hypotheses"
            class="px-3 py-1.5 bg-blue-600/20 hover:bg-blue-600/30 text-blue-300 text-sm rounded-lg"
          >
            Generate Hypotheses
          </button>
          <button
            :if={@dc.evidence_items != [] && @dc.hypotheses != []}
            phx-click="run_pipeline"
            disabled={@processing}
            class="px-3 py-1.5 bg-emerald-600/20 hover:bg-emerald-600/30 text-emerald-300 text-sm rounded-lg disabled:opacity-50"
          >
            {if @processing, do: "Scoring...", else: "Score & Recommend"}
          </button>
          <button
            :if={@dc.status == "decided" && @dc.outcome_records == []}
            phx-click="toggle_outcome_form"
            class="px-3 py-1.5 bg-purple-600/20 hover:bg-purple-600/30 text-purple-300 text-sm rounded-lg"
          >
            Record Decision
          </button>
          <.link
            navigate={~p"/hub/dd/decisions/#{@dc.id}/report"}
            class="inline-flex items-center gap-1.5 px-3 py-1.5 bg-indigo-600/20 hover:bg-indigo-600/30 text-indigo-300 text-sm rounded-lg"
          >
            <span class="hero-document-text h-4 w-4" /> NBS Report
          </.link>
          <.link
            navigate={~p"/hub/dd/decisions/calibration"}
            class="inline-flex items-center gap-1.5 px-3 py-1.5 bg-cyan-600/20 hover:bg-cyan-600/30 text-cyan-300 text-sm rounded-lg"
          >
            <span class="hero-chart-bar-square h-4 w-4" /> Calibration
          </.link>
        </div>

        <%!-- Add evidence form --%>
        <div :if={@show_add_evidence} class="bg-white/[0.03] rounded-lg border border-white/10 p-5">
          <h3 class="text-sm font-semibold text-white mb-3">Add Evidence</h3>
          <form phx-submit="add_evidence" class="space-y-3">
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label class="block text-xs font-medium text-gray-400 mb-1">Title</label>
                <input
                  type="text"
                  name="title"
                  required
                  class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm"
                />
              </div>
              <div>
                <label class="block text-xs font-medium text-gray-400 mb-1">Category</label>
                <select name="category" class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm">
                  <option value="legal">Legal</option>
                  <option value="financial">Financial</option>
                  <option value="integrity">Integrity</option>
                  <option value="reputation">Reputation</option>
                  <option value="technical">Technical</option>
                  <option value="relationships">Relationships</option>
                  <option value="general" selected>General</option>
                </select>
              </div>
              <div>
                <label class="block text-xs font-medium text-gray-400 mb-1">Direction</label>
                <select name="direction" class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm">
                  <option value="positive">Positive (supports favorable view)</option>
                  <option value="negative">Negative (indicates risk)</option>
                  <option value="neutral" selected>Neutral</option>
                  <option value="contradictory">Contradictory</option>
                </select>
              </div>
              <div>
                <label class="block text-xs font-medium text-gray-400 mb-1">Reliability (0-1)</label>
                <input
                  type="number"
                  name="reliability"
                  value="0.5"
                  min="0"
                  max="1"
                  step="0.1"
                  class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm"
                />
              </div>
            </div>
            <div>
              <label class="block text-xs font-medium text-gray-400 mb-1">Content</label>
              <textarea name="content" rows="2" class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm"></textarea>
            </div>
            <div class="flex gap-2">
              <button type="submit" class="px-3 py-1.5 bg-blue-600 text-white text-sm rounded-lg">Add</button>
              <button
                type="button"
                phx-click="toggle_add_evidence"
                class="px-3 py-1.5 bg-white/5 text-gray-400 text-sm rounded-lg"
              >
                Cancel
              </button>
            </div>
          </form>
        </div>

        <%!-- Panel tabs --%>
        <div class="flex gap-1 border-b border-white/5 pb-1">
          <%= for {panel, label} <- [{"overview", "Overview"}, {"evidence", "Evidence"}, {"hypotheses", "Hypotheses"}, {"scorecard", "Scorecard"}, {"outcome", "Outcome"}] do %>
            <button
              phx-click="switch_panel"
              phx-value-panel={panel}
              class={"px-3 py-2 text-sm rounded-t-lg #{if @active_panel == panel, do: "bg-white/[0.05] text-white font-medium", else: "text-gray-400 hover:text-gray-300"}"}
            >
              {label}
              {panel_badge(panel, @dc)}
            </button>
          <% end %>
        </div>

        <%!-- Panel content --%>
        <div class="min-h-[400px]">
          <%= case @active_panel do %>
            <% "overview" -> %>
              <.overview_panel dc={@dc} />
            <% "evidence" -> %>
              <.evidence_panel evidence={@dc.evidence_items} />
            <% "hypotheses" -> %>
              <.hypotheses_panel hypotheses={@dc.hypotheses} />
            <% "scorecard" -> %>
              <.scorecard_panel score_cards={@dc.score_cards} />
            <% "outcome" -> %>
              <.outcome_panel dc={@dc} show_outcome_form={@show_outcome_form} />
            <% _ -> %>
              <p class="text-gray-400">Unknown panel</p>
          <% end %>
        </div>
      </div>
    </.dd_layout>
    """
  end

  # === Panel Components ===

  defp overview_panel(assigns) do
    rec = latest_recommendation(assigns.dc)
    assigns = assign(assigns, :rec, rec)

    ~H"""
    <div class="space-y-4">
      <%!-- Recommendation summary --%>
      <div :if={@rec} class={"rounded-lg p-4 border #{verdict_border(@rec.verdict)}"}>
        <div class="flex items-center justify-between mb-2">
          <span class="text-sm font-semibold text-white">Recommendation</span>
          <span class={"px-2 py-0.5 rounded text-xs font-bold #{verdict_class(@rec.verdict)}"}>
            {Recommendation.verdict_label(@rec.verdict)}
          </span>
        </div>
        <p class="text-sm text-gray-300">{@rec.summary}</p>

        <div :if={@rec.what_would_change != []} class="mt-3">
          <p class="text-xs font-medium text-gray-400 mb-1">What would change the recommendation:</p>
          <ul class="space-y-1">
            <%= for item <- @rec.what_would_change do %>
              <li class="text-xs text-gray-400">· {item}</li>
            <% end %>
          </ul>
        </div>

        <div :if={@rec.missing_critical != []} class="mt-3">
          <p class="text-xs font-medium text-amber-400 mb-1">Missing critical evidence:</p>
          <div class="flex flex-wrap gap-1">
            <%= for cat <- @rec.missing_critical do %>
              <span class="px-2 py-0.5 bg-amber-900/30 text-amber-300 rounded text-xs">{cat}</span>
            <% end %>
          </div>
        </div>
      </div>

      <div :if={@rec == nil} class="text-center py-8 text-gray-500">
        <p>No recommendation yet. Add evidence, generate hypotheses, then run the scoring pipeline.</p>
      </div>

      <%!-- Quick stats --%>
      <div class="grid grid-cols-2 sm:grid-cols-4 gap-3">
        <div class="bg-white/[0.03] rounded-lg p-3 border border-white/5">
          <p class="text-xs text-gray-400">Evidence</p>
          <p class="text-xl font-bold text-white">{length(@dc.evidence_items)}</p>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-3 border border-white/5">
          <p class="text-xs text-gray-400">Hypotheses</p>
          <p class="text-xl font-bold text-white">{length(@dc.hypotheses)}</p>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-3 border border-white/5">
          <p class="text-xs text-gray-400">Score Versions</p>
          <p class="text-xl font-bold text-white">{length(@dc.score_cards)}</p>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-3 border border-white/5">
          <p class="text-xs text-gray-400">Outcomes</p>
          <p class="text-xl font-bold text-white">{length(@dc.outcome_records)}</p>
        </div>
      </div>
    </div>
    """
  end

  defp evidence_panel(assigns) do
    ~H"""
    <div class="space-y-2">
      <div :if={@evidence == []} class="text-center py-8 text-gray-500">
        <p>No evidence items yet. Add evidence manually or import from DD findings.</p>
      </div>
      <%= for e <- @evidence do %>
        <div class="bg-white/[0.03] rounded-lg p-3 border border-white/5">
          <div class="flex items-center justify-between">
            <div class="flex items-center gap-2">
              <span class={"w-2 h-2 rounded-full #{direction_dot(e.direction)}"}></span>
              <span class="text-sm font-medium text-white">{e.title}</span>
            </div>
            <div class="flex items-center gap-2">
              <span class="px-2 py-0.5 bg-white/5 text-gray-400 rounded text-xs">{e.category}</span>
              <span class="text-xs text-gray-500">rel: {format_pct(e.reliability)}</span>
            </div>
          </div>
          <p :if={e.content} class="text-xs text-gray-400 mt-1 line-clamp-2">{e.content}</p>
          <div class="flex items-center gap-2 mt-1">
            <span class="text-xs text-gray-600">{e.source_type}</span>
            <span :if={e.source_ref} class="text-xs text-gray-600">· {e.source_ref}</span>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp hypotheses_panel(assigns) do
    ~H"""
    <div class="space-y-3">
      <div :if={@hypotheses == []} class="text-center py-8 text-gray-500">
        <p>No hypotheses generated. Click "Generate Hypotheses" to create competing assessments.</p>
      </div>
      <%= for h <- @hypotheses do %>
        <div class="bg-white/[0.03] rounded-lg p-4 border border-white/5">
          <div class="flex items-start justify-between">
            <div class="flex-1">
              <div class="flex items-center gap-2">
                <span class={"px-2 py-0.5 rounded text-xs font-medium #{hypothesis_category_class(h.category)}"}>
                  {h.category}
                </span>
                <span class={"px-2 py-0.5 rounded text-xs #{hypothesis_status_class(h.status)}"}>{h.status}</span>
              </div>
              <p class="text-sm font-medium text-white mt-1">{h.label}</p>
            </div>
            <div class="text-right ml-4">
              <div class="text-xs text-gray-400">Confidence</div>
              <div class="text-lg font-bold text-white">
                {format_pct(h.posterior_confidence || h.prior_confidence)}
              </div>
              <div :if={h.posterior_confidence} class="text-xs text-gray-500">
                prior: {format_pct(h.prior_confidence)}
              </div>
            </div>
          </div>
          <div class="flex items-center gap-4 mt-2 text-xs text-gray-500">
            <span class="text-emerald-400">+{length(h.supporting_evidence_ids)} supporting</span>
            <span class="text-red-400">-{length(h.contradicting_evidence_ids)} contradicting</span>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp scorecard_panel(assigns) do
    sc = List.first(assigns.score_cards)
    assigns = assign(assigns, :sc, sc)

    ~H"""
    <div :if={@sc == nil} class="text-center py-8 text-gray-500">
      <p>No scorecard yet. Add evidence and run the scoring pipeline.</p>
    </div>
    <div :if={@sc} class="space-y-4">
      <%!-- Overall score --%>
      <div class="bg-white/[0.03] rounded-lg p-4 border border-white/5">
        <div class="flex items-center justify-between mb-3">
          <span class="text-sm font-semibold text-white">Overall Risk Score</span>
          <span class={"text-2xl font-bold #{score_color(@sc.overall_score)}"}>{@sc.overall_score}/100</span>
        </div>
        <div class="grid grid-cols-3 gap-3 text-center">
          <div>
            <p class="text-xs text-gray-400">Confidence</p>
            <p class="text-sm font-bold text-white">{format_pct(@sc.confidence)}</p>
          </div>
          <div>
            <p class="text-xs text-gray-400">Contradictions</p>
            <p class="text-sm font-bold text-white">{format_pct(@sc.contradiction_index)}</p>
          </div>
          <div>
            <p class="text-xs text-gray-400">Coverage</p>
            <p class="text-sm font-bold text-white">{format_pct(@sc.evidence_coverage)}</p>
          </div>
        </div>
      </div>

      <%!-- Dimension breakdown --%>
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
        <.dimension_bar label="Legal/Compliance" score={@sc.legal_compliance_score} weight={@sc.legal_weight} />
        <.dimension_bar label="Financial/Operational" score={@sc.financial_operational_score} weight={@sc.financial_weight} />
        <.dimension_bar
          label="Integrity/Transparency"
          score={@sc.integrity_transparency_score}
          weight={@sc.integrity_weight}
        />
        <.dimension_bar label="Evidence Completeness" score={@sc.evidence_completeness_score} weight={@sc.evidence_weight} />
      </div>

      <%!-- Top drivers --%>
      <div :if={@sc.top_drivers != []} class="bg-white/[0.03] rounded-lg p-4 border border-white/5">
        <h4 class="text-sm font-semibold text-white mb-2">Top Risk Drivers</h4>
        <div class="space-y-1">
          <%= for driver <- @sc.top_drivers do %>
            <div class="flex items-center justify-between text-xs">
              <span class="text-gray-300">{Map.get(driver, "title", "Unknown")}</span>
              <span class="text-gray-500">
                {Map.get(driver, "category", "")} · rel: {format_pct(Map.get(driver, "reliability", 0))}
              </span>
            </div>
          <% end %>
        </div>
      </div>

      <%!-- Contradictions --%>
      <div :if={@sc.contradictions != []} class="bg-amber-900/10 rounded-lg p-4 border border-amber-800/30">
        <h4 class="text-sm font-semibold text-amber-300 mb-2">Contradictions Detected</h4>
        <%= for c <- @sc.contradictions do %>
          <div class="text-xs text-amber-200 mb-1">
            <span class="font-medium">{Map.get(c, "category", "")}:</span>
            positive ({Enum.join(Map.get(c, "positive_evidence", []), ", ")})
            vs negative ({Enum.join(Map.get(c, "negative_evidence", []), ", ")})
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp outcome_panel(assigns) do
    outcome = List.first(assigns.dc.outcome_records || [])
    rec = latest_recommendation(assigns.dc)
    assigns = assigns |> assign(:outcome, outcome) |> assign(:rec, rec)

    ~H"""
    <div class="space-y-4">
      <%!-- No outcome yet --%>
      <div :if={@outcome == nil && @dc.status != "decided"} class="text-center py-8 text-gray-500">
        <p>Complete the scoring pipeline first, then record your decision and the actual outcome.</p>
      </div>

      <%!-- Record decision form --%>
      <div :if={@show_outcome_form && @outcome == nil} class="bg-white/[0.03] rounded-lg p-5 border border-white/10">
        <h3 class="text-sm font-semibold text-white mb-3">Record Your Decision</h3>
        <form phx-submit="record_decision" class="space-y-3">
          <div>
            <label class="block text-xs font-medium text-gray-400 mb-1">What did you decide?</label>
            <select name="decision_taken" class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm">
              <option value="accepted">Accepted the recommendation</option>
              <option value="rejected">Rejected the recommendation</option>
              <option value="modified">Modified / partially followed</option>
              <option value="deferred">Deferred decision</option>
            </select>
          </div>
          <div>
            <label class="block text-xs font-medium text-gray-400 mb-1">Notes</label>
            <textarea
              name="hindsight_notes"
              rows="2"
              class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm"
              placeholder="Why did you make this decision?"
            ></textarea>
          </div>
          <button type="submit" class="px-3 py-1.5 bg-purple-600 text-white text-sm rounded-lg">Save Decision</button>
        </form>
      </div>

      <%!-- Existing outcome --%>
      <div :if={@outcome} class="space-y-4">
        <div class="bg-white/[0.03] rounded-lg p-4 border border-white/5">
          <h4 class="text-sm font-semibold text-white mb-3">Decision Record</h4>
          <div class="grid grid-cols-2 gap-3 text-sm">
            <div>
              <span class="text-xs text-gray-400">Decision Taken</span>
              <p class="text-white font-medium">{@outcome.decision_taken}</p>
            </div>
            <div>
              <span class="text-xs text-gray-400">Recommended</span>
              <p class="text-white">{@outcome.recommended_verdict || "N/A"}</p>
            </div>
            <div :if={@outcome.actual_outcome}>
              <span class="text-xs text-gray-400">Actual Outcome</span>
              <p class={"font-medium #{outcome_color(@outcome.actual_outcome)}"}>{@outcome.actual_outcome}</p>
            </div>
            <div :if={@outcome.correctness}>
              <span class="text-xs text-gray-400">Correctness</span>
              <p class={"font-medium #{correctness_color(@outcome.correctness)}"}>{@outcome.correctness}</p>
            </div>
          </div>
          <p :if={@outcome.hindsight_notes} class="text-xs text-gray-400 mt-2 italic">{@outcome.hindsight_notes}</p>
        </div>

        <%!-- Record actual outcome --%>
        <div :if={@outcome.actual_outcome == nil} class="bg-white/[0.03] rounded-lg p-4 border border-white/10">
          <h4 class="text-sm font-semibold text-white mb-3">Record Actual Outcome</h4>
          <form phx-submit="record_outcome" class="space-y-3">
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label class="block text-xs font-medium text-gray-400 mb-1">What actually happened?</label>
                <select name="actual_outcome" class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm">
                  <option value="positive">Positive outcome</option>
                  <option value="negative">Negative outcome</option>
                  <option value="mixed">Mixed outcome</option>
                  <option value="pending">Still pending</option>
                </select>
              </div>
              <div>
                <label class="block text-xs font-medium text-gray-400 mb-1">Was the recommendation correct?</label>
                <select name="correctness" class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm">
                  <option value="correct">Correct</option>
                  <option value="partially_correct">Partially correct</option>
                  <option value="incorrect">Incorrect</option>
                  <option value="indeterminate">Cannot determine</option>
                </select>
              </div>
            </div>
            <div>
              <label class="block text-xs font-medium text-gray-400 mb-1">Hindsight Notes</label>
              <textarea
                name="hindsight_notes"
                rows="2"
                class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm"
                placeholder="What did you learn?"
              ></textarea>
            </div>
            <button type="submit" class="px-3 py-1.5 bg-purple-600 text-white text-sm rounded-lg">Record Outcome</button>
          </form>
        </div>
      </div>
    </div>
    """
  end

  # === Shared Components ===

  attr :label, :string, required: true
  attr :score, :integer, required: true
  attr :weight, :float, required: true

  defp dimension_bar(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-lg p-3 border border-white/5">
      <div class="flex items-center justify-between mb-1">
        <span class="text-xs font-medium text-gray-300">{@label}</span>
        <span class={"text-sm font-bold #{score_color(@score)}"}>{@score}/100</span>
      </div>
      <div class="w-full bg-white/10 rounded-full h-1.5">
        <div class={"h-1.5 rounded-full #{bar_color(@score)}"} style={"width: #{@score}%"}></div>
      </div>
      <span class="text-xs text-gray-600">weight: {round(@weight * 100)}%</span>
    </div>
    """
  end

  # === Helpers ===

  defp load_case(id) do
    DecisionEngine.get_case(id)
  rescue
    e in [RuntimeError, ArgumentError, DBConnection.ConnectionError, KeyError, FunctionClauseError, Ecto.QueryError] ->
      require Logger

      Logger.warning("#{__MODULE__} load_case failed: #{inspect(e)}")
      nil
  end

  defp latest_recommendation(dc) do
    case dc.recommendations do
      [rec | _] -> rec
      _ -> nil
    end
  end

  defp panel_badge("evidence", dc), do: "(#{length(dc.evidence_items)})"
  defp panel_badge("hypotheses", dc), do: "(#{length(dc.hypotheses)})"
  defp panel_badge("scorecard", dc), do: "(#{length(dc.score_cards)})"
  defp panel_badge("outcome", dc), do: "(#{length(dc.outcome_records)})"
  defp panel_badge(_, _), do: ""

  defp format_pct(nil), do: "N/A"
  defp format_pct(v) when is_float(v), do: "#{round(v * 100)}%"
  defp format_pct(v) when is_integer(v), do: "#{v}%"
  defp format_pct(_), do: "N/A"

  defp parse_float(str) when is_binary(str) do
    case Float.parse(str) do
      {f, _} -> f
      :error -> 0.5
    end
  end

  defp parse_float(_), do: 0.5

  defp status_class("open"), do: "bg-gray-800 text-gray-300"
  defp status_class("evidence_gathering"), do: "bg-blue-900/30 text-blue-300"
  defp status_class("scoring"), do: "bg-amber-900/30 text-amber-300"
  defp status_class("decided"), do: "bg-emerald-900/30 text-emerald-300"
  defp status_class("outcome_recorded"), do: "bg-purple-900/30 text-purple-300"
  defp status_class("closed"), do: "bg-gray-900 text-gray-500"
  defp status_class(_), do: "bg-gray-800 text-gray-400"

  defp verdict_class("proceed"), do: "bg-emerald-900/50 text-emerald-200 border border-emerald-600"
  defp verdict_class("proceed_with_conditions"), do: "bg-amber-900/50 text-amber-200 border border-amber-600"
  defp verdict_class("caution"), do: "bg-orange-900/50 text-orange-200 border border-orange-600"
  defp verdict_class("halt"), do: "bg-red-900/50 text-red-200 border border-red-600"
  defp verdict_class(_), do: "bg-gray-800 text-gray-400"

  defp verdict_border("proceed"), do: "border-emerald-700 bg-emerald-900/20"
  defp verdict_border("proceed_with_conditions"), do: "border-amber-700 bg-amber-900/20"
  defp verdict_border("caution"), do: "border-orange-700 bg-orange-900/20"
  defp verdict_border("halt"), do: "border-red-700 bg-red-900/20"
  defp verdict_border(_), do: "border-white/10 bg-white/[0.03]"

  defp score_color(score) when score <= 30, do: "text-emerald-400"
  defp score_color(score) when score <= 50, do: "text-amber-400"
  defp score_color(score) when score <= 70, do: "text-orange-400"
  defp score_color(_), do: "text-red-400"

  defp bar_color(score) when score <= 30, do: "bg-emerald-500"
  defp bar_color(score) when score <= 50, do: "bg-amber-500"
  defp bar_color(score) when score <= 70, do: "bg-orange-500"
  defp bar_color(_), do: "bg-red-500"

  defp direction_dot("positive"), do: "bg-emerald-500"
  defp direction_dot("negative"), do: "bg-red-500"
  defp direction_dot("contradictory"), do: "bg-amber-500"
  defp direction_dot(_), do: "bg-gray-500"

  defp hypothesis_category_class("risk"), do: "bg-red-900/30 text-red-300"
  defp hypothesis_category_class("opportunity"), do: "bg-emerald-900/30 text-emerald-300"
  defp hypothesis_category_class("integrity"), do: "bg-amber-900/30 text-amber-300"
  defp hypothesis_category_class("operational"), do: "bg-blue-900/30 text-blue-300"
  defp hypothesis_category_class(_), do: "bg-gray-800 text-gray-400"

  defp hypothesis_status_class("evaluated"), do: "bg-blue-900/20 text-blue-400"
  defp hypothesis_status_class("selected"), do: "bg-emerald-900/20 text-emerald-400"
  defp hypothesis_status_class("rejected"), do: "bg-red-900/20 text-red-400"
  defp hypothesis_status_class(_), do: "bg-white/5 text-gray-500"

  defp outcome_color("positive"), do: "text-emerald-400"
  defp outcome_color("negative"), do: "text-red-400"
  defp outcome_color("mixed"), do: "text-amber-400"
  defp outcome_color(_), do: "text-gray-400"

  defp correctness_color("correct"), do: "text-emerald-400"
  defp correctness_color("partially_correct"), do: "text-amber-400"
  defp correctness_color("incorrect"), do: "text-red-400"
  defp correctness_color(_), do: "text-gray-400"
end
