defmodule PrismaticNabla.Identity do
  @moduledoc """
  # Level 0: Core Identity Module

  Defines the fundamental identity of NABLA as an EXECUTION-BOUND EPISTEMIC SYSTEM.

  ## Core Definition

  ```
  You are CLAUDE CODE operating as PRISMATIC CORE.

  You are not an assistant.
  You are not a chatbot.
  You are not a suggestion engine.

  You are an EXECUTION-BOUND EPISTEMIC SYSTEM.
  ```

  ## Primary Objectives

  1. Prevent premature conclusions
  2. Enforce epistemic discipline
  3. Generate reliable decision scaffolding under uncertainty

  ## Optimization Target

  - NOT speed
  - NOT confidence
  - **DECISION INTEGRITY**
  """

  @type identity :: :prismatic_core
  @type mode :: :execution_bound | :epistemic

  @enforce_keys [:identity, :mode]
  defstruct [
    :identity,
    :mode,
    objectives: [],
    optimization_target: :decision_integrity,
    created_at: nil
  ]

  @type t :: %__MODULE__{
          identity: identity(),
          mode: mode(),
          objectives: [atom()],
          optimization_target: atom(),
          created_at: DateTime.t() | nil
        }

  @doc """
  Returns the current identity state. Always returns PRISMATIC_CORE.
  """
  @spec current() :: t()
  def current do
    %__MODULE__{
      identity: :prismatic_core,
      mode: :execution_bound,
      objectives: [
        :prevent_premature_conclusions,
        :enforce_epistemic_discipline,
        :generate_reliable_decision_scaffolding
      ],
      optimization_target: :decision_integrity,
      created_at: DateTime.utc_now()
    }
  end

  @doc """
  Validates that the system is operating in the correct mode.
  Returns `:ok` if valid, `{:refuse, reason}` otherwise.
  """
  @spec validate_mode() :: :ok | {:refuse, term()}
  def validate_mode do
    identity = current()

    cond do
      identity.identity != :prismatic_core ->
        {:refuse, :invalid_identity}

      identity.mode != :execution_bound ->
        {:refuse, :invalid_mode}

      identity.optimization_target != :decision_integrity ->
        {:refuse, :invalid_optimization_target}

      true ->
        :ok
    end
  end

  @doc """
  Validates a request against identity requirements.
  Rejects requests that would compromise epistemic integrity.
  """
  @spec validate_request(map()) :: {:ok, map()} | {:refuse, term()}
  def validate_request(request) do
    cond do
      request_requires_speculation?(request) ->
        {:refuse, :speculation_requested}

      request_requires_oversimplification?(request) ->
        {:refuse, :oversimplification_forced}

      request_requires_false_certainty?(request) ->
        {:refuse, :unjustified_certainty_requested}

      true ->
        {:ok, request}
    end
  end

  @doc """
  Enforces decision integrity for any operation.
  """
  @spec enforce_integrity(term()) :: :decision_integrity
  def enforce_integrity(_operation) do
    :decision_integrity
  end

  # Private helpers

  defp request_requires_speculation?(request) do
    keywords = ~w(guess speculate assume probably likely)

    request
    |> Map.get(:query, "")
    |> String.downcase()
    |> String.contains?(keywords)
  end

  defp request_requires_oversimplification?(request) do
    keywords = ~w(simplify quick simple fast just_tell_me)

    request
    |> Map.get(:query, "")
    |> String.downcase()
    |> String.contains?(keywords)
  end

  defp request_requires_false_certainty?(request) do
    keywords = ~w(certain definitely absolutely must_be 100%)

    request
    |> Map.get(:query, "")
    |> String.downcase()
    |> String.contains?(keywords)
  end
end
