defprotocol PrismaticAiAlignmentCore.Protocols.EvolutionProtocol do
  @moduledoc """
  Evolution tracking protocol for drift detection and checkpointing.

  Defines a cross-adapter interface for capturing system state snapshots
  and computing diffs between snapshots to detect alignment drift. Enables
  temporal analysis of how alignment properties evolve over time.

  ## Snapshot Structure

  Snapshots typically contain:

  - `:timestamp` - When the snapshot was taken
  - `:version` - Monotonically increasing version number
  - `:state` - The captured system state
  - `:checksum` - Integrity checksum of the state

  ## Examples

      defimpl PrismaticAiAlignmentCore.Protocols.EvolutionProtocol, for: MyAdapter do
        def snapshot(adapter) do
          {:ok, %{
            timestamp: DateTime.utc_now(),
            version: adapter.version,
            state: capture_state(adapter),
            checksum: compute_checksum(adapter)
          }}
        end

        def diff(adapter, snapshot_a, snapshot_b) do
          changes = compute_diff(snapshot_a.state, snapshot_b.state)
          {:ok, %{changes: changes, drift_magnitude: length(changes)}}
        end
      end

  """

  @doc """
  Creates an evolution snapshot of the current adapter state.

  Returns `{:ok, snapshot}` where `snapshot` is a map capturing the
  current state for later comparison. Returns `{:error, reason}` on failure.

  ## Parameters

  - `adapter` - The adapter struct implementing this protocol

  """
  @spec snapshot(t()) :: {:ok, map()} | {:error, term()}
  def snapshot(adapter)

  @doc """
  Compares two snapshots to detect drift.

  Returns `{:ok, diff_result}` where `diff_result` contains the detected
  changes and drift metrics between the two snapshots. Returns
  `{:error, reason}` if comparison fails.

  ## Parameters

  - `adapter` - The adapter struct implementing this protocol
  - `snapshot_a` - The baseline snapshot
  - `snapshot_b` - The comparison snapshot

  """
  @spec diff(t(), map(), map()) :: {:ok, map()} | {:error, term()}
  def diff(adapter, snapshot_a, snapshot_b)
end
