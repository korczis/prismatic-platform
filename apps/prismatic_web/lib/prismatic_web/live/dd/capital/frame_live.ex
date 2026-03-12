defmodule PrismaticWeb.DD.Capital.FrameLive do
  @moduledoc """
  Capital Frame display with override capability.

  Shows the effective frame (algo + human overrides merged),
  allows authorized users to create append-only overrides.

  Route: /dd/capital/:id
  """

  use PrismaticWeb, :live_view

  alias PrismaticDd.Capital.EffectiveFrame
  alias PrismaticDd.Capital.Frame
  alias PrismaticDd.Capital.FrameStore
  alias PrismaticDd.Capital.Override
  alias PrismaticDd.Capital.OverrideStore

  @impl true
  def mount(%{"id" => case_id}, _session, socket) do
    case FrameStore.load(case_id) do
      {:ok, frame} ->
        overrides = OverrideStore.list(case_id)
        effective = EffectiveFrame.resolve(frame, overrides)

        socket =
          socket
          |> assign(:page_title, "Capital Frame: #{case_id}")
          |> assign(:case_id, case_id)
          |> assign(:frame, frame)
          |> assign(:effective, effective)
          |> assign(:overrides, overrides)
          |> assign(:show_override_form, false)
          |> assign(:override_field, nil)
          |> assign(:override_error, nil)

        {:ok, socket}

      {:error, :not_found} ->
        {:ok,
         socket
         |> put_flash(:error, "Frame not found.")
         |> push_navigate(to: ~p"/hub/dd/capital")}
    end
  end

  @impl true
  def handle_event("show_override_form", %{"field" => field}, socket) do
    {:noreply,
     socket
     |> assign(:show_override_form, true)
     |> assign(:override_field, String.to_existing_atom(field))
     |> assign(:override_error, nil)}
  end

  @impl true
  def handle_event("cancel_override", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_override_form, false)
     |> assign(:override_field, nil)
     |> assign(:override_error, nil)}
  end

  @impl true
  def handle_event("submit_override", params, socket) do
    field = socket.assigns.override_field
    frame = socket.assigns.frame
    author = get_author(socket)

    override_value = parse_override_value(field, params["override_value"])
    original_value = Map.get(frame, field)

    attrs = %{
      case_id: socket.assigns.case_id,
      inputs_hash: frame.inputs_hash,
      author: author,
      field: field,
      original_value: original_value,
      override_value: override_value,
      justification: params["justification"] || ""
    }

    case Override.new(attrs) do
      {:ok, override} ->
        OverrideStore.save(override)

        :telemetry.execute(
          [:prismatic, :dd, :capital, :override_created],
          %{count: 1},
          %{case_id: socket.assigns.case_id, field: field, author: author}
        )

        overrides = OverrideStore.list(socket.assigns.case_id)
        effective = EffectiveFrame.resolve(frame, overrides)

        {:noreply,
         socket
         |> assign(:overrides, overrides)
         |> assign(:effective, effective)
         |> assign(:show_override_form, false)
         |> assign(:override_field, nil)
         |> assign(:override_error, nil)
         |> put_flash(:info, "Override recorded for #{field}.")}

      {:error, reason} ->
        {:noreply, assign(socket, :override_error, reason)}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-4xl mx-auto py-4 sm:py-8 px-3 sm:px-4">
      <!-- Header -->
      <div class="flex flex-col sm:flex-row sm:items-center justify-between mb-4 sm:mb-6 gap-2">
        <div>
          <h1 class="text-xl sm:text-2xl font-bold text-gray-900">Capital Executive Frame</h1>
          <p class="text-xs sm:text-sm text-gray-500 font-mono truncate">{@case_id}</p>
        </div>
        <.link navigate={~p"/hub/dd/capital"} class="text-sm text-gray-500 hover:text-gray-700">
          New Investigation
        </.link>
      </div>
      
    <!-- Recommendation Badge -->
      <div class={"mb-4 sm:mb-6 p-3 sm:p-4 rounded-lg border-2 #{recommendation_style(@effective.recommendation)}"}>
        <div class="flex flex-wrap items-center justify-between gap-2">
          <div>
            <span class="text-xs font-medium uppercase tracking-wide text-gray-500">Recommendation</span>
            <p class="text-lg font-bold">{Frame.recommendation_label(@effective.recommendation)}</p>
          </div>
          <%= if EffectiveFrame.overridden?(@effective, :recommendation) do %>
            <span class="text-xs bg-amber-500/10 text-amber-300 px-2 py-1 rounded font-medium">OVERRIDDEN</span>
          <% end %>
          <button
            phx-click="show_override_form"
            phx-value-field="recommendation"
            class="text-xs text-gray-500 hover:text-gray-700 border border-gray-300 px-2 py-1 rounded"
          >
            Override
          </button>
        </div>
      </div>
      
    <!-- Scores -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-3 sm:gap-4 mb-4 sm:mb-6">
        <div class="bg-gray-50 border border-gray-200 rounded-lg p-3 sm:p-4">
          <div class="flex items-center justify-between mb-2">
            <span class="text-xs sm:text-sm font-medium text-gray-500">Structural Fragility</span>
            <%= if EffectiveFrame.overridden?(@effective, :structural_fragility_score) do %>
              <span class="text-xs bg-amber-500/10 text-amber-300 px-2 py-1 rounded">OVERRIDDEN</span>
            <% end %>
          </div>
          <p class={"text-3xl font-bold #{score_color(@effective.structural_fragility_score)}"}>
            {@effective.structural_fragility_score}
          </p>
          <div class="mt-2 w-full bg-gray-200 rounded-full h-2">
            <div
              class={"h-2 rounded-full #{score_bar_color(@effective.structural_fragility_score)}"}
              style={"width: #{@effective.structural_fragility_score}%"}
            >
            </div>
          </div>
        </div>
        <div class="bg-gray-50 border border-gray-200 rounded-lg p-3 sm:p-4">
          <div class="flex items-center justify-between mb-2">
            <span class="text-xs sm:text-sm font-medium text-gray-500">Reputational Instability</span>
            <%= if EffectiveFrame.overridden?(@effective, :reputational_instability_score) do %>
              <span class="text-xs bg-amber-500/10 text-amber-300 px-2 py-1 rounded">OVERRIDDEN</span>
            <% end %>
          </div>
          <p class={"text-3xl font-bold #{score_color(@effective.reputational_instability_score)}"}>
            {@effective.reputational_instability_score}
          </p>
          <div class="mt-2 w-full bg-gray-200 rounded-full h-2">
            <div
              class={"h-2 rounded-full #{score_bar_color(@effective.reputational_instability_score)}"}
              style={"width: #{@effective.reputational_instability_score}%"}
            >
            </div>
          </div>
        </div>
      </div>
      
    <!-- Insufficiency Warning -->
      <%= if @effective.insufficiency do %>
        <div class="mb-6 p-4 bg-red-50 border border-red-200 rounded-lg">
          <p class="text-sm font-medium text-red-800">Data Insufficiency Detected</p>
          <ul class="mt-1 text-sm text-red-700">
            <%= for reason <- @effective.insufficiency_reasons do %>
              <li>&bull; {reason}</li>
            <% end %>
          </ul>
        </div>
      <% end %>
      
    <!-- Capital Exposure Summary -->
      <div class="mb-6 bg-gray-50 border border-gray-200 rounded-lg p-4">
        <span class="text-sm font-medium text-gray-500">Capital Exposure Summary</span>
        <p class="text-sm text-gray-900 mt-1">{@effective.capital_exposure_summary}</p>
      </div>
      
    <!-- Scenarios -->
      <div class="mb-4 sm:mb-6">
        <h2 class="text-base sm:text-lg font-bold text-gray-900 mb-3">Scenarios</h2>
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-3 sm:gap-4">
          <%= for scenario <- @effective.scenarios do %>
            <div class={"p-4 rounded-lg border #{scenario_style(scenario.type)}"}>
              <p class="text-sm font-medium text-gray-900">{scenario.title}</p>
              <p class="text-xs text-gray-500 mb-2">{scenario.probability_hint}</p>
              <ul class="text-xs text-gray-700 space-y-1">
                <%= for bullet <- scenario.bullets do %>
                  <li>&bull; {bullet}</li>
                <% end %>
              </ul>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Red Flags -->
      <%= if @effective.red_flags != [] do %>
        <div class="mb-6">
          <h2 class="text-lg font-bold text-gray-900 mb-3">Red Flags</h2>
          <div class="space-y-2">
            <%= for flag <- @effective.red_flags do %>
              <div class="flex items-start gap-3 p-3 bg-gray-50 border border-gray-200 rounded-lg">
                <span class={"text-xs font-medium px-2 py-1 rounded #{severity_badge(flag.severity)}"}>
                  {flag.severity}
                </span>
                <div>
                  <p class="text-sm font-medium text-gray-900">{flag.name}</p>
                  <p class="text-xs text-gray-500">
                    {Enum.join(flag.evidence_refs, ", ")}
                  </p>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
      
    <!-- Conflict Vectors -->
      <%= if @effective.conflict_vector_map != [] do %>
        <div class="mb-6">
          <h2 class="text-lg font-bold text-gray-900 mb-3">Conflict Vectors</h2>
          <div class="space-y-2">
            <%= for vector <- @effective.conflict_vector_map do %>
              <div class="flex items-center gap-2 p-3 bg-gray-50 border border-gray-200 rounded-lg text-sm">
                <span class="font-medium text-gray-900">{vector.source}</span>
                <span class="text-gray-400">&rarr;</span>
                <span class="font-medium text-gray-900">{vector.target}</span>
                <span class="text-xs text-gray-500 ml-auto">{vector.type}</span>
                <span class={"text-xs font-medium px-2 py-1 rounded #{severity_badge(vector.severity)}"}>
                  {vector.severity}
                </span>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
      
    <!-- Determinism Proof -->
      <div class="mb-6 p-4 bg-gray-50 border border-gray-200 rounded-lg">
        <span class="text-sm font-medium text-gray-500">Determinism Proof</span>
        <p class="text-xs font-mono text-gray-600 mt-1">inputs_hash: {@effective.inputs_hash}</p>
        <p class="text-xs text-gray-500 mt-1">Generated: {@effective.generated_at}</p>
      </div>
      
    <!-- Override History -->
      <%= if @overrides != [] do %>
        <div class="mb-6">
          <h2 class="text-lg font-bold text-gray-900 mb-3">Override Audit Log</h2>
          <div class="space-y-2">
            <%= for override <- @overrides do %>
              <div class="p-3 bg-amber-50 border border-amber-200 rounded-lg text-sm">
                <div class="flex items-center justify-between">
                  <span class="font-medium text-gray-900">{override.field}</span>
                  <span class="text-xs text-gray-500">{override.created_at}</span>
                </div>
                <p class="text-xs text-gray-600 mt-1">
                  By: {override.author} &mdash; "{override.justification}"
                </p>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
      
    <!-- Override Form Modal -->
      <%= if @show_override_form do %>
        <div class="fixed inset-0 bg-black bg-opacity-50 flex items-center justify-center z-50">
          <div class="bg-white rounded-lg p-6 max-w-md w-full mx-4">
            <h3 class="text-lg font-bold text-gray-900 mb-4">
              Override: {@override_field}
            </h3>

            <%= if @override_error do %>
              <div class="mb-4 p-3 bg-red-50 border border-red-200 rounded text-sm text-red-700">
                {@override_error}
              </div>
            <% end %>

            <form phx-submit="submit_override" class="space-y-4">
              <div>
                <label class="block text-sm font-medium text-gray-700 mb-1">New Value</label>
                <%= if @override_field == :recommendation do %>
                  <select
                    name="override_value"
                    class="w-full rounded-lg border-gray-300 focus:border-gray-500 focus:ring-gray-500"
                  >
                    <%= for rec <- Frame.recommendations() do %>
                      <option value={rec}>{Frame.recommendation_label(rec)}</option>
                    <% end %>
                  </select>
                <% else %>
                  <input
                    type="text"
                    name="override_value"
                    placeholder="New value"
                    class="w-full rounded-lg border-gray-300 focus:border-gray-500 focus:ring-gray-500"
                  />
                <% end %>
              </div>

              <div>
                <label class="block text-sm font-medium text-gray-700 mb-1">Justification (min 10 chars)</label>
                <textarea
                  name="justification"
                  rows="3"
                  placeholder="Why is this override necessary?"
                  class="w-full rounded-lg border-gray-300 focus:border-gray-500 focus:ring-gray-500"
                ></textarea>
              </div>

              <div class="flex gap-3">
                <button
                  type="button"
                  phx-click="cancel_override"
                  class="flex-1 py-2 px-4 bg-white border border-gray-300 text-gray-700 rounded-lg font-medium hover:bg-gray-50"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  class="flex-1 py-2 px-4 bg-gray-900 text-white rounded-lg font-medium hover:bg-gray-800"
                >
                  Record Override
                </button>
              </div>
            </form>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp get_author(socket) do
    case Map.get(socket.assigns, :current_user) do
      nil -> "anonymous"
      user -> Map.get(user, :email, Map.get(user, :name, "unknown"))
    end
  end

  defp parse_override_value(:recommendation, value) when is_binary(value), do: String.to_existing_atom(value)

  defp parse_override_value(:structural_fragility_score, value) when is_binary(value) do
    case Integer.parse(value) do
      {n, _} -> min(100, max(0, n))
      :error -> 0
    end
  end

  defp parse_override_value(:reputational_instability_score, value) when is_binary(value) do
    case Integer.parse(value) do
      {n, _} -> min(100, max(0, n))
      :error -> 0
    end
  end

  defp parse_override_value(_field, value), do: value

  defp recommendation_style(:proceed), do: "border-green-300 bg-green-50"
  defp recommendation_style(:proceed_with_conditions), do: "border-amber-300 bg-amber-50"
  defp recommendation_style(:halt), do: "border-red-300 bg-red-50"

  defp score_color(score) when score <= 40, do: "text-green-700"
  defp score_color(score) when score <= 65, do: "text-amber-700"
  defp score_color(_score), do: "text-red-700"

  defp score_bar_color(score) when score <= 40, do: "bg-green-500"
  defp score_bar_color(score) when score <= 65, do: "bg-amber-500"
  defp score_bar_color(_score), do: "bg-red-500"

  defp scenario_style(:conservative), do: "border-green-200 bg-green-50"
  defp scenario_style(:realistic), do: "border-gray-200 bg-gray-50"
  defp scenario_style(:stress), do: "border-red-200 bg-red-50"
  defp scenario_style(_), do: "border-gray-200 bg-gray-50"

  defp severity_badge(:low), do: "bg-gray-500/10 text-gray-300"
  defp severity_badge(:medium), do: "bg-amber-500/10 text-amber-300"
  defp severity_badge(:high), do: "bg-orange-500/10 text-orange-300"
  defp severity_badge(:critical), do: "bg-red-500/10 text-red-300"
  defp severity_badge(_), do: "bg-gray-500/10 text-gray-300"
end
