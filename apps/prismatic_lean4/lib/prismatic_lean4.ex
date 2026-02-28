defmodule PrismaticLean4 do
  @moduledoc """
  Lean4 formal verification integration for Prismatic Platform Trinity Bridge.

  This module provides Elixir integration for Lean4 formal verification theorems
  used in the Trinity Bridge verification framework. It manages loading, validation,
  and execution of Lean4 theorem files for formal verification of platform components.

  ## Trinity Bridge Integration

  The Lean4 integration is part of the Trinity Bridge verification framework:
  - **Lean4**: Formal theorem proving (this module)
  - **Prolog**: Logic inference (`PrismaticLogicProlog`)
  - **KuzuDB**: Graph validation (`PrismaticStorageKuzudb`)
  - **Monte Carlo**: Randomized testing (`Prismatic.Test.MonteCarlo`)

  ## Verification Levels

  - **Critical**: Lean4 theorem proving required (formal-reasoning-specialist, etc.)
  - **High**: Prolog inference required (strategic-command, coordinators)
  - **Medium**: KuzuDB validation required (customization specialists)
  - **Basic**: Monte Carlo testing required (all other entities)

  ## Usage

      # Load all theorems
      PrismaticLean4.load_theorems()

      # Verify a specific component
      PrismaticLean4.verify_component("formal-reasoning-specialist")

      # Check Trinity Bridge status
      PrismaticLean4.trinity_bridge_status()
  """

  alias PrismaticLean4.{TheoremLoader, Verification, TrinityBridge}

  @version "1.0.0"

  @doc """
  Returns the version of the PrismaticLean4 application.
  """
  @spec version() :: String.t()
  def version, do: @version

  @doc """
  Loads all available Lean4 theorems from the theorems/ directory.

  Returns `{:ok, theorems}` on success or `{:error, reason}` on failure.
  """
  @spec load_theorems() :: {:ok, map()} | {:error, String.t()}
  defdelegate load_theorems(), to: TheoremLoader

  @doc """
  Verifies a specific component using Lean4 formal verification.

  ## Parameters
  - `component`: The component name to verify (e.g., "formal-reasoning-specialist")

  Returns `{:ok, verification_result}` on success or `{:error, reason}` on failure.
  """
  @spec verify_component(String.t()) :: {:ok, map()} | {:error, String.t()}
  defdelegate verify_component(component), to: Verification

  @doc """
  Checks the status of Trinity Bridge Lean4 integration.

  Returns a map containing:
  - `:status` - Overall status (`:operational`, `:degraded`, `:failed`)
  - `:theorems_loaded` - Number of loaded theorems
  - `:verifications_available` - List of available verification components
  - `:last_verification` - Timestamp of last verification
  """
  @spec trinity_bridge_status() :: map()
  defdelegate trinity_bridge_status(), to: TrinityBridge

  @doc """
  Lists all available Lean4 theorem files.

  Returns a list of theorem file paths relative to the application root.
  """
  @spec list_theorem_files() :: [String.t()]
  defdelegate list_theorem_files(), to: TheoremLoader

  @doc """
  Validates the integrity of Trinity Bridge Lean4 components.

  Performs comprehensive validation including:
  - File integrity checks
  - Theorem syntax validation
  - Cross-reference verification
  - Integration status

  Returns `{:ok, validation_report}` or `{:error, reason}`.
  """
  @spec validate_trinity_bridge() :: {:ok, map()} | {:error, String.t()}
  defdelegate validate_trinity_bridge(), to: TrinityBridge, as: :validate

  @doc """
  Gets formal verification evidence for a component.

  Returns structured evidence that can be used by other Trinity Bridge components
  for cross-system verification.

  ## Parameters
  - `component`: Component name to get evidence for
  - `opts`: Options (default: `[]`)
    - `:format` - Evidence format (`:lean4`, `:prolog`, `:kuzu`, `:monte_carlo`)

  Returns `{:ok, evidence}` or `{:error, reason}`.
  """
  @spec get_verification_evidence(String.t(), keyword()) :: {:ok, map()} | {:error, String.t()}
  defdelegate get_verification_evidence(component, opts \\ []), to: Verification, as: :get_evidence
end
