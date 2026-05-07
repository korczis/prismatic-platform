defmodule Hawkeye.Billing.ProviderFactory do
  @moduledoc """
  Factory for selecting billing providers.

  Provides centralized provider selection logic with Stripe as default
  to maintain backward compatibility and zero regression guarantees.
  """

  alias Hawkeye.Billing.DodoProvider
  alias Hawkeye.Billing.StripeProvider

  @type provider_name :: :stripe | :dodo
  @type provider_module :: module()

  @doc """
  Returns the appropriate provider module for the given provider name.

  Default is Stripe to maintain backward compatibility.

  ## Examples

      iex> ProviderFactory.get_provider(:stripe)
      Hawkeye.Billing.StripeProvider

      iex> ProviderFactory.get_provider(:dodo)
      Hawkeye.Billing.DodoProvider

      iex> ProviderFactory.get_provider()
      Hawkeye.Billing.StripeProvider
  """
  @spec get_provider(provider_name() | nil) :: provider_module()
  def get_provider(provider_name \\ nil)

  def get_provider(nil), do: get_provider(:stripe)
  def get_provider(:stripe), do: StripeProvider
  def get_provider(:dodo), do: DodoProvider

  def get_provider(unknown_provider) do
    raise ArgumentError, """
    Unknown billing provider: #{inspect(unknown_provider)}

    Supported providers:
    - :stripe (default)
    - :dodo

    Example: ProviderFactory.get_provider(:dodo)
    """
  end

  @doc """
  Lists all available providers.

  Returns a list of {provider_name, module} tuples.
  """
  @spec list_providers() :: [{provider_name(), provider_module()}]
  def list_providers do
    [
      {:stripe, StripeProvider},
      {:dodo, DodoProvider}
    ]
  end

  @doc """
  Checks if a provider is available and properly configured.

  ## Examples

      iex> ProviderFactory.provider_available?(:stripe)
      true

      iex> ProviderFactory.provider_available?(:dodo)
      false  # if DODO_PAYMENTS_API_KEY not set
  """
  @spec provider_available?(provider_name()) :: boolean()
  def provider_available?(:stripe) do
    # Stripe provider is always available if module exists
    Code.ensure_loaded?(StripeProvider)
  end

  def provider_available?(:dodo) do
    # Dodo requires API key configuration
    Code.ensure_loaded?(DodoProvider) &&
      Application.get_env(:hawkeye, :dodo_payments_api_key) != nil
  end

  def provider_available?(_), do: false
end
