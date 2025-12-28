defmodule PrismaticWeb.Hawkeye.Settings.BillingLive do
  @moduledoc """
  HAWKEYE Billing Settings LiveView (TASK E.2)

  Displays billing status, plan, and monthly usage for Hawkeye workspace
  WITHOUT modifying any billing logic. Pure UI/orchestration only.

  ## Features
  - Current plan display
  - Monthly usage bar with visual indicators
  - Status badges (green: within limit, amber: soft limit exceeded)
  - Non-intrusive upgrade call-to-action
  - Real-time updates via PubSub events

  ## Design Principles
  - READ-ONLY: No billing logic modifications
  - NON-INTRUSIVE: No forced modals or auto-redirects
  - PROVIDER-AGNOSTIC: No Stripe/Dodo coupling
  - ADVISORY-ONLY: Reflects existing soft-limit philosophy
  """

  use PrismaticWeb, :live_view

  alias Hawkeye.Billing
  alias Hawkeye.Billing.LimitEvents

  require Logger

  @impl true
  def mount(params, session, socket) do
    # Get workspace_id from session or use demo workspace for HAWKEYE-only mode
    workspace_id = get_workspace_id(session)

    # Subscribe to billing events for reactive updates
    if connected?(socket) do
      LimitEvents.subscribe_workspace(workspace_id)
    end

    socket =
      socket
      |> assign(:page_title, "Billing Settings")
      |> assign(:workspace_id, workspace_id)
      |> assign(:loading, true)
      |> assign(:billing_summary, nil)
      |> assign(:error, nil)
      |> handle_checkout_redirect_params(params)

    # Load billing data
    send(self(), :load_billing_data)

    {:ok, socket}
  end

  @impl true
  def handle_info(:load_billing_data, socket) do
    workspace_id = socket.assigns.workspace_id

    case Billing.summary(workspace_id) do
      {:ok, billing_summary} ->
        Logger.debug("[BillingLive] Billing summary loaded successfully",
          workspace_id: workspace_id,
          plan: billing_summary.plan,
          status: billing_summary.status
        )

        {:noreply,
         socket
         |> assign(:loading, false)
         |> assign(:billing_summary, billing_summary)
         |> assign(:error, nil)}

      {:error, reason} ->
        Logger.error("[BillingLive] Error loading billing summary",
          workspace_id: workspace_id,
          error: inspect(reason)
        )

        # Use fallback summary for UI stability
        fallback_summary = %{
          plan: :starter,
          usage: %{used: 0, limit: 2000, remaining: 2000, percentage: 0.0},
          status: :error,
          warnings: [
            %{
              type: :error,
              message: "Unable to load billing information.",
              severity: :error
            }
          ],
          year_month: "2025-12",
          updated_at: DateTime.utc_now()
        }

        {:noreply,
         socket
         |> assign(:loading, false)
         |> assign(:billing_summary, fallback_summary)
         |> assign(:error, reason)}
    end
  end

  # Handle PubSub events for reactive updates (TASK E.4)
  @impl true
  def handle_info({:billing_limit_exceeded, :visitors, _metadata}, socket) do
    Logger.info("[BillingLive] Received limit exceeded event, refreshing data")

    # Refresh billing data after limit exceeded
    send(self(), :load_billing_data)

    {:noreply, socket}
  end

  def handle_info({:billing_limit_approaching, :visitors, _metadata}, socket) do
    Logger.info("[BillingLive] Received approaching limit event, refreshing data")

    # Refresh billing data after approaching limit
    send(self(), :load_billing_data)

    {:noreply, socket}
  end

  def handle_info({:billing_limit_restored, :visitors, _metadata}, socket) do
    Logger.info("[BillingLive] Received limit restored event, refreshing data")

    # Refresh billing data after limit restored
    send(self(), :load_billing_data)

    {:noreply, socket}
  end

  @impl true
  def handle_event("refresh_billing", _params, socket) do
    # Manual refresh trigger
    send(self(), :load_billing_data)
    {:noreply, assign(socket, :loading, true)}
  end

  # TASK F.5: Handle plan upgrade clicks
  @impl true
  def handle_event("upgrade_plan", %{"plan" => plan}, socket)
      when plan in ["starter", "pro", "business", "enterprise"] do
    workspace_id = socket.assigns.workspace_id
    plan_atom = String.to_existing_atom(plan)

    Logger.info("[BillingLive] Plan upgrade requested",
      workspace_id: workspace_id,
      plan: plan_atom
    )

    case Billing.create_checkout(workspace_id, plan_atom, provider: :dodo, user_id: workspace_id) do
      {:ok, checkout_result} ->
        Logger.info("[BillingLive] Checkout created successfully",
          checkout_url: checkout_result.checkout_url
        )

        # Redirect to Dodo checkout
        {:noreply, redirect(socket, external: checkout_result.checkout_url)}

      {:error, reason} ->
        Logger.error("[BillingLive] Checkout creation failed",
          error: inspect(reason)
        )

        error_message =
          case reason do
            :provider_required -> "Payment provider selection required for upgrade"
            :same_plan -> "You are already on this plan"
            :invalid_plan -> "Invalid plan selected"
            _ -> "Unable to process upgrade request. Please try again."
          end

        {:noreply, put_flash(socket, :error, error_message)}
    end
  end

  def handle_event("upgrade_plan", params, socket) do
    Logger.warning("[BillingLive] Invalid upgrade plan request", params: inspect(params))
    {:noreply, put_flash(socket, :error, "Invalid plan selection")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-4xl mx-auto p-6">
      <!-- Page Header -->
      <div class="mb-8">
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white mb-2">
          Billing Settings
        </h1>
        <p class="text-gray-600 dark:text-gray-400">
          Monitor your Hawkeye visitor tracking usage and plan details.
        </p>
      </div>
      
    <!-- Loading State -->
      <div :if={@loading} class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <div class="animate-pulse space-y-4">
          <div class="h-4 bg-gray-200 dark:bg-gray-700 rounded w-1/4"></div>
          <div class="h-8 bg-gray-200 dark:bg-gray-700 rounded w-1/2"></div>
          <div class="h-4 bg-gray-200 dark:bg-gray-700 rounded w-3/4"></div>
        </div>
      </div>
      
    <!-- Billing Summary Card -->
      <div :if={not @loading and @billing_summary} class="space-y-6">
        <!-- Current Plan Section -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
          <div class="p-6 border-b border-gray-200 dark:border-gray-700">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white">Current Plan</h2>
          </div>
          <div class="p-6">
            <div class="flex items-center justify-between mb-4">
              <div>
                <h3 class="text-2xl font-bold text-gray-900 dark:text-white">
                  {plan_display_name(@billing_summary.plan)}
                </h3>
                <p class="text-gray-600 dark:text-gray-400">
                  {format_number(@billing_summary.usage.limit)} visitors per month
                </p>
              </div>
              <div class={["px-3 py-1 rounded-full text-sm font-medium", status_badge_classes(@billing_summary.status)]}>
                {status_display_text(@billing_summary.status)}
              </div>
            </div>
          </div>
        </div>
        
    <!-- TASK F.5: Available Plans Section -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
          <div class="p-6 border-b border-gray-200 dark:border-gray-700">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white">Available Plans</h2>
            <p class="text-gray-600 dark:text-gray-400 mt-1">Choose the plan that fits your visitor tracking needs</p>
          </div>
          <div class="p-6">
            <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
              <!-- Starter Plan -->
              <div class={[
                "border rounded-lg p-4 transition-all duration-200",
                if(@billing_summary.plan == :starter,
                  do: "border-blue-500 bg-blue-50 dark:bg-blue-900/20 ring-1 ring-blue-500",
                  else: "border-gray-200 dark:border-gray-700 hover:border-blue-300 dark:hover:border-blue-600"
                )
              ]}>
                <div class="text-center">
                  <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Starter</h3>
                  <p class="text-2xl font-bold text-gray-900 dark:text-white mt-2">Free</p>
                  <p class="text-sm text-gray-600 dark:text-gray-400 mt-1">2,000 visitors/month</p>

                  <ul class="text-sm text-gray-600 dark:text-gray-400 mt-4 space-y-1">
                    <li>Basic visitor tracking</li>
                    <li>Real-time analytics</li>
                    <li>Email reports</li>
                  </ul>

                  <button
                    :if={@billing_summary.plan != :starter}
                    phx-click="upgrade_plan"
                    phx-value-plan="starter"
                    class="w-full mt-4 px-4 py-2 text-sm font-medium rounded-md border border-gray-300 dark:border-gray-600 text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 transition-colors duration-200"
                  >
                    Downgrade
                  </button>
                  <div
                    :if={@billing_summary.plan == :starter}
                    class="w-full mt-4 px-4 py-2 text-sm font-medium rounded-md text-blue-700 dark:text-blue-300 bg-blue-100 dark:bg-blue-900/30 text-center"
                  >
                    Current Plan
                  </div>
                </div>
              </div>
              
    <!-- Pro Plan -->
              <div class={[
                "border rounded-lg p-4 transition-all duration-200",
                if(@billing_summary.plan == :pro,
                  do: "border-blue-500 bg-blue-50 dark:bg-blue-900/20 ring-1 ring-blue-500",
                  else: "border-gray-200 dark:border-gray-700 hover:border-blue-300 dark:hover:border-blue-600"
                )
              ]}>
                <div class="text-center">
                  <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Professional</h3>
                  <p class="text-2xl font-bold text-gray-900 dark:text-white mt-2">$29/mo</p>
                  <p class="text-sm text-gray-600 dark:text-gray-400 mt-1">10,000 visitors/month</p>

                  <ul class="text-sm text-gray-600 dark:text-gray-400 mt-4 space-y-1">
                    <li>Advanced analytics</li>
                    <li>Custom dashboards</li>
                    <li>API access</li>
                  </ul>

                  <button
                    :if={@billing_summary.plan != :pro}
                    phx-click="upgrade_plan"
                    phx-value-plan="pro"
                    class="w-full mt-4 px-4 py-2 text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 dark:focus:ring-offset-gray-800 transition-colors duration-200"
                  >
                    {if @billing_summary.plan == :starter, do: "Upgrade", else: "Change Plan"}
                  </button>
                  <div
                    :if={@billing_summary.plan == :pro}
                    class="w-full mt-4 px-4 py-2 text-sm font-medium rounded-md text-blue-700 dark:text-blue-300 bg-blue-100 dark:bg-blue-900/30 text-center"
                  >
                    Current Plan
                  </div>
                </div>
              </div>
              
    <!-- Business Plan -->
              <div class={[
                "border rounded-lg p-4 transition-all duration-200",
                if(@billing_summary.plan == :business,
                  do: "border-blue-500 bg-blue-50 dark:bg-blue-900/20 ring-1 ring-blue-500",
                  else: "border-gray-200 dark:border-gray-700 hover:border-blue-300 dark:hover:border-blue-600"
                )
              ]}>
                <div class="text-center">
                  <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Business</h3>
                  <p class="text-2xl font-bold text-gray-900 dark:text-white mt-2">$99/mo</p>
                  <p class="text-sm text-gray-600 dark:text-gray-400 mt-1">50,000 visitors/month</p>

                  <ul class="text-sm text-gray-600 dark:text-gray-400 mt-4 space-y-1">
                    <li>Team collaboration</li>
                    <li>Advanced reporting</li>
                    <li>Priority support</li>
                  </ul>

                  <button
                    :if={@billing_summary.plan != :business}
                    phx-click="upgrade_plan"
                    phx-value-plan="business"
                    class="w-full mt-4 px-4 py-2 text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 dark:focus:ring-offset-gray-800 transition-colors duration-200"
                  >
                    {if @billing_summary.plan in [:starter, :pro], do: "Upgrade", else: "Change Plan"}
                  </button>
                  <div
                    :if={@billing_summary.plan == :business}
                    class="w-full mt-4 px-4 py-2 text-sm font-medium rounded-md text-blue-700 dark:text-blue-300 bg-blue-100 dark:bg-blue-900/30 text-center"
                  >
                    Current Plan
                  </div>
                </div>
              </div>
              
    <!-- Enterprise Plan -->
              <div class={[
                "border rounded-lg p-4 transition-all duration-200",
                if(@billing_summary.plan == :enterprise,
                  do: "border-blue-500 bg-blue-50 dark:bg-blue-900/20 ring-1 ring-blue-500",
                  else: "border-gray-200 dark:border-gray-700 hover:border-blue-300 dark:hover:border-blue-600"
                )
              ]}>
                <div class="text-center">
                  <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Enterprise</h3>
                  <p class="text-2xl font-bold text-gray-900 dark:text-white mt-2">$299/mo</p>
                  <p class="text-sm text-gray-600 dark:text-gray-400 mt-1">200,000 visitors/month</p>

                  <ul class="text-sm text-gray-600 dark:text-gray-400 mt-4 space-y-1">
                    <li>White-label solution</li>
                    <li>Custom integrations</li>
                    <li>Dedicated support</li>
                  </ul>

                  <button
                    :if={@billing_summary.plan != :enterprise}
                    phx-click="upgrade_plan"
                    phx-value-plan="enterprise"
                    class="w-full mt-4 px-4 py-2 text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 dark:focus:ring-offset-gray-800 transition-colors duration-200"
                  >
                    {if @billing_summary.plan in [:starter, :pro, :business], do: "Upgrade", else: "Change Plan"}
                  </button>
                  <div
                    :if={@billing_summary.plan == :enterprise}
                    class="w-full mt-4 px-4 py-2 text-sm font-medium rounded-md text-blue-700 dark:text-blue-300 bg-blue-100 dark:bg-blue-900/30 text-center"
                  >
                    Current Plan
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Usage Section -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
          <div class="p-6 border-b border-gray-200 dark:border-gray-700">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
              Monthly Usage - {@billing_summary.year_month}
            </h2>
          </div>
          <div class="p-6">
            <!-- Usage Stats -->
            <div class="grid grid-cols-3 gap-4 mb-6">
              <div class="text-center">
                <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
                  {format_number(@billing_summary.usage.used)}
                </div>
                <div class="text-sm text-gray-600 dark:text-gray-400">Used</div>
              </div>
              <div class="text-center">
                <div class="text-2xl font-bold text-gray-600 dark:text-gray-400">
                  {format_number(@billing_summary.usage.limit)}
                </div>
                <div class="text-sm text-gray-600 dark:text-gray-400">Limit</div>
              </div>
              <div class="text-center">
                <div class="text-2xl font-bold text-green-600 dark:text-green-400">
                  {format_number(@billing_summary.usage.remaining)}
                </div>
                <div class="text-sm text-gray-600 dark:text-gray-400">Remaining</div>
              </div>
            </div>
            
    <!-- Usage Progress Bar -->
            <div class="mb-4">
              <div class="flex justify-between text-sm text-gray-600 dark:text-gray-400 mb-2">
                <span>Usage Progress</span>
                <span>{Float.round(@billing_summary.usage.percentage, 1)}%</span>
              </div>
              <div class="w-full bg-gray-200 rounded-full h-3 dark:bg-gray-700">
                <div
                  class={[
                    "h-3 rounded-full transition-all duration-300",
                    usage_bar_color(@billing_summary.status, @billing_summary.usage.percentage)
                  ]}
                  style={"width: #{min(@billing_summary.usage.percentage, 100)}%"}
                >
                </div>
              </div>
            </div>
            
    <!-- Usage Description -->
            <p class="text-sm text-gray-600 dark:text-gray-400">
              Tracking continues uninterrupted. Upgrade to increase limits.
            </p>
          </div>
        </div>
        
    <!-- Warnings Section -->
        <div :if={length(@billing_summary.warnings) > 0} class="space-y-3">
          <div
            :for={warning <- @billing_summary.warnings}
            class={["rounded-lg p-4 border", warning_classes(warning.severity)]}
          >
            <div class="flex items-start">
              <div class={["flex-shrink-0 mt-0.5", warning_icon_classes(warning.severity)]}>
                <%= if warning.severity == :error do %>
                  <.icon name="hero-exclamation-triangle" class="h-5 w-5" />
                <% else %>
                  <.icon name="hero-information-circle" class="h-5 w-5" />
                <% end %>
              </div>
              <div class="ml-3">
                <p class={["text-sm font-medium", warning_text_classes(warning.severity)]}>
                  {warning.message}
                </p>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Upgrade Call-to-Action (TASK E.3) -->
        <div
          :if={@billing_summary.status in [:limit_exceeded, :approaching_limit]}
          class="bg-blue-50 dark:bg-blue-900/20 rounded-lg p-6 border border-blue-200 dark:border-blue-800"
        >
          <div class="flex items-start">
            <div class="flex-shrink-0">
              <.icon name="hero-arrow-trending-up" class="h-6 w-6 text-blue-600 dark:text-blue-400" />
            </div>
            <div class="ml-3 flex-1">
              <h3 class="text-lg font-medium text-blue-900 dark:text-blue-100 mb-2">
                <%= if @billing_summary.status == :limit_exceeded do %>
                  Upgrade Your Plan
                <% else %>
                  Consider Upgrading
                <% end %>
              </h3>
              <p class="text-blue-700 dark:text-blue-300 mb-4">
                <%= if @billing_summary.status == :limit_exceeded do %>
                  You've exceeded your monthly visitor limit. Upgrade to get higher limits and additional features.
                <% else %>
                  You're approaching your monthly visitor limit. Upgrade now to avoid any restrictions.
                <% end %>
              </p>
              <a
                href="/settings/billing"
                class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 dark:focus:ring-offset-gray-800 transition-colors duration-200"
              >
                View Plans & Upgrade
              </a>
            </div>
          </div>
        </div>
        
    <!-- Refresh Button -->
        <div class="flex justify-between items-center pt-4 border-t border-gray-200 dark:border-gray-700">
          <p class="text-sm text-gray-500 dark:text-gray-400">
            Last updated: {format_datetime(@billing_summary.updated_at)}
          </p>
          <button
            phx-click="refresh_billing"
            class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 shadow-sm text-sm leading-4 font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 dark:focus:ring-offset-gray-800 transition-colors duration-200"
          >
            <.icon name="hero-arrow-path" class="h-4 w-4 mr-2" /> Refresh
          </button>
        </div>
      </div>
      
    <!-- Error State -->
      <div
        :if={not @loading and @error}
        class="bg-red-50 dark:bg-red-900/20 rounded-lg p-6 border border-red-200 dark:border-red-800"
      >
        <div class="flex items-start">
          <div class="flex-shrink-0">
            <.icon name="hero-exclamation-triangle" class="h-6 w-6 text-red-600 dark:text-red-400" />
          </div>
          <div class="ml-3">
            <h3 class="text-lg font-medium text-red-900 dark:text-red-100 mb-2">
              Unable to Load Billing Information
            </h3>
            <p class="text-red-700 dark:text-red-300 mb-4">
              There was an error loading your billing information. Please try refreshing or contact support if the issue persists.
            </p>
            <button
              phx-click="refresh_billing"
              class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-red-600 hover:bg-red-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-red-500 dark:focus:ring-offset-gray-800 transition-colors duration-200"
            >
              Try Again
            </button>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions for checkout redirect and UI display

  # TASK F.6: Handle success/cancel redirects from checkout
  defp handle_checkout_redirect_params(socket, %{"checkout_success" => checkout_id}) do
    Logger.info("[BillingLive] Checkout success redirect received",
      checkout_id: checkout_id
    )

    # Show success message - webhook will handle subscription creation
    put_flash(
      socket,
      :info,
      "Payment successful! Your subscription is being activated. This page will update automatically."
    )
  end

  defp handle_checkout_redirect_params(socket, %{"checkout_cancel" => _}) do
    Logger.info("[BillingLive] Checkout cancel redirect received")

    # Show info message about no changes
    put_flash(socket, :info, "No changes made. You can try upgrading again anytime.")
  end

  defp handle_checkout_redirect_params(socket, _params), do: socket

  defp get_workspace_id(%{"workspace_id" => workspace_id}), do: workspace_id
  defp get_workspace_id(%{"tenant_id" => tenant_id}), do: tenant_id
  defp get_workspace_id(%{"current_user" => %{"workspace_id" => workspace_id}}), do: workspace_id
  # Fallback for HAWKEYE-only mode or demo
  defp get_workspace_id(_), do: "demo-workspace-hawkeye-only"

  defp plan_display_name(:starter), do: "Starter"
  defp plan_display_name(:pro), do: "Professional"
  defp plan_display_name(:business), do: "Business"
  defp plan_display_name(:enterprise), do: "Enterprise"
  defp plan_display_name(_), do: "Unknown"

  defp status_display_text(:within_limit), do: "Active"
  defp status_display_text(:approaching_limit), do: "Approaching Limit"
  defp status_display_text(:limit_exceeded), do: "Limit Exceeded"
  defp status_display_text(:error), do: "Error"
  defp status_display_text(_), do: "Unknown"

  defp status_badge_classes(:within_limit), do: "bg-green-100 text-green-800 dark:bg-green-900/20 dark:text-green-400"

  defp status_badge_classes(:approaching_limit),
    do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900/20 dark:text-yellow-400"

  defp status_badge_classes(:limit_exceeded),
    do: "bg-orange-100 text-orange-800 dark:bg-orange-900/20 dark:text-orange-400"

  defp status_badge_classes(:error), do: "bg-red-100 text-red-800 dark:bg-red-900/20 dark:text-red-400"
  defp status_badge_classes(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-400"

  defp usage_bar_color(:within_limit, percentage) when percentage < 80, do: "bg-green-500"
  defp usage_bar_color(:approaching_limit, _), do: "bg-yellow-500"
  defp usage_bar_color(:limit_exceeded, _), do: "bg-orange-500"
  defp usage_bar_color(_, percentage) when percentage >= 80, do: "bg-yellow-500"
  defp usage_bar_color(_, _), do: "bg-green-500"

  defp warning_classes(:info), do: "bg-blue-50 border-blue-200 dark:bg-blue-900/20 dark:border-blue-800"
  defp warning_classes(:warning), do: "bg-orange-50 border-orange-200 dark:bg-orange-900/20 dark:border-orange-800"
  defp warning_classes(:error), do: "bg-red-50 border-red-200 dark:bg-red-900/20 dark:border-red-800"

  defp warning_icon_classes(:info), do: "text-blue-600 dark:text-blue-400"
  defp warning_icon_classes(:warning), do: "text-orange-600 dark:text-orange-400"
  defp warning_icon_classes(:error), do: "text-red-600 dark:text-red-400"

  defp warning_text_classes(:info), do: "text-blue-800 dark:text-blue-200"
  defp warning_text_classes(:warning), do: "text-orange-800 dark:text-orange-200"
  defp warning_text_classes(:error), do: "text-red-800 dark:text-red-200"

  defp format_number(number) when is_integer(number) do
    number
    |> Integer.to_string()
    |> String.graphemes()
    |> Enum.reverse()
    |> Enum.chunk_every(3)
    |> Enum.join(",")
    |> String.reverse()
  end

  defp format_datetime(%DateTime{} = datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M UTC")
  end
end
