defmodule PrismaticOsintSocialMedia.Provider do
  @moduledoc """
  Behaviour definition for Capability-based Social Media Providers.

  Separates platform capabilities from acquisition transports.

  The behaviour only fixes the callback shapes; it enforces nothing. Every
  callback receives a `PolicyDecision`, and an implementation must act only on
  a decision `PolicyEngine.authentic?/2` accepts for the request it is handed
  and whose verdict is `:allow` (`Providers.MockFixture` does; see the app's
  CLAUDE.md for the provider that does not yet). Callers are expected to reach
  providers through `RestrictedExecutor`, which lands separately.
  """

  alias PrismaticOsintSocialMedia.{Observation, OperationRequest, PolicyDecision}

  @type provider_ref :: module() | atom()

  @doc """
  Returns the list of capabilities supported by this provider.
  """
  @callback capabilities() :: list(String.t())

  @doc """
  Returns the supported acquisition transports (e.g. :official_api, :authenticated_browser, :public_web).
  """
  @callback supported_transports() :: list(atom())

  @doc """
  Observes a social media subject (profile, feed, post) under an evaluated policy decision.
  """
  @callback observe(OperationRequest.t(), PolicyDecision.t(), keyword()) ::
              {:ok, list(Observation.t())} | {:error, term()}

  @doc """
  Executes a search query on the social platform.
  """
  @callback search(String.t(), OperationRequest.t(), PolicyDecision.t(), keyword()) ::
              {:ok, list(Observation.t())} | {:error, term()}

  @doc """
  Publishes a response or notice. Approval-gated capabilities reach `:allow`
  only through `PolicyEngine.lift_approval/2` (a signed approval grant).
  """
  @callback publish(map(), OperationRequest.t(), PolicyDecision.t(), keyword()) ::
              {:ok, map()} | {:error, term()}

  @doc """
  Submits an abuse or manipulation report to the platform.
  """
  @callback report(map(), OperationRequest.t(), PolicyDecision.t(), keyword()) ::
              {:ok, map()} | {:error, term()}
end
