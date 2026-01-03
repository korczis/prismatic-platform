defmodule SparklineWeb.App.SubscriptionLive do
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
        {:ok, workspace} = Workspace.create_workspace(user, %{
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

    case Map.get(plans, String.to_atom(plan_id)) do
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

    provider = Application.get_env(:sparkline, :billing_provider, Sparkline.Billing.Providers.Dodo)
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

    provider = Application.get_env(:sparkline, :billing_provider, Sparkline.Billing.Providers.Dodo)
    success_url = "#{get_base_url()}/app/subscription?success=true"
    cancel_url = "#{get_base_url()}/app/subscription"

    case provider.create_checkout_session(socket.assigns.workspace, plan_id, success_url, cancel_url) do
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
      <h1 class="text-3xl font-bold">Subscription Management</h1>

      <!-- Error Alert -->
      <div :if={@error_message} class="alert alert-error">
        <svg xmlns="http://www.w3.org/2000/svg" class="stroke-current shrink-0 h-6 w-6" fill="none" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M10 14l2-2m0 0l2-2m-2 2l-2-2m2 2l2 2m7-2a9 9 0 11-18 0 9 9 0 0118 0z" />
        </svg>
        <span><%= @error_message %></span>
        <button phx-click="dismiss_error" class="btn btn-sm btn-ghost">✕</button>
      </div>

      <!-- Current Plan -->
      <div class="card bg-base-200">
        <div class="card-body">
          <h2 class="card-title mb-4">Current Plan</h2>

          <div :if={@subscription} class="bg-base-100 p-6 rounded-lg">
            <div class="flex justify-between items-start mb-4">
              <div>
                <h3 class="text-xl font-bold"><%= @subscription.limits.name %></h3>
                <p class="text-base-content opacity-70"><%= @subscription.limits.description %></p>
              </div>
              <span class={"badge #{status_badge_class(@subscription.status)}"}>
                <%= String.capitalize(@subscription.status) %>
              </span>
            </div>

            <div class="space-y-2 mb-4">
              <div class="flex items-center">
                <svg class="w-5 h-5 text-success mr-2" fill="currentColor" viewBox="0 0 20 20">
                  <path fill-rule="evenodd" d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z" clip-rule="evenodd"></path>
                </svg>
                <%= @subscription.limits.credits %> analysis credits per month
              </div>
              <div class="flex items-center">
                <svg class="w-5 h-5 text-success mr-2" fill="currentColor" viewBox="0 0 20 20">
                  <path fill-rule="evenodd" d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z" clip-rule="evenodd"></path>
                </svg>
                API access included
              </div>
              <div :if={@subscription.next_renewal} class="flex items-center">
                <svg class="w-5 h-5 text-info mr-2" fill="currentColor" viewBox="0 0 20 20">
                  <path fill-rule="evenodd" d="M6 2a1 1 0 00-1 1v1H4a2 2 0 00-2 2v10a2 2 0 002 2h12a2 2 0 002-2V6a2 2 0 00-2-2h-1V3a1 1 0 10-2 0v1H7V3a1 1 0 00-1-1zm0 5a1 1 0 000 2h8a1 1 0 100-2H6z" clip-rule="evenodd"></path>
                </svg>
                Next renewal: <%= @subscription.next_renewal %>
              </div>
            </div>

            <div class="flex gap-2">
              <button
                phx-click="manage_billing"
                disabled={@loading}
                class="btn btn-primary flex-1"
              >
                <%= if @loading, do: "Loading...", else: "Manage Billing" %>
              </button>
              <button
                :if={@subscription.plan_id != "enterprise"}
                phx-click="change_plan"
                phx-value-plan_id="professional"
                disabled={@loading}
                class="btn btn-outline flex-1"
              >
                <%= if @loading, do: "Loading...", else: "Change Plan" %>
              </button>
            </div>
          </div>

          <div :if={!@subscription} class="bg-base-100 p-6 rounded-lg">
            <div class="text-center">
              <p class="text-base-content opacity-50 mb-4">No subscription found</p>
              <button
                phx-click="change_plan"
                phx-value-plan_id="starter"
                disabled={@loading}
                class="btn btn-primary"
              >
                <%= if @loading, do: "Loading...", else: "Get Started" %>
              </button>
            </div>
          </div>
        </div>
      </div>

      <!-- Available Plans -->
      <div class="card bg-base-200">
        <div class="card-body">
          <h2 class="card-title mb-4">Available Plans</h2>

          <div class="grid md:grid-cols-3 gap-4">
            <%= for {plan_id, plan} <- @plans do %>
              <div class="card bg-base-100">
                <div class="card-body">
                  <div :if={plan_id == "starter"} class="badge badge-primary mb-2">Recommended</div>
                  <h3 class="text-xl font-bold"><%= plan.name %></h3>
                  <div class="text-2xl font-bold text-primary my-2">
                    <%= if plan.price_cents == 0 do %>
                      Free
                    <% else %>
                      $<%= div(plan.price_cents, 100) %><span class="text-base font-normal">/month</span>
                    <% end %>
                  </div>
                  <ul class="space-y-2 mb-4">
                    <li class="flex items-center text-sm">
                      <svg class="w-4 h-4 text-success mr-2" fill="currentColor" viewBox="0 0 20 20">
                        <path fill-rule="evenodd" d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z" clip-rule="evenodd"></path>
                      </svg>
                      <%= plan.credits %> analysis credits/month
                    </li>
                    <li class="flex items-center text-sm">
                      <svg class="w-4 h-4 text-success mr-2" fill="currentColor" viewBox="0 0 20 20">
                        <path fill-rule="evenodd" d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z" clip-rule="evenodd"></path>
                      </svg>
                      API access
                    </li>
                    <li class="flex items-center text-sm">
                      <svg class="w-4 h-4 text-success mr-2" fill="currentColor" viewBox="0 0 20 20">
                        <path fill-rule="evenodd" d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z" clip-rule="evenodd"></path>
                      </svg>
                      <%= if plan.price_cents > 5000, do: "Priority", else: "Standard" %> support
                    </li>
                  </ul>
                  <button
                    phx-click="change_plan"
                    phx-value-plan_id={to_string(plan_id)}
                    disabled={@loading || (@subscription && @subscription.plan_id == to_string(plan_id))}
                    class={"btn btn-sm btn-block #{if @subscription && @subscription.plan_id == to_string(plan_id), do: "btn-disabled", else: "btn-primary"}"}
                  >
                    <%= cond do %>
                      <% @subscription && @subscription.plan_id == to_string(plan_id) -> %>
                        Current Plan
                      <% @loading -> %>
                        Loading...
                      <% true -> %>
                        <%= if !@subscription || plan.price_cents > get_current_plan_price(@subscription, @plans), do: "Upgrade", else: "Switch" %>
                    <% end %>
                  </button>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>

      <!-- Billing Portal Link -->
      <div class="card bg-base-200">
        <div class="card-body">
          <h2 class="card-title mb-4">Billing & Payment</h2>

          <div class="bg-base-100 p-4 rounded-lg">
            <p class="text-base-content opacity-70 mb-4">
              Manage your payment methods, view invoices, and download receipts in the billing portal.
            </p>
            <button
              phx-click="manage_billing"
              disabled={@loading}
              class="btn btn-primary btn-block"
            >
              <%= if @loading, do: "Loading...", else: "Open Billing Portal" %>
            </button>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp status_badge_class("active"), do: "badge-success"
  defp status_badge_class("trialing"), do: "badge-info"
  defp status_badge_class("past_due"), do: "badge-warning"
  defp status_badge_class("canceled"), do: "badge-error"
  defp status_badge_class("paused"), do: "badge-warning"
  defp status_badge_class(_), do: "badge-ghost"

  defp get_current_plan_price(subscription, plans) do
    case Map.get(plans, String.to_atom(subscription.plan_id)) do
      nil -> 0
      plan -> plan.price_cents
    end
  end
end