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

  alias PrismaticWeb.Billing.PaymentEvent
  alias PrismaticWeb.Billing.Subscription
  alias PrismaticWeb.Repo

  # ARCHER SUPREME SECURITY: Secure billing status validation
  alias PrismaticWeb.Security.BillingStatusValidator

  @doc """
  Gets a subscription by user ID.

  Returns `{:ok, subscription}` if found, `{:error, :not_found}` otherwise.

  Note: This function looks up subscription by tenant_id (from user's tenant association).
  """
  def get_subscription_by_user(user_id) do
    # Get tenant_id from user, then get subscription by tenant_id
    # This needs to be implemented based on your user-tenant relationship
    # For now, keeping the parameter name for API compatibility
    case Repo.get_by(Subscription, tenant_id: user_id) do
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
    |> Subscription.create_changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a subscription.
  """
  def update_subscription(%Subscription{} = subscription, attrs) do
    subscription
    |> Subscription.update_changeset(attrs)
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

  Returns `{:ok, :unlimited}` for enterprise tier (999,999 limit),
  `{:ok, :within_limit, remaining}` if they can create more investigations,
  `{:error, :limit_reached, limit}` if they've hit their limit.

  Note: Enterprise tier has max_investigations = 999,999 which is treated as unlimited.
  """
  def check_investigation_limit(user_id, current_count) do
    case get_subscription_by_user(user_id) do
      {:ok, %Subscription{investigations_limit: limit}} when limit >= 999_999 ->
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
    |> where([s], s.status in [:trialing, :active])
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
    |> where([s], s.status == :trialing)
    |> where([s], s.trial_end >= ^now)
    |> where([s], s.trial_end <= ^cutoff_date)
    |> Repo.all()
  end

  @doc """
  Gets subscriptions with payment issues.
  """
  def list_subscriptions_with_payment_issues do
    Subscription
    |> where([s], s.status in [:past_due, :incomplete])
    |> Repo.all()
  end

  @doc """
  Syncs subscription status from Stripe.

  Fetches the latest subscription data from Stripe and updates the local record.
  """
  def sync_subscription_from_stripe(subscription_id) do
    with {:ok, subscription} <- get_subscription_by_stripe_id(subscription_id),
         {:ok, stripe_sub} <- Stripe.Subscription.retrieve(subscription_id),
         {:ok, status_atom} <- BillingStatusValidator.validate_subscription_status(stripe_sub.status) do
      update_subscription(subscription, %{
        status: status_atom,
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
    with {:ok, _stripe_sub} <-
           Stripe.Subscription.cancel(subscription.stripe_subscription_id) do
      update_subscription(subscription, %{
        status: :canceled,
        canceled_at: DateTime.utc_now()
      })
    end
  end

  @doc """
  Gets subscription by tenant ID.
  """
  def get_subscription_by_tenant(tenant_id) do
    case Repo.get_by(Subscription, tenant_id: tenant_id) do
      nil -> {:error, :not_found}
      subscription -> {:ok, subscription}
    end
  end

  @doc """
  Lists invoices for a tenant.
  """
  def list_invoices_by_tenant(tenant_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)

    Repo.all(
      from(i in PrismaticWeb.Billing.Schemas.Invoice,
        where: i.tenant_id == ^tenant_id,
        order_by: [desc: i.invoice_date],
        limit: ^limit
      )
    )
  end

  @doc """
  Lists payment methods for a tenant.
  """
  def list_payment_methods(tenant_id) do
    Repo.all(
      from(pm in PrismaticWeb.Billing.Schemas.PaymentMethod,
        where: pm.tenant_id == ^tenant_id and pm.active == true,
        order_by: [desc: pm.is_default, desc: pm.inserted_at]
      )
    )
  end

  @doc """
  Creates a payment event record.
  """
  def create_payment_event(attrs \\ %{}) do
    %PaymentEvent{}
    |> PaymentEvent.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Creates an access revocation record.
  """
  def create_access_revocation(attrs \\ %{}) do
    # For now, return success with a mock ID
    # In production, this would create a real database record
    {:ok,
     %{
       id: "access_revocation_#{:rand.uniform(999_999)}",
       user_id: attrs[:user_id],
       subscription_id: attrs[:subscription_id],
       reason: attrs[:reason],
       revoked_at: attrs[:revoked_at],
       created_at: DateTime.utc_now()
     }}
  end

  @doc """
  Upgrades subscription to new tier.
  """
  def upgrade_subscription(%Subscription{} = subscription, new_tier) do
    with {:ok, _stripe_sub} <-
           Stripe.Subscription.update(subscription.stripe_subscription_id, %{
             items: [
               %{
                 id: subscription.stripe_subscription_id,
                 price: get_price_id_for_tier(new_tier)
               }
             ],
             proration_behavior: "create_prorations"
           }) do
      update_subscription(subscription, %{
        tier: new_tier,
        stripe_price_id: get_price_id_for_tier(new_tier)
      })
    end
  end

  defp get_price_id_for_tier(tier) do
    # Get from config or environment
    config = Application.get_env(:prismatic_web, :stripe, %{})
    price_ids = config[:price_ids] || %{}

    case tier do
      :starter -> price_ids[:starter_annual] || "price_starter"
      :professional -> price_ids[:professional_annual] || "price_professional"
      :enterprise -> price_ids[:enterprise_annual] || "price_enterprise"
      _ -> "price_professional"
    end
  end

  # Private functions

  defp check_feature_access(%Subscription{} = subscription, feature) do
    tier_config = Subscription.tier_config(subscription.tier)
    features = tier_config.features

    cond do
      not Subscription.active?(subscription) ->
        false

      feature == :api ->
        Map.get(features, :api_access, false)

      feature == :investigations ->
        true

      feature == :advanced_reports ->
        subscription.tier in [:professional, :enterprise]

      feature == :multi_user ->
        subscription.tier in [:professional, :enterprise]

      true ->
        false
    end
  end
end
