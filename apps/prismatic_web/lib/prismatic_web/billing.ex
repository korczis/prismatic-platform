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
  alias PrismaticWeb.Security.BillingStatusValidator

  require Logger

  # ARCHER SUPREME SECURITY: Secure billing status validation
  @doc """
  Gets a subscription by user ID.

  Returns `{:ok, subscription}` if found, `{:error, :not_found}` otherwise.
  """
  @spec get_subscription_by_user(term()) :: {:ok, term()} | {:error, term()}
  def get_subscription_by_user(user_id) do
    case Repo.get_by(Subscription, user_id: user_id) do
      nil -> {:error, :not_found}
      subscription -> {:ok, subscription}
    end
  end

  @doc """
  Gets a subscription by Stripe subscription ID.
  """
  @spec get_subscription_by_stripe_id(term()) :: {:ok, term()} | {:error, term()}
  def get_subscription_by_stripe_id(stripe_subscription_id) do
    case Repo.get_by(Subscription, stripe_subscription_id: stripe_subscription_id) do
      nil -> {:error, :not_found}
      subscription -> {:ok, subscription}
    end
  end

  @doc """
  Gets a subscription by Stripe customer ID.
  """
  @spec get_subscription_by_customer_id(term()) :: {:ok, term()} | {:error, term()}
  def get_subscription_by_customer_id(stripe_customer_id) do
    case Repo.get_by(Subscription, stripe_customer_id: stripe_customer_id) do
      nil -> {:error, :not_found}
      subscription -> {:ok, subscription}
    end
  end

  @doc """
  Creates a new subscription.
  """
  @spec create_subscription(term()) :: {:ok, term()} | {:error, term()}
  def create_subscription(attrs \\ %{}) do
    %Subscription{}
    |> Subscription.create_changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a subscription.
  """
  @spec update_subscription(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_subscription(%Subscription{} = subscription, attrs) do
    subscription
    |> Subscription.update_changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a subscription.
  """
  @spec delete_subscription(term()) :: :ok | {:error, term()}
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
  @spec check_investigation_limit(term(), term()) :: term()
  def check_investigation_limit(user_id, current_count) do
    case get_subscription_by_user(user_id) do
      {:ok, %Subscription{max_investigations: limit}} when limit >= 999_999 ->
        {:ok, :unlimited}

      {:ok, %Subscription{max_investigations: limit}} ->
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
  @spec list_active_subscriptions() :: list()
  def list_active_subscriptions do
    Subscription
    |> where([s], s.status in ["trialing", "active"])
    |> safe_repo_all()
  end

  @doc """
  Gets subscriptions that are about to expire their trial.

  Returns subscriptions with trial ending in the next `days` days.
  """
  @spec list_expiring_trials(term()) :: list()
  def list_expiring_trials(days \\ 3) do
    cutoff_date = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(days * 24 * 3600, :second)
    now = DateTime.truncate(DateTime.utc_now(), :second)

    Subscription
    |> where([s], s.status == "trialing")
    |> where([s], s.trial_end >= ^now)
    |> where([s], s.trial_end <= ^cutoff_date)
    |> safe_repo_all()
  end

  @doc """
  Gets subscriptions with payment issues.
  """
  @spec list_subscriptions_with_payment_issues() :: list()
  def list_subscriptions_with_payment_issues do
    Subscription
    |> where([s], s.status in ["past_due", "incomplete"])
    |> safe_repo_all()
  end

  @doc """
  Creates a Stripe customer for a tenant and user.

  Creates both the Stripe customer and initializes a local subscription record.
  Returns `{:ok, {stripe_customer, subscription}}` on success.

  ## Parameters
  - `tenant` - The tenant record
  - `user` - The user record
  - `attrs` - Additional subscription attributes (optional)

  ## Examples

      iex> create_stripe_customer(tenant, user, %{tier: "professional"})
      {:ok, {%Stripe.Customer{}, %Subscription{}}}
  """
  @spec create_stripe_customer(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def create_stripe_customer(tenant, user, attrs \\ %{}) do
    with {:ok, stripe_customer} <-
           Stripe.Customer.create(%{
             email: user.email,
             name: tenant.company_name || tenant.name,
             metadata: %{
               tenant_id: tenant.id,
               user_id: user.id,
               environment: to_string(Application.get_env(:prismatic_web, :env, "development"))
             }
           }),
         subscription_attrs =
           Map.merge(attrs, %{
             tenant_id: tenant.id,
             user_id: user.id,
             stripe_customer_id: stripe_customer.id
           }),
         {:ok, subscription} <- create_subscription(subscription_attrs) do
      {:ok, {stripe_customer, subscription}}
    else
      {:error, reason} -> {:error, reason}
      error -> {:error, {:stripe_error, error}}
    end
  end

  @doc """
  Creates a Stripe subscription for a customer with a specific tier.

  Creates the Stripe subscription with the appropriate price ID based on tier and billing interval.
  Updates the local subscription record with the Stripe subscription details.

  ## Parameters
  - `stripe_customer_id` - The Stripe customer ID
  - `local_subscription` - The local subscription record (must already exist)
  - `opts` - Options map with:
    - `:tier` - The subscription tier (required)
    - `:billing_interval` - "monthly" or "annual" (default: "monthly")
    - `:trial_days` - Number of trial days (optional)

  ## Examples

      iex> create_stripe_subscription("cus_123", subscription, %{tier: :professional, trial_days: 14})
      {:ok, %Stripe.Subscription{}}
  """
  @spec create_stripe_subscription(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def create_stripe_subscription(stripe_customer_id, local_subscription, opts \\ %{}) do
    tier = Map.get(opts, :tier, :professional)
    billing_interval = Map.get(opts, :billing_interval) || "monthly"
    trial_days = Map.get(opts, :trial_days)

    price_id = get_price_id_for_tier(tier, billing_interval)

    subscription_params = %{
      customer: stripe_customer_id,
      items: [
        %{
          price: price_id
        }
      ],
      metadata: %{
        tenant_id: local_subscription.tenant_id,
        user_id: local_subscription.user_id,
        tier: to_string(tier),
        environment: to_string(Application.get_env(:prismatic_web, :env, "development"))
      }
    }

    subscription_params =
      if trial_days do
        Map.put(subscription_params, :trial_period_days, trial_days)
      else
        subscription_params
      end

    with {:ok, stripe_subscription} <- Stripe.Subscription.create(subscription_params),
         {:ok, updated_subscription} <-
           update_subscription(local_subscription, %{
             stripe_subscription_id: stripe_subscription.id,
             stripe_price_id: price_id,
             status: stripe_subscription.status,
             current_period_start: DateTime.from_unix!(stripe_subscription.current_period_start),
             current_period_end: DateTime.from_unix!(stripe_subscription.current_period_end),
             trial_start:
               stripe_subscription.trial_start &&
                 DateTime.from_unix!(stripe_subscription.trial_start),
             trial_end: stripe_subscription.trial_end && DateTime.from_unix!(stripe_subscription.trial_end)
           }) do
      {:ok, stripe_subscription, updated_subscription}
    else
      {:error, reason} -> {:error, reason}
      error -> {:error, {:stripe_subscription_error, error}}
    end
  end

  @doc """
  Attaches a payment method to a Stripe customer and optionally sets it as default.

  ## Parameters
  - `payment_method_id` - The Stripe payment method ID (e.g., "pm_...")
  - `stripe_customer_id` - The Stripe customer ID
  - `opts` - Options map with:
    - `:set_as_default` - Whether to set as default payment method (default: true)

  ## Examples

      iex> attach_payment_method("pm_123", "cus_456", %{set_as_default: true})
      {:ok, %Stripe.PaymentMethod{}}
  """
  @spec attach_payment_method(term(), term(), term()) :: term()
  def attach_payment_method(payment_method_id, stripe_customer_id, opts \\ %{}) do
    set_as_default = Map.get(opts, :set_as_default, true)

    with {:ok, payment_method} <-
           Stripe.PaymentMethod.attach(%{
             payment_method: payment_method_id,
             customer: stripe_customer_id
           }),
         {:ok, _customer} <-
           maybe_set_default_payment_method(
             stripe_customer_id,
             payment_method_id,
             set_as_default
           ) do
      {:ok, payment_method}
    else
      {:error, reason} -> {:error, reason}
      error -> {:error, {:payment_method_error, error}}
    end
  end

  defp maybe_set_default_payment_method(customer_id, payment_method_id, true) do
    Stripe.Customer.update(customer_id, %{
      invoice_settings: %{
        default_payment_method: payment_method_id
      }
    })
  end

  defp maybe_set_default_payment_method(_customer_id, _payment_method_id, false) do
    {:ok, :skipped}
  end

  @doc """
  Syncs subscription status from Stripe.

  Fetches the latest subscription data from Stripe and updates the local record.
  """
  @spec sync_subscription_from_stripe(term()) :: term()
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
  @spec cancel_subscription_at_period_end(term()) :: term()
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
  @spec cancel_subscription_immediately(term()) :: term()
  def cancel_subscription_immediately(%Subscription{} = subscription) do
    with {:ok, _stripe_sub} <-
           Stripe.Subscription.cancel(subscription.stripe_subscription_id) do
      update_subscription(subscription, %{
        status: :canceled,
        canceled_at: DateTime.truncate(DateTime.utc_now(), :second)
      })
    end
  end

  @doc """
  Gets subscription by tenant ID.
  """
  @spec get_subscription_by_tenant(term()) :: {:ok, term()} | {:error, term()}
  def get_subscription_by_tenant(tenant_id) do
    case Repo.get_by(Subscription, tenant_id: tenant_id) do
      nil -> {:error, :not_found}
      subscription -> {:ok, subscription}
    end
  end

  @doc """
  Lists invoices for a tenant.
  """
  @spec list_invoices_by_tenant(term(), term()) :: list()
  def list_invoices_by_tenant(tenant_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)

    Repo.all(
      from(i in PrismaticWeb.Billing.Schemas.Invoice,
        where: i.tenant_id == ^tenant_id,
        order_by: [desc: i.period_start],
        limit: ^limit
      )
    )
  end

  @doc """
  Lists payment methods for a tenant.
  """
  @spec list_payment_methods(term()) :: list()
  def list_payment_methods(tenant_id) do
    Repo.all(
      from(pm in PrismaticWeb.Billing.Schemas.PaymentMethod,
        where: pm.tenant_id == ^tenant_id and pm.status == "active",
        order_by: [desc: pm.is_default, desc: pm.inserted_at],
        limit: 1000
      )
    )
  end

  @doc """
  Creates a payment event record.
  """
  @spec create_payment_event(term()) :: {:ok, term()} | {:error, term()}
  def create_payment_event(attrs \\ %{}) do
    %PaymentEvent{}
    |> PaymentEvent.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Creates an access revocation record.
  """
  @spec create_access_revocation(term()) :: {:ok, term()} | {:error, term()}
  def create_access_revocation(attrs \\ %{}) do
    # For now, return success with a mock ID
    # In production, this would create a real database record
    {:ok,
     %{
       id: "access_revocation_#{:rand.uniform(999_999)}",
       user_id: Map.get(attrs, :user_id),
       subscription_id: Map.get(attrs, :subscription_id),
       reason: Map.get(attrs, :reason),
       revoked_at: Map.get(attrs, :revoked_at),
       created_at: DateTime.truncate(DateTime.utc_now(), :second)
     }}
  end

  @doc """
  Upgrades subscription to new tier.
  """
  @spec upgrade_subscription(term(), term()) :: term()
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

  defp get_price_id_for_tier(tier, billing_interval \\ "annual") do
    # Get from config or environment
    config = Application.get_env(:prismatic_web, :stripe, %{})
    price_ids = Map.get(config, :price_ids, %{})

    # Normalize tier to atom if string
    tier_atom =
      case tier do
        atom when is_atom(atom) -> atom
        string when is_binary(string) -> String.to_existing_atom(string)
      end

    # Normalize billing interval
    interval =
      case billing_interval do
        "monthly" -> :monthly
        "annual" -> :annual
        :monthly -> :monthly
        :annual -> :annual
        _ -> :annual
      end

    # Build the price ID key (e.g., :starter_monthly, :professional_annual)
    price_key = :"#{tier_atom}_#{interval}"

    # Fallback keys for backward compatibility
    fallback_key = :"#{tier_atom}_annual"

    case tier_atom do
      :starter ->
        price_ids[price_key] || price_ids[fallback_key] || "price_starter_#{interval}"

      :professional ->
        price_ids[price_key] || price_ids[fallback_key] || "price_professional_#{interval}"

      :enterprise ->
        price_ids[price_key] || price_ids[fallback_key] || "price_enterprise_#{interval}"

      _ ->
        "price_professional_#{interval}"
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
        subscription.tier in ["professional", "enterprise"]

      feature == :multi_user ->
        subscription.tier in ["professional", "enterprise"]

      true ->
        false
    end
  end

  # Safely queries the repo, returning [] if the table doesn't exist.
  # This prevents periodic workers from crashing when migrations haven't run.
  defp safe_repo_all(queryable) do
    queryable |> limit(10_000) |> Repo.all()
  rescue
    e in Postgrex.Error ->
      if Map.get(e.postgres || %{}, :code) == :undefined_table do
        Logger.debug("[Billing] Table does not exist, returning empty list. Run migrations.")
        []
      else
        reraise e, __STACKTRACE__
      end
  end
end
