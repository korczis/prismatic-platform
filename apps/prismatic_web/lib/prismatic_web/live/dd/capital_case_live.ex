defmodule PrismaticWeb.DD.CapitalCaseLive do
  @moduledoc """
  Capital Due Diligence case display with executive frame and override capability.

  Shows deterministic executive frame with:
  - Risk scores and grades
  - Three-scenario analysis
  - Red flags with evidence
  - Clear recommendations
  - Optional human override with audit trail
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.DD.Capital.CapitalCase
  alias PrismaticWeb.DD.Capital.CapitalEffectiveFrame
  alias PrismaticWeb.DD.Capital.CapitalFrame
  alias PrismaticWeb.DD.Capital.CapitalOverride

  @impl true
  def mount(%{"id" => case_id}, _session, socket) do
    case load_capital_case(case_id) do
      {:ok, capital_case} ->
        effective_frame = resolve_effective_frame(capital_case)

        socket =
          socket
          |> assign(:page_title, "Capital DD Case #{String.slice(case_id, -8, 8)}")
          |> assign(:meta_description, "Capital due diligence case analysis and executive frame")
          |> assign(:case_id, case_id)
          |> assign(:capital_case, capital_case)
          |> assign(:effective_frame, effective_frame)
          |> assign(:show_override_form, false)
          |> assign(:override_form, nil)

        {:ok, socket}

      {:error, :not_found} ->
        socket =
          socket
          |> put_flash(:error, "Capital DD case not found")
          |> redirect(to: ~p"/dd/capital")

        {:ok, socket}
    end
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("show_override_form", _params, socket) do
    override_changeset =
      CapitalOverride.changeset(%{
        case_id: socket.assigns.case_id,
        # In production would use actual user
        created_by: "operator"
      })

    socket =
      socket
      |> assign(:show_override_form, true)
      |> assign(:override_form, to_form(override_changeset, as: "override"))

    {:noreply, socket}
  end

  @impl true
  def handle_event("hide_override_form", _params, socket) do
    socket =
      socket
      |> assign(:show_override_form, false)
      |> assign(:override_form, nil)

    {:noreply, socket}
  end

  @impl true
  def handle_event("validate_override", %{"override" => override_params}, socket) do
    changeset = CapitalOverride.changeset(override_params)

    socket = assign(socket, :override_form, to_form(changeset, as: "override"))

    {:noreply, socket}
  end

  @impl true
  def handle_event("submit_override", %{"override" => override_params}, socket) do
    changeset = CapitalOverride.changeset(override_params)

    if changeset.valid? do
      try do
        # Create override
        override =
          CapitalOverride.new(
            override_params["case_id"],
            override_params["created_by"],
            override_params["rationale"],
            parse_changes(override_params["changes"] || "")
          )

        # Sign if requested
        override =
          if override_params["signed"] == "true" do
            %{
              override
              | signed: true,
                signed_at: DateTime.utc_now(),
                signature_ref: "operator_signature",
                resulting_recommendation:
                  String.to_existing_atom(override_params["resulting_recommendation"] || "proceed")
            }
          else
            override
          end

        # Store override (simplified)
        store_capital_override(socket.assigns.case_id, override)

        # Reload case with new override
        {:ok, updated_case} = load_capital_case(socket.assigns.case_id)
        effective_frame = resolve_effective_frame(updated_case)

        socket =
          socket
          |> assign(:capital_case, updated_case)
          |> assign(:effective_frame, effective_frame)
          |> assign(:show_override_form, false)
          |> assign(:override_form, nil)
          |> put_flash(:info, if(override.signed, do: "Override signed and applied", else: "Override draft saved"))

        {:noreply, socket}
      rescue
        error ->
          socket = put_flash(socket, :error, "Failed to create override: #{Exception.message(error)}")

          {:noreply, socket}
      end
    else
      socket =
        socket
        |> assign(:override_form, to_form(changeset, as: "override"))
        |> put_flash(:error, "Please correct the errors below")

      {:noreply, socket}
    end
  end

  # Private helper functions

  defp load_capital_case(case_id) do
    case_dir = Path.join([Application.app_dir(:prismatic_web), "priv", "capital_cases", case_id])
    case_file = Path.join(case_dir, "metadata.json")

    if File.exists?(case_file) do
      case_json = File.read!(case_file)
      case_data = Jason.decode!(case_json, keys: :atoms)

      # Convert back to structs (simplified)
      capital_case = struct(CapitalCase, case_data)
      {:ok, capital_case}
    else
      {:error, :not_found}
    end
  rescue
    _ -> {:error, :not_found}
  end

  defp resolve_effective_frame(%CapitalCase{} = capital_case) do
    # Load overrides
    overrides = load_capital_overrides(capital_case.id)

    case capital_case.executive_frame do
      nil -> nil
      frame -> CapitalEffectiveFrame.resolve(frame, overrides)
    end
  end

  defp load_capital_overrides(case_id) do
    overrides_dir = Path.join([Application.app_dir(:prismatic_web), "priv", "capital_cases", case_id, "overrides"])

    if File.exists?(overrides_dir) do
      overrides_dir
      |> File.ls!()
      |> Enum.map(fn filename ->
        override_file = Path.join(overrides_dir, filename)
        override_json = File.read!(override_file)
        override_data = Jason.decode!(override_json, keys: :atoms)
        struct(CapitalOverride, override_data)
      end)
      |> Enum.sort_by(& &1.created_at, {:desc, DateTime})
    else
      []
    end
  rescue
    _ -> []
  end

  defp store_capital_override(case_id, override) do
    overrides_dir = Path.join([Application.app_dir(:prismatic_web), "priv", "capital_cases", case_id, "overrides"])
    File.mkdir_p!(overrides_dir)

    override_file = Path.join(overrides_dir, "#{override.override_id}.json")
    override_json = Jason.encode!(override, pretty: true)
    File.write!(override_file, override_json)

    {:ok, override}
  end

  defp parse_changes(""), do: []

  defp parse_changes(changes_text) when is_binary(changes_text) do
    changes_text
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.map(fn line ->
      [field, reason] = String.split(line, ":", parts: 2)

      %{
        field_path: String.trim(field),
        from: "original_value",
        to: "new_value",
        reason: String.trim(reason || "Manual adjustment")
      }
    end)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50">
      <!-- Header -->
      <div class="bg-white border-b border-gray-200">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="py-6">
            <!-- Breadcrumb -->
            <nav class="flex mb-4" aria-label="Breadcrumb">
              <ol class="flex items-center space-x-4">
                <li>
                  <.link navigate={~p"/dd"} class="text-gray-400 hover:text-gray-500">
                    <svg class="flex-shrink-0 h-5 w-5" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M9.707 16.707a1 1 0 01-1.414 0l-6-6a1 1 0 010-1.414l6-6a1 1 0 011.414 1.414L5.414 9H17a1 1 0 110 2H5.414l4.293 4.293a1 1 0 010 1.414z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    <span class="sr-only">Back to DD</span>
                  </.link>
                </li>
                <li>
                  <div class="flex items-center">
                    <svg class="flex-shrink-0 h-5 w-5 text-gray-300" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    <.link navigate={~p"/dd/capital"} class="ml-4 text-sm font-medium text-gray-500 hover:text-gray-700">
                      Capital DD
                    </.link>
                  </div>
                </li>
                <li>
                  <div class="flex items-center">
                    <svg class="flex-shrink-0 h-5 w-5 text-gray-300" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    <span class="ml-4 text-sm font-medium text-gray-500">Case {String.slice(@case_id, -8, 8)}</span>
                  </div>
                </li>
              </ol>
            </nav>
            
    <!-- Case Header -->
            <div class="flex items-center justify-between">
              <div>
                <h1 class="text-2xl font-bold text-gray-900">
                  Capital DD Case
                </h1>
                <p class="text-sm text-gray-500">
                  {@capital_case.intake.target_entity} • {String.capitalize(to_string(@capital_case.intake.deal_type))} •
                  Created {Calendar.strftime(@capital_case.inserted_at, "%B %d, %Y")}
                </p>
              </div>
              <div class="flex items-center space-x-3">
                <!-- Status Badge -->
                <span class={[
                  "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                  case @capital_case.status do
                    :new -> "bg-blue-100 text-blue-800"
                    :triage -> "bg-yellow-100 text-yellow-800"
                    :active -> "bg-green-100 text-green-800"
                    :closed -> "bg-gray-100 text-gray-800"
                  end
                ]}>
                  {String.capitalize(to_string(@capital_case.status))}
                </span>
                
    <!-- Override Badge -->
                <%= if @effective_frame && @effective_frame.override_applied do %>
                  <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-orange-100 text-orange-800">
                    Override Applied
                  </span>
                <% end %>
              </div>
            </div>
          </div>
        </div>
      </div>

      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div class="grid grid-cols-1 lg:grid-cols-4 gap-8">
          <!-- Main Content -->
          <div class="lg:col-span-3 space-y-8">
            <!-- Executive Frame -->
            <%= if @effective_frame do %>
              {render_executive_frame(assigns)}
            <% else %>
              <div class="bg-yellow-50 border border-yellow-200 rounded-lg p-6">
                <div class="flex items-center">
                  <svg class="h-5 w-5 text-yellow-400 mr-2" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  <span class="text-sm text-yellow-800">Executive frame is being generated...</span>
                </div>
              </div>
            <% end %>
          </div>
          
    <!-- Sidebar -->
          <div class="lg:col-span-1">
            {render_case_sidebar(assigns)}
          </div>
        </div>
      </div>
      
    <!-- Override Form Modal -->
      <%= if @show_override_form do %>
        {render_override_modal(assigns)}
      <% end %>
    </div>
    """
  end

  defp render_executive_frame(assigns) do
    assigns =
      assigns
      |> assign(:frame, assigns.effective_frame)
      |> assign(:base_frame, assigns.effective_frame.base_frame)

    ~H"""
    <div class="space-y-6">
      <!-- Risk Overview -->
      <div class="bg-white rounded-lg shadow-sm border border-gray-200 p-6">
        <div class="flex items-center justify-between mb-4">
          <h2 class="text-lg font-semibold text-gray-900">Risk Assessment Overview</h2>
          <%= if @frame.override_applied do %>
            <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-orange-100 text-orange-800">
              <svg class="mr-1 h-3 w-3" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                  clip-rule="evenodd"
                />
              </svg>
              Human Override Applied
            </span>
          <% end %>
        </div>

        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <!-- Structural Risk -->
          <div class="text-center">
            <div class={[
              "mx-auto h-16 w-16 rounded-full flex items-center justify-center mb-3 text-2xl font-bold",
              case CapitalFrame.risk_grade(@base_frame.structural_fragility_score) do
                :A -> "bg-green-100 text-green-800"
                :B -> "bg-blue-100 text-blue-800"
                :C -> "bg-yellow-100 text-yellow-800"
                :D -> "bg-orange-100 text-orange-800"
                :F -> "bg-red-100 text-red-800"
              end
            ]}>
              {CapitalFrame.risk_grade(@base_frame.structural_fragility_score)}
            </div>
            <h3 class="text-sm font-medium text-gray-900">Structural Risk</h3>
            <p class="text-2xl font-semibold text-gray-700">{@base_frame.structural_fragility_score}/100</p>
            <p class="text-xs text-gray-500 mt-1">Dependencies, governance, operations</p>
          </div>
          
    <!-- Reputational Risk -->
          <div class="text-center">
            <div class={[
              "mx-auto h-16 w-16 rounded-full flex items-center justify-center mb-3 text-2xl font-bold",
              case CapitalFrame.risk_grade(@base_frame.reputational_instability_score) do
                :A -> "bg-green-100 text-green-800"
                :B -> "bg-blue-100 text-blue-800"
                :C -> "bg-yellow-100 text-yellow-800"
                :D -> "bg-orange-100 text-orange-800"
                :F -> "bg-red-100 text-red-800"
              end
            ]}>
              {CapitalFrame.risk_grade(@base_frame.reputational_instability_score)}
            </div>
            <h3 class="text-sm font-medium text-gray-900">Reputational Risk</h3>
            <p class="text-2xl font-semibold text-gray-700">{@base_frame.reputational_instability_score}/100</p>
            <p class="text-xs text-gray-500 mt-1">Stakeholders, media, compliance</p>
          </div>
          
    <!-- Overall Recommendation -->
          <div class="text-center">
            <div class={[
              "mx-auto h-16 w-16 rounded-full flex items-center justify-center mb-3",
              case @frame.effective_view.recommendation do
                :proceed -> "bg-green-100"
                :proceed_with_conditions -> "bg-yellow-100"
                :halt -> "bg-red-100"
              end
            ]}>
              {case @frame.effective_view.recommendation do
                :proceed -> "✓"
                :proceed_with_conditions -> "⚠"
                :halt -> "✕"
              end}
            </div>
            <h3 class="text-sm font-medium text-gray-900">Recommendation</h3>
            <p class="text-sm font-semibold text-gray-700 capitalize">
              {String.replace(to_string(@frame.effective_view.recommendation), "_", " ")}
            </p>
          </div>
        </div>
      </div>
      
    <!-- Scenarios -->
      <div class="bg-white rounded-lg shadow-sm border border-gray-200 p-6">
        <h2 class="text-lg font-semibold text-gray-900 mb-4">Three-Scenario Analysis</h2>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <%= for scenario <- @base_frame.scenarios do %>
            <div class="border rounded-lg p-4">
              <div class="flex items-center mb-2">
                <div class={[
                  "h-3 w-3 rounded-full mr-2",
                  case scenario.type do
                    :conservative -> "bg-green-500"
                    :realistic -> "bg-yellow-500"
                    :stress -> "bg-red-500"
                  end
                ]}>
                </div>
                <h3 class="font-medium text-gray-900 text-sm">{scenario.title}</h3>
              </div>
              <ul class="text-xs text-gray-600 space-y-1 mb-3">
                <%= for bullet <- scenario.bullets do %>
                  <li class="flex items-start">
                    <span class="mr-1">•</span>
                    <span>{bullet}</span>
                  </li>
                <% end %>
              </ul>
              <%= if scenario.probability_hint do %>
                <p class="text-xs text-gray-500 italic">{scenario.probability_hint}</p>
              <% end %>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Red Flags -->
      <%= if length(@base_frame.red_flags) > 0 do %>
        <div class="bg-white rounded-lg shadow-sm border border-gray-200 p-6">
          <h2 class="text-lg font-semibold text-gray-900 mb-4">Red Flags</h2>
          <div class="space-y-3">
            <%= for flag <- @base_frame.red_flags do %>
              <div class="flex items-start p-3 rounded-lg border-l-4 border-red-400 bg-red-50">
                <div class="flex-shrink-0">
                  <div class={[
                    "h-6 w-6 rounded-full flex items-center justify-center text-xs font-bold text-white",
                    case flag.severity do
                      s when s >= 4 -> "bg-red-600"
                      3 -> "bg-orange-500"
                      s when s <= 2 -> "bg-yellow-500"
                    end
                  ]}>
                    {flag.severity}
                  </div>
                </div>
                <div class="ml-3 flex-1">
                  <h4 class="text-sm font-medium text-red-800">{flag.name}</h4>
                  <div class="mt-1 text-xs text-red-700">
                    Evidence: {Enum.join(flag.evidence_refs, ", ")}
                  </div>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp render_case_sidebar(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Case Information -->
      <div class="bg-white rounded-lg shadow-sm border border-gray-200 p-6">
        <h3 class="text-lg font-medium text-gray-900 mb-4">Case Information</h3>
        <dl class="space-y-3 text-sm">
          <div>
            <dt class="font-medium text-gray-700">Case ID:</dt>
            <dd class="mt-1 text-gray-900 font-mono">{@case_id}</dd>
          </div>
          <div>
            <dt class="font-medium text-gray-700">Target:</dt>
            <dd class="mt-1 text-gray-900">{@capital_case.intake.target_entity}</dd>
          </div>
          <div>
            <dt class="font-medium text-gray-700">Deal Type:</dt>
            <dd class="mt-1 text-gray-900 capitalize">{@capital_case.intake.deal_type}</dd>
          </div>
          <div>
            <dt class="font-medium text-gray-700">Deal Size:</dt>
            <dd class="mt-1 text-gray-900">
              {case @capital_case.intake.deal_size_range do
                :under_1m -> "Under €1M"
                :range_1_10m -> "€1M - €10M"
                :range_10_50m -> "€10M - €50M"
                :over_50m -> "Over €50M"
              end}
            </dd>
          </div>
          <div>
            <dt class="font-medium text-gray-700">Jurisdiction:</dt>
            <dd class="mt-1 text-gray-900">{@capital_case.intake.jurisdiction}</dd>
          </div>
          <div>
            <dt class="font-medium text-gray-700">Urgency:</dt>
            <dd class="mt-1 text-gray-900 capitalize">
              {String.replace(to_string(@capital_case.intake.urgency_level), "_", " ")}
            </dd>
          </div>
        </dl>
      </div>
      
    <!-- Actions -->
      <div class="bg-white rounded-lg shadow-sm border border-gray-200 p-6">
        <h3 class="text-lg font-medium text-gray-900 mb-4">Actions</h3>
        <div class="space-y-3">
          <button
            type="button"
            phx-click="show_override_form"
            class="w-full inline-flex items-center justify-center px-4 py-2 border border-gray-300 text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
          >
            <svg class="mr-2 h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M11 5H6a2 2 0 00-2 2v11a2 2 0 002 2h11a2 2 0 002-2v-5m-1.414-9.414a2 2 0 112.828 2.828L11.828 15H9v-2.828l8.586-8.586z"
              />
            </svg>
            Create Override
          </button>

          <.link
            navigate={~p"/dd/cases/#{@case_id}/investigate"}
            class="w-full inline-flex items-center justify-center px-4 py-2 border border-blue-300 text-sm font-medium rounded-md text-blue-700 bg-blue-50 hover:bg-blue-100 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
          >
            <svg class="mr-2 h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
              />
            </svg>
            Deep Investigation
          </.link>
        </div>
      </div>
      
    <!-- Key People -->
      <div class="bg-white rounded-lg shadow-sm border border-gray-200 p-6">
        <h3 class="text-lg font-medium text-gray-900 mb-4">Key People</h3>
        <ul class="space-y-2 text-sm">
          <%= for person <- @capital_case.intake.key_people do %>
            <li class="flex items-center">
              <div class="h-2 w-2 bg-gray-400 rounded-full mr-3"></div>
              <span class="text-gray-900">{person}</span>
            </li>
          <% end %>
        </ul>
      </div>
      
    <!-- Risk Hypothesis -->
      <div class="bg-gray-50 rounded-lg p-4">
        <h4 class="text-sm font-medium text-gray-900 mb-2">Risk Hypothesis</h4>
        <p class="text-sm text-gray-700">{@capital_case.intake.risk_hypothesis}</p>
      </div>
    </div>
    """
  end

  defp render_override_modal(assigns) do
    ~H"""
    <div class="fixed inset-0 bg-gray-600 bg-opacity-50 overflow-y-auto h-full w-full z-50" phx-click="hide_override_form">
      <div
        class="relative top-20 mx-auto p-5 border w-11/12 md:w-3/4 lg:w-1/2 shadow-lg rounded-md bg-white"
        phx-click-away="hide_override_form"
      >
        <div class="mt-3">
          <!-- Modal Header -->
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-lg font-medium text-gray-900">Create Executive Frame Override</h3>
            <button type="button" phx-click="hide_override_form" class="text-gray-400 hover:text-gray-600">
              <svg class="h-6 w-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
              </svg>
            </button>
          </div>
          
    <!-- Override Form -->
          <.form :let={f} for={@override_form} phx-submit="submit_override" phx-change="validate_override" class="space-y-4">
            <input type="hidden" name="override[case_id]" value={f[:case_id].value} />
            <input type="hidden" name="override[created_by]" value={f[:created_by].value} />
            
    <!-- Rationale -->
            <.input
              field={f[:rationale]}
              type="textarea"
              label="Rationale for Override"
              rows={3}
              placeholder="Explain why the algorithmic assessment needs adjustment and what additional context justifies this override..."
              help="Minimum 50 characters required"
            />
            
    <!-- Changes -->
            <.input
              field={f[:changes]}
              type="textarea"
              label="Specific Changes"
              rows={4}
              placeholder="recommendation: Changing from proceed_with_conditions to halt due to undisclosed regulatory concerns"
              help="Format: field_name: explanation (one per line)"
            />
            
    <!-- Resulting Recommendation -->
            <.input
              field={f[:resulting_recommendation]}
              type="select"
              label="Final Recommendation"
              options={[
                {"Proceed", :proceed},
                {"Proceed with Conditions", :proceed_with_conditions},
                {"Halt", :halt}
              ]}
              prompt="Select recommendation"
            />
            
    <!-- Sign Override -->
            <div class="border-t pt-4">
              <.input
                field={f[:signed]}
                type="checkbox"
                label="Sign and Apply Override — Check this box to immediately apply the override to the executive frame. Unsigned overrides are saved as drafts and do not affect the active recommendation."
              />
            </div>
            
    <!-- Action Buttons -->
            <div class="flex justify-end space-x-3 pt-4 border-t">
              <button
                type="button"
                phx-click="hide_override_form"
                class="inline-flex items-center px-4 py-2 border border-gray-300 text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50"
              >
                Cancel
              </button>
              <button
                type="submit"
                class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700"
              >
                Save Override
              </button>
            </div>
          </.form>
        </div>
      </div>
    </div>
    """
  end
end
