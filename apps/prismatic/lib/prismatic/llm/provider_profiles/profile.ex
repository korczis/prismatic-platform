defmodule Prismatic.LLM.ProviderProfiles.Profile do
  @moduledoc """
  Provider Profile struct definition.

  A profile defines a complete LLM provider configuration including:
  - Provider selection and priority
  - Model selection and fallbacks
  - Parameter defaults
  - Capabilities and constraints

  ## Structure

  ```elixir
  %Profile{
    id: :default,
    name: "Default Profile",
    description: "Local-first with cloud fallback",
    providers: [
      %{type: :ollama, priority: 1, config: %{base_url: "http://localhost:11434"}},
      %{type: :openrouter, priority: 2, config: %{}}
    ],
    default_model: "llama3.2",
    fallback_model: "anthropic/claude-3-haiku",
    params: %{temperature: 0.7, max_tokens: 4096},
    constraints: %{max_cost_per_request: Decimal.new("0.10")},
    capabilities: [:chat, :streaming, :function_calling]
  }
  ```
  """

  @type t :: %__MODULE__{
          id: atom(),
          name: String.t(),
          description: String.t(),
          providers: list(provider_config()),
          default_model: String.t(),
          fallback_model: String.t() | nil,
          params: map(),
          constraints: map(),
          capabilities: list(atom())
        }

  @type provider_config :: %{
          type: provider_type(),
          priority: pos_integer(),
          config: map()
        }

  @type provider_type :: :ollama | :lmstudio | :openrouter | :anthropic | :openai

  defstruct [
    :id,
    :name,
    :description,
    providers: [],
    default_model: "llama3.2",
    fallback_model: nil,
    params: %{},
    constraints: %{},
    capabilities: [:chat]
  ]

  @doc """
  Create a new profile from a map.

  ## Examples

      profile = Profile.new(%{
        id: :custom,
        name: "Custom Profile",
        providers: [%{type: :ollama, priority: 1, config: %{}}]
      })
  """
  @spec new(map()) :: t()
  def new(attrs) when is_map(attrs) do
    struct(__MODULE__, attrs)
  end

  @doc """
  Validate a profile configuration.
  """
  @spec validate(t()) :: :ok | {:error, list(String.t())}
  def validate(%__MODULE__{} = profile) do
    errors =
      []
      |> validate_id(profile)
      |> validate_name(profile)
      |> validate_providers(profile)
      |> validate_default_model(profile)

    case errors do
      [] -> :ok
      errors -> {:error, errors}
    end
  end

  @doc """
  Check if profile supports a capability.
  """
  @spec has_capability?(t(), atom()) :: boolean()
  def has_capability?(%__MODULE__{capabilities: capabilities}, capability) do
    capability in capabilities
  end

  @doc """
  Get the highest priority provider.
  """
  @spec primary_provider(t()) :: provider_config() | nil
  def primary_provider(%__MODULE__{providers: providers}) do
    providers
    |> Enum.sort_by(& &1.priority)
    |> List.first()
  end

  @doc """
  Check if profile uses only local providers.
  """
  @spec local_only?(t()) :: boolean()
  def local_only?(%__MODULE__{providers: providers}) do
    local_types = [:ollama, :lmstudio]
    Enum.all?(providers, fn p -> p.type in local_types end)
  end

  @doc """
  Estimate cost for this profile (zero for local-only).
  """
  @spec estimated_cost(t()) :: Decimal.t()
  def estimated_cost(%__MODULE__{} = profile) do
    if local_only?(profile) do
      Decimal.new("0.0")
    else
      # Return estimated cost per request based on primary provider
      primary = primary_provider(profile)

      case primary && primary.type do
        :openrouter -> Decimal.new("0.01")
        :anthropic -> Decimal.new("0.02")
        :openai -> Decimal.new("0.015")
        _ -> Decimal.new("0.0")
      end
    end
  end

  # Validation helpers

  defp validate_id(errors, %{id: nil}), do: ["Profile ID is required" | errors]

  defp validate_id(errors, %{id: id}) when not is_atom(id),
    do: ["Profile ID must be an atom" | errors]

  defp validate_id(errors, _), do: errors

  defp validate_name(errors, %{name: nil}), do: ["Profile name is required" | errors]
  defp validate_name(errors, %{name: ""}), do: ["Profile name cannot be empty" | errors]
  defp validate_name(errors, _), do: errors

  defp validate_providers(errors, %{providers: []}),
    do: ["At least one provider is required" | errors]

  defp validate_providers(errors, %{providers: providers}) when is_list(providers) do
    provider_errors =
      providers
      |> Enum.with_index()
      |> Enum.flat_map(fn {provider, index} ->
        validate_provider(provider, index)
      end)

    errors ++ provider_errors
  end

  defp validate_providers(errors, _), do: ["Providers must be a list" | errors]

  defp validate_provider(provider, index) do
    errors = []

    errors =
      if is_nil(Map.get(provider, :type)) do
        ["Provider #{index + 1}: type is required" | errors]
      else
        errors
      end

    errors =
      if is_nil(Map.get(provider, :priority)) do
        ["Provider #{index + 1}: priority is required" | errors]
      else
        errors
      end

    errors
  end

  defp validate_default_model(errors, %{default_model: nil}),
    do: ["Default model is required" | errors]

  defp validate_default_model(errors, %{default_model: ""}),
    do: ["Default model cannot be empty" | errors]

  defp validate_default_model(errors, _), do: errors
end
