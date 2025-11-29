defmodule PrismaticWeb.ValidationOrchestratorLive do
  @moduledoc """
  Main dashboard for Tri-Modal Validation Orchestrator.

  Features:
  - Real-time health monitoring
  - Active session tracking
  - Submit new validation requests
  - Quick access to recent sessions
  - System metrics and adapter status
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias Prismatic.Validation.Orchestrator

  # ARCHER SUPREME SECURITY: Import form field validator for secure validation orchestration
  alias PrismaticWeb.Security.FormFieldValidator

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Real-time updates every 2 seconds
      Process.send_after(self(), :update_metrics, 2000)
    end

    {:ok,
     socket
     |> assign(:page_title, "Validation Orchestrator")
     |> assign(:current_page, :validation)
     |> assign(:health, %{})
     |> assign(:sessions, [])
     |> assign(:show_submit_modal, false)
     |> assign(:validation_form, default_form())
     |> load_dashboard_data()}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    # Schedule next update
    Process.send_after(self(), :update_metrics, 2000)

    {:noreply, load_dashboard_data(socket)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    {:noreply,
     socket
     |> load_dashboard_data()
     |> put_flash(:info, "Dashboard refreshed")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("show_submit_modal", _params, socket) do
    {:noreply, assign(socket, :show_submit_modal, true)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("hide_submit_modal", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_submit_modal, false)
     |> assign(:validation_form, default_form())}
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("update_form", %{"field" => field, "value" => value}, socket) do
    # ARCHER SUPREME SECURITY: Validate form field before atom conversion
    case FormFieldValidator.validate_field(field) do
      {:ok, field_atom} ->
        form = Map.put(socket.assigns.validation_form, field_atom, value)
        {:noreply, assign(socket, :validation_form, form)}

      {:error, :invalid_field} ->
        Logger.warning("Security violation: Invalid form field attempted",
          field: field,
          value: value,
          valid_fields: FormFieldValidator.valid_fields()
        )

        {:noreply, put_flash(socket, :error, "Invalid form field: #{field}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("submit_validation", _params, socket) do
    form = socket.assigns.validation_form

    # ARCHER SUPREME SECURITY: Validate validation type before atom conversion
    case FormFieldValidator.validate_validation_type(form.validation_type) do
      {:ok, validation_type_atom} ->
        request = %{
          investigation_id: form.investigation_id,
          validation_type: validation_type_atom,
          inputs: build_inputs(form),
          options: []
        }

        execute_validation(socket, request)

      {:error, :invalid_validation_type} ->
        Logger.warning("Security violation: Invalid validation type attempted",
          validation_type: form.validation_type,
          valid_validation_types: FormFieldValidator.valid_validation_types()
        )

        {:noreply, put_flash(socket, :error, "Invalid validation type: #{form.validation_type}")}
    end
  end

  defp execute_validation(socket, request) do
    case Orchestrator.validate(request) do
      {:ok, session_id} ->
        Logger.info("Validation submitted", session_id: session_id)

        {:noreply,
         socket
         |> assign(:show_submit_modal, false)
         |> assign(:validation_form, default_form())
         |> put_flash(:info, "Validation submitted: #{session_id}")
         |> push_navigate(to: "/validation/sessions/#{session_id}")}

      {:error, reason} ->
        Logger.error("Validation failed", reason: inspect(reason))

        {:noreply, put_flash(socket, :error, "Failed to submit validation: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 space-y-6">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            Tri-Modal Validation Orchestrator
          </h1>
          <p class="mt-2 text-gray-600 dark:text-gray-400">
            Parallel validation across Prolog, Lean4, and Nabla adapters
          </p>
        </div>
        <div class="flex gap-3">
          <button
            phx-click="refresh"
            class="px-4 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg hover:bg-gray-50 dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-700"
          >
            <.icon name="hero-arrow-path" class="w-4 h-4 inline mr-2" /> Refresh
          </button>
          <button
            phx-click="show_submit_modal"
            class="px-4 py-2 text-sm font-medium text-white bg-blue-600 rounded-lg hover:bg-blue-700"
          >
            <.icon name="hero-plus" class="w-4 h-4 inline mr-2" /> Submit Validation
          </button>
        </div>
      </div>
      
    <!-- Health Status Cards -->
      <div class="grid grid-cols-1 gap-6 md:grid-cols-2 lg:grid-cols-4">
        <!-- Overall Health -->
        <div class="p-6 bg-white border border-gray-200 rounded-lg shadow-sm dark:bg-gray-800 dark:border-gray-700">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400">System Status</h3>
            <%= if Map.get(@health, :status) == :healthy do %>
              <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-800">
                Healthy
              </span>
            <% else %>
              <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-red-100 text-red-800">
                Degraded
              </span>
            <% end %>
          </div>
          <div class="text-3xl font-bold text-gray-900 dark:text-white">
            {Map.get(@health, :active_sessions) || 0}
          </div>
          <p class="text-sm text-gray-500 dark:text-gray-400">Active Sessions</p>
        </div>
        
    <!-- Prolog Adapter -->
        <div class="p-6 bg-white border border-gray-200 rounded-lg shadow-sm dark:bg-gray-800 dark:border-gray-700">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400">Prolog Adapter</h3>
            {adapter_status_badge(get_in(@health, [:adapter_states, :prolog]))}
          </div>
          <div class="text-lg font-semibold text-gray-900 dark:text-white">
            Logical Consistency
          </div>
          <p class="text-sm text-gray-500 dark:text-gray-400">Weight: 35%</p>
        </div>
        
    <!-- Lean4 Adapter -->
        <div class="p-6 bg-white border border-gray-200 rounded-lg shadow-sm dark:bg-gray-800 dark:border-gray-700">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400">Lean4 Adapter</h3>
            {adapter_status_badge(get_in(@health, [:adapter_states, :lean]))}
          </div>
          <div class="text-lg font-semibold text-gray-900 dark:text-white">
            Formal Proof
          </div>
          <p class="text-sm text-gray-500 dark:text-gray-400">Weight: 40%</p>
        </div>
        
    <!-- Nabla Adapter -->
        <div class="p-6 bg-white border border-gray-200 rounded-lg shadow-sm dark:bg-gray-800 dark:border-gray-700">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400">Nabla Adapter</h3>
            {adapter_status_badge(get_in(@health, [:adapter_states, :nabla]))}
          </div>
          <div class="text-lg font-semibold text-gray-900 dark:text-white">
            Epistemic Validation
          </div>
          <p class="text-sm text-gray-500 dark:text-gray-400">Weight: 25%</p>
        </div>
      </div>
      
    <!-- Recent Sessions -->
      <div class="p-6 bg-white border border-gray-200 rounded-lg shadow-sm dark:bg-gray-800 dark:border-gray-700">
        <div class="flex items-center justify-between mb-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
            Active Sessions
          </h2>
          <.link
            navigate="/validation/sessions"
            class="text-sm font-medium text-blue-600 hover:text-blue-700 dark:text-blue-500"
          >
            View All ->
          </.link>
        </div>

        <%= if Enum.empty?(@sessions) do %>
          <div class="text-center py-12">
            <.icon name="hero-inbox" class="mx-auto h-12 w-12 text-gray-400" />
            <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">No active sessions</h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Submit a new validation request to get started
            </p>
            <div class="mt-6">
              <button
                phx-click="show_submit_modal"
                class="inline-flex items-center px-4 py-2 text-sm font-medium text-white bg-blue-600 rounded-lg hover:bg-blue-700"
              >
                <.icon name="hero-plus" class="w-4 h-4 mr-2" /> Submit Validation
              </button>
            </div>
          </div>
        <% else %>
          <div class="overflow-hidden">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
              <thead class="bg-gray-50 dark:bg-gray-900">
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">
                    Session ID
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">
                    Status
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">
                    Actions
                  </th>
                </tr>
              </thead>
              <tbody class="bg-white divide-y divide-gray-200 dark:bg-gray-800 dark:divide-gray-700">
                <%= for session_id <- Enum.take(@sessions, 10) do %>
                  <tr class="hover:bg-gray-50 dark:hover:bg-gray-700">
                    <td class="px-6 py-4 whitespace-nowrap text-sm font-mono text-gray-900 dark:text-white">
                      {session_id}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                      <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800">
                        Active
                      </span>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm font-medium">
                      <.link
                        navigate={"/validation/sessions/#{session_id}"}
                        class="text-blue-600 hover:text-blue-900 dark:text-blue-500"
                      >
                        View Details ->
                      </.link>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        <% end %>
      </div>
      
    <!-- Statistics -->
      <div class="grid grid-cols-1 gap-6 md:grid-cols-3">
        <div class="p-6 bg-white border border-gray-200 rounded-lg dark:bg-gray-800 dark:border-gray-700">
          <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-2">Total Sessions</h3>
          <div class="text-3xl font-bold text-gray-900 dark:text-white">
            {Map.get(@health, :total_sessions) || 0}
          </div>
        </div>

        <div class="p-6 bg-white border border-gray-200 rounded-lg dark:bg-gray-800 dark:border-gray-700">
          <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-2">Active Now</h3>
          <div class="text-3xl font-bold text-gray-900 dark:text-white">
            {length(@sessions)}
          </div>
        </div>

        <div class="p-6 bg-white border border-gray-200 rounded-lg dark:bg-gray-800 dark:border-gray-700">
          <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-2">System Uptime</h3>
          <div class="text-3xl font-bold text-green-600">
            100%
          </div>
        </div>
      </div>
    </div>

    <!-- Submit Validation Modal -->
    <%= if @show_submit_modal do %>
      <div class="fixed inset-0 z-50 overflow-y-auto" phx-click="hide_submit_modal">
        <div class="flex items-center justify-center min-h-screen px-4 pt-4 pb-20 text-center sm:block sm:p-0">
          <div class="fixed inset-0 transition-opacity bg-gray-500 bg-opacity-75"></div>

          <div
            class="inline-block overflow-hidden text-left align-bottom transition-all transform bg-white rounded-lg shadow-xl sm:my-8 sm:align-middle sm:max-w-lg sm:w-full dark:bg-gray-800"
            phx-click="stop_propagation"
          >
            <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white">
                Submit Validation Request
              </h3>
            </div>

            <div class="px-6 py-4 space-y-4">
              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                  Investigation ID
                </label>
                <input
                  type="text"
                  value={@validation_form.investigation_id}
                  phx-change="update_form"
                  phx-value-field="investigation_id"
                  class="block w-full px-3 py-2 border border-gray-300 rounded-lg dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                  placeholder="inv-123"
                />
              </div>

              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                  Validation Type
                </label>
                <select
                  phx-change="update_form"
                  phx-value-field="validation_type"
                  class="block w-full px-3 py-2 border border-gray-300 rounded-lg dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                >
                  <option value="tri_modal" selected={@validation_form.validation_type == "tri_modal"}>
                    Tri-Modal (All Three)
                  </option>
                  <option value="prolog_only">Prolog Only</option>
                  <option value="lean_only">Lean4 Only</option>
                  <option value="nabla_only">Nabla Only</option>
                </select>
              </div>

              <div class="text-sm text-gray-500 dark:text-gray-400">
                Note: Input configuration will be pre-filled with sample data
              </div>
            </div>

            <div class="px-6 py-4 bg-gray-50 dark:bg-gray-900 flex justify-end gap-3">
              <button
                phx-click="hide_submit_modal"
                class="px-4 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg hover:bg-gray-50 dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600"
              >
                Cancel
              </button>
              <button
                phx-click="submit_validation"
                class="px-4 py-2 text-sm font-medium text-white bg-blue-600 rounded-lg hover:bg-blue-700"
              >
                Submit
              </button>
            </div>
          </div>
        </div>
      </div>
    <% end %>
    """
  end

  # Private Functions

  defp load_dashboard_data(socket) do
    # Load health status (with timeout handling)
    health =
      try do
        case Orchestrator.health() do
          {:ok, health_info} -> health_info
          {:error, _} -> unavailable_health_status()
        end
      catch
        :exit, _ -> unavailable_health_status()
      end

    # Load active sessions (with timeout handling)
    sessions =
      try do
        case Orchestrator.list_sessions() do
          {:ok, session_list} -> session_list
          {:error, _} -> []
        end
      catch
        :exit, _ -> []
      end

    socket
    |> assign(:health, health)
    |> assign(:sessions, sessions)
  end

  defp unavailable_health_status do
    %{
      status: :unavailable,
      active_sessions: 0,
      total_sessions: 0,
      adapter_states: %{
        prolog: :unavailable,
        lean: :unavailable,
        nabla: :unavailable
      }
    }
  end

  defp default_form do
    %{
      investigation_id: "inv-#{System.unique_integer([:positive])}",
      validation_type: "tri_modal"
    }
  end

  defp build_inputs(%{validation_type: type}) do
    case type do
      "tri_modal" -> sample_tri_modal_inputs()
      "prolog_only" -> %{prolog: sample_prolog_input()}
      "lean_only" -> %{lean: sample_lean_input()}
      "nabla_only" -> %{nabla: sample_nabla_input()}
      _ -> sample_tri_modal_inputs()
    end
  end

  defp sample_tri_modal_inputs do
    %{
      prolog: sample_prolog_input(),
      lean: sample_lean_input(),
      nabla: sample_nabla_input()
    }
  end

  defp sample_prolog_input do
    %{
      "facts" => ["test(sample)"],
      "rules" => [],
      "query" => "test(sample)"
    }
  end

  defp sample_lean_input do
    %{
      "theorem" => "theorem sample (x : Nat) : x = x",
      "proof" => "by refl"
    }
  end

  defp sample_nabla_input do
    %{
      "claim" => "System knows that validation is correct",
      "evidence" => ["test1", "test2"],
      "belief_strength" => 0.9,
      "justification" => "strong"
    }
  end

  defp adapter_status_badge(assigns) when is_map(assigns) do
    status = Map.get(assigns, :status) || Map.get(assigns, :adapter_state) || :unknown

    {color_class, text} =
      case status do
        :initialized -> {"bg-green-100 text-green-800", "Ready"}
        :unavailable -> {"bg-yellow-100 text-yellow-800", "Unavailable"}
        _ -> {"bg-gray-100 text-gray-800", "Unknown"}
      end

    assigns = assign(assigns, :color_class, color_class)
    assigns = assign(assigns, :text, text)

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{@color_class}"}>
      {@text}
    </span>
    """
  end

  defp adapter_status_badge(status) when is_atom(status) do
    adapter_status_badge(%{status: status})
  end
end
