defmodule SparklineWeb.App.SubscriptionLive do
  @moduledoc """
  LiveView component for managing Sparkline SaaS subscriptions and billing.

  Provides comprehensive subscription management interface for the Sparkline content
  analysis SaaS platform, including plan selection, billing history, payment method
  management, and subscription lifecycle operations (upgrade/downgrade/cancellation).

  ## Features

  - **Multi-Provider Billing**: Supports Stripe, LemonSqueezy, and Dodo payment providers
  - **Real-time Updates**: Live subscription status and billing information
  - **Plan Management**: Interactive plan comparison and subscription changes
  - **Usage Monitoring**: Credit balance tracking and usage analytics
  - **Invoice History**: Complete billing history with downloadable invoices
  - **Payment Methods**: Credit card management and payment method updates
  - **Workspace Integration**: Multi-tenant subscription management per workspace

  ## Subscription States

  - `active` - Subscription is current and services are available
  - `past_due` - Payment failed, retry period active
  - `canceled` - Subscription cancelled, services disabled at period end
  - `unpaid` - Payment failed beyond retry period, services suspended
  - `trialing` - Free trial period active

  ## Billing Providers

  The component integrates with multiple billing providers through the unified
  `Sparkline.Billing.LedgerIntegration` interface, supporting provider-specific
  features while maintaining a consistent user experience.

  This component serves as the primary interface for subscription management,
  handling both self-service operations and administrative billing functions
  within the Sparkline SaaS platform.
  """

  use SparklineWeb, :live_view

  alias Sparkline.Billing
  alias Sparkline.Billing.LedgerIntegration
  alias Sparkline.Workspace

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    # Get user's first workspace (or create one if needed)
    workspace = get_or_create_user_workspace(user)

    # Load subscription data
    subscription = load_subscription_data(workspace)

    # Load available plans
    plans = LedgerIntegration.get_plans()

    socket =
      socket
      |> assign(:active_tab, :subscription)
      |> assign(:page_title, "Subscription - Sparkline")
      |> assign(:workspace, workspace)
      |> assign(:subscription, subscription)
      |> assign(:plans, plans)
      |> assign(:loading, false)
      |> assign(:error_message, nil)

    {:ok, socket, layout: {SparklineWeb.Layouts, :app}}
  end

  defp get_or_create_user_workspace(user) do
    case Workspace.list_user_workspaces(user) do
      [] ->
        # Create a default workspace for the user
        {:ok, workspace} =
          Workspace.create_workspace(user, %{
            name: "#{user.email}'s Workspace",
            slug: generate_slug(user.email)
          })

        workspace

      [{workspace, _role} | _] ->
        # Use the first workspace
        workspace
    end
  end

  defp generate_slug(email) do
    email
    |> String.split("@")
    |> List.first()
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9-]/, "-")
    |> then(&"#{&1}-#{:rand.uniform(9999)}")
  end

  defp load_subscription_data(workspace) do
    case Billing.get_or_create_subscription(workspace) do
      {:ok, subscription} ->
        # Enhance with additional details
        subscription
        |> Map.put(:limits, get_plan_limits(subscription.plan_id))
        |> Map.put(:next_renewal, format_renewal_date(subscription))

      {:error, reason} ->
        Logger.error("Failed to load subscription: #{inspect(reason)}")
        nil
    end
  end

  defp get_plan_limits(plan_id) do
    plans = LedgerIntegration.get_plans()

    # Safe conversion: plan_id from Stripe is validated against known plans map
    plan_atom =
      try do
        String.to_existing_atom(plan_id)
      rescue
        ArgumentError -> nil
      end

    case plan_atom && Map.get(plans, plan_atom) do
      nil ->
        # Default limits for unknown plans
        %{credits: 10, name: "Free Plan", description: "Basic access"}

      plan_config ->
        %{
          credits: plan_config.credits,
          name: plan_config.name,
          description: plan_config.description || "#{plan_config.name} plan"
        }
    end
  end

  defp format_renewal_date(%{current_period_end: period_end}) when not is_nil(period_end) do
    period_end
    |> Calendar.strftime("%B %d, %Y")
  end

  defp format_renewal_date(_), do: nil

  @impl true
  def handle_event("manage_billing", _params, socket) do
    socket = assign(socket, :loading, true)

    provider =
      Application.get_env(:sparkline, :billing_provider, Sparkline.Billing.Providers.Dodo)

    return_url = "#{get_base_url()}/app/subscription"

    case provider.create_portal_session(socket.assigns.workspace, return_url) do
      {:ok, session} ->
        {:noreply, redirect(socket, external: session.url)}

      {:error, reason} ->
        Logger.error("Failed to create portal session: #{inspect(reason)}")

        socket =
          socket
          |> assign(:loading, false)
          |> assign(:error_message, "Failed to open billing portal. Please try again.")
          |> put_flash(:error, "Failed to open billing portal")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("change_plan", %{"plan_id" => plan_id}, socket) do
    socket = assign(socket, :loading, true)

    provider =
      Application.get_env(:sparkline, :billing_provider, Sparkline.Billing.Providers.Dodo)

    success_url = "#{get_base_url()}/app/subscription?success=true"
    cancel_url = "#{get_base_url()}/app/subscription"

    case provider.create_checkout_session(
           socket.assigns.workspace,
           plan_id,
           success_url,
           cancel_url
         ) do
      {:ok, session} ->
        {:noreply, redirect(socket, external: session.url)}

      {:error, reason} ->
        Logger.error("Failed to create checkout session: #{inspect(reason)}")

        socket =
          socket
          |> assign(:loading, false)
          |> assign(:error_message, "Failed to start checkout. Please try again.")
          |> put_flash(:error, "Failed to start checkout")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("dismiss_error", _params, socket) do
    {:noreply, assign(socket, :error_message, nil)}
  end

  defp get_base_url do
    Application.get_env(:sparkline, SparklineWeb.Endpoint)[:url][:host]
    |> then(fn host ->
      scheme = Application.get_env(:sparkline, SparklineWeb.Endpoint)[:url][:scheme] || "https"
      port = Application.get_env(:sparkline, SparklineWeb.Endpoint)[:url][:port]

      if port && port != 80 && port != 443 do
        "#{scheme}://#{host}:#{port}"
      else
        "#{scheme}://#{host}"
      end
    end)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="space-y-6">
      <h1 class="text-3xl font-bold text-gray-900">Subscription Management</h1>
      
    <!-- Error Alert -->
      <div :if={@error_message} class="bg-red-50 border border-red-200 rounded-lg p-4">
        <div class="flex items-start">
          <svg
            xmlns="http://www.w3.org/2000/svg"
            class="w-5 h-5 text-red-500 mt-0.5 mr-3 flex-shrink-0"
            fill="none"
            viewBox="0 0 24 24"
            stroke="currentColor"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M10 14l2-2m0 0l2-2m-2 2l-2-2m2 2l2 2m7-2a9 9 0 11-18 0 9 9 0 0118 0z"
            />
          </svg>
          <div class="flex-1">
            <h3 class="text-red-800 font-medium">Error</h3>
            <p class="text-red-700 text-sm mt-1">{@error_message}</p>
          </div>
          <button phx-click="dismiss_error" class="ml-auto text-red-500 hover:text-red-700">
            <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                clip-rule="evenodd"
              />
            </svg>
          </button>
        </div>
      </div>
      
    <!-- Current Plan Card -->
      <div class="bg-white rounded-xl shadow-sm border border-gray-200 p-6">
        <h2 class="text-xl font-semibold text-gray-900 mb-6">Current Plan</h2>

        <div :if={@subscription} class="bg-gray-50 rounded-lg p-6">
          <div class="flex justify-between items-start mb-4">
            <div>
              <h3 class="text-xl font-bold text-gray-900">{@subscription.limits.name}</h3>
              <p class="text-gray-600">{@subscription.limits.description}</p>
            </div>
            <% status_class =
              case @subscription.status do
                "active" -> "bg-green-100 text-green-800"
                "trialing" -> "bg-blue-100 text-blue-800"
                "past_due" -> "bg-yellow-100 text-yellow-800"
                "canceled" -> "bg-red-100 text-red-800"
                "paused" -> "bg-yellow-100 text-yellow-800"
                _ -> "bg-gray-100 text-gray-800"
              end %>
            <span class={"px-3 py-1 rounded-full text-xs font-medium #{status_class}"}>
              {String.capitalize(@subscription.status)}
            </span>
          </div>

          <div class="space-y-3 mb-6">
            <div class="flex items-center">
              <svg class="w-5 h-5 text-green-500 mr-3" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                  clip-rule="evenodd"
                >
                </path>
              </svg>
              <span class="text-gray-700">
                {@subscription.limits.credits} analysis credits per month
              </span>
            </div>
            <div class="flex items-center">
              <svg class="w-5 h-5 text-green-500 mr-3" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                  clip-rule="evenodd"
                >
                </path>
              </svg>
              <span class="text-gray-700">API access included</span>
            </div>
            <div :if={@subscription.next_renewal} class="flex items-center">
              <svg class="w-5 h-5 text-blue-500 mr-3" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M6 2a1 1 0 00-1 1v1H4a2 2 0 00-2 2v10a2 2 0 002 2h12a2 2 0 002-2V6a2 2 0 00-2-2h-1V3a1 1 0 10-2 0v1H7V3a1 1 0 00-1-1zm0 5a1 1 0 000 2h8a1 1 0 100-2H6z"
                  clip-rule="evenodd"
                >
                </path>
              </svg>
              <span class="text-gray-700">Next renewal: {@subscription.next_renewal}</span>
            </div>
          </div>

          <div class="flex gap-3">
            <button
              phx-click="manage_billing"
              disabled={@loading}
              class="flex-1 bg-red-600 text-white py-3 rounded-lg hover:bg-red-700 transition-colors font-medium focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-red-500 disabled:opacity-50 disabled:cursor-not-allowed"
            >
              {if @loading, do: "Loading...", else: "Manage Billing"}
            </button>
            <button
              :if={@subscription.plan_id != "standard"}
              phx-click="change_plan"
              phx-value-plan_id="standard"
              disabled={@loading}
              class="flex-1 border border-gray-300 text-gray-700 py-3 rounded-lg hover:bg-gray-50 transition-colors font-medium focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-gray-500 disabled:opacity-50 disabled:cursor-not-allowed"
            >
              {if @loading, do: "Loading...", else: "Change Plan"}
            </button>
          </div>
        </div>

        <div :if={!@subscription} class="bg-gray-50 rounded-lg p-6">
          <div class="text-center">
            <p class="text-gray-500 mb-4">No subscription found</p>
            <button
              phx-click="change_plan"
              phx-value-plan_id="basic"
              disabled={@loading}
              class="bg-red-600 text-white px-6 py-3 rounded-lg hover:bg-red-700 transition-colors font-medium focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-red-500 disabled:opacity-50 disabled:cursor-not-allowed"
            >
              {if @loading, do: "Loading...", else: "Get Started"}
            </button>
          </div>
        </div>
      </div>
      
    <!-- Available Plans -->
      <div class="bg-white rounded-xl shadow-sm border border-gray-200 p-6">
        <h2 class="text-xl font-semibold text-gray-900 mb-6">Available Plans</h2>

        <div class="grid md:grid-cols-3 gap-8">
          <%= for {plan_id, plan} <- @plans do %>
            <div class={"bg-white rounded-xl p-8 border #{if @subscription && @subscription.plan_id == to_string(plan_id), do: "border-2 border-red-600 shadow-xl relative", else: "border-gray-200"}"}>
              <%= if @subscription && @subscription.plan_id == to_string(plan_id) do %>
                <div class="absolute -top-3.5 left-1/2 transform -translate-x-1/2">
                  <span class="px-4 py-1.5 text-sm font-medium text-white bg-red-600 rounded-full">
                    Current Plan
                  </span>
                </div>
              <% end %>
              <%= if plan_id == :basic && (!@subscription || @subscription.plan_id != "basic") do %>
                <div class="absolute -top-3.5 left-1/2 transform -translate-x-1/2">
                  <span class="px-4 py-1.5 text-sm font-medium text-white bg-blue-600 rounded-full">
                    Recommended
                  </span>
                </div>
              <% end %>
              <h3 class="text-2xl font-bold text-gray-900 mb-6">{plan.name}</h3>
              <div class="mb-8">
                <%= if plan.price_cents == 0 do %>
                  <span class="text-5xl font-bold text-gray-900">$0</span>
                  <span class="text-base text-gray-600">/month</span>
                <% else %>
                  <span class="text-5xl font-bold text-gray-900">${div(plan.price_cents, 100)}</span>
                  <span class="text-base text-gray-600">/month</span>
                <% end %>
              </div>
              <ul class="space-y-4 mb-8">
                <li class="flex items-start">
                  <svg
                    class="w-5 h-5 text-green-500 mr-3 mt-0.5"
                    fill="currentColor"
                    viewBox="0 0 20 20"
                  >
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    >
                    </path>
                  </svg>
                  <span class="text-gray-700">{plan.credits} analysis credits/month</span>
                </li>
                <li class="flex items-start">
                  <svg
                    class="w-5 h-5 text-green-500 mr-3 mt-0.5"
                    fill="currentColor"
                    viewBox="0 0 20 20"
                  >
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    >
                    </path>
                  </svg>
                  <span class="text-gray-700">API access</span>
                </li>
                <li class="flex items-start">
                  <svg
                    class="w-5 h-5 text-green-500 mr-3 mt-0.5"
                    fill="currentColor"
                    viewBox="0 0 20 20"
                  >
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    >
                    </path>
                  </svg>
                  <span class="text-gray-700">
                    {if plan.price_cents > 5000, do: "Priority", else: "Standard"} support
                  </span>
                </li>
              </ul>
              <button
                phx-click="change_plan"
                phx-value-plan_id={to_string(plan_id)}
                disabled={@loading || (@subscription && @subscription.plan_id == to_string(plan_id))}
                class={"w-full py-3 rounded-lg transition-colors font-medium focus:outline-none focus:ring-2 focus:ring-offset-2 #{
                  if @subscription && @subscription.plan_id == to_string(plan_id) do
                    "bg-gray-100 text-gray-400 cursor-not-allowed"
                  else
                    "bg-red-600 text-white hover:bg-red-700 focus:ring-red-500 disabled:opacity-50 disabled:cursor-not-allowed"
                  end
                }"}
              >
                <%= cond do %>
                  <% @subscription && @subscription.plan_id == to_string(plan_id) -> %>
                    Current Plan
                  <% @loading -> %>
                    Loading...
                  <% true -> %>
                    {if !@subscription ||
                          plan.price_cents > get_current_plan_price(@subscription, @plans),
                        do: "Upgrade",
                        else: "Switch"}
                <% end %>
              </button>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Billing Portal Link -->
      <div class="bg-white rounded-xl shadow-sm border border-gray-200 p-6">
        <h2 class="text-xl font-semibold text-gray-900 mb-6">Billing & Payment</h2>

        <div class="bg-gray-50 rounded-lg p-6">
          <p class="text-gray-600 mb-4">
            Manage your payment methods, view invoices, and download receipts in the billing portal.
          </p>
          <button
            phx-click="manage_billing"
            disabled={@loading}
            class="w-full bg-red-600 text-white py-3 rounded-lg hover:bg-red-700 transition-colors font-medium focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-red-500 disabled:opacity-50 disabled:cursor-not-allowed"
          >
            {if @loading, do: "Loading...", else: "Open Billing Portal"}
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp get_current_plan_price(subscription, plans) do
    # Safe conversion: plan_id from subscription is validated against known plans map
    plan_atom =
      try do
        String.to_existing_atom(subscription.plan_id)
      rescue
        ArgumentError -> nil
      end

    case plan_atom && Map.get(plans, plan_atom) do
      nil -> 0
      plan -> plan.price_cents
    end
  end
end
