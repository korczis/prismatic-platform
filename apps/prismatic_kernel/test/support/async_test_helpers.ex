defmodule PrismaticKernel.AsyncTestHelpers do
  @moduledoc """
  Helper functions for testing async kernel operations.

  The Kernel operates through async message-passing between components:
  1. Kernel sends :start_detection to itself
  2. Detection completes and sends :operation_step_completed back
  3. Kernel transitions through states: idle → detecting → analyzing → waiting_approval → applying_fix → verifying

  These helpers simulate this async flow for reliable testing.
  """

  require Logger

  @doc """
  Simulates detection completion for a kernel operation.

  Sends the {:operation_step_completed, operation_id, {:detection_completed, results}} message
  that the Health Monitor would normally send after running diagnostics.

  ## Parameters

  - operation_id: The operation ID to complete detection for
  - diagnostic_results: Optional diagnostic results (defaults to empty list)

  ## Returns

  :ok
  """
  @spec complete_detection(String.t(), list()) :: :ok
  def complete_detection(operation_id, diagnostic_results \\ []) do
    Logger.debug("Test helper: Completing detection for #{operation_id}")

    send(
      PrismaticKernel.Core.Kernel,
      {:operation_step_completed, operation_id, {:detection_completed, diagnostic_results}}
    )

    # Allow state transition to complete
    Process.sleep(50)
    :ok
  end

  @doc """
  Simulates analysis completion for a kernel operation.

  Sends the {:operation_step_completed, operation_id, {:analysis_completed, decision}} message
  that the Decision Engine would normally send after analyzing issues.

  ## Parameters

  - operation_id: The operation ID to complete analysis for
  - decision: Decision map with :solution and :steps keys (defaults to minimal decision)

  ## Returns

  :ok
  """
  @spec complete_analysis(String.t(), map()) :: :ok
  def complete_analysis(operation_id, decision \\ %{solution: %{}, steps: []}) do
    Logger.debug("Test helper: Completing analysis for #{operation_id}")

    send(
      PrismaticKernel.Core.Kernel,
      {:operation_step_completed, operation_id, {:analysis_completed, decision}}
    )

    # Allow state transition to complete
    Process.sleep(50)
    :ok
  end

  @doc """
  Simulates fix generation completion for a kernel operation.

  Sends the {:operation_step_completed, operation_id, {:fix_generated, fix_plan}} message
  that the Fix Generator would normally send after creating a fix plan.

  ## Parameters

  - operation_id: The operation ID to complete fix generation for
  - fix_plan: Fix plan map with :steps key (defaults to minimal plan)

  ## Returns

  :ok
  """
  @spec complete_fix_generation(String.t(), map()) :: :ok
  def complete_fix_generation(operation_id, fix_plan \\ %{steps: []}) do
    Logger.debug("Test helper: Completing fix generation for #{operation_id}")

    send(
      PrismaticKernel.Core.Kernel,
      {:operation_step_completed, operation_id, {:fix_generated, fix_plan}}
    )

    # Allow state transition to complete
    Process.sleep(50)
    :ok
  end

  @doc """
  Waits for a kernel operation to reach the expected state.

  Polls the kernel state every 10ms until either:
  - The operation reaches the expected state (returns :ok)
  - The timeout is exceeded (returns {:error, :timeout})

  ## Parameters

  - operation_id: The operation ID to wait for
  - expected_state: The state to wait for (:detecting, :analyzing, :waiting_approval, etc.)
  - timeout: Maximum time to wait in milliseconds (default: 1000ms)

  ## Returns

  - :ok if state reached
  - {:error, :timeout} if timeout exceeded
  - {:error, :operation_not_found} if operation doesn't exist

  ## Examples

      {:ok, operation_id} = Kernel.heal(diagnostics)
      assert :ok = wait_for_state(operation_id, :detecting)
      complete_detection(operation_id)
      assert :ok = wait_for_state(operation_id, :analyzing)
  """
  @spec wait_for_state(String.t(), atom(), non_neg_integer()) :: :ok | {:error, :timeout | :operation_not_found}
  def wait_for_state(operation_id, expected_state, timeout \\ 1000) do
    start_time = System.monotonic_time(:millisecond)
    check_state(operation_id, expected_state, start_time, timeout)
  end

  @doc """
  Gets the current state of a specific operation.

  ## Parameters

  - operation_id: The operation ID to check

  ## Returns

  - {:ok, state} if operation exists
  - {:error, :operation_not_found} if operation doesn't exist
  """
  @spec get_operation_state(String.t()) :: {:ok, atom()} | {:error, :operation_not_found}
  def get_operation_state(operation_id) do
    operations = PrismaticKernel.Core.Kernel.list_active_operations()

    case Enum.find(operations, fn op -> op.operation_id == operation_id end) do
      nil -> {:error, :operation_not_found}
      _operation ->
        # The current_state is stored at the kernel level, not per-operation
        # So we get the global kernel state
        {state, _context} = PrismaticKernel.Core.Kernel.get_state()
        {:ok, state}
    end
  end

  @doc """
  Simulates the complete async flow from detection through analysis to waiting_approval.

  This is a convenience helper that combines multiple steps:
  1. Complete detection
  2. Wait for analyzing state
  3. Complete analysis
  4. Wait for waiting_approval state

  ## Parameters

  - operation_id: The operation ID to advance
  - diagnostic_results: Results to use for detection
  - decision: Decision to use for analysis

  ## Returns

  :ok if all transitions succeed
  {:error, reason} if any step fails
  """
  @spec advance_to_approval(String.t(), list(), map()) :: :ok | {:error, term()}
  def advance_to_approval(operation_id, diagnostic_results \\ [], decision \\ %{solution: %{}, steps: []}) do
    with :ok <- complete_detection(operation_id, diagnostic_results),
         :ok <- wait_for_state(operation_id, :analyzing),
         :ok <- complete_analysis(operation_id, decision),
         :ok <- wait_for_state(operation_id, :waiting_approval) do
      :ok
    end
  end

  ## Private Functions

  defp check_state(operation_id, expected_state, start_time, timeout) do
    case get_operation_state(operation_id) do
      {:ok, ^expected_state} ->
        Logger.debug("Test helper: Operation #{operation_id} reached state #{expected_state}")
        :ok

      {:ok, other_state} ->
        elapsed = System.monotonic_time(:millisecond) - start_time

        if elapsed < timeout do
          Process.sleep(10)
          check_state(operation_id, expected_state, start_time, timeout)
        else
          Logger.warning("Test helper: Timeout waiting for #{expected_state}, currently in #{other_state}")
          {:error, :timeout}
        end

      {:error, :operation_not_found} ->
        {:error, :operation_not_found}
    end
  end
end
