defmodule Prismatic.StackMode.Frame do
  @moduledoc """
  Immutable frame structure for Stack-Based Conversation Mode.

  Each frame represents exactly one user↔assistant exchange and contains:
  - frame_id: monotonically increasing integer identifier
  - user_summary: 1-2 line summary of user input
  - assistant_summary: 1-3 line summary of assistant response
  - assumptions: list of NEW assumptions introduced in this frame
  - decisions: list of conclusions/commitments reached in this frame
  - bifurcation_markers: list of declared bifurcation points
  - checkpoint_tags: list of checkpoint names referencing this frame
  - created_at: timestamp of frame creation

  ## Frame Immutability Contract

  Frames are treated as IMMUTABLE BY CONTRACT. Once created, a frame's
  core content (user_summary, assistant_summary, assumptions, decisions)
  MUST NOT be modified. The only mutable fields are:
  - checkpoint_tags: can be added via checkpoint operations

  ## Authority Level

  COSMIC CLEARANCE - This module enforces epistemic clarity and
  state isolation as mandated by Stack-Based Conversation Policy.

  ## Examples

      iex> frame = Frame.new(0, "User asked about tests", "Explained testing strategy")
      iex> frame.frame_id
      0
      iex> Frame.immutable?(frame)
      true

  """

  @vsn "1.0.0"

  @type t :: %__MODULE__{
          frame_id: non_neg_integer(),
          user_summary: String.t(),
          assistant_summary: String.t(),
          assumptions: [String.t()],
          decisions: [String.t()],
          bifurcation_markers: [String.t()],
          checkpoint_tags: [String.t()],
          created_at: DateTime.t()
        }

  @enforce_keys [:frame_id, :user_summary, :assistant_summary, :created_at]
  defstruct [
    :frame_id,
    :user_summary,
    :assistant_summary,
    assumptions: [],
    decisions: [],
    bifurcation_markers: [],
    checkpoint_tags: [],
    created_at: nil
  ]

  @doc """
  Creates a new immutable frame with the given parameters.

  ## Parameters

  - `frame_id` - Non-negative integer identifier (monotonically increasing)
  - `user_summary` - 1-2 line summary of user input
  - `assistant_summary` - 1-3 line summary of assistant response
  - `opts` - Optional keyword list with:
    - `:assumptions` - List of new assumptions (default: [])
    - `:decisions` - List of decisions/conclusions (default: [])
    - `:bifurcation_markers` - List of bifurcation points (default: [])

  ## Returns

  - `{:ok, %Frame{}}` on success
  - `{:error, reason}` on validation failure

  ## Examples

      iex> Frame.new(0, "User query", "Assistant response")
      {:ok, %Frame{frame_id: 0, ...}}

      iex> Frame.new(-1, "Query", "Response")
      {:error, :invalid_frame_id}

  """
  @spec new(non_neg_integer(), String.t(), String.t(), keyword()) ::
          {:ok, t()} | {:error, atom()}
  def new(frame_id, user_summary, assistant_summary, opts \\ [])

  def new(frame_id, _user_summary, _assistant_summary, _opts)
      when not is_integer(frame_id) or frame_id < 0 do
    {:error, :invalid_frame_id}
  end

  def new(_frame_id, user_summary, _assistant_summary, _opts)
      when not is_binary(user_summary) or byte_size(user_summary) == 0 do
    {:error, :invalid_user_summary}
  end

  def new(_frame_id, _user_summary, assistant_summary, _opts)
      when not is_binary(assistant_summary) or byte_size(assistant_summary) == 0 do
    {:error, :invalid_assistant_summary}
  end

  def new(frame_id, user_summary, assistant_summary, opts) do
    assumptions = Keyword.get(opts, :assumptions, [])
    decisions = Keyword.get(opts, :decisions, [])
    bifurcation_markers = Keyword.get(opts, :bifurcation_markers, [])

    with :ok <- validate_string_list(assumptions, :invalid_assumptions),
         :ok <- validate_string_list(decisions, :invalid_decisions),
         :ok <- validate_string_list(bifurcation_markers, :invalid_bifurcation_markers) do
      frame = %__MODULE__{
        frame_id: frame_id,
        user_summary: user_summary,
        assistant_summary: assistant_summary,
        assumptions: assumptions,
        decisions: decisions,
        bifurcation_markers: bifurcation_markers,
        checkpoint_tags: [],
        created_at: DateTime.utc_now()
      }

      {:ok, frame}
    end
  end

  @doc """
  Creates a new frame, raising on validation failure.

  Same as `new/4` but raises `ArgumentError` on failure.

  ## Examples

      iex> Frame.new!(0, "Query", "Response")
      %Frame{frame_id: 0, ...}

      iex> Frame.new!(-1, "Query", "Response")
      ** (ArgumentError) invalid_frame_id

  """
  @spec new!(non_neg_integer(), String.t(), String.t(), keyword()) :: t()
  def new!(frame_id, user_summary, assistant_summary, opts \\ []) do
    case new(frame_id, user_summary, assistant_summary, opts) do
      {:ok, frame} -> frame
      {:error, reason} -> raise ArgumentError, to_string(reason)
    end
  end

  @doc """
  Adds a checkpoint tag to a frame.

  This is the ONLY mutation allowed on a frame - adding checkpoint references.
  The frame's content (summaries, assumptions, decisions) remains immutable.

  ## Parameters

  - `frame` - The frame to tag
  - `tag` - The checkpoint name to add

  ## Returns

  - `{:ok, %Frame{}}` with the tag added
  - `{:error, :invalid_tag}` if tag is not a non-empty string
  - `{:error, :tag_exists}` if tag already exists on this frame

  ## Examples

      iex> {:ok, frame} = Frame.new(0, "Query", "Response")
      iex> Frame.add_checkpoint_tag(frame, "milestone-1")
      {:ok, %Frame{checkpoint_tags: ["milestone-1"], ...}}

  """
  @spec add_checkpoint_tag(t(), String.t()) :: {:ok, t()} | {:error, atom()}
  def add_checkpoint_tag(%__MODULE__{} = frame, tag)
      when is_binary(tag) and byte_size(tag) > 0 do
    if tag in frame.checkpoint_tags do
      {:error, :tag_exists}
    else
      {:ok, %{frame | checkpoint_tags: [tag | frame.checkpoint_tags]}}
    end
  end

  def add_checkpoint_tag(%__MODULE__{}, _tag) do
    {:error, :invalid_tag}
  end

  @doc """
  Checks if a frame has a specific checkpoint tag.

  ## Examples

      iex> {:ok, frame} = Frame.new(0, "Query", "Response")
      iex> {:ok, tagged} = Frame.add_checkpoint_tag(frame, "test")
      iex> Frame.has_checkpoint_tag?(tagged, "test")
      true

  """
  @spec has_checkpoint_tag?(t(), String.t()) :: boolean()
  def has_checkpoint_tag?(%__MODULE__{checkpoint_tags: tags}, tag) do
    tag in tags
  end

  @doc """
  Checks if the frame's core content is immutable (always returns true).

  This function exists to document and enforce the immutability contract.
  Frames are immutable by design - their content cannot change after creation.

  ## Examples

      iex> {:ok, frame} = Frame.new(0, "Query", "Response")
      iex> Frame.immutable?(frame)
      true

  """
  @spec immutable?(t()) :: true
  def immutable?(%__MODULE__{}), do: true

  @doc """
  Validates that a frame struct is well-formed.

  ## Returns

  - `:ok` if frame is valid
  - `{:error, reason}` if frame is invalid

  ## Examples

      iex> {:ok, frame} = Frame.new(0, "Query", "Response")
      iex> Frame.validate(frame)
      :ok

  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{} = frame) do
    cond do
      not is_integer(frame.frame_id) or frame.frame_id < 0 ->
        {:error, :invalid_frame_id}

      not is_binary(frame.user_summary) or byte_size(frame.user_summary) == 0 ->
        {:error, :invalid_user_summary}

      not is_binary(frame.assistant_summary) or byte_size(frame.assistant_summary) == 0 ->
        {:error, :invalid_assistant_summary}

      not is_list(frame.assumptions) ->
        {:error, :invalid_assumptions}

      not is_list(frame.decisions) ->
        {:error, :invalid_decisions}

      not is_list(frame.bifurcation_markers) ->
        {:error, :invalid_bifurcation_markers}

      not is_list(frame.checkpoint_tags) ->
        {:error, :invalid_checkpoint_tags}

      true ->
        :ok
    end
  end

  @doc """
  Returns a single-line summary of the frame for /stack command output.

  Format: "Frame {id}: {truncated_user_summary} → {truncated_assistant_summary}"

  ## Examples

      iex> {:ok, frame} = Frame.new(0, "User asked about testing", "Explained ExUnit patterns")
      iex> Frame.summary_line(frame)
      "Frame 0: User asked about testing → Explained ExUnit patterns"

  """
  @spec summary_line(t()) :: String.t()
  def summary_line(%__MODULE__{} = frame) do
    user = truncate(frame.user_summary, 50)
    assistant = truncate(frame.assistant_summary, 50)
    "Frame #{frame.frame_id}: #{user} → #{assistant}"
  end

  @doc """
  Returns full details of the frame for /frame N command output.

  ## Examples

      iex> {:ok, frame} = Frame.new(0, "Query", "Response", assumptions: ["A1"])
      iex> Frame.full_details(frame)
      "Frame ID: 0\\nUser: Query\\nAssistant: Response\\nAssumptions:\\n  - A1\\n..."

  """
  @spec full_details(t()) :: String.t()
  def full_details(%__MODULE__{} = frame) do
    """
    Frame ID: #{frame.frame_id}
    Created: #{DateTime.to_iso8601(frame.created_at)}

    User Summary:
      #{frame.user_summary}

    Assistant Summary:
      #{frame.assistant_summary}

    Assumptions:
    #{format_list(frame.assumptions)}

    Decisions:
    #{format_list(frame.decisions)}

    Bifurcation Markers:
    #{format_list(frame.bifurcation_markers)}

    Checkpoint Tags:
    #{format_list(frame.checkpoint_tags)}
    """
    |> String.trim()
  end

  # Private helpers

  @spec validate_string_list(list(), atom()) :: :ok | {:error, atom()}
  defp validate_string_list(list, error_atom) when is_list(list) do
    if Enum.all?(list, &is_binary/1) do
      :ok
    else
      {:error, error_atom}
    end
  end

  defp validate_string_list(_not_list, error_atom), do: {:error, error_atom}

  @spec truncate(String.t(), pos_integer()) :: String.t()
  defp truncate(string, max_length) when byte_size(string) <= max_length do
    string
  end

  defp truncate(string, max_length) do
    String.slice(string, 0, max_length - 3) <> "..."
  end

  @spec format_list([String.t()]) :: String.t()
  defp format_list([]), do: "  (none)"

  defp format_list(items) do
    items
    |> Enum.map(&"  - #{&1}")
    |> Enum.join("\n")
  end
end
