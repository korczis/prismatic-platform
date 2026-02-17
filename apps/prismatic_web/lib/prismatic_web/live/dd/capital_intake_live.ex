defmodule PrismaticWeb.DD.CapitalIntakeLive do
  @moduledoc """
  Capital Due Diligence intake wizard with three-step process.

  Steps:
  1. Scope Gate - Initial qualification and consent
  2. Structured Intake - Detailed transaction information
  3. Confirmation - Review and case creation

  All steps enforce strict validation and evidence collection.
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.DD.Capital.CapitalCase
  alias PrismaticWeb.DD.Capital.CapitalIntake
  alias PrismaticWeb.DD.Capital.EvidenceRef

  @steps [:scope_gate, :structured_intake, :confirmation]

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Capital Due Diligence Intake")
      |> assign(:meta_description, "Structured intake for capital due diligence cases")
      |> assign(:current_step, :scope_gate)
      |> assign(:step_number, 1)
      |> assign(:total_steps, length(@steps))
      |> assign(:scope_qualified, false)
      |> assign(:scope_rejection, nil)
      |> assign(:intake_form, to_form(CapitalIntake.changeset(%{}), as: "intake"))
      |> assign(:intake_data, %{})
      |> assign(:intake_errors, false)
      |> assign(:key_people_text, "")

    {:ok, socket}
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("qualify_scope", %{"qualification" => qualification}, socket) do
    required_fields = ["transaction_type", "authority", "scope_acceptance", "concerns"]

    qualified =
      Enum.all?(required_fields, fn field ->
        Map.has_key?(qualification, field) and qualification[field] != ""
      end) and
        qualification["transaction_type"] in ["acquisition", "investment", "partnership"] and
        qualification["authority"] == "confirmed" and
        qualification["scope_acceptance"] == "accepted"

    if qualified do
      {:noreply,
       socket
       |> assign(:scope_qualified, true)
       |> assign(:scope_rejection, nil)
       |> assign(:current_step, :structured_intake)
       |> assign(:step_number, 2)}
    else
      {:noreply,
       socket
       |> assign(:scope_qualified, false)
       |> assign(:scope_rejection, "This transaction may not be suitable for our due diligence scope.")}
    end
  end

  def handle_event("validate_intake", %{"intake" => intake_params}, socket) do
    processed = preprocess_intake_params(intake_params)
    changeset = processed |> CapitalIntake.changeset() |> Map.put(:action, :validate)

    {:noreply,
     socket
     |> assign(:intake_form, to_form(changeset, as: "intake"))
     |> assign(:key_people_text, intake_params["key_people"] || "")}
  end

  def handle_event("submit_intake", %{"intake" => intake_params}, socket) do
    processed = preprocess_intake_params(intake_params)
    changeset = CapitalIntake.changeset(processed)

    if changeset.valid? do
      {:noreply,
       socket
       |> assign(:intake_data, processed)
       |> assign(:current_step, :confirmation)
       |> assign(:step_number, 3)
       |> assign(:intake_errors, false)}
    else
      {:noreply,
       socket
       |> assign(:intake_form, to_form(Map.put(changeset, :action, :validate), as: "intake"))
       |> assign(:intake_errors, true)
       |> assign(:key_people_text, intake_params["key_people"] || "")}
    end
  end

  def handle_event("create_case", _params, socket) do
    # Create evidence ref
    {:ok, evidence_ref} = EvidenceRef.new(:dd_case, "intake_wizard", "structured_intake")

    # Create intake struct from processed data
    intake_params = Map.put(socket.assigns.intake_data, "evidence_ref", evidence_ref)
    changeset = CapitalIntake.changeset(intake_params)

    if changeset.valid? do
      intake = Ecto.Changeset.apply_changes(changeset)
      capital_case = CapitalCase.new(intake, :public)

      # TODO: Store case (will be implemented with storage integration)

      {:noreply,
       socket
       |> put_flash(:info, "Due diligence case created successfully.")
       |> redirect(to: ~p"/dd/cases/#{capital_case.id}")}
    else
      {:noreply,
       socket
       |> put_flash(:error, "Failed to create case. Please try again.")
       |> assign(:current_step, :structured_intake)
       |> assign(:step_number, 2)}
    end
  end

  def handle_event("back_to_qualification", _params, socket) do
    {:noreply,
     socket
     |> assign(:current_step, :scope_gate)
     |> assign(:step_number, 1)
     |> assign(:scope_qualified, false)
     |> assign(:scope_rejection, nil)
     |> assign(:intake_errors, false)
     |> assign(:key_people_text, "")
     |> assign(:intake_form, to_form(CapitalIntake.changeset(%{}), as: "intake"))}
  end

  def handle_event("back_to_intake", _params, socket) do
    {:noreply,
     socket
     |> assign(:current_step, :structured_intake)
     |> assign(:step_number, 2)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50">
      <.page_header
        title="Capital Due Diligence Intake"
        subtitle="Structured assessment for high-stakes transactions"
      />

      <div class="max-w-4xl mx-auto py-8 px-4 sm:px-6 lg:px-8">
        <!-- Progress Stepper -->
        <div class="mb-8">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-lg font-medium text-gray-900">Step {@step_number} of {@total_steps}</h2>
            <div class="text-sm text-gray-500">
              <%= case @current_step do %>
                <% :scope_gate -> %>
                  Scope Gate - Initial Qualification
                <% :structured_intake -> %>
                  Structured Transaction Intake
                <% :confirmation -> %>
                  Confirm & Create Case
              <% end %>
            </div>
          </div>

          <div class="w-full bg-gray-200 rounded-full h-2">
            <div
              class="bg-blue-600 h-2 rounded-full transition-all duration-300"
              style={"width: #{(@step_number / @total_steps) * 100}%"}
            >
            </div>
          </div>
        </div>
        
    <!-- Step Content -->
        <%= case @current_step do %>
          <% :scope_gate -> %>
            {render_scope_gate(assigns)}
          <% :structured_intake -> %>
            {render_structured_intake(assigns)}
          <% :confirmation -> %>
            {render_confirmation(assigns)}
        <% end %>
      </div>
    </div>
    """
  end

  defp render_scope_gate(assigns) do
    ~H"""
    <div class="bg-white shadow-sm rounded-lg">
      <div class="px-6 py-8">
        <div class="mb-8">
          <h3 class="text-xl font-semibold text-gray-900 mb-4">Scope Gate - Initial Qualification</h3>
          <p class="text-gray-600">
            Please confirm this transaction fits our due diligence scope before proceeding.
          </p>
        </div>

        <div :if={@scope_rejection} class="mb-6 rounded-lg bg-red-50 p-4 text-sm text-red-800 border border-red-200">
          {@scope_rejection}
        </div>

        <.form :let={_f} for={%{}} as={:qualification} phx-submit="qualify_scope" id="qualification" class="space-y-6">
          <!-- Transaction Type -->
          <div>
            <label class="block text-sm font-medium text-gray-700 mb-3">Transaction Type</label>
            <div class="space-y-2">
              <label class="flex items-center">
                <input type="radio" name="qualification[transaction_type]" value="acquisition" class="mr-3" />
                <span>Acquisition - Purchasing control or significant stake</span>
              </label>
              <label class="flex items-center">
                <input type="radio" name="qualification[transaction_type]" value="investment" class="mr-3" />
                <span>Investment - Capital injection or partnership investment</span>
              </label>
              <label class="flex items-center">
                <input type="radio" name="qualification[transaction_type]" value="partnership" class="mr-3" />
                <span>Strategic Partnership - Long-term business alliance</span>
              </label>
              <label class="flex items-center">
                <input type="radio" name="qualification[transaction_type]" value="other" class="mr-3" />
                <span>Other (may require different scope)</span>
              </label>
            </div>
          </div>
          
    <!-- Authority Confirmation -->
          <div>
            <label class="block text-sm font-medium text-gray-700 mb-3">Authority Confirmation</label>
            <div class="space-y-2">
              <label class="flex items-center">
                <input type="radio" name="qualification[authority]" value="confirmed" class="mr-3" />
                <span>I have authority to initiate due diligence for this transaction</span>
              </label>
              <label class="flex items-center">
                <input type="radio" name="qualification[authority]" value="seeking" class="mr-3" />
                <span>I am seeking preliminary information to get authority</span>
              </label>
            </div>
          </div>
          
    <!-- Scope Acceptance -->
          <div>
            <label class="block text-sm font-medium text-gray-700 mb-3">Scope Acceptance</label>
            <div class="space-y-2">
              <label class="flex items-center">
                <input type="radio" name="qualification[scope_acceptance]" value="accepted" class="mr-3" />
                <span>I understand this covers structural and reputational risk, not legal or financial DD</span>
              </label>
              <label class="flex items-center">
                <input type="radio" name="qualification[scope_acceptance]" value="need_broader" class="mr-3" />
                <span>I need broader due diligence coverage</span>
              </label>
            </div>
          </div>
          
    <!-- Specific Risk Concerns -->
          <div>
            <label for="qualification_concerns" class="block text-sm font-medium text-gray-700 mb-2">
              Specific Risk Concerns
            </label>
            <textarea
              name="qualification[concerns]"
              id="qualification_concerns"
              rows="3"
              placeholder="What specific risks or red flags concern you about this transaction?"
              class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 sm:text-sm"
            ></textarea>
          </div>

          <div class="flex justify-between pt-6">
            <div></div>
            <button
              type="submit"
              class="bg-blue-600 text-white px-6 py-2 rounded-md hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2"
            >
              Proceed to Intake
            </button>
          </div>
        </.form>
      </div>
    </div>
    """
  end

  defp render_structured_intake(assigns) do
    ~H"""
    <div class="bg-white shadow-sm rounded-lg">
      <div class="px-6 py-8">
        <div class="mb-8">
          <h3 class="text-xl font-semibold text-gray-900 mb-4">Structured Transaction Intake</h3>
          <p class="text-gray-600">
            Provide detailed information about the transaction for structured risk assessment.
          </p>
        </div>

        <div :if={@intake_errors} class="mb-6 rounded-lg bg-red-50 p-4 text-sm text-red-800 border border-red-200">
          Please correct the errors below.
        </div>

        <.form
          :let={f}
          for={@intake_form}
          phx-submit="submit_intake"
          phx-change="validate_intake"
          id="intake"
          class="space-y-6"
        >
          <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
            <!-- Deal Type -->
            <.input
              field={f[:deal_type]}
              type="select"
              label="Deal Type"
              options={[
                {"Acquisition", :acquisition},
                {"Investment", :investment},
                {"Partnership", :partnership},
                {"Other", :other}
              ]}
              prompt="Select deal type"
            />
            
    <!-- Deal Size Range -->
            <.input
              field={f[:deal_size_range]}
              type="select"
              label="Deal Size Range"
              options={[
                {"Under €1M", :under_1m},
                {"€1M - €10M", :range_1_10m},
                {"€10M - €50M", :range_10_50m},
                {"Over €50M", :over_50m}
              ]}
              prompt="Select size range"
            />
          </div>
          
    <!-- Jurisdiction -->
          <.input
            field={f[:jurisdiction]}
            type="text"
            label="Primary Jurisdiction"
            placeholder="e.g., Czech Republic, Germany, EU"
          />
          
    <!-- Target Entity -->
          <.input
            field={f[:target_entity]}
            type="text"
            label="Target Entity"
            placeholder="Full legal entity name"
          />
          
    <!-- Key People -->
          <.input
            field={f[:key_people]}
            type="textarea"
            label="Key People"
            value={@key_people_text}
            placeholder="List key stakeholders, one per line"
            rows={4}
            help="Enter each person on a separate line"
          />
          
    <!-- Risk Hypothesis -->
          <.input
            field={f[:risk_hypothesis]}
            type="textarea"
            label="Risk Hypothesis"
            placeholder="Describe specific risk concerns and why they matter..."
            rows={6}
            help="Minimum 80 characters. Be specific about what worries you and why."
          />

          <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
            <!-- Urgency Level -->
            <.input
              field={f[:urgency_level]}
              type="select"
              label="Urgency Level"
              options={[
                {"Low - More than 8 weeks", :low},
                {"Medium - Within 4-8 weeks", :medium},
                {"High - Within 2-4 weeks", :high},
                {"Critical - Within 2 weeks", :critical}
              ]}
              prompt="Select urgency"
            />
            
    <!-- Contact Email -->
            <.input
              field={f[:contact_email]}
              type="email"
              label="Contact Email"
              placeholder="your.email@company.com"
            />
          </div>
          
    <!-- Consent Checkbox -->
          <div class="border-t border-gray-200 pt-6">
            <.input
              field={f[:consent_checkbox]}
              type="checkbox"
              label="I confirm that I have authority to submit this information for due diligence purposes. I understand that this creates a confidential case record."
            />
          </div>

          <div class="flex justify-between pt-6">
            <button
              type="button"
              phx-click="back_to_qualification"
              class="bg-gray-300 text-gray-700 px-6 py-2 rounded-md hover:bg-gray-400 focus:outline-none focus:ring-2 focus:ring-gray-500 focus:ring-offset-2"
            >
              Back to Qualification
            </button>
            <button
              type="submit"
              class="bg-blue-600 text-white px-6 py-2 rounded-md hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2"
            >
              Review & Confirm
            </button>
          </div>
        </.form>
      </div>
    </div>
    """
  end

  defp render_confirmation(assigns) do
    ~H"""
    <div class="bg-white shadow-sm rounded-lg">
      <div class="px-6 py-8">
        <div class="mb-8">
          <h3 class="text-xl font-semibold text-gray-900 mb-4">Confirm & Create Case</h3>
          <p class="text-gray-600">
            Review your submission and create the due diligence case.
          </p>
        </div>

        <div class="space-y-6">
          <!-- Transaction Summary -->
          <div class="bg-gray-50 rounded-lg p-6">
            <h4 class="font-medium text-gray-900 mb-4">Transaction Summary</h4>
            <div class="grid grid-cols-1 md:grid-cols-2 gap-4 text-sm">
              <div>
                <span class="font-medium text-gray-700">Deal Type:</span>
                <span class="ml-2 capitalize">{@intake_data["deal_type"] || "Not specified"}</span>
              </div>
              <div>
                <span class="font-medium text-gray-700">Size Range:</span>
                <span class="ml-2">{format_deal_size(@intake_data["deal_size_range"])}</span>
              </div>
              <div>
                <span class="font-medium text-gray-700">Target:</span>
                <span class="ml-2">{@intake_data["target_entity"] || "Not specified"}</span>
              </div>
              <div>
                <span class="font-medium text-gray-700">Jurisdiction:</span>
                <span class="ml-2">{@intake_data["jurisdiction"] || "Not specified"}</span>
              </div>
              <div>
                <span class="font-medium text-gray-700">Urgency:</span>
                <span class="ml-2">{format_urgency(@intake_data["urgency_level"])}</span>
              </div>
              <div>
                <span class="font-medium text-gray-700">Contact:</span>
                <span class="ml-2">{@intake_data["contact_email"] || "Not specified"}</span>
              </div>
            </div>
          </div>
          
    <!-- Key People -->
          <div>
            <h4 class="font-medium text-gray-900 mb-2">Key People</h4>
            <ul class="text-sm text-gray-700 space-y-1">
              <%= for person <- (@intake_data["key_people"] || []) do %>
                <li>• {person}</li>
              <% end %>
            </ul>
          </div>
          
    <!-- Risk Hypothesis -->
          <div>
            <h4 class="font-medium text-gray-900 mb-2">Risk Hypothesis</h4>
            <p class="text-sm text-gray-700 leading-relaxed">
              {@intake_data["risk_hypothesis"] || "Not provided"}
            </p>
          </div>

          <div class="flex justify-between pt-6 border-t border-gray-200">
            <button
              type="button"
              phx-click="back_to_intake"
              class="bg-gray-300 text-gray-700 px-6 py-2 rounded-md hover:bg-gray-400 focus:outline-none focus:ring-2 focus:ring-gray-500 focus:ring-offset-2"
            >
              Back to Edit
            </button>
            <button
              type="button"
              phx-click="create_case"
              class="bg-green-600 text-white px-6 py-2 rounded-md hover:bg-green-700 focus:outline-none focus:ring-2 focus:ring-green-500 focus:ring-offset-2"
            >
              Create DD Case
            </button>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp preprocess_intake_params(params) do
    key_people_raw = params["key_people"] || ""

    key_people =
      case key_people_raw do
        list when is_list(list) ->
          list |> Enum.map(&String.trim/1) |> Enum.reject(&(&1 == ""))

        str when is_binary(str) ->
          str |> String.split("\n") |> Enum.map(&String.trim/1) |> Enum.reject(&(&1 == ""))

        _ ->
          []
      end

    Map.put(params, "key_people", key_people)
  end

  defp format_deal_size(nil), do: "Not specified"
  defp format_deal_size(:under_1m), do: "Under €1M"
  defp format_deal_size("under_1m"), do: "Under €1M"
  defp format_deal_size(:range_1_10m), do: "€1M - €10M"
  defp format_deal_size("range_1_10m"), do: "€1M - €10M"
  defp format_deal_size(:range_10_50m), do: "€10M - €50M"
  defp format_deal_size("range_10_50m"), do: "€10M - €50M"
  defp format_deal_size(:over_50m), do: "Over €50M"
  defp format_deal_size("over_50m"), do: "Over €50M"
  defp format_deal_size(_), do: "Not specified"

  defp format_urgency(nil), do: "Not specified"
  defp format_urgency(:low), do: "Low - More than 8 weeks"
  defp format_urgency("low"), do: "Low - More than 8 weeks"
  defp format_urgency(:medium), do: "Medium - Within 4-8 weeks"
  defp format_urgency("medium"), do: "Medium - Within 4-8 weeks"
  defp format_urgency(:high), do: "High - Within 2-4 weeks"
  defp format_urgency("high"), do: "High - Within 2-4 weeks"
  defp format_urgency(:critical), do: "Critical - Within 2 weeks"
  defp format_urgency("critical"), do: "Critical - Within 2 weeks"
  defp format_urgency(_), do: "Not specified"
end
