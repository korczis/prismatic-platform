defmodule PrismaticWeb.DD.Capital.IntakeLive do
  @moduledoc """
  Capital Risk Gateway intake wizard.

  3-step flow:
    Step 0: Scope Gate — transaction type + capital range selection
    Step 1: Structured Intake — full form with validation
    Step 2: Confirm + Generate Frame — review and submit

  Route: /dd/capital
  """

  use PrismaticWeb, :live_view

  alias PrismaticDd.Capital.FrameEngine
  alias PrismaticDd.Capital.FrameStore
  alias PrismaticDd.Capital.Intake

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Capital Risk Gateway")
      |> assign(:step, 0)
      |> assign(:changeset, Intake.changeset(%{}))
      |> assign(:form_params, %{})
      |> assign(:generating, false)

    {:ok, socket}
  end

  @impl true
  def handle_event("select_transaction_type", %{"type" => type}, socket) do
    params = Map.put(socket.assigns.form_params, "transaction_type", type)
    {:noreply, assign(socket, :form_params, params)}
  end

  @impl true
  def handle_event("select_capital_size", %{"size" => size}, socket) do
    params = Map.put(socket.assigns.form_params, "capital_size_range", size)
    {:noreply, assign(socket, :form_params, params)}
  end

  @impl true
  def handle_event("confirm_scope", _params, socket) do
    fp = socket.assigns.form_params

    cond do
      is_nil(fp["transaction_type"]) ->
        {:noreply, put_flash(socket, :error, "Select a transaction type.")}

      is_nil(fp["capital_size_range"]) ->
        {:noreply, put_flash(socket, :error, "Select a capital size range.")}

      true ->
        {:noreply, socket |> assign(:step, 1) |> clear_flash()}
    end
  end

  @impl true
  def handle_event("validate", %{"intake" => params}, socket) do
    merged = Map.merge(socket.assigns.form_params, params)
    changeset = merged |> build_changeset() |> Map.put(:action, :validate)
    {:noreply, socket |> assign(:changeset, changeset) |> assign(:form_params, merged)}
  end

  @impl true
  def handle_event("proceed_to_confirm", %{"intake" => params}, socket) do
    merged = Map.merge(socket.assigns.form_params, params)
    changeset = build_changeset(merged)

    if changeset.valid? do
      {:noreply, socket |> assign(:form_params, merged) |> assign(:step, 2)}
    else
      changeset = Map.put(changeset, :action, :validate)
      {:noreply, socket |> assign(:changeset, changeset) |> assign(:form_params, merged)}
    end
  end

  @impl true
  def handle_event("back_to_scope", _params, socket) do
    {:noreply, assign(socket, :step, 0)}
  end

  @impl true
  def handle_event("back_to_intake", _params, socket) do
    {:noreply, assign(socket, :step, 1)}
  end

  @impl true
  def handle_event("generate_frame", _params, socket) do
    params = atomize_params(socket.assigns.form_params)
    changeset = build_changeset(socket.assigns.form_params)

    if changeset.valid? do
      case_id = generate_case_id(params)

      :telemetry.execute(
        [:prismatic, :dd, :capital, :frame_generated],
        %{count: 1},
        %{case_id: case_id, transaction_type: params[:transaction_type]}
      )

      intake_for_engine = %{
        transaction_type: Map.get(params, :transaction_type),
        capital_size_range: Map.get(params, :capital_size_range),
        jurisdiction: params[:jurisdiction] || "",
        target_entity: params[:target_entity] || "",
        stakeholders: parse_stakeholders(Map.get(params, :stakeholders)),
        risk_hypothesis: params[:risk_hypothesis] || "",
        urgency_level: Map.get(params, :urgency_level, :standard),
        confidentiality_level: Map.get(params, :confidentiality_level, :standard)
      }

      frame = FrameEngine.generate(case_id, intake_for_engine)
      FrameStore.save(frame)

      {:noreply,
       socket
       |> put_flash(:info, "Capital frame generated.")
       |> push_navigate(to: ~p"/hub/dd/capital/#{case_id}")}
    else
      changeset = Map.put(changeset, :action, :validate)

      {:noreply,
       socket
       |> assign(:changeset, changeset)
       |> assign(:step, 1)}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-3xl mx-auto py-4 sm:py-8 px-3 sm:px-4">
      <!-- Progress Bar -->
      <div class="mb-6 sm:mb-8">
        <div class="flex items-center justify-between mb-2">
          <span class={"text-sm font-medium #{if @step >= 0, do: "text-gray-900", else: "text-gray-400"}"}>
            Scope
          </span>
          <span class={"text-sm font-medium #{if @step >= 1, do: "text-gray-900", else: "text-gray-400"}"}>
            Details
          </span>
          <span class={"text-sm font-medium #{if @step >= 2, do: "text-gray-900", else: "text-gray-400"}"}>
            Generate
          </span>
        </div>
        <div class="w-full bg-gray-200 rounded-full h-2">
          <div
            class="bg-gray-800 h-2 rounded-full transition-all duration-300"
            style={"width: #{(@step + 1) / 3 * 100}%"}
          >
          </div>
        </div>
      </div>
      
    <!-- Step 0: Scope Gate -->
      <%= if @step == 0 do %>
        <div>
          <h1 class="text-2xl font-bold text-gray-900 mb-2">Capital Risk Gateway</h1>
          <p class="text-sm text-gray-500 mb-6">
            Define the scope of your capital due diligence investigation.
          </p>

          <div class="mb-6">
            <label class="block text-sm font-medium text-gray-700 mb-3">Transaction Type</label>
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <%= for tt <- Intake.transaction_types() do %>
                <button
                  phx-click="select_transaction_type"
                  phx-value-type={tt}
                  class={"p-3 border-2 rounded-lg text-left transition text-sm #{if @form_params["transaction_type"] == to_string(tt), do: "border-gray-900 bg-gray-50", else: "border-gray-200 hover:border-gray-400"}"}
                >
                  <span class="block font-medium text-gray-900">
                    {Intake.transaction_type_label(tt)}
                  </span>
                </button>
              <% end %>
            </div>
          </div>

          <div class="mb-6">
            <label class="block text-sm font-medium text-gray-700 mb-3">Capital Size Range</label>
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <%= for cs <- Intake.capital_size_ranges() do %>
                <button
                  phx-click="select_capital_size"
                  phx-value-size={cs}
                  class={"p-3 border-2 rounded-lg text-left transition text-sm #{if @form_params["capital_size_range"] == to_string(cs), do: "border-gray-900 bg-gray-50", else: "border-gray-200 hover:border-gray-400"}"}
                >
                  <span class="block font-medium text-gray-900">
                    {Intake.capital_size_label(cs)}
                  </span>
                </button>
              <% end %>
            </div>
          </div>

          <button
            phx-click="confirm_scope"
            disabled={is_nil(@form_params["transaction_type"]) or is_nil(@form_params["capital_size_range"])}
            class="w-full py-3 px-4 bg-gray-900 text-white rounded-lg font-medium hover:bg-gray-800 disabled:opacity-50 disabled:cursor-not-allowed"
          >
            Continue to Details
          </button>
        </div>
      <% end %>
      
    <!-- Step 1: Structured Intake Form -->
      <%= if @step == 1 do %>
        <div>
          <div class="flex items-center justify-between mb-6">
            <div>
              <h1 class="text-2xl font-bold text-gray-900">Investigation Details</h1>
              <p class="text-sm text-gray-500">
                {Intake.transaction_type_label(String.to_existing_atom(@form_params["transaction_type"]))} &middot; {Intake.capital_size_label(
                  String.to_existing_atom(@form_params["capital_size_range"])
                )}
              </p>
            </div>
            <button phx-click="back_to_scope" class="text-sm text-gray-500 hover:text-gray-700">
              Change scope
            </button>
          </div>

          <.form
            for={@changeset}
            phx-change="validate"
            phx-submit="proceed_to_confirm"
            class="space-y-5"
          >
            <input type="hidden" name="intake[transaction_type]" value={@form_params["transaction_type"]} />
            <input type="hidden" name="intake[capital_size_range]" value={@form_params["capital_size_range"]} />

            <div>
              <label class="block text-sm font-medium text-gray-700 mb-1">Jurisdiction</label>
              <input
                type="text"
                name="intake[jurisdiction]"
                value={@form_params["jurisdiction"] || ""}
                placeholder="e.g., Czech Republic, Delaware, UK"
                class="w-full rounded-lg border-gray-300 focus:border-gray-500 focus:ring-gray-500"
              />
              <.field_error changeset={@changeset} field={:jurisdiction} />
            </div>

            <div>
              <label class="block text-sm font-medium text-gray-700 mb-1">Target Entity</label>
              <input
                type="text"
                name="intake[target_entity]"
                value={@form_params["target_entity"] || ""}
                placeholder="Company or entity name"
                class="w-full rounded-lg border-gray-300 focus:border-gray-500 focus:ring-gray-500"
              />
              <.field_error changeset={@changeset} field={:target_entity} />
            </div>

            <div>
              <label class="block text-sm font-medium text-gray-700 mb-1">
                Key Stakeholders <span class="text-gray-400 font-normal">(optional, one per line)</span>
              </label>
              <textarea
                name="intake[stakeholders]"
                rows="3"
                placeholder="Names of key individuals, one per line"
                class="w-full rounded-lg border-gray-300 focus:border-gray-500 focus:ring-gray-500"
              ><%= @form_params["stakeholders"] || "" %></textarea>
            </div>

            <div>
              <label class="block text-sm font-medium text-gray-700 mb-1">Risk Hypothesis</label>
              <textarea
                name="intake[risk_hypothesis]"
                rows="4"
                placeholder="Describe your primary concern or risk thesis (min 20 characters)"
                class="w-full rounded-lg border-gray-300 focus:border-gray-500 focus:ring-gray-500"
              ><%= @form_params["risk_hypothesis"] || "" %></textarea>
              <.field_error changeset={@changeset} field={:risk_hypothesis} />
            </div>

            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <div>
                <label class="block text-sm font-medium text-gray-700 mb-1">Urgency</label>
                <select
                  name="intake[urgency_level]"
                  class="w-full rounded-lg border-gray-300 focus:border-gray-500 focus:ring-gray-500"
                >
                  <%= for u <- Intake.urgency_levels() do %>
                    <option value={u} selected={@form_params["urgency_level"] == to_string(u)}>
                      {Intake.urgency_label(u)}
                    </option>
                  <% end %>
                </select>
              </div>
              <div>
                <label class="block text-sm font-medium text-gray-700 mb-1">Confidentiality</label>
                <select
                  name="intake[confidentiality_level]"
                  class="w-full rounded-lg border-gray-300 focus:border-gray-500 focus:ring-gray-500"
                >
                  <%= for cl <- Intake.confidentiality_levels() do %>
                    <option value={cl} selected={@form_params["confidentiality_level"] == to_string(cl)}>
                      {Intake.confidentiality_label(cl)}
                    </option>
                  <% end %>
                </select>
              </div>
            </div>

            <div>
              <label class="block text-sm font-medium text-gray-700 mb-1">Contact Email</label>
              <input
                type="email"
                name="intake[contact_email]"
                value={@form_params["contact_email"] || ""}
                placeholder="your@email.com"
                class="w-full rounded-lg border-gray-300 focus:border-gray-500 focus:ring-gray-500"
              />
              <.field_error changeset={@changeset} field={:contact_email} />
            </div>

            <div class="flex items-start gap-3">
              <input
                type="checkbox"
                name="intake[consent]"
                value="true"
                checked={@form_params["consent"] == "true"}
                class="mt-1 rounded border-gray-300 text-gray-900 focus:ring-gray-500"
              />
              <label class="text-sm text-gray-600">
                I confirm this investigation is authorized and I have the authority to initiate capital due diligence on the named entity.
              </label>
            </div>
            <.field_error changeset={@changeset} field={:consent} />

            <button
              type="submit"
              class="w-full py-3 px-4 bg-gray-900 text-white rounded-lg font-medium hover:bg-gray-800"
            >
              Review &amp; Generate
            </button>
          </.form>
        </div>
      <% end %>
      
    <!-- Step 2: Confirm & Generate -->
      <%= if @step == 2 do %>
        <div>
          <h1 class="text-2xl font-bold text-gray-900 mb-2">Confirm &amp; Generate Frame</h1>
          <p class="text-sm text-gray-500 mb-6">
            Review the details. Frame generation is deterministic — same inputs always produce the same output.
          </p>

          <div class="bg-gray-50 border border-gray-200 rounded-lg p-5 mb-6">
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4 text-sm">
              <div>
                <span class="font-medium text-gray-500">Transaction Type</span>
                <p class="text-gray-900">
                  {Intake.transaction_type_label(String.to_existing_atom(@form_params["transaction_type"]))}
                </p>
              </div>
              <div>
                <span class="font-medium text-gray-500">Capital Size</span>
                <p class="text-gray-900">
                  {Intake.capital_size_label(String.to_existing_atom(@form_params["capital_size_range"]))}
                </p>
              </div>
              <div>
                <span class="font-medium text-gray-500">Jurisdiction</span>
                <p class="text-gray-900">{@form_params["jurisdiction"]}</p>
              </div>
              <div>
                <span class="font-medium text-gray-500">Target</span>
                <p class="text-gray-900">{@form_params["target_entity"]}</p>
              </div>
              <div>
                <span class="font-medium text-gray-500">Urgency</span>
                <p class="text-gray-900">
                  {Intake.urgency_label(String.to_existing_atom(@form_params["urgency_level"] || "standard"))}
                </p>
              </div>
              <div>
                <span class="font-medium text-gray-500">Confidentiality</span>
                <p class="text-gray-900">
                  {Intake.confidentiality_label(
                    String.to_existing_atom(@form_params["confidentiality_level"] || "standard")
                  )}
                </p>
              </div>
            </div>
            <div class="mt-4 text-sm">
              <span class="font-medium text-gray-500">Risk Hypothesis</span>
              <p class="text-gray-900">{@form_params["risk_hypothesis"]}</p>
            </div>
            <%= if @form_params["stakeholders"] && @form_params["stakeholders"] != "" do %>
              <div class="mt-4 text-sm">
                <span class="font-medium text-gray-500">Key Stakeholders</span>
                <p class="text-gray-900 whitespace-pre-line">{@form_params["stakeholders"]}</p>
              </div>
            <% end %>
          </div>

          <div class="flex gap-3">
            <button
              phx-click="back_to_intake"
              class="flex-1 py-3 px-4 bg-white border border-gray-300 text-gray-700 rounded-lg font-medium hover:bg-gray-50"
            >
              Edit Details
            </button>
            <button
              phx-click="generate_frame"
              class="flex-1 py-3 px-4 bg-gray-900 text-white rounded-lg font-medium hover:bg-gray-800"
            >
              Generate Capital Frame
            </button>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp field_error(assigns) do
    field = assigns.field

    errors =
      if assigns.changeset.action do
        for {^field, {msg, _opts}} <- assigns.changeset.errors, do: msg
      else
        []
      end

    assigns = assign(assigns, :errors, errors)

    ~H"""
    <%= for error <- @errors do %>
      <p class="mt-1 text-sm text-red-600">{error}</p>
    <% end %>
    """
  end

  defp build_changeset(params) do
    atomized = atomize_params(params)
    Intake.changeset(atomized)
  end

  defp atomize_params(params) when is_map(params) do
    known_keys =
      ~w(transaction_type capital_size_range jurisdiction target_entity stakeholders risk_hypothesis urgency_level confidentiality_level contact_email consent)

    params
    |> Enum.filter(fn {k, _v} -> to_string(k) in known_keys end)
    |> Map.new(fn {k, v} ->
      key = if is_binary(k), do: String.to_existing_atom(k), else: k

      value =
        case {key, v} do
          {:transaction_type, v} when is_binary(v) -> String.to_existing_atom(v)
          {:capital_size_range, v} when is_binary(v) -> String.to_existing_atom(v)
          {:urgency_level, v} when is_binary(v) -> String.to_existing_atom(v)
          {:confidentiality_level, v} when is_binary(v) -> String.to_existing_atom(v)
          {:consent, "true"} -> true
          {:consent, "false"} -> false
          {:stakeholders, v} when is_binary(v) -> parse_stakeholders(v)
          _ -> v
        end

      {key, value}
    end)
  end

  defp parse_stakeholders(text) when is_binary(text) do
    text
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp parse_stakeholders(list) when is_list(list), do: list
  defp parse_stakeholders(_), do: []

  defp generate_case_id(params) do
    date = Date.to_iso8601(Date.utc_today())

    entity =
      (params[:target_entity] || "unknown")
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9]+/, "-")
      |> String.trim("-")

    suffix = 4 |> :crypto.strong_rand_bytes() |> Base.hex_encode32(case: :lower, padding: false) |> String.slice(0, 6)
    "#{date}-#{entity}-#{suffix}"
  end
end
