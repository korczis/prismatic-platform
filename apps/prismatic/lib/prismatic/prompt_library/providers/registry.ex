defmodule Prismatic.PromptLibrary.Providers.Registry do
  @moduledoc """
  Static provider → adapter lookup for the Prompt Library execution engine.

  This is intentionally **not** a GenServer with dynamic runtime state: it is a
  fixed, compile-time map from a provider atom to the module implementing
  `Prismatic.PromptLibrary.Providers.Behaviour`. Two mission rules drive this:

    * *avoid dynamic atom creation from request parameters* — `adapter_for/1`
      only ever looks up in the fixed `@adapters` map; it never derives a module
      name from an incoming atom/string via `Module.concat/1` or
      `String.to_atom/1`.
    * *avoid compile-time secret reads* — no credential is read here; whether a
      provider is usable is answered at call time by each adapter's
      `configured?/0`.

  Adding a provider is a deliberate, reviewed edit to `@adapters`, not something a
  request can trigger.
  """

  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.Providers.AnthropicAdapter
  alias Prismatic.PromptLibrary.Providers.LMStudioAdapter
  alias Prismatic.PromptLibrary.Providers.MockAdapter
  alias Prismatic.PromptLibrary.Providers.OllamaAdapter
  alias Prismatic.PromptLibrary.Providers.OpenAIAdapter

  @adapters %{
    anthropic: AnthropicAdapter,
    openai: OpenAIAdapter,
    ollama: OllamaAdapter,
    lm_studio: LMStudioAdapter,
    mock: MockAdapter
  }

  @doc """
  Resolves a provider atom to its adapter module.

  Returns `{:error, %Error{code: :provider_not_configured}}` for any provider not
  present in the fixed map (including non-atoms) — the lookup never fabricates a
  module name.
  """
  @spec adapter_for(atom()) :: {:ok, module()} | {:error, Error.t()}
  def adapter_for(provider) do
    case Map.fetch(@adapters, provider) do
      {:ok, module} ->
        {:ok, module}

      :error ->
        {:error,
         Error.new(:provider_not_configured, "unknown provider #{inspect(provider)}",
           details: %{provider: provider, known: list_providers()}
         )}
    end
  end

  @doc "All registered provider atoms (regardless of whether they are configured)."
  @spec list_providers() :: [atom()]
  def list_providers, do: Map.keys(@adapters)

  @doc "Provider atoms whose adapter reports `configured?/0 == true`."
  @spec list_configured() :: [atom()]
  def list_configured do
    Enum.filter(list_providers(), fn provider ->
      {:ok, module} = adapter_for(provider)
      module.configured?()
    end)
  end

  @doc """
  Health-checks every configured provider and collects the results into a map
  keyed by provider atom.

  Each adapter's `health_check/1` result is normalized into a small status map.
  A `{:error, _}` return is captured as `%{status: :error, ...}` — it does not
  abort the report or affect other providers. (Per the behaviour contract,
  adapters return `{:error, _}` rather than raising for expected failures.)
  """
  @spec health_report() :: %{atom() => map()}
  def health_report do
    Map.new(list_configured(), fn provider ->
      {:ok, module} = adapter_for(provider)

      status =
        case module.health_check([]) do
          {:ok, details} when is_map(details) -> Map.put_new(details, :status, :ok)
          {:ok, details} -> %{status: :ok, details: details}
          {:error, reason} -> %{status: :error, reason: reason}
        end

      {provider, status}
    end)
  end
end
