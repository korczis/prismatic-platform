defmodule Hawkeye.Billing do
  @moduledoc """
  Provider-agnostic billing facade for HAWKEYE.

  Provides unified interface for billing operations regardless of underlying
  payment provider (Stripe, Dodo, etc.). Maintains backward compatibility
  while enabling multi-provider support.

  All existing HAWKEYE UI code should use this module instead of calling
  providers directly to ensure consistency and enable easy provider switching.
  """

  alias Hawkeye.Billing.Entitlements
  alias Hawkeye.Billing.Provider
  alias Hawkeye.Billing.ProviderFactory

  require Logger

  @type provider_name :: ProviderFactory.provider_name()
  @type workspace_id :: binary()
  @type plan_tier :: :starter | :pro | :business | :enterprise | :unknown
  @type status :: :within_limit | :limit_exceeded | :approaching_limit | :error
  @type billing_summary :: %{
          plan: plan_tier(),
          usage: usage_info(),
          status: status(),
          warnings: [warning()],
          year_month: String.t(),
          updated_at: DateTime.t()
        }
  @type usage_info :: %{
          used: non_neg_integer(),
          limit: non_neg_integer(),
          remaining: non_neg_integer(),
          percentage: float()
        }
  @type warning :: %{
          type: :soft_limit_exceeded | :approaching_limit,
          message: String.t(),
          severity: :info | :warning | :error
        }

  @doc """
  Creates a checkout session using the EXPLICITLY specified provider.

  ## Parameters
  - params: Checkout parameters (see Provider behaviour)
  - provider: Provider to use (:stripe | :dodo) - REQUIRED for TASK F safety

  ## Examples

      # EXPLICIT provider required (TASK F safety rule)
      Hawkeye.Billing.create_checkout(params, :stripe)
      Hawkeye.Billing.create_checkout(params, :dodo)

  Returns standardized checkout result regardless of provider.

  ## TASK F Safety Rules
  - Provider MUST be explicitly specified
  - NO default provider selection to prevent accidental charges
  - Returns {:error, :provider_required} if provider is nil
  """
  @spec create_checkout(Provider.checkout_params(), provider_name() | nil) ::
          {:ok, Provider.checkout_result()} | {:error, term()}
  def create_checkout(params, provider) do
    # TASK F.1: Explicit provider selection required
    case provider do
      nil ->
        Logger.error("[Hawkeye.Billing] Provider selection required for safety",
          user_id: params.user_id,
          workspace_id: params.workspace_id
        )

        {:error, :provider_required}

      provider_name when provider_name in [:stripe, :dodo] ->
        provider_module = ProviderFactory.get_provider(provider_name)

        Logger.info("[Hawkeye.Billing] Creating checkout session with explicit provider",
          provider: provider_name,
          user_id: params.user_id,
          workspace_id: params.workspace_id
        )

        case provider_module.create_checkout(params) do
          {:ok, result} ->
            Logger.info("[Hawkeye.Billing] Checkout session created successfully",
              provider: result.provider,
              checkout_id: result.checkout_id
            )

            {:ok, result}

          {:error, reason} = error ->
            Logger.error("[Hawkeye.Billing] Checkout session creation failed",
              provider: provider_name,
              error: inspect(reason)
            )

            error
        end

      unknown_provider ->
        Logger.error("[Hawkeye.Billing] Invalid provider specified",
          provider: unknown_provider,
          user_id: params.user_id,
          workspace_id: params.workspace_id
        )

        {:error, {:invalid_provider, unknown_provider}}
    end
  end

  @doc """
  Creates a checkout session for specific workspace and plan (TASK F.1).

  ## Parameters
  - workspace_id: Binary UUID identifying the workspace
  - plan: Plan tier (:starter | :pro | :business | :enterprise)
  - provider: Provider to use (:stripe | :dodo) - REQUIRED

  ## Examples

      # Explicit Dodo checkout
      Hawkeye.Billing.create_checkout(workspace_id, :pro, provider: :dodo)

      # Explicit Stripe checkout
      Hawkeye.Billing.create_checkout(workspace_id, :pro, provider: :stripe)

  ## Safety Rules (TASK F)
  - Provider MUST be explicitly specified via keyword argument
  - Returns {:error, :provider_required} if provider not specified
  - NO automatic customer creation or migrations
  """
  @spec create_checkout(workspace_id(), plan_tier(), keyword()) ::
          {:ok, Provider.checkout_result()} | {:error, term()}
  def create_checkout(workspace_id, plan, opts) do
    provider = Keyword.get(opts, :provider)

    if is_nil(provider) do
      Logger.error("[Hawkeye.Billing] Provider required for checkout",
        workspace_id: workspace_id,
        plan: plan
      )

      {:error, :provider_required}
    else
      # Build checkout params
      checkout_params = %{
        workspace_id: workspace_id,
        # fallback to workspace_id
        user_id: Keyword.get(opts, :user_id, workspace_id),
        customer_email: Keyword.get(opts, :customer_email),
        price_id: plan_to_price_id(plan),
        success_url: Keyword.get(opts, :success_url, default_success_url()),
        cancel_url: Keyword.get(opts, :cancel_url, default_cancel_url()),
        metadata: %{
          workspace_id: workspace_id,
          plan: Atom.to_string(plan),
          provider: Atom.to_string(provider)
        }
      }

      create_checkout(checkout_params, provider)
    end
  end

  @doc """
  Verifies webhook signature for the specified provider.

  ## Parameters
  - payload: Raw webhook payload
  - signature: Signature header
  - secret: Webhook secret
  - provider: Provider that sent the webhook (:stripe | :dodo)

  Used by webhook controllers to verify authenticity before processing.
  """
  @spec verify_webhook(binary(), String.t(), String.t(), provider_name()) ::
          {:ok, :verified} | {:error, term()}
  def verify_webhook(payload, signature, secret, provider) do
    provider_module = ProviderFactory.get_provider(provider)

    Logger.debug("[Hawkeye.Billing] Verifying webhook signature",
      provider: provider,
      payload_size: byte_size(payload)
    )

    case provider_module.verify_webhook(payload, signature, secret) do
      {:ok, :verified} ->
        Logger.debug("[Hawkeye.Billing] Webhook signature verified",
          provider: provider
        )

        {:ok, :verified}

      {:error, reason} = error ->
        Logger.warning("[Hawkeye.Billing] Webhook signature verification failed",
          provider: provider,
          error: inspect(reason)
        )

        error
    end
  end

  @doc """
  Parses webhook event from the specified provider.

  Transforms provider-specific webhook events into standardized internal format
  compatible with existing billing pipeline.

  ## Parameters
  - event: Provider-specific webhook event
  - provider: Provider that sent the event (:stripe | :dodo)

  Used by webhook handlers to normalize events before processing.
  """
  @spec parse_webhook_event(map(), provider_name()) ::
          {:ok, map()} | {:error, term()}
  def parse_webhook_event(event, provider) do
    provider_module = ProviderFactory.get_provider(provider)

    Logger.debug("[Hawkeye.Billing] Parsing webhook event",
      provider: provider,
      event_type: Map.get(event, "type")
    )

    case provider_module.parse_event(event) do
      {:ok, parsed_event} ->
        Logger.debug("[Hawkeye.Billing] Webhook event parsed successfully",
          provider: provider,
          internal_type: Map.get(parsed_event, :type)
        )

        {:ok, parsed_event}

      {:error, reason} = error ->
        Logger.warning("[Hawkeye.Billing] Webhook event parsing failed",
          provider: provider,
          error: inspect(reason)
        )

        error
    end
  end

  @doc """
  Lists available billing providers.

  Returns providers that are both implemented and properly configured.
  """
  @spec list_available_providers() :: [provider_name()]
  def list_available_providers do
    ProviderFactory.list_providers()
    |> Enum.filter(fn {provider, _module} ->
      ProviderFactory.provider_available?(provider)
    end)
    |> Enum.map(fn {provider, _module} -> provider end)
  end

  @doc """
  Checks if the specified provider is available.

  ## Examples

      iex> Hawkeye.Billing.provider_available?(:stripe)
      true

      iex> Hawkeye.Billing.provider_available?(:dodo)
      false  # if not configured
  """
  @spec provider_available?(provider_name()) :: boolean()
  def provider_available?(provider) do
    ProviderFactory.provider_available?(provider)
  end

  # ==========================================
  # TASK E: UI Integration Functions
  # ==========================================

  @doc """
  Gets complete billing summary for a workspace (TASK E.1).

  This is the primary API for UI integration. Returns all billing information
  needed to render the billing section of the Hawkeye UI.

  **READ-ONLY**: No writes, no side effects, no billing logic modifications.

  ## Parameters

  - workspace_id: Binary UUID identifying the workspace

  ## Returns

  - `{:ok, summary}` - Complete billing summary
  - `{:error, reason}` - Error retrieving billing information

  ## Examples

      # Normal workspace with active subscription
      {:ok, summary} = Hawkeye.Billing.summary("workspace-123")
      # => %{
      #   plan: :pro,
      #   usage: %{used: 15000, limit: 20000, remaining: 5000, percentage: 75.0},
      #   status: :within_limit,
      #   warnings: [],
      #   year_month: "2025-12",
      #   updated_at: ~U[2025-12-24 16:30:00Z]
      # }

  """
  @spec summary(workspace_id()) :: {:ok, billing_summary()} | {:error, term()}
  def summary(workspace_id) do
    Logger.debug("[Hawkeye.Billing] Getting billing summary for UI",
      workspace_id: workspace_id
    )

    with {:ok, entitlement_status, metadata} <- get_entitlement_status(workspace_id),
         {:ok, usage_info} <- extract_usage_info(metadata),
         {:ok, plan_tier} <- extract_plan_tier(metadata) do
      warnings = generate_warnings(entitlement_status, metadata)
      status = determine_ui_status(entitlement_status, metadata)

      summary = %{
        plan: plan_tier,
        usage: usage_info,
        status: status,
        warnings: warnings,
        year_month: metadata.year_month,
        updated_at: DateTime.utc_now()
      }

      Logger.debug("[Hawkeye.Billing] Billing summary generated successfully",
        workspace_id: workspace_id,
        plan: plan_tier,
        status: status,
        used: usage_info.used,
        limit: usage_info.limit
      )

      {:ok, summary}
    else
      {:error, reason} = _error ->
        Logger.warning("[Hawkeye.Billing] Error generating billing summary",
          error: inspect(reason),
          workspace_id: workspace_id
        )

        # Return fallback summary for UI stability
        fallback_summary = get_fallback_summary(workspace_id)
        {:ok, fallback_summary}
    end
  end

  @doc """
  Gets current usage status for a workspace (TASK E.1).

  Simplified API that returns only usage information without plan details.
  Useful for dashboard widgets or usage meters.
  """
  @spec usage_status(workspace_id()) :: {:ok, usage_info()} | {:error, term()}
  def usage_status(workspace_id) do
    case summary(workspace_id) do
      {:ok, summary} -> {:ok, summary.usage}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Gets current plan information for a workspace (TASK E.1).

  Returns plan tier and limits without usage data.
  Useful for plan comparison or upgrade UI.
  """
  @spec plan_info(workspace_id()) :: {:ok, map()} | {:error, term()}
  def plan_info(workspace_id) do
    case summary(workspace_id) do
      {:ok, summary} ->
        plan_info = %{
          tier: summary.plan,
          limit: summary.usage.limit,
          name: plan_display_name(summary.plan)
        }

        {:ok, plan_info}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Checks if workspace is approaching or exceeding limits (TASK E.1).

  Convenience function for UI warnings and upgrade prompts.
  """
  @spec quick_status_check(workspace_id()) ::
          :within_safe_range | :approaching_limit | :limit_exceeded | :error
  def quick_status_check(workspace_id) do
    case summary(workspace_id) do
      {:ok, %{status: status}} -> status
      {:error, _} -> :error
    end
  end

  @doc """
  Lists all available plan tiers and their limits (TASK E.1).

  Returns plan information for upgrade UI and plan comparison.
  """
  @spec available_plans() :: map()
  def available_plans do
    Entitlements.list_tier_limits()
    |> Enum.into(%{}, fn {tier_name, limit} ->
      tier_atom = String.to_existing_atom(tier_name)

      plan_details = %{
        name: plan_display_name(tier_atom),
        limit: limit,
        recommended: tier_atom == :pro
      }

      {tier_atom, plan_details}
    end)
  rescue
    ArgumentError ->
      # Handle unknown tier names gracefully
      %{
        starter: %{name: "Starter", limit: 2000, recommended: false},
        pro: %{name: "Professional", limit: 20_000, recommended: true},
        business: %{name: "Business", limit: 80_000, recommended: false}
      }
  end

  # Private helper functions for UI integration

  defp get_entitlement_status(workspace_id) do
    case Entitlements.entitlement_status(workspace_id) do
      {:ok, status, metadata} -> {:ok, status, metadata}
      {:warn, status, metadata} -> {:ok, status, metadata}
      {:error, reason} -> {:error, reason}
    end
  end

  defp extract_usage_info(metadata) do
    usage_info = %{
      used: metadata.used,
      limit: metadata.limit,
      remaining: metadata.remaining,
      percentage: metadata.percentage_used
    }

    {:ok, usage_info}
  end

  defp extract_plan_tier(metadata) do
    plan_tier =
      case metadata.tier do
        "starter" -> :starter
        "pro" -> :pro
        "business" -> :business
        "enterprise" -> :enterprise
        # Default fallback
        nil -> :starter
        _ -> :unknown
      end

    {:ok, plan_tier}
  end

  defp determine_ui_status(:within_limit, metadata) do
    if metadata.percentage_used >= 80.0 do
      :approaching_limit
    else
      :within_limit
    end
  end

  defp determine_ui_status(:limit_exceeded, _metadata), do: :limit_exceeded

  defp generate_warnings(:within_limit, metadata) do
    if metadata.percentage_used >= 80.0 do
      [
        %{
          type: :approaching_limit,
          message: "Approaching monthly visitor limit. Consider upgrading to avoid restrictions.",
          severity: :info
        }
      ]
    else
      []
    end
  end

  defp generate_warnings(:limit_exceeded, _metadata) do
    [
      %{
        type: :soft_limit_exceeded,
        message: "Monthly visitor limit exceeded. Tracking continues uninterrupted.",
        severity: :warning
      }
    ]
  end

  defp plan_display_name(:starter), do: "Starter"
  defp plan_display_name(:pro), do: "Professional"
  defp plan_display_name(:business), do: "Business"
  defp plan_display_name(:enterprise), do: "Enterprise"
  defp plan_display_name(:unknown), do: "Unknown"
  defp plan_display_name(_), do: "Unknown"

  defp get_fallback_summary(_workspace_id) do
    %{
      plan: :starter,
      usage: %{used: 0, limit: 2000, remaining: 2000, percentage: 0.0},
      status: :within_limit,
      warnings: [
        %{
          type: :error,
          message: "Unable to load billing information. Using fallback data.",
          severity: :error
        }
      ],
      year_month: Hawkeye.Billing.MonthlyUniqueVisitor.current_year_month(),
      updated_at: DateTime.utc_now()
    }
  end

  # Private helper functions for TASK F checkout operations

  defp plan_to_price_id(:starter), do: "price_starter"
  defp plan_to_price_id(:pro), do: "price_pro"
  defp plan_to_price_id(:business), do: "price_business"
  defp plan_to_price_id(:enterprise), do: "price_enterprise"

  defp default_success_url do
    Application.get_env(:hawkeye, :checkout_success_url, "/billing/checkout/success")
  end

  defp default_cancel_url do
    Application.get_env(:hawkeye, :checkout_cancel_url, "/billing/checkout/cancel")
  end

  # ==========================================
  # TASK F.4: Upgrade/Downgrade Operations
  # ==========================================

  @doc """
  Schedules an upgrade for a workspace subscription (TASK F.4).

  Creates a new checkout session for the upgraded plan. Upgrades are allowed
  at any time per TASK F.4 rules.

  ## Parameters
  - workspace_id: Binary UUID of the workspace
  - new_plan: Target plan atom (:starter | :pro | :business | :enterprise)
  - opts: Additional options (user_id, customer_email, etc.)

  ## Examples

      # Upgrade to pro plan
      {:ok, checkout} = Hawkeye.Billing.schedule_upgrade(workspace_id, :pro,
        user_id: user_id,
        customer_email: "user@example.com"
      )

  ## TASK F.4 Safety
  - Explicit provider selection (uses :dodo)
  - Validates upgrade path
  - Audit trail via telemetry
  """
  @spec schedule_upgrade(workspace_id(), plan_tier(), keyword()) ::
          {:ok, Provider.checkout_result()} | {:error, term()}
  def schedule_upgrade(workspace_id, new_plan, opts \\ [])
      when new_plan in [:starter, :pro, :business, :enterprise] do
    alias Hawkeye.Billing.WorkspaceSubscription
    alias Prismatic.Repo

    new_plan_string = Atom.to_string(new_plan)
    WorkspaceSubscription.schedule_upgrade(Repo, workspace_id, new_plan_string, opts)
  end

  @doc """
  Schedules a downgrade for a workspace subscription (TASK F.4).

  Marks the current subscription as cancel_at_period_end, with the new plan
  taking effect at the end of the current billing period.

  ## Parameters
  - workspace_id: Binary UUID of the workspace
  - new_plan: Target plan atom (must be lower tier)
  - opts: Additional options including reason

  ## Examples

      # Downgrade to starter
      {:ok, subscription} = Hawkeye.Billing.schedule_downgrade(workspace_id, :starter,
        reason: "cost_optimization"
      )

  ## TASK F.4 Safety
  - No immediate cancellation
  - Takes effect at period end
  - NO proration unless documented
  - Comprehensive audit trail
  """
  @spec schedule_downgrade(workspace_id(), plan_tier(), keyword()) ::
          {:ok, WorkspaceSubscription.t()} | {:error, term()}
  def schedule_downgrade(workspace_id, new_plan, opts \\ [])
      when new_plan in [:starter, :pro, :business, :enterprise] do
    alias Hawkeye.Billing.WorkspaceSubscription
    alias Prismatic.Repo

    new_plan_string = Atom.to_string(new_plan)
    WorkspaceSubscription.schedule_downgrade(Repo, workspace_id, new_plan_string, opts)
  end

  @doc """
  Cancels a workspace subscription immediately (TASK F.4).

  Different from downgrade - this cancels immediately rather than waiting
  for the billing period to end.

  ## Parameters
  - workspace_id: Binary UUID of the workspace
  - reason: Cancellation reason (optional)

  ## Examples

      {:ok, subscription} = Hawkeye.Billing.cancel_subscription(workspace_id, "user_request")

  """
  @spec cancel_subscription(workspace_id(), String.t()) ::
          {:ok, WorkspaceSubscription.t()} | {:error, term()}
  def cancel_subscription(workspace_id, reason \\ "user_requested") do
    alias Hawkeye.Billing.WorkspaceSubscription
    alias Prismatic.Repo

    WorkspaceSubscription.cancel_subscription(Repo, workspace_id, reason)
  end

  @doc """
  Gets the current active subscription for a workspace (TASK F.4).

  Returns the active subscription regardless of provider (Stripe or Dodo).

  ## Examples

      case Hawkeye.Billing.get_current_subscription(workspace_id) do
        {:ok, subscription} -> subscription.plan
        {:error, :not_found} -> :starter  # No subscription, use default
      end

  """
  @spec get_current_subscription(workspace_id()) ::
          {:ok, WorkspaceSubscription.t()} | {:error, :not_found}
  def get_current_subscription(workspace_id) do
    alias Hawkeye.Billing.WorkspaceSubscription
    alias Prismatic.Repo

    WorkspaceSubscription.get_current_subscription(Repo, workspace_id)
  end
end
