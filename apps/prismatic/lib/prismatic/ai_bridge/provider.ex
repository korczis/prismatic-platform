defmodule Prismatic.AIBridge.Provider do
  @moduledoc """
  Behaviour contract for AI collaboration provider adapters.

  This is the bus-facing port. Production adapters (OpenAI Responses, Claude
  Code, local LLMs) implement this behaviour and internally delegate protocol
  translation to the existing `Prismatic.LLM.ProviderBehaviour` where
  appropriate. Keeping a dedicated port lets the orchestrator and the mocked
  vertical slice run without any live provider dependency.

  `execute/2` receives a validated handoff *request* payload (string-keyed map)
  and must return a handoff *response* payload (string-keyed map) that validates
  against `Prismatic.AIBridge.Schemas.handoff_response/0`.
  """

  @typedoc "A JSON-ready, string-keyed payload map."
  @type payload :: %{optional(String.t()) => term()}

  @doc "Stable provider identifier, e.g. `:openai_responses`."
  @callback provider_name() :: atom()

  @doc "Capabilities this provider supports (mirrors `Participant` capabilities)."
  @callback capabilities() :: [atom()]

  @doc "Liveness/capability probe."
  @callback health(keyword()) :: {:ok, map()} | {:error, term()}

  @doc "Execute a handoff request, returning a handoff response payload."
  @callback execute(payload(), keyword()) :: {:ok, payload()} | {:error, term()}

  @doc """
  Return `true` when `module` implements the `Provider` behaviour's callbacks.

  Used by the orchestrator to fail fast on a misconfigured adapter rather than
  calling an unsupported function.
  """
  @spec implemented_by?(module()) :: boolean()
  def implemented_by?(module) when is_atom(module) do
    Code.ensure_loaded?(module) and
      function_exported?(module, :execute, 2) and
      function_exported?(module, :provider_name, 0) and
      function_exported?(module, :capabilities, 0) and
      function_exported?(module, :health, 1)
  end
end
