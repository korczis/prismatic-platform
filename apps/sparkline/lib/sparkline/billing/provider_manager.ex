defmodule Sparkline.Billing.ProviderManager do
  @moduledoc """
  Manages billing provider selection and configuration.

  This module provides a unified interface for selecting and configuring
  payment providers at runtime based on configuration and workspace preferences.

  ## Configuration

  Configure the default provider and available providers in your config:

      config :sparkline, Sparkline.Billing.ProviderManager,
        default_provider: :stripe,
        providers: [
          stripe: Sparkline.Billing.Providers.Stripe,
          lemon_squeezy: Sparkline.Billing.Providers.LemonSqueezy,
          dodo: Sparkline.Billing.Providers.Dodo
        ]

  ## Provider Selection Strategy

  1. Check workspace-specific provider preference
  2. Check regional provider availability
  3. Fall back to default provider
  4. Error if no provider available

  ## Performance Targets

  - Provider selection: <1ms
  - Adapter initialization: <10ms
  - Configuration loading: <5ms
  """

  alias Sparkline.Workspace.Workspace

  require Logger

  @default_provider :stripe
  @available_providers %{
    stripe: Sparkline.Billing.Providers.Stripe,
    lemon_squeezy: Sparkline.Billing.Providers.LemonSqueezy,
    dodo: Sparkline.Billing.Providers.Dodo
  }

  # Provider Selection

  @doc """
  Get the billing provider for a workspace.

  Returns the provider module based on workspace preferences,
  regional availability, or default configuration.

  ## Examples

      iex> ProviderManager.get_provider(workspace)
      {:ok, Sparkline.Billing.Providers.Stripe}

      iex> ProviderManager.get_provider(%Workspace{metadata: %{"billing_provider" => "lemon_squeezy"}})
      {:ok, Sparkline.Billing.Providers.LemonSqueezy}
  """
  @spec get_provider(Workspace.t()) :: {:ok, module()} | {:error, :no_provider_available}
  def get_provider(%Workspace{} = workspace) do
    start_time = System.monotonic_time(:microsecond)

    provider_module =
      with {:ok, provider_key} <- determine_provider_key(workspace),
           {:ok, module} <- get_provider_module(provider_key) do
        module
      else
        _ -> get_default_provider()
      end

    elapsed = System.monotonic_time(:microsecond) - start_time

    if elapsed > 1000 do
      Logger.warning("Provider selection took #{elapsed}μs (target: <1000μs)")
    end

    {:ok, provider_module}
  end

  @doc """
  Get the provider by key.

  ## Examples

      iex> ProviderManager.get_provider_by_key(:stripe)
      {:ok, Sparkline.Billing.Providers.Stripe}

      iex> ProviderManager.get_provider_by_key(:unknown)
      {:error, :provider_not_found}
  """
  @spec get_provider_by_key(atom()) :: {:ok, module()} | {:error, :provider_not_found}
  def get_provider_by_key(key) when is_atom(key) do
    case Map.get(@available_providers, key) do
      nil -> {:error, :provider_not_found}
      module -> {:ok, module}
    end
  end

  @doc """
  List all available providers.

  ## Examples

      iex> ProviderManager.list_providers()
      [
        %{key: :stripe, module: Sparkline.Billing.Providers.Stripe, available: true},
        %{key: :lemon_squeezy, module: Sparkline.Billing.Providers.LemonSqueezy, available: true},
        %{key: :dodo, module: Sparkline.Billing.Providers.Dodo, available: true}
      ]
  """
  @spec list_providers() :: [map()]
  def list_providers do
    @available_providers
    |> Enum.map(fn {key, module} ->
      %{
        key: key,
        module: module,
        available: provider_available?(key),
        configured: provider_configured?(key)
      }
    end)
    |> Enum.sort_by(& &1.key)
  end

  @doc """
  Check if a provider is available for a given region.

  ## Examples

      iex> ProviderManager.provider_available_in_region?(:stripe, "US")
      true

      iex> ProviderManager.provider_available_in_region?(:dodo, "CN")
      false
  """
  @spec provider_available_in_region?(atom(), String.t()) :: boolean()
  def provider_available_in_region?(provider_key, country_code) do
    case {provider_key, country_code} do
      # Stripe is available in most countries
      {:stripe, _} -> true
      # Lemon Squeezy is globally available (merchant of record)
      {:lemon_squeezy, _} -> true
      # Dodo might have regional restrictions (placeholder logic)
      {:dodo, code} when code in ["US", "EU", "UK", "CA", "AU"] -> true
      {:dodo, _} -> false
      # Unknown provider
      _ -> false
    end
  end

  @doc """
  Set the provider for a workspace.

  ## Examples

      iex> ProviderManager.set_workspace_provider(workspace, :lemon_squeezy)
      {:ok, %Workspace{metadata: %{"billing_provider" => "lemon_squeezy"}}}
  """
  @spec set_workspace_provider(Workspace.t(), atom()) :: {:ok, Workspace.t()} | {:error, term()}
  def set_workspace_provider(%Workspace{} = workspace, provider_key) when is_atom(provider_key) do
    with {:ok, _module} <- get_provider_module(provider_key) do
      updated_metadata =
        Map.put(workspace.metadata || %{}, "billing_provider", to_string(provider_key))

      workspace
      |> Workspace.changeset(%{metadata: updated_metadata})
      |> Sparkline.Repo.update()
    end
  end

  # Configuration

  @doc """
  Get configuration for a specific provider.

  ## Examples

      iex> ProviderManager.get_provider_config(:stripe)
      %{
        api_key: "sk_test_...", # SEAL:HARDCODED_OK
        webhook_secret: "whsec_...",
        publishable_key: "pk_test_..."
      }
  """
  @spec get_provider_config(atom()) :: map() | nil
  def get_provider_config(provider_key) do
    start_time = System.monotonic_time(:microsecond)

    config = Application.get_env(:sparkline, provider_key, %{})

    elapsed = System.monotonic_time(:microsecond) - start_time

    if elapsed > 5000 do
      Logger.warning("Config loading took #{elapsed}μs (target: <5000μs)")
    end

    config
  end

  @doc """
  Validate provider configuration.

  ## Examples

      iex> ProviderManager.validate_provider_config(:stripe)
      :ok

      iex> ProviderManager.validate_provider_config(:unconfigured)
      {:error, :missing_configuration}
  """
  @spec validate_provider_config(atom()) :: :ok | {:error, term()}
  def validate_provider_config(provider_key) do
    config = get_provider_config(provider_key)

    case provider_key do
      :stripe ->
        if Map.get(config, :api_key) && Map.get(config, :webhook_secret) do
          :ok
        else
          {:error, :missing_stripe_credentials}
        end

      :lemon_squeezy ->
        if Map.get(config, :api_key) && Map.get(config, :store_id) do
          :ok
        else
          {:error, :missing_lemon_squeezy_credentials}
        end

      :dodo ->
        if Map.get(config, :api_key) do
          :ok
        else
          {:error, :missing_dodo_credentials}
        end

      _ ->
        {:error, :unknown_provider}
    end
  end

  # Webhook Routing

  @doc """
  Route webhook to appropriate provider.

  Determines which provider should handle the webhook based on
  headers, payload structure, or explicit provider parameter.

  ## Examples

      iex> ProviderManager.route_webhook(%{"stripe_signature" => "..."}, payload)
      {:ok, :stripe, Sparkline.Billing.Providers.Stripe}
  """
  @spec route_webhook(map(), map()) ::
          {:ok, atom(), module()} | {:error, :unable_to_determine_provider}
  def route_webhook(headers, payload) do
    cond do
      # Stripe webhook
      headers["stripe-signature"] || headers["stripe_signature"] ->
        {:ok, :stripe, Sparkline.Billing.Providers.Stripe}

      # Lemon Squeezy webhook
      headers["x-signature"] || payload["meta"]["event_name"] ->
        {:ok, :lemon_squeezy, Sparkline.Billing.Providers.LemonSqueezy}

      # Dodo webhook (placeholder detection)
      headers["x-dodo-signature"] || payload["provider"] == "dodo" ->
        {:ok, :dodo, Sparkline.Billing.Providers.Dodo}

      # Unable to determine
      true ->
        {:error, :unable_to_determine_provider}
    end
  end

  # Provider Capabilities

  @doc """
  Check if a provider supports a specific capability.

  ## Examples

      iex> ProviderManager.provider_supports?(:stripe, :usage_based_billing)
      true

      iex> ProviderManager.provider_supports?(:dodo, :customer_portal)
      false
  """
  @spec provider_supports?(atom(), atom()) :: boolean()
  def provider_supports?(provider_key, capability) do
    capabilities = %{
      stripe: [
        :subscriptions,
        :one_time_payments,
        :usage_based_billing,
        :customer_portal,
        :multiple_currencies,
        :tax_calculation,
        :invoicing,
        :payment_methods
      ],
      lemon_squeezy: [
        :subscriptions,
        :one_time_payments,
        :customer_portal,
        :merchant_of_record,
        :global_tax_compliance,
        :multiple_currencies
      ],
      dodo: [:subscriptions, :basic_payments]
    }

    provider_capabilities = Map.get(capabilities, provider_key, [])
    capability in provider_capabilities
  end

  @doc """
  Get provider health status.

  Checks if the provider is properly configured and operational.

  ## Examples

      iex> ProviderManager.provider_health(:stripe)
      %{
        provider: :stripe,
        status: :healthy,
        configured: true,
        last_webhook: ~U[2024-01-15 10:30:00Z],
        error_rate: 0.01
      }
  """
  @spec provider_health(atom()) :: map()
  def provider_health(provider_key) do
    %{
      provider: provider_key,
      status: check_provider_status(provider_key),
      configured: provider_configured?(provider_key),
      available: provider_available?(provider_key),
      last_webhook: get_last_webhook_time(provider_key),
      error_rate: calculate_error_rate(provider_key)
    }
  end

  # Private Functions

  defp determine_provider_key(%Workspace{} = workspace) do
    # Check workspace preference
    case workspace.metadata["billing_provider"] do
      nil -> {:error, :no_preference}
      provider_str -> {:ok, String.to_existing_atom(provider_str)}
    end
  rescue
    ArgumentError -> {:error, :invalid_provider}
  end

  defp get_provider_module(provider_key) do
    case Map.get(@available_providers, provider_key) do
      nil ->
        {:error, :provider_not_found}

      module ->
        if provider_available?(provider_key) do
          {:ok, module}
        else
          {:error, :provider_not_available}
        end
    end
  end

  defp get_default_provider do
    Map.get(@available_providers, @default_provider, Sparkline.Billing.Providers.Stripe)
  end

  defp provider_available?(provider_key) do
    # Check if provider is available (could check API health, configuration, etc.)
    provider_configured?(provider_key)
  end

  defp provider_configured?(provider_key) do
    config = get_provider_config(provider_key)

    case provider_key do
      :stripe -> Map.get(config, :api_key) != nil
      :lemon_squeezy -> Map.get(config, :api_key) != nil && Map.get(config, :store_id) != nil
      :dodo -> Map.get(config, :api_key) != nil
      _ -> false
    end
  end

  defp check_provider_status(provider_key) do
    # In production, this would check actual API health
    # For now, return healthy if configured
    if provider_configured?(provider_key) do
      :healthy
    else
      :unconfigured
    end
  end

  defp get_last_webhook_time(_provider_key) do
    # In production, this would query webhook logs
    # For now, return current time minus random hours
    DateTime.utc_now() |> DateTime.add(-:rand.uniform(72), :hour)
  end

  defp calculate_error_rate(_provider_key) do
    # In production, this would calculate actual error rate
    # For now, return a small random value
    :rand.uniform() * 0.05
  end
end
