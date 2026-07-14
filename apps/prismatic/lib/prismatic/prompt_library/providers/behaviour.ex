defmodule Prismatic.PromptLibrary.Providers.Behaviour do
  @moduledoc """
  Canonical provider adapter contract for the Prompt Library execution engine
  (Phase 3/4 seam).

  Defined once here, ahead of both the provider implementations
  (`Prismatic.PromptLibrary.Providers.*`) and the execution engine
  (`Prismatic.PromptLibrary.Execution.Executor`), so the two can be built
  independently against a stable interface.

  Implementations MUST NOT raise for recoverable/expected failures — every
  `execute/2` failure returns `{:error, %Prismatic.PromptLibrary.Error{}}`
  with an appropriate `code` (see `Prismatic.PromptLibrary.Error`), notably
  `:provider_not_configured`, `:provider_unavailable`, `:model_not_available`,
  `:rate_limited`, `:request_timeout`, `:provider_error`,
  `:response_parse_error`.
  """

  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.ExecutionRequest
  alias Prismatic.PromptLibrary.ProviderResponse

  @doc "Stable atom identifying this provider, e.g. `:anthropic`, `:openai`, `:ollama`, `:lm_studio`, `:mock`."
  @callback id() :: atom()

  @doc "Whether this provider has the runtime configuration it needs (API key / reachable base URL) without making a network call."
  @callback configured?() :: boolean()

  @doc "Lightweight reachability/health check. Safe to call even when unconfigured (returns `{:error, ...}` rather than raising)."
  @callback health_check(opts :: keyword()) :: {:ok, map()} | {:error, term()}

  @doc "Lists models this provider currently reports as available."
  @callback list_models(opts :: keyword()) :: {:ok, [map()]} | {:error, term()}

  @doc "Static/queried capability map for a model (e.g. `%{streaming: true, structured_output: true, max_context_tokens: 200_000}`). `model: nil` returns provider-level defaults."
  @callback capabilities(model :: String.t() | nil) :: map()

  @doc "Executes a normalized request against the real provider and returns a normalized response."
  @callback execute(request :: ExecutionRequest.t(), opts :: keyword()) ::
              {:ok, ProviderResponse.t()} | {:error, Error.t()}

  @doc "Best-effort token count for the given messages under the given model, without executing a request."
  @callback count_tokens(
              messages :: [ExecutionRequest.message()],
              model :: String.t(),
              opts :: keyword()
            ) ::
              {:ok, non_neg_integer()} | {:error, term()}
end
