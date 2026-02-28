defmodule PrismaticWeb.Billing.SuccessLive do
  @moduledoc """
  LiveView for successful subscription checkout.

  Displays after user completes Stripe Checkout and confirms subscription activation.
  """

  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"session_id" => _session_id}, _session, socket) do
    # Stripe not configured - retrieve_checkout_session would always return error
    {:ok,
     socket
     |> assign(:subscription, nil)
     |> assign(:status, :error)
     |> assign(:page_title, "Subscription Error")
     |> put_flash(:error, "Stripe is not configured")}
  end

  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:status, :error)
     |> assign(:error, "Missing session ID")
     |> assign(:page_title, "Subscription Error")}
  end
end
