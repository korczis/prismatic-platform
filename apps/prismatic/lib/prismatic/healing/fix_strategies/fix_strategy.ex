defmodule Prismatic.Healing.FixStrategies.FixStrategy do
  @moduledoc """
  Behaviour for implementing automatic code fix strategies.

  Each fix strategy must implement:
  - `can_fix?/1` - Determine if this strategy can fix the warning
  - `fix/1` - Apply the fix to the source code
  - `verify_fix/1` - Verify the fix was successful
  """

  @type warning :: %{
          id: String.t() | nil,
          message: String.t(),
          category: atom(),
          source_file: String.t() | nil,
          source_line: integer() | nil,
          source_function: String.t() | nil,
          module: atom() | nil,
          metadata: map()
        }

  @type fix_result ::
          {:ok, :fixed, changes :: map()}
          | {:ok, :no_fix_needed}
          | {:error, reason :: term()}

  @type verify_result :: :ok | {:error, reason :: term()}

  @doc """
  Determines if this strategy can fix the given warning.
  """
  @callback can_fix?(warning :: warning()) :: boolean()

  @doc """
  Applies the fix to the source code.
  Returns changes made for commit message generation.
  """
  @callback fix(warning :: warning()) :: fix_result()

  @doc """
  Verifies that the fix was successful.
  Called after applying the fix.
  """
  @callback verify_fix(warning :: warning()) :: verify_result()

  @doc """
  Returns a human-readable description of the fix strategy.
  """
  @callback description() :: String.t()

  @optional_callbacks [verify_fix: 1, description: 0]
end
