defmodule PrismaticNabla.Levels.LevelBehaviour do
  @moduledoc """
  Behaviour definition for NABLA-Infinity processing levels.

  Each level in the NABLA framework must implement this behaviour to ensure
  consistent interface across all processing stages.

  ## Level Contract

  - `level/0` - Return the level number
  - `name/0` - Return the level name
  - `description/0` - Return the level description
  - `process/2` - Main processing function for the level
  - `validate_input/1` - Validate input before processing
  """

  alias PrismaticNabla.Types.EpistemicState

  @type input :: term()
  @type output :: term()
  @type context :: map()
  @type level_result :: {:ok, output()} | {:error, term()}

  @doc """
  Return the level number for this processor.
  Level 0 is raw perception, increasing numbers represent higher
  cognitive abstraction.
  """
  @callback level() :: non_neg_integer() | :infinity

  @doc """
  Return the human-readable name for this level.
  """
  @callback name() :: String.t()

  @doc """
  Return a description of what this level does.
  """
  @callback description() :: String.t()

  @doc """
  Process input at this level.

  ## Parameters
  - `input` - The input data to process
  - `context` - Additional context for processing

  ## Returns
  - `{:ok, output}` on success
  - `{:error, reason}` on failure
  """
  @callback process(input(), context()) :: level_result()

  @doc """
  Validate input before processing.

  ## Parameters
  - `input` - The input data to validate

  ## Returns
  - `:ok` if valid
  - `{:error, reason}` if invalid
  """
  @callback validate_input(input()) :: :ok | {:error, term()}

  @doc """
  Optional callback for level-specific initialization.
  """
  @callback init_level(keyword()) :: {:ok, term()} | {:error, term()}

  @doc """
  Optional callback for epistemic state transformation.
  """
  @callback transform_epistemic_state(EpistemicState.t(), input()) :: EpistemicState.t()

  @optional_callbacks [init_level: 1, transform_epistemic_state: 2, validate_input: 1]

  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticNabla.Levels.LevelBehaviour

      # Default implementations for optional callbacks
      @impl true
      def init_level(_opts), do: {:ok, %{}}

      @impl true
      def transform_epistemic_state(state, _input), do: state

      defoverridable [init_level: 1, transform_epistemic_state: 2]
    end
  end
end
