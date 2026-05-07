defmodule PrismaticWeb.DD.IntakeLive do
  @moduledoc """
  3-step M&A Due Diligence intake wizard.

  Step 0: Scope Gate - deal type selection, authority/scope confirmation
  Step 1: Structured Intake - full form with phx-change validation
  Step 2: Confirm + Create Case - summary review and submission

  Route: /dd/intake
  """

  use PrismaticWeb, :live_view

  alias PrismaticDd.Intake
  alias PrismaticDd.IntakeCase

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "DD Intake - Decision Clarity Engine")
      |> assign(:step, 0)
      |> assign(:scope_confirmed, false)
      |> assign(:changeset, Intake.changeset(%{}))
      |> assign(:form_params, %{})

    {:ok, socket}
  end

  @impl true
  def handle_event("select_deal_type", %{"deal_type" => deal_type}, socket) do
    params = Map.put(socket.assigns.form_params, "deal_type", deal_type)
    {:noreply, assign(socket, :form_params, params)}
  end

  @impl true
  def handle_event("confirm_scope", _params, socket) do
    if socket.assigns.form_params["deal_type"] do
      {:noreply, socket |> assign(:scope_confirmed, true) |> assign(:step, 1)}
    else
      {:noreply, put_flash(socket, :error, "Select a deal type to proceed.")}
    end
  end

  @impl true
  def handle_event("validate", %{"intake" => params}, socket) do
    merged = Map.merge(socket.assigns.form_params, params)
    changeset = merged |> atomize_params() |> Intake.changeset() |> Map.put(:action, :validate)
    {:noreply, socket |> assign(:changeset, changeset) |> assign(:form_params, merged)}
  end

  @impl true
  def handle_event("proceed_to_confirm", %{"intake" => params}, socket) do
    merged = Map.merge(socket.assigns.form_params, params)
    changeset = Intake.changeset(atomize_params(merged))

    if changeset.valid? do
      {:noreply, socket |> assign(:form_params, merged) |> assign(:step, 2)}
    else
      changeset = Map.put(changeset, :action, :validate)
      {:noreply, socket |> assign(:changeset, changeset) |> assign(:form_params, merged)}
    end
  end

  @impl true
  def handle_event("back_to_intake", _params, socket) do
    {:noreply, assign(socket, :step, 1)}
  end

  @impl true
  def handle_event("back_to_scope", _params, socket) do
    {:noreply, assign(socket, :step, 0)}
  end

  @impl true
  def handle_event("create_case", _params, socket) do
    params = atomize_params(socket.assigns.form_params)
    changeset = Intake.changeset(params)

    if changeset.valid? do
      :telemetry.execute(
        [:prismatic, :dd, :intake, :submitted],
        %{count: 1},
        %{deal_type: params[:deal_type]}
      )

      {:ok, intake_case} = IntakeCase.create(params)

      {:noreply,
       socket
       |> put_flash(:info, "Case created successfully.")
       |> push_navigate(to: ~p"/hub/dd/intake/#{intake_case.id}")}
    else
      {:noreply,
       socket
       |> assign(:changeset, Map.put(changeset, :action, :validate))
       |> assign(:step, 1)}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-3xl mx-auto py-8 px-4">
      <!-- Progress Bar -->
      <div class="mb-8">
        <div class="flex items-center justify-between mb-2">
          <span class={"text-sm font-medium #{if @step >= 0, do: "text-gray-900", else: "text-gray-400"}"}>
            Scope
          </span>
          <span class={"text-sm font-medium #{if @step >= 1, do: "text-gray-900", else: "text-gray-400"}"}>
            Details
          </span>
          <span class={"text-sm font-medium #{if @step >= 2, do: "text-gray-900", else: "text-gray-400"}"}>
            Confirm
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
          <h1 class="text-2xl font-bold text-gray-900 mb-2">Due Diligence Intake</h1>
          <p class="text-sm text-gray-500 mb-6">
            Select the type of deal to scope the investigation.
          </p>

          <div class="grid grid-cols-1 sm:grid-cols-2 gap-4 mb-6">
            <%= for dt <- Intake.deal_types() do %>
              <button
                phx-click="select_deal_type"
                phx-value-deal_type={dt}
                class={"p-4 border-2 rounded-lg text-left transition #{if @form_params["deal_type"] == to_string(dt), do: "border-gray-900 bg-gray-50", else: "border-gray-200 hover:border-gray-400"}"}
              >
                <span class="block font-medium text-gray-900">
                  {Intake.deal_type_label(dt)}
                </span>
              </button>
            <% end %>
          </div>

          <button
            phx-click="confirm_scope"
            disabled={is_nil(@form_params["deal_type"])}
            class="w-full py-3 px-4 bg-gray-900 text-white rounded-lg font-medium hover:bg-gray-800 disabled:opacity-50 disabled:cursor-not-allowed"
          >
            Continue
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
                Deal type: {Intake.deal_type_label(String.to_existing_atom(@form_params["deal_type"]))}
              </p>
            </div>
            <button phx-click="back_to_scope" class="text-sm text-gray-500 hover:text-gray-700">
              Change deal type
            </button>
          </div>

          <.form
            for={@changeset}
            phx-change="validate"
            phx-submit="proceed_to_confirm"
            class="space-y-5"
          >
            <input type="hidden" name="intake[deal_type]" value={@form_params["deal_type"]} />
            
    <!-- Deal Size -->
            <div>
              <label class="block text-sm font-medium text-gray-700 mb-1">Deal Size Range</label>
              <select
                name="intake[deal_size_range]"
                class="w-full rounded-lg border-gray-300 focus:border-gray-500 focus:ring-gray-500"
              >
                <option value="">Select size range</option>
                <%= for ds <- Intake.deal_size_ranges() do %>
                  <option value={ds} selected={@form_params["deal_size_range"] == to_string(ds)}>
                    {Intake.deal_size_label(ds)}
                  </option>
                <% end %>
              </select>
              <.field_error changeset={@changeset} field={:deal_size_range} />
            </div>
            
    <!-- Jurisdiction -->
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
            
    <!-- Target Entity -->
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
            
    <!-- Key People -->
            <div>
              <label class="block text-sm font-medium text-gray-700 mb-1">
                Key People <span class="text-gray-400 font-normal">(optional)</span>
              </label>
              <textarea
                name="intake[key_people]"
                rows="3"
                placeholder="Names of key individuals, one per line"
                class="w-full rounded-lg border-gray-300 focus:border-gray-500 focus:ring-gray-500"
              ><%= @form_params["key_people"] || "" %></textarea>
              <.field_error changeset={@changeset} field={:key_people} />
            </div>
            
    <!-- Risk Hypothesis -->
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
            
    <!-- Urgency -->
            <div>
              <label class="block text-sm font-medium text-gray-700 mb-1">Urgency</label>
              <select
                name="intake[urgency]"
                class="w-full rounded-lg border-gray-300 focus:border-gray-500 focus:ring-gray-500"
              >
                <%= for u <- Intake.urgencies() do %>
                  <option value={u} selected={@form_params["urgency"] == to_string(u)}>
                    {Intake.urgency_label(u)}
                  </option>
                <% end %>
              </select>
            </div>
            
    <!-- Contact Email -->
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
            
    <!-- Consent -->
            <div class="flex items-start gap-3">
              <input
                type="checkbox"
                name="intake[consent]"
                value="true"
                checked={@form_params["consent"] == "true"}
                class="mt-1 rounded border-gray-300 text-gray-900 focus:ring-gray-500"
              />
              <label class="text-sm text-gray-600">
                I confirm this investigation is authorized and I have the authority to initiate due diligence on the named entity.
              </label>
            </div>
            <.field_error changeset={@changeset} field={:consent} />

            <button
              type="submit"
              class="w-full py-3 px-4 bg-gray-900 text-white rounded-lg font-medium hover:bg-gray-800"
            >
              Review &amp; Confirm
            </button>
          </.form>
        </div>
      <% end %>
      
    <!-- Step 2: Confirm & Create -->
      <%= if @step == 2 do %>
        <div>
          <h1 class="text-2xl font-bold text-gray-900 mb-2">Confirm Investigation</h1>
          <p class="text-sm text-gray-500 mb-6">
            Review the details below before creating the case.
          </p>

          <div class="bg-gray-50 border border-gray-200 rounded-lg p-5 mb-6">
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4 text-sm">
              <div>
                <span class="font-medium text-gray-500">Deal Type</span>
                <p class="text-gray-900">{Intake.deal_type_label(String.to_existing_atom(@form_params["deal_type"]))}</p>
              </div>
              <div>
                <span class="font-medium text-gray-500">Deal Size</span>
                <p class="text-gray-900">
                  {Intake.deal_size_label(String.to_existing_atom(@form_params["deal_size_range"]))}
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
                  {Intake.urgency_label(String.to_existing_atom(@form_params["urgency"] || "standard"))}
                </p>
              </div>
              <div>
                <span class="font-medium text-gray-500">Contact</span>
                <p class="text-gray-900">{@form_params["contact_email"]}</p>
              </div>
            </div>
            <%= if @form_params["key_people"] && @form_params["key_people"] != "" do %>
              <div class="mt-4 text-sm">
                <span class="font-medium text-gray-500">Key People</span>
                <p class="text-gray-900 whitespace-pre-line">{@form_params["key_people"]}</p>
              </div>
            <% end %>
            <div class="mt-4 text-sm">
              <span class="font-medium text-gray-500">Risk Hypothesis</span>
              <p class="text-gray-900">{@form_params["risk_hypothesis"]}</p>
            </div>
          </div>

          <div class="flex gap-3">
            <button
              phx-click="back_to_intake"
              class="flex-1 py-3 px-4 bg-white border border-gray-300 text-gray-700 rounded-lg font-medium hover:bg-gray-50"
            >
              Edit Details
            </button>
            <button
              phx-click="create_case"
              class="flex-1 py-3 px-4 bg-gray-900 text-white rounded-lg font-medium hover:bg-gray-800"
            >
              Create Case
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

  defp atomize_params(params) when is_map(params) do
    known_keys =
      ~w(deal_type deal_size_range jurisdiction target_entity key_people risk_hypothesis urgency contact_email consent)

    params
    |> Enum.filter(fn {k, _v} -> to_string(k) in known_keys end)
    |> Map.new(fn {k, v} ->
      key = if is_binary(k), do: String.to_existing_atom(k), else: k

      value =
        case {key, v} do
          {:deal_type, v} when is_binary(v) -> String.to_existing_atom(v)
          {:deal_size_range, v} when is_binary(v) -> String.to_existing_atom(v)
          {:urgency, v} when is_binary(v) -> String.to_existing_atom(v)
          {:consent, "true"} -> true
          {:consent, "false"} -> false
          _ -> v
        end

      {key, value}
    end)
  end
end
