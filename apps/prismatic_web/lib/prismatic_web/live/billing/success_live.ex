defmodule PrismaticWeb.Billing.SuccessLive do
  @moduledoc """
  LiveView for successful subscription checkout.

  Displays after user completes Stripe Checkout and confirms subscription activation.
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Billing

  @impl true
  def mount(%{"session_id" => session_id}, _session, socket) do
    case retrieve_checkout_session(session_id) do
      {:ok, stripe_session} ->
        _user = socket.assigns[:current_user]

        # Check if subscription already exists
        case Billing.get_subscription_by_customer_id(stripe_session.customer) do
          {:ok, subscription} ->
            {:ok,
             socket
             |> assign(:subscription, subscription)
             |> assign(:status, :active)
             |> assign(:page_title, "Subscription Active")}

          {:error, :not_found} ->
            # Subscription not yet created by webhook - show pending
            {:ok,
             socket
             |> assign(:subscription, nil)
             |> assign(:status, :pending)
             |> assign(:stripe_session, stripe_session)
             |> assign(:page_title, "Processing Subscription")}
        end

      {:error, reason} ->
        {:ok,
         socket
         |> assign(:status, :error)
         |> assign(:error, reason)
         |> assign(:page_title, "Subscription Error")}
    end
  end

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:status, :error)
     |> assign(:error, "Missing session ID")
     |> assign(:page_title, "Subscription Error")}
  end

  defp retrieve_checkout_session(session_id) do
    case Stripe.Session.retrieve(session_id) do
      {:ok, session} -> {:ok, session}
      {:error, %Stripe.Error{} = error} -> {:error, error.message}
      {:error, reason} -> {:error, reason}
    end
  end
end
