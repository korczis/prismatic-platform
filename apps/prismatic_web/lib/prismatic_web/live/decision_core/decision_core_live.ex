# TACH:INTEGRATION_OK - Cross-app integration tested
# DOCS:EXEMPT - LiveView callbacks documented via @moduledoc
# OTEL:NO_LOGGING_OK - UI display LiveView, logging handled at domain layer
defmodule PrismaticWeb.DecisionCore.DecisionCoreLive do
  @moduledoc """
  LiveView for the Decision Core - submit decisions, view traces, attach outcomes.

  Provides:
  - Decision input submission form
  - Decision list with status
  - Full trace view (hypotheses, evaluations, decision, outcome)
  - Outcome attachment
  - Calibration summary
  """

  use PrismaticWeb, :live_view

  alias PrismaticDd.Decisions

  @impl true
  def mount(_params, _session, socket) do
    inputs =
      try do
        Decisions.list_decision_inputs(limit: 20)
      rescue
        e in [
          RuntimeError,
          ArgumentError,
          DBConnection.ConnectionError,
          Postgrex.Error,
          Ecto.QueryError,
          UndefinedFunctionError
        ] ->
          require Logger

          Logger.warning("#{__MODULE__} mount failed: #{inspect(e)}")
          []
      end

    {:ok,
     assign(socket,
       page_title: "Decision Core",
       inputs: inputs,
       selected_trace: nil,
       view: :list,
       form:
         to_form(%{
           "title" => "",
           "problem_statement" => "",
           "context" => "",
           "structured_data" => "",
           "constraints" => ""
         }),
       outcome_form: to_form(%{"outcome_label" => "success", "success_score" => "0.5", "notes" => ""}),
       submitting: false,
       error: nil,
       calibration: nil
     )}
  end

  @impl true
  def handle_params(%{"id" => id}, _uri, socket) do
    trace =
      try do
        Decisions.get_decision_trace(id)
      rescue
        e in [
          RuntimeError,
          ArgumentError,
          DBConnection.ConnectionError,
          Postgrex.Error,
          Ecto.QueryError,
          UndefinedFunctionError
        ] ->
          require Logger

          Logger.warning("#{__MODULE__} get_decision_trace failed: #{inspect(e)}")
          nil
      end

    if trace do
      {:noreply, assign(socket, selected_trace: trace, view: :trace)}
    else
      {:noreply, assign(socket, error: "Decision not found", view: :list)}
    end
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("submit_decision", params, socket) do
    structured_data = parse_json_field(params["structured_data"])
    constraints = parse_json_field(params["constraints"])

    attrs = %{
      title: params["title"],
      problem_statement: params["problem_statement"],
      context: params["context"],
      structured_data: structured_data,
      constraints: constraints,
      source_type: "manual"
    }

    socket = assign(socket, submitting: true, error: nil)

    case Decisions.run_pipeline(attrs) do
      {:ok, trace} ->
        inputs = Decisions.list_decision_inputs(limit: 20)

        {:noreply,
         assign(socket,
           selected_trace: trace,
           view: :trace,
           inputs: inputs,
           submitting: false,
           form:
             to_form(%{
               "title" => "",
               "problem_statement" => "",
               "context" => "",
               "structured_data" => "",
               "constraints" => ""
             })
         )}

      {:error, %Ecto.Changeset{} = changeset} ->
        errors = Ecto.Changeset.traverse_errors(changeset, fn {msg, _opts} -> msg end)

        {:noreply,
         assign(socket,
           error: "Validation error: #{inspect(errors)}",
           submitting: false
         )}

      {:error, reason} ->
        {:noreply, assign(socket, error: "Error: #{inspect(reason)}", submitting: false)}
    end
  end

  def handle_event("submit_outcome", params, socket) do
    trace = socket.assigns.selected_trace

    if trace && trace.decision do
      success_score =
        case Float.parse(params["success_score"] || "0.5") do
          {f, _} -> max(0.0, min(1.0, f))
          :error -> 0.5
        end

      attrs = %{
        outcome_label: params["outcome_label"] || "success",
        success_score: success_score,
        notes: params["notes"],
        measured_at: DateTime.utc_now()
      }

      case Decisions.attach_outcome(trace.decision.id, attrs) do
        {:ok, _result} ->
          updated_trace = Decisions.get_decision_trace(trace.input.id)
          inputs = Decisions.list_decision_inputs(limit: 20)

          {:noreply,
           assign(socket,
             selected_trace: updated_trace,
             inputs: inputs,
             error: nil
           )}

        {:error, reason} ->
          {:noreply, assign(socket, error: "Outcome error: #{inspect(reason)}")}
      end
    else
      {:noreply, assign(socket, error: "No decision to attach outcome to")}
    end
  end

  def handle_event("view_trace", %{"id" => id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/hub/decision-core/#{id}")}
  end

  def handle_event("view_list", _params, socket) do
    inputs = Decisions.list_decision_inputs(limit: 20)
    {:noreply, assign(socket, view: :list, selected_trace: nil, inputs: inputs, error: nil)}
  end

  def handle_event("view_new", _params, socket) do
    {:noreply, assign(socket, view: :new, selected_trace: nil, error: nil)}
  end

  def handle_event("view_calibration", _params, socket) do
    calibration =
      try do
        Decisions.calibration_summary()
      rescue
        e in [
          RuntimeError,
          ArgumentError,
          DBConnection.ConnectionError,
          Postgrex.Error,
          Ecto.QueryError,
          UndefinedFunctionError
        ] ->
          require Logger

          Logger.warning("#{__MODULE__} calibration_summary failed: #{inspect(e)}")
          %{total_events: 0, mean_absolute_error: 0.0, mean_delta: 0.0, buckets: %{}}
      end

    {:noreply, assign(socket, view: :calibration, calibration: calibration, error: nil)}
  end

  # -- Render --

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-6xl mx-auto p-4">
      <div class="flex items-center justify-between mb-6">
        <h1 class="text-2xl font-bold text-white">Decision Core</h1>
        <div class="flex gap-2">
          <button
            phx-click="view_list"
            class={"px-3 py-1.5 text-sm rounded #{if @view == :list, do: "bg-blue-600 text-white", else: "bg-gray-700 text-gray-300 hover:bg-gray-600"}"}
          >
            List
          </button>
          <button
            phx-click="view_new"
            class={"px-3 py-1.5 text-sm rounded #{if @view == :new, do: "bg-blue-600 text-white", else: "bg-gray-700 text-gray-300 hover:bg-gray-600"}"}
          >
            New Decision
          </button>
          <button
            phx-click="view_calibration"
            class={"px-3 py-1.5 text-sm rounded #{if @view == :calibration, do: "bg-blue-600 text-white", else: "bg-gray-700 text-gray-300 hover:bg-gray-600"}"}
          >
            Calibration
          </button>
        </div>
      </div>

      <%= if @error do %>
        <div class="p-3 mb-4 text-sm text-red-300 bg-red-900/50 border border-red-700 rounded-lg">
          {@error}
        </div>
      <% end %>

      <%= case @view do %>
        <% :list -> %>
          <.render_list inputs={@inputs} />
        <% :new -> %>
          <.render_form form={@form} submitting={@submitting} />
        <% :trace -> %>
          <.render_trace trace={@selected_trace} outcome_form={@outcome_form} />
        <% :calibration -> %>
          <.render_calibration calibration={@calibration} />
      <% end %>
    </div>
    """
  end

  defp render_list(assigns) do
    ~H"""
    <div class="bg-gray-800 border border-gray-700 rounded-lg overflow-hidden">
      <table class="w-full text-sm text-left text-gray-300">
        <thead class="text-xs text-gray-400 uppercase bg-gray-900">
          <tr>
            <th class="px-4 py-3">Title</th>
            <th class="px-4 py-3">Status</th>
            <th class="px-4 py-3">Source</th>
            <th class="px-4 py-3">Created</th>
            <th class="px-4 py-3">Actions</th>
          </tr>
        </thead>
        <tbody>
          <%= for input <- @inputs do %>
            <tr class="border-t border-gray-700 hover:bg-gray-750">
              <td class="px-4 py-3 font-medium text-white">{input.title}</td>
              <td class="px-4 py-3">
                <span class={"px-2 py-0.5 text-xs rounded #{status_color(input.status)}"}>
                  {input.status}
                </span>
              </td>
              <td class="px-4 py-3">{input.source_type}</td>
              <td class="px-4 py-3">{format_datetime(input.inserted_at)}</td>
              <td class="px-4 py-3">
                <button phx-click="view_trace" phx-value-id={input.id} class="text-blue-400 hover:text-blue-300 text-sm">
                  View Trace
                </button>
              </td>
            </tr>
          <% end %>
          <%= if @inputs == [] do %>
            <tr>
              <td colspan="5" class="px-4 py-8 text-center text-gray-500">
                No decisions yet. Submit one to get started.
              </td>
            </tr>
          <% end %>
        </tbody>
      </table>
    </div>
    """
  end

  defp render_form(assigns) do
    ~H"""
    <div class="bg-gray-800 border border-gray-700 rounded-lg p-6">
      <h2 class="text-lg font-semibold text-white mb-4">Submit Decision Request</h2>
      <form phx-submit="submit_decision" class="space-y-4">
        <div>
          <label class="block text-sm font-medium text-gray-300 mb-1">Title *</label>
          <input
            type="text"
            name="title"
            value={@form["title"].value}
            required
            class="w-full px-3 py-2 bg-gray-900 border border-gray-600 rounded text-white text-sm focus:ring-blue-500 focus:border-blue-500"
            placeholder="e.g., Should we invest in Acme Corp?"
          />
        </div>
        <div>
          <label class="block text-sm font-medium text-gray-300 mb-1">Problem Statement *</label>
          <textarea
            name="problem_statement"
            required
            rows="3"
            class="w-full px-3 py-2 bg-gray-900 border border-gray-600 rounded text-white text-sm focus:ring-blue-500 focus:border-blue-500"
            placeholder="Describe the decision problem in detail..."
          ><%= @form["problem_statement"].value %></textarea>
        </div>
        <div>
          <label class="block text-sm font-medium text-gray-300 mb-1">Context</label>
          <textarea
            name="context"
            rows="2"
            class="w-full px-3 py-2 bg-gray-900 border border-gray-600 rounded text-white text-sm focus:ring-blue-500 focus:border-blue-500"
            placeholder="Additional context..."
          ><%= @form["context"].value %></textarea>
        </div>
        <div class="grid grid-cols-2 gap-4">
          <div>
            <label class="block text-sm font-medium text-gray-300 mb-1">Structured Data (JSON)</label>
            <textarea
              name="structured_data"
              rows="3"
              class="w-full px-3 py-2 bg-gray-900 border border-gray-600 rounded text-white text-sm font-mono focus:ring-blue-500 focus:border-blue-500"
              placeholder='{"revenue": 1000000, "employees": 50}'
            ><%= @form["structured_data"].value %></textarea>
          </div>
          <div>
            <label class="block text-sm font-medium text-gray-300 mb-1">Constraints (JSON)</label>
            <textarea
              name="constraints"
              rows="3"
              class="w-full px-3 py-2 bg-gray-900 border border-gray-600 rounded text-white text-sm font-mono focus:ring-blue-500 focus:border-blue-500"
              placeholder='{"budget": "limited", "timeline": "Q2 2026"}'
            ><%= @form["constraints"].value %></textarea>
          </div>
        </div>
        <button
          type="submit"
          disabled={@submitting}
          class="px-4 py-2 bg-blue-600 text-white rounded hover:bg-blue-700 disabled:opacity-50 text-sm font-medium"
        >
          {if @submitting, do: "Processing...", else: "Submit Decision"}
        </button>
      </form>
    </div>
    """
  end

  defp render_trace(assigns) do
    ~H"""
    <div class="space-y-4">
      <%= if @trace do %>
        <%!-- Input Summary --%>
        <div class="bg-gray-800 border border-gray-700 rounded-lg p-4">
          <h2 class="text-lg font-semibold text-white mb-2">Input</h2>
          <p class="text-white font-medium">{@trace.input.title}</p>
          <p class="text-gray-400 text-sm mt-1">{@trace.input.problem_statement}</p>
          <div class="flex gap-4 mt-2 text-xs text-gray-500">
            <span>
              Status: <span class={"font-medium #{status_color(@trace.input.status)}"}>{@trace.input.status}</span>
            </span>
            <span>Source: {@trace.input.source_type}</span>
            <span>Created: {format_datetime(@trace.input.inserted_at)}</span>
          </div>
        </div>

        <%!-- Hypotheses + Evaluations --%>
        <div class="bg-gray-800 border border-gray-700 rounded-lg p-4">
          <h2 class="text-lg font-semibold text-white mb-3">Hypotheses & Evaluations</h2>
          <div class="space-y-3">
            <%= for h <- @trace.hypotheses do %>
              <% eval = Map.get(h, :evaluation) || h.evaluation %>
              <% is_selected = @trace.decision && @trace.decision.selected_hypothesis_id == h.id %>
              <div class={"p-3 rounded border #{if is_selected, do: "border-green-600 bg-green-900/20", else: "border-gray-600 bg-gray-900"}"}>
                <div class="flex items-start justify-between">
                  <div class="flex-1">
                    <div class="flex items-center gap-2">
                      <span class="text-xs text-gray-500 font-mono">#{h.ordinal}</span>
                      <%= if is_selected do %>
                        <span class="px-1.5 py-0.5 text-xs bg-green-600 text-white rounded">SELECTED</span>
                      <% end %>
                    </div>
                    <p class="text-white text-sm mt-1">{h.claim}</p>
                    <p class="text-gray-400 text-xs mt-1">{h.reasoning_summary}</p>
                  </div>
                  <%= if eval do %>
                    <div class="text-right ml-4 shrink-0">
                      <div class="text-xs space-y-1">
                        <div>
                          Confidence: <span class="text-green-400 font-mono">{format_score(eval.confidence_score)}</span>
                        </div>
                        <div>
                          Uncertainty: <span class="text-yellow-400 font-mono">{format_score(eval.uncertainty_score)}</span>
                        </div>
                        <div>Risk: <span class="text-red-400 font-mono">{format_score(eval.risk_score)}</span></div>
                      </div>
                    </div>
                  <% end %>
                </div>
                <%= if eval && eval.missing_data != [] do %>
                  <div class="mt-2 text-xs text-yellow-400">
                    Missing: {Enum.join(eval.missing_data, ", ")}
                  </div>
                <% end %>
              </div>
            <% end %>
          </div>
        </div>

        <%!-- Decision --%>
        <%= if @trace.decision do %>
          <div class="bg-gray-800 border border-gray-700 rounded-lg p-4">
            <h2 class="text-lg font-semibold text-white mb-2">Decision</h2>
            <div class="grid grid-cols-4 gap-4 mb-3">
              <div class="text-center">
                <div class="text-2xl font-bold text-blue-400 font-mono">{format_score(@trace.decision.decision_score)}</div>
                <div class="text-xs text-gray-500">Decision Score</div>
              </div>
              <div class="text-center">
                <div class="text-2xl font-bold text-green-400 font-mono">
                  {format_score(@trace.decision.confidence_score)}
                </div>
                <div class="text-xs text-gray-500">Confidence</div>
              </div>
              <div class="text-center">
                <div class="text-2xl font-bold text-yellow-400 font-mono">
                  {format_score(@trace.decision.uncertainty_score)}
                </div>
                <div class="text-xs text-gray-500">Uncertainty</div>
              </div>
              <div class="text-center">
                <div class="text-2xl font-bold text-red-400 font-mono">{format_score(@trace.decision.risk_score)}</div>
                <div class="text-xs text-gray-500">Risk</div>
              </div>
            </div>
            <p class="text-gray-300 text-sm">{@trace.decision.selection_rationale}</p>
            <div class="mt-2 text-xs text-gray-500">
              Engine: {@trace.decision.engine_version} |
              Fingerprint:
              <span class="font-mono">{String.slice(@trace.decision.deterministic_fingerprint || "", 0..15)}...</span>
            </div>
          </div>

          <%!-- Outcome --%>
          <%= if @trace.decision.outcome do %>
            <div class="bg-gray-800 border border-gray-700 rounded-lg p-4">
              <h2 class="text-lg font-semibold text-white mb-2">Outcome</h2>
              <div class="grid grid-cols-3 gap-4">
                <div>
                  <span class="text-xs text-gray-500">Label</span>
                  <div class={"text-sm font-medium #{outcome_color(@trace.decision.outcome.outcome_label)}"}>
                    {@trace.decision.outcome.outcome_label}
                  </div>
                </div>
                <div>
                  <span class="text-xs text-gray-500">Success Score</span>
                  <div class="text-sm font-mono text-white">{format_score(@trace.decision.outcome.success_score)}</div>
                </div>
                <div>
                  <span class="text-xs text-gray-500">Measured At</span>
                  <div class="text-sm text-gray-300">{format_datetime(@trace.decision.outcome.measured_at)}</div>
                </div>
              </div>
              <%= if @trace.decision.outcome.notes do %>
                <p class="text-gray-400 text-sm mt-2">{@trace.decision.outcome.notes}</p>
              <% end %>
            </div>

            <%!-- Calibration Events --%>
            <%= if @trace.calibration_events != [] do %>
              <div class="bg-gray-800 border border-gray-700 rounded-lg p-4">
                <h2 class="text-lg font-semibold text-white mb-2">Calibration</h2>
                <%= for event <- @trace.calibration_events do %>
                  <div class="grid grid-cols-4 gap-4 text-sm">
                    <div>
                      <span class="text-xs text-gray-500">Predicted</span>
                      <div class="font-mono text-green-400">{format_score(event.predicted_confidence)}</div>
                    </div>
                    <div>
                      <span class="text-xs text-gray-500">Observed</span>
                      <div class="font-mono text-blue-400">{format_score(event.observed_success)}</div>
                    </div>
                    <div>
                      <span class="text-xs text-gray-500">Delta</span>
                      <div class={"font-mono #{if event.calibration_delta >= 0, do: "text-green-400", else: "text-red-400"}"}>
                        {format_delta(event.calibration_delta)}
                      </div>
                    </div>
                    <div>
                      <span class="text-xs text-gray-500">Bucket</span>
                      <div class="font-mono text-gray-300">{event.bucket}</div>
                    </div>
                  </div>
                <% end %>
              </div>
            <% end %>
          <% else %>
            <%!-- Outcome Form --%>
            <div class="bg-gray-800 border border-gray-700 rounded-lg p-4">
              <h2 class="text-lg font-semibold text-white mb-3">Attach Outcome</h2>
              <form phx-submit="submit_outcome" class="space-y-3">
                <div class="grid grid-cols-2 gap-4">
                  <div>
                    <label class="block text-sm font-medium text-gray-300 mb-1">Outcome Label</label>
                    <select
                      name="outcome_label"
                      class="w-full px-3 py-2 bg-gray-900 border border-gray-600 rounded text-white text-sm"
                    >
                      <option value="success">Success</option>
                      <option value="partial">Partial</option>
                      <option value="failure">Failure</option>
                      <option value="inconclusive">Inconclusive</option>
                    </select>
                  </div>
                  <div>
                    <label class="block text-sm font-medium text-gray-300 mb-1">Success Score (0.0-1.0)</label>
                    <input
                      type="number"
                      name="success_score"
                      value={@outcome_form["success_score"].value}
                      step="0.05"
                      min="0"
                      max="1"
                      class="w-full px-3 py-2 bg-gray-900 border border-gray-600 rounded text-white text-sm"
                    />
                  </div>
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-300 mb-1">Notes</label>
                  <textarea
                    name="notes"
                    rows="2"
                    class="w-full px-3 py-2 bg-gray-900 border border-gray-600 rounded text-white text-sm"
                    placeholder="What actually happened?"
                  ></textarea>
                </div>
                <button
                  type="submit"
                  class="px-4 py-2 bg-green-600 text-white rounded hover:bg-green-700 text-sm font-medium"
                >
                  Record Outcome
                </button>
              </form>
            </div>
          <% end %>
        <% end %>
      <% else %>
        <div class="text-center text-gray-500 py-8">No trace data available.</div>
      <% end %>
    </div>
    """
  end

  defp render_calibration(assigns) do
    ~H"""
    <div class="bg-gray-800 border border-gray-700 rounded-lg p-4">
      <h2 class="text-lg font-semibold text-white mb-4">Calibration Summary</h2>
      <%= if @calibration do %>
        <div class="grid grid-cols-3 gap-4 mb-6">
          <div class="text-center p-3 bg-gray-900 rounded">
            <div class="text-2xl font-bold text-white">{@calibration.total_events}</div>
            <div class="text-xs text-gray-500">Total Events</div>
          </div>
          <div class="text-center p-3 bg-gray-900 rounded">
            <div class="text-2xl font-bold text-yellow-400 font-mono">{format_score(@calibration.mean_absolute_error)}</div>
            <div class="text-xs text-gray-500">Mean Absolute Error</div>
          </div>
          <div class="text-center p-3 bg-gray-900 rounded">
            <div class={"text-2xl font-bold font-mono #{if @calibration.mean_delta >= 0, do: "text-green-400", else: "text-red-400"}"}>
              {format_delta(@calibration.mean_delta)}
            </div>
            <div class="text-xs text-gray-500">Mean Delta (bias)</div>
          </div>
        </div>

        <%= if map_size(@calibration.buckets) > 0 do %>
          <h3 class="text-sm font-medium text-gray-400 mb-2">Per-Bucket Breakdown</h3>
          <table class="w-full text-sm text-gray-300">
            <thead class="text-xs text-gray-500 uppercase">
              <tr>
                <th class="px-3 py-2 text-left">Bucket</th>
                <th class="px-3 py-2 text-right">Count</th>
                <th class="px-3 py-2 text-right">Mean Delta</th>
                <th class="px-3 py-2 text-right">Mean Abs Error</th>
              </tr>
            </thead>
            <tbody>
              <%= for {bucket, stats} <- Enum.sort(@calibration.buckets) do %>
                <tr class="border-t border-gray-700">
                  <td class="px-3 py-2 font-mono">{bucket}</td>
                  <td class="px-3 py-2 text-right">{stats.count}</td>
                  <td class={"px-3 py-2 text-right font-mono #{if stats.mean_delta >= 0, do: "text-green-400", else: "text-red-400"}"}>
                    {format_delta(stats.mean_delta)}
                  </td>
                  <td class="px-3 py-2 text-right font-mono text-yellow-400">{format_score(stats.mean_abs_error)}</td>
                </tr>
              <% end %>
            </tbody>
          </table>
        <% else %>
          <p class="text-gray-500 text-sm">
            No calibration data yet. Attach outcomes to decisions to build calibration history.
          </p>
        <% end %>
      <% else %>
        <p class="text-gray-500 text-sm">Loading calibration data...</p>
      <% end %>
    </div>
    """
  end

  # -- Helpers --

  defp format_score(nil), do: "-"
  defp format_score(score), do: :erlang.float_to_binary(score * 1.0, decimals: 3)

  defp format_delta(nil), do: "-"

  defp format_delta(delta) do
    sign = if delta >= 0, do: "+", else: ""
    "#{sign}#{:erlang.float_to_binary(delta * 1.0, decimals: 3)}"
  end

  defp format_datetime(nil), do: "-"

  defp format_datetime(dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M")
  end

  defp status_color("pending"), do: "bg-gray-600 text-gray-200"
  defp status_color("processing"), do: "bg-blue-600 text-blue-200"
  defp status_color("decided"), do: "bg-green-600 text-green-200"
  defp status_color("outcome_recorded"), do: "bg-purple-600 text-purple-200"
  defp status_color(_), do: "bg-gray-600 text-gray-200"

  defp outcome_color("success"), do: "text-green-400"
  defp outcome_color("failure"), do: "text-red-400"
  defp outcome_color("partial"), do: "text-yellow-400"
  defp outcome_color(_), do: "text-gray-400"

  defp parse_json_field(nil), do: %{}
  defp parse_json_field(""), do: %{}

  defp parse_json_field(str) when is_binary(str) do
    case Jason.decode(str) do
      {:ok, map} when is_map(map) -> map
      _ -> %{}
    end
  end

  defp parse_json_field(_), do: %{}
end
