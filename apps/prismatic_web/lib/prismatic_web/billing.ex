defmodule PrismaticWeb.Billing do
  @moduledoc """
  Billing context for managing subscriptions, payments, and feature access.

  Handles all subscription-related business logic including:
  - Creating and managing subscriptions
  - Checking feature access and limits
  - Processing webhooks from Stripe
  - Trial management
  """

  import Ecto.Query, warn: false

  alias PrismaticWeb.Billing.Subscription
  alias PrismaticWeb.Repo

  @doc """
  Gets a subscription by user ID.

  Returns `{:ok, subscription}` if found, `{:error, :not_found}` otherwise.
  """
  def get_subscription_by_user(user_id) do
    case Repo.get_by(Subscription, user_id: user_id) do
      nil -> {:error, :not_found}
      subscription -> {:ok, subscription}
    end
  end

  @doc """
  Gets a subscription by Stripe subscription ID.
  """
  def get_subscription_by_stripe_id(stripe_subscription_id) do
    case Repo.get_by(Subscription, stripe_subscription_id: stripe_subscription_id) do
      nil -> {:error, :not_found}
      subscription -> {:ok, subscription}
    end
  end

  @doc """
  Gets a subscription by Stripe customer ID.
  """
  def get_subscription_by_customer_id(stripe_customer_id) do
    case Repo.get_by(Subscription, stripe_customer_id: stripe_customer_id) do
      nil -> {:error, :not_found}
      subscription -> {:ok, subscription}
    end
  end

  @doc """
  Creates a new subscription.
  """
  def create_subscription(attrs \\ %{}) do
    %Subscription{}
    |> Subscription.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a subscription.
  """
  def update_subscription(%Subscription{} = subscription, attrs) do
    subscription
    |> Subscription.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a subscription.
  """
  def delete_subscription(%Subscription{} = subscription) do
    Repo.delete(subscription)
  end

  @doc """
  Checks if a user has an active subscription.
  """
  def has_active_subscription?(user_id) do
    case get_subscription_by_user(user_id) do
      {:ok, subscription} -> Subscription.active?(subscription)
      {:error, _} -> false
    end
  end

  @doc """
  Checks if a user can access a specific feature.

  Features can be:
  - `:investigations` - Can create investigations
  - `:api` - Can use API
  - `:advanced_reports` - Can generate advanced reports
  - `:multi_user` - Can add team members
  """
  def can_access_feature?(user_id, feature) do
    case get_subscription_by_user(user_id) do
      {:ok, subscription} ->
        check_feature_access(subscription, feature)

      {:error, _} ->
        false
    end
  end

  @doc """
  Checks if a user has reached their investigation limit.

  Returns `{:ok, :within_limit}` if they can create more investigations,
  `{:error, :limit_reached}` if they've hit their limit.
  """
  def check_investigation_limit(user_id, current_count) do
    case get_subscription_by_user(user_id) do
      {:ok, %Subscription{investigations_limit: -1}} ->
        {:ok, :unlimited}

      {:ok, %Subscription{investigations_limit: limit}} ->
        if current_count < limit do
          {:ok, :within_limit, limit - current_count}
        else
          {:error, :limit_reached, limit}
        end

      {:error, _} ->
        {:error, :no_subscription}
    end
  end

  @doc """
  Gets all active subscriptions.
  """
  def list_active_subscriptions do
    Subscription
    |> where([s], s.status in ["trialing", "active"])
    |> Repo.all()
  end

  @doc """
  Gets subscriptions that are about to expire their trial.

  Returns subscriptions with trial ending in the next `days` days.
  """
  def list_expiring_trials(days \\ 3) do
    cutoff_date = DateTime.add(DateTime.utc_now(), days * 24 * 3600, :second)
    now = DateTime.utc_now()

    Subscription
    |> where([s], s.status == "trialing")
    |> where([s], s.trial_end >= ^now)
    |> where([s], s.trial_end <= ^cutoff_date)
    |> Repo.all()
  end

  @doc """
  Gets subscriptions with payment issues.
  """
  def list_subscriptions_with_payment_issues do
    Subscription
    |> where([s], s.status in ["past_due", "incomplete"])
    |> Repo.all()
  end

  @doc """
  Syncs subscription status from Stripe.

  Fetches the latest subscription data from Stripe and updates the local record.
  """
  def sync_subscription_from_stripe(subscription_id) do
    with {:ok, subscription} <- get_subscription_by_stripe_id(subscription_id),
         {:ok, stripe_sub} <- Stripe.Subscription.retrieve(subscription_id) do
      update_subscription(subscription, %{
        status: stripe_sub.status,
        current_period_start: DateTime.from_unix!(stripe_sub.current_period_start),
        current_period_end: DateTime.from_unix!(stripe_sub.current_period_end),
        trial_end: stripe_sub.trial_end && DateTime.from_unix!(stripe_sub.trial_end)
      })
    end
  end

  @doc """
  Cancels a subscription at period end.
  """
  def cancel_subscription_at_period_end(%Subscription{} = subscription) do
    with {:ok, _stripe_sub} <-
           Stripe.Subscription.update(
             subscription.stripe_subscription_id,
             %{cancel_at_period_end: true}
           ) do
      update_subscription(subscription, %{
        metadata: Map.put(subscription.metadata || %{}, "cancel_at_period_end", true)
      })
    end
  end

  @doc """
  Immediately cancels a subscription.
  """
  def cancel_subscription_immediately(%Subscription{} = subscription) do
    # TODO(PLAT-004): Implement Stripe subscription cancellation [priority:medium]
    # Correct API is likely Stripe.Subscription.cancel/2 or similar
    # Reference: https://hexdocs.pm/stripity_stripe/Stripe.Subscription.html
    update_subscription(subscription, %{status: "canceled"})
  end

  # Private functions

  defp check_feature_access(%Subscription{} = subscription, feature) do
    cond do
      not Subscription.active?(subscription) ->
        false

      feature == :api ->
        subscription.api_enabled

      feature == :investigations ->
        true

      feature == :advanced_reports ->
        subscription.tier in ["professional", "enterprise"]

      feature == :multi_user ->
        subscription.tier in ["professional", "enterprise"]

      true ->
        false
    end
  end
end
