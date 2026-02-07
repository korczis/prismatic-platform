defprotocol PrismaticAiAlignmentCore.Protocols.AlignmentProtocol do
  @moduledoc """
  Cross-module alignment message protocol.

  Defines how alignment operations communicate between modules, providing
  a unified interface for assessing alignment and querying alignment status
  across heterogeneous adapter implementations.

  Any struct that implements this protocol can participate in alignment
  assessment pipelines regardless of its underlying implementation.

  ## Examples

      defimpl PrismaticAiAlignmentCore.Protocols.AlignmentProtocol, for: MyAdapter do
        def assess(adapter, subject, opts) do
          MyAdapter.assess_alignment(adapter, subject, opts)
        end

        def status(adapter, subject) do
          MyAdapter.get_status(adapter, subject)
        end
      end

  """

  @doc """
  Sends an alignment assessment request for a given subject.

  Returns `{:ok, result}` where `result` is a map containing at minimum
  `:score` and `:confidence` keys. Returns `{:error, reason}` on failure.

  ## Parameters

  - `adapter` - The adapter struct implementing this protocol
  - `subject` - The AI system or component being assessed
  - `opts` - Keyword list of assessment options

  ## Options

  - `:value_system` - Value system to assess against
  - `:timeout` - Assessment timeout in milliseconds
  - `:detail_level` - Level of detail (`:minimal` | `:standard` | `:comprehensive`)

  """
  @spec assess(t(), term(), keyword()) :: {:ok, map()} | {:error, term()}
  def assess(adapter, subject, opts)

  @doc """
  Retrieves the current alignment status for a subject.

  Returns `{:ok, status_map}` with current alignment state including
  score, last assessment timestamp, and any active violations.
  Returns `{:error, reason}` if status cannot be retrieved.

  ## Parameters

  - `adapter` - The adapter struct implementing this protocol
  - `subject` - The AI system or component to query

  """
  @spec status(t(), term()) :: {:ok, map()} | {:error, term()}
  def status(adapter, subject)
end
