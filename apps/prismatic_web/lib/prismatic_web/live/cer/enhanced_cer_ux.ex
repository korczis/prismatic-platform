defmodule PrismaticWeb.Cer.EnhancedCerUX do
  @moduledoc """
  Enhanced UX components and handlers for CER Dashboard.

  This module provides enhanced user experience features including:
  1. Advanced error handling with user-friendly messages
  2. Loading states and progress indicators
  3. Retry mechanisms for failed operations
  4. Graceful degradation for service unavailability
  """

  use Phoenix.Component

  alias Phoenix.LiveView.JS

  @doc """
  Enhanced VET ID validation with detailed feedback.
  Returns {status, message, suggestion} tuple.
  """
  def validate_vetting_id(vetting_id) do
    cond do
      is_nil(vetting_id) ->
        {:invalid, "Vetting ID is required", "Please enter a valid vetting ID (e.g., VET-12345)"}

      not is_binary(vetting_id) ->
        {:invalid, "Invalid ID format", "Vetting ID must be text"}

      String.trim(vetting_id) == "" ->
        {:invalid, "Vetting ID cannot be empty", "Please enter a valid vetting ID (e.g., VET-12345)"}

      String.length(vetting_id) > 100 ->
        {:invalid, "Vetting ID too long", "Maximum length is 100 characters"}

      String.length(vetting_id) < 3 ->
        {:invalid, "Vetting ID too short", "Minimum length is 3 characters"}

      not Regex.match?(~r/^[A-Z0-9\-_]+$/i, String.trim(vetting_id)) ->
        {:invalid, "Invalid characters in ID", "Only letters, numbers, hyphens, and underscores are allowed"}

      true ->
        normalized_id = vetting_id |> String.trim() |> String.upcase()
        {:valid, "Valid vetting ID format", normalized_id}
    end
  end

  @doc """
  Enhanced error message generation based on error type and context.
  """
  def format_error_message(error_type, context \\ %{}) do
    case error_type do
      :not_found ->
        vetting_id = Map.get(context, :vetting_id, "unknown")

        %{
          type: :warning,
          title: "Vetting Case Not Found",
          message: "The vetting case #{vetting_id} could not be found in the system.",
          actions: [
            %{label: "Check ID", action: "verify_id"},
            %{label: "Browse Cases", action: "browse_cases"}
          ],
          auto_dismiss: 10_000
        }

      :timeout ->
        %{
          type: :error,
          title: "Service Timeout",
          message: "The vetting service is experiencing delays. Please try again in a moment.",
          actions: [
            %{label: "Retry", action: "retry_request"},
            %{label: "View Cached Data", action: "show_cache"}
          ],
          auto_dismiss: 8_000
        }

      :service_unavailable ->
        %{
          type: :error,
          title: "Service Temporarily Unavailable",
          message: "The Commercial Register service is currently unavailable. Showing limited information.",
          actions: [
            %{label: "Show Cached Data", action: "show_cache"},
            %{label: "Check Status", action: "check_service_status"}
          ],
          # Don't auto-dismiss critical service issues
          auto_dismiss: false
        }

      :network_error ->
        %{
          type: :error,
          title: "Connection Issue",
          message: "Unable to connect to the service. Please check your connection and try again.",
          actions: [
            %{label: "Retry", action: "retry_request"},
            %{label: "Work Offline", action: "offline_mode"}
          ],
          auto_dismiss: 12_000
        }

      :validation_error ->
        validation_errors = Map.get(context, :validation_errors, [])

        %{
          type: :warning,
          title: "Invalid Input",
          message: "Please correct the following issues:",
          details: validation_errors,
          actions: [
            %{label: "Clear Form", action: "clear_form"}
          ],
          # User needs to fix validation errors
          auto_dismiss: false
        }

      :rate_limited ->
        retry_after = Map.get(context, :retry_after, 60)

        %{
          type: :warning,
          title: "Rate Limit Exceeded",
          message: "Too many requests. Please wait #{retry_after} seconds before trying again.",
          actions: [
            %{label: "Wait and Retry", action: "scheduled_retry", delay: retry_after * 1000}
          ],
          auto_dismiss: false
        }

      :permission_denied ->
        %{
          type: :error,
          title: "Access Denied",
          message: "You don't have permission to access this vetting case.",
          actions: [
            %{label: "Request Access", action: "request_access"}
          ],
          auto_dismiss: false
        }

      _ ->
        %{
          type: :error,
          title: "Unexpected Error",
          message: "An unexpected error occurred. Please try again or contact support.",
          actions: [
            %{label: "Retry", action: "retry_request"},
            %{label: "Report Issue", action: "report_issue"}
          ],
          auto_dismiss: 15_000
        }
    end
  end

  @doc """
  Enhanced loading state management with progress indicators.
  """
  def loading_states do
    %{
      fetching_vetting: %{
        message: "Loading vetting case details...",
        progress: :indeterminate,
        cancellable: true
      },
      commercial_register_lookup: %{
        message: "Checking Commercial Register...",
        progress: :indeterminate,
        cancellable: false,
        fallback_message: "This may take up to 30 seconds"
      },
      beneficial_owners_analysis: %{
        message: "Analyzing beneficial ownership...",
        steps: [
          "Fetching company data",
          "Identifying ownership structure",
          "Calculating ownership percentages",
          "Verifying regulatory compliance"
        ],
        progress: :stepped,
        cancellable: true
      },
      risk_assessment: %{
        message: "Performing risk assessment...",
        progress: :percentage,
        cancellable: true
      }
    }
  end

  @doc """
  Generate JavaScript commands for enhanced UX interactions.
  """
  def js_commands do
    %{
      show_enhanced_error: fn error_info ->
        "opacity-100"
        |> JS.add_class(to: "#error-toast")
        |> JS.remove_class("opacity-0", to: "#error-toast")
        |> JS.set_attribute({"data-error-type", error_info.type}, to: "#error-toast")
        |> conditional_auto_dismiss(error_info)
      end,
      show_loading_with_progress: fn loading_type ->
        loading = Map.get(loading_states(), loading_type)

        "flex"
        |> JS.add_class(to: "#loading-overlay")
        |> JS.remove_class("hidden", to: "#loading-overlay")
        |> JS.set_attribute({"data-loading-message", loading.message}, to: "#loading-message")
        |> JS.add_class("animate-spin", to: "#loading-spinner")
      end,
      hide_loading: fn ->
        "hidden"
        |> JS.add_class(to: "#loading-overlay")
        |> JS.remove_class("flex", to: "#loading-overlay")
        |> JS.remove_class("animate-spin", to: "#loading-spinner")
      end,
      highlight_input_error: fn input_id ->
        "border-red-500 ring-red-200"
        |> JS.add_class(to: "##{input_id}")
        |> JS.remove_class("border-white/10", to: "##{input_id}")
      end,
      clear_input_error: fn input_id ->
        "border-red-500 ring-red-200"
        |> JS.remove_class(to: "##{input_id}")
        |> JS.add_class("border-white/10", to: "##{input_id}")
      end
    }
  end

  defp conditional_auto_dismiss(js_command, %{auto_dismiss: false}), do: js_command

  defp conditional_auto_dismiss(js_command, %{auto_dismiss: delay}) when is_integer(delay) do
    # Add auto-dismiss after delay
    JS.transition(
      js_command,
      {"ease-out duration-300", "opacity-100", "opacity-0"},
      to: "#error-toast",
      time: delay
    )
  end

  defp conditional_auto_dismiss(js_command, _), do: js_command

  @doc """
  Enhanced VET modal rendering with better UX.
  """
  def render_enhanced_vetting_modal(assigns) do
    ~H"""
    <div
      id="enhanced-vetting-modal"
      class="fixed inset-0 z-50 overflow-y-auto"
      style="display: none;"
      data-test="vetting-modal"
    >
      <!-- Backdrop -->
      <div class="fixed inset-0 bg-black bg-opacity-50 transition-opacity"></div>
      
    <!-- Modal -->
      <div class="flex min-h-full items-center justify-center p-4">
        <div class="relative bg-white/[0.03] rounded-lg shadow-xl max-w-4xl w-full max-h-[90vh] overflow-hidden">
          
    <!-- Header with loading state -->
          <div class="px-6 py-4 border-b border-white/5">
            <div class="flex items-center justify-between">
              <h3 class="text-lg font-semibold text-white">
                Vetting Case Details
                <%= if @vetting_loading do %>
                  <span class="ml-2 inline-flex items-center">
                    <svg
                      class="animate-spin h-4 w-4 text-blue-600"
                      xmlns="http://www.w3.org/2000/svg"
                      fill="none"
                      viewBox="0 0 24 24"
                    >
                      <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
                      <path
                        class="opacity-75"
                        fill="currentColor"
                        d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                      >
                      </path>
                    </svg>
                    <span class="ml-1 text-sm text-gray-600">Loading...</span>
                  </span>
                <% end %>
              </h3>

              <button
                type="button"
                phx-click="close_vetting_modal"
                class="text-gray-400 hover:text-gray-600 transition-colors"
              >
                <svg
                  class="h-6 w-6"
                  xmlns="http://www.w3.org/2000/svg"
                  fill="none"
                  viewBox="0 0 24 24"
                  stroke="currentColor"
                >
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                </svg>
              </button>
            </div>
          </div>
          
    <!-- Content with error handling -->
          <div class="px-6 py-4 max-h-96 overflow-y-auto" data-test="vetting-modal-content">
            <%= if @vetting_error do %>
              {render_error_state(@vetting_error, @selected_vetting)}
            <% else %>
              {render_vetting_content(@selected_vetting, @vetting_loading)}
            <% end %>
          </div>
          
    <!-- Footer with actions -->
          <div class="px-6 py-4 border-t border-white/5 bg-gray-50">
            <div class="flex items-center justify-between">
              <div class="text-sm text-gray-500">
                <%= if @selected_vetting do %>
                  Last updated: {format_datetime(@selected_vetting.updated_at)}
                <% end %>
              </div>

              <div class="flex space-x-3">
                <%= if @vetting_error == :timeout do %>
                  <button
                    type="button"
                    phx-click="retry_vetting_load"
                    phx-value-vetting_id={@last_vetting_id}
                    class="px-4 py-2 bg-blue-600 text-white rounded-md hover:bg-blue-700 transition-colors"
                  >
                    Retry
                  </button>
                <% end %>

                <button
                  type="button"
                  phx-click="close_vetting_modal"
                  class="px-4 py-2 bg-gray-600 text-white rounded-md hover:bg-gray-700 transition-colors"
                >
                  Close
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_error_state(error_type, _vetting) do
    assigns = %{error_info: format_error_message(error_type)}

    ~H"""
    <div class="text-center py-12">
      <div class="mx-auto w-16 h-16 mb-4">
        <%= case @error_info.type do %>
          <% :warning -> %>
            <svg
              class="w-full h-full text-amber-500"
              xmlns="http://www.w3.org/2000/svg"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.732-.833-2.5 0L4.268 13.5c-.77.833.192 2.5 1.732 2.5z"
              />
            </svg>
          <% :error -> %>
            <svg
              class="w-full h-full text-red-500"
              xmlns="http://www.w3.org/2000/svg"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
              />
            </svg>
          <% _ -> %>
            <svg
              class="w-full h-full text-blue-500"
              xmlns="http://www.w3.org/2000/svg"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
              />
            </svg>
        <% end %>
      </div>

      <h4 class="text-lg font-semibold text-white mb-2">
        {@error_info.title}
      </h4>

      <p class="text-gray-600 mb-6">
        {@error_info.message}
      </p>

      <%= if Map.has_key?(@error_info, :details) do %>
        <div class="text-left bg-red-50 border border-red-200 rounded-lg p-4 mb-6">
          <ul class="space-y-1">
            <%= for detail <- @error_info.details do %>
              <li class="text-sm text-red-700">• {detail}</li>
            <% end %>
          </ul>
        </div>
      <% end %>

      <%= if match?([_ | _], @error_info.actions) do %>
        <div class="flex justify-center space-x-3">
          <%= for action <- @error_info.actions do %>
            <button
              type="button"
              phx-click={action.action}
              class="px-4 py-2 bg-blue-600 text-white rounded-md hover:bg-blue-700 transition-colors"
            >
              {action.label}
            </button>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  defp render_vetting_content(vetting, loading) do
    assigns = %{vetting: vetting, loading: loading}

    ~H"""
    <%= if @loading do %>
      <div class="text-center py-12">
        <svg
          class="animate-spin h-12 w-12 text-blue-600 mx-auto mb-4"
          xmlns="http://www.w3.org/2000/svg"
          fill="none"
          viewBox="0 0 24 24"
        >
          <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
          <path
            class="opacity-75"
            fill="currentColor"
            d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
          >
          </path>
        </svg>
        <p class="text-gray-600">Loading vetting case details...</p>
      </div>
    <% else %>
      <%= if @vetting do %>
        <div class="space-y-6">
          <!-- Company Information -->
          <div class="bg-blue-50 border border-blue-200 rounded-lg p-4">
            <h4 class="font-semibold text-blue-900 mb-2">Company Information</h4>
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4 text-sm">
              <div>
                <span class="font-medium text-gray-300">Company Name:</span>
                <span class="ml-2 text-white">{@vetting.company_name || "N/A"}</span>
              </div>
              <div>
                <span class="font-medium text-gray-300">Status:</span>
                <span class={[
                  "ml-2 px-2 py-1 rounded-full text-xs font-medium",
                  case @vetting.status do
                    "completed" -> "bg-green-500/10 text-green-300"
                    "processing" -> "bg-yellow-500/10 text-yellow-300"
                    "failed" -> "bg-red-500/10 text-red-300"
                    _ -> "bg-gray-500/10 text-gray-300"
                  end
                ]}>
                  {String.capitalize(@vetting.status || "unknown")}
                </span>
              </div>
            </div>
          </div>
          
    <!-- Beneficial Owners -->
          <%= if @vetting.beneficial_owners && @vetting.beneficial_owners != [] do %>
            <div>
              <h4 class="font-semibold text-white mb-3">Beneficial Owners</h4>
              <div class="space-y-2">
                <%= for owner <- @vetting.beneficial_owners do %>
                  <div class="flex items-center justify-between bg-white/[0.03] rounded-lg p-3">
                    <div>
                      <div class="font-medium text-white">{owner.name}</div>
                    </div>
                    <div class="text-right">
                      <div class="font-semibold text-blue-600">{owner.percentage}%</div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          <% else %>
            <div class="text-center py-8 bg-yellow-50 border border-yellow-200 rounded-lg">
              <div class="text-yellow-800">
                <svg
                  class="w-8 h-8 mx-auto mb-2"
                  xmlns="http://www.w3.org/2000/svg"
                  fill="none"
                  viewBox="0 0 24 24"
                  stroke="currentColor"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.732-.833-2.5 0L4.268 13.5c-.77.833.192 2.5 1.732 2.5z"
                  />
                </svg>
                <p class="font-medium">Beneficial owners information unavailable</p>
                <p class="text-sm mt-1">Commercial Register data may be incomplete or temporarily unavailable.</p>
              </div>
            </div>
          <% end %>
        </div>
      <% else %>
        <div class="text-center py-12">
          <p class="text-gray-600">No vetting case selected.</p>
        </div>
      <% end %>
    <% end %>
    """
  end

  defp format_datetime(nil), do: "N/A"

  defp format_datetime(datetime) do
    datetime
    |> DateTime.to_naive()
    |> NaiveDateTime.to_string()
    |> String.split(".")
    |> hd()
  end
end
