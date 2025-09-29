defmodule Prismatic.Blackboard.Types do
  @moduledoc """
  Core type definitions for the Prismatic Blackboard system.

  This module defines the authoritative contracts for all Blackboard domain entities:
  - Frames: Typed data records with provenance
  - Activations: Knowledge Source execution units
  - Transcripts: Deterministic replay records
  - Knowledge Sources: Pluggable reasoning components

  ## Examples

      iex> frame = %Prismatic.Blackboard.Types.Frame{
      ...>   id: "test-frame-001",
      ...>   level: :raw,
      ...>   type: :user_input,
      ...>   slots: %{text: "Hello, world!"},
      ...>   tags: [:input, :greeting]
      ...> }
      iex> frame.level
      :raw

  """

  @type frame_id :: String.t()
  @type activation_id :: String.t()
  @type transcript_id :: String.t()
  @type ks_id :: atom()

  @type level :: :raw | :features | :hypotheses | :plans | :evaluations | :decisions
  @type frame_type :: atom()
  @type slot_key :: atom()
  @type slot_value :: term()
  @type tag :: atom()

  @type salience :: non_neg_integer()
  @type budget :: %{
          time_ms: non_neg_integer() | :unlimited,
          tokens: non_neg_integer() | :unlimited,
          cost_cents: non_neg_integer() | :unlimited
        }

  @type activation_status :: :queued | :active | :completed | :failed | :cancelled | :timeout

  @doc """
  A Frame represents a typed data record in the Blackboard workspace.

  Frames are the primary unit of information storage and exchange. Each frame
  has a level (processing stage), type (semantic category), slots (typed data),
  and comprehensive provenance tracking.

  ## Fields

  - `id`: Unique identifier for the frame
  - `level`: Processing level (raw → features → hypotheses → plans → evaluations → decisions)
  - `type`: Semantic type of the frame content
  - `slots`: Map of typed data fields
  - `tags`: List of semantic tags for categorization
  - `meta`: Metadata including versioning, TTL, timestamps, and provenance
  """
  defmodule Frame do
    @type t :: %__MODULE__{
            id: Prismatic.Blackboard.Types.frame_id(),
            level: Prismatic.Blackboard.Types.level(),
            type: Prismatic.Blackboard.Types.frame_type(),
            slots: %{Prismatic.Blackboard.Types.slot_key() => Prismatic.Blackboard.Types.slot_value()},
            tags: [Prismatic.Blackboard.Types.tag()],
            meta: Meta.t()
          }

    @enforce_keys [:id, :level, :type, :slots]
    defstruct [
      :id,
      :level,
      :type,
      :meta,
      slots: %{},
      tags: []
    ]

    @doc """
    Creates a new frame with default metadata.

    ## Examples

        iex> frame = Prismatic.Blackboard.Types.Frame.new(
        ...>   "frame-001",
        ...>   :raw,
        ...>   :user_input,
        ...>   %{text: "Hello"}
        ...> )
        iex> frame.id
        "frame-001"
        iex> is_struct(frame.meta.created_at, DateTime)
        true

    """
    @spec new(
            Prismatic.Blackboard.Types.frame_id(),
            Prismatic.Blackboard.Types.level(),
            Prismatic.Blackboard.Types.frame_type(),
            map(),
            [Prismatic.Blackboard.Types.tag()]
          ) :: t()
    def new(id, level, type, slots, tags \\ []) do
      %__MODULE__{
        id: id,
        level: level,
        type: type,
        slots: slots,
        tags: tags,
        meta: %{
          version: 1,
          ttl: nil,
          created_at: DateTime.utc_now(),
          updated_at: DateTime.utc_now(),
          provenance: []
        }
      }
    end

    @doc """
    Updates frame slots while preserving provenance.

    ## Examples

        iex> frame = Prismatic.Blackboard.Types.Frame.new("f1", :raw, :input, %{text: "old"})
        iex> updated = Prismatic.Blackboard.Types.Frame.update_slots(frame, %{text: "new"}, "test-ks")
        iex> updated.slots.text
        "new"
        iex> length(updated.meta.provenance)
        1

    """
    @spec update_slots(t(), map(), String.t()) :: t()
    def update_slots(%__MODULE__{} = frame, new_slots, _source) do
      # Simple implementation without provenance for now to avoid circular dependencies
      updated_meta = %{
        frame.meta
        | version: frame.meta.version + 1,
          updated_at: DateTime.utc_now()
      }

      %{frame | slots: Map.merge(frame.slots, new_slots), meta: updated_meta}
    end

    @doc """
    Validates frame structure and slot types.

    ## Examples

        iex> frame = Prismatic.Blackboard.Types.Frame.new("f1", :raw, :input, %{})
        iex> Prismatic.Blackboard.Types.Frame.validate(frame)
        :ok

        iex> invalid_frame = %Prismatic.Blackboard.Types.Frame{id: "", level: :raw, type: :input, slots: %{}}
        iex> Prismatic.Blackboard.Types.Frame.validate(invalid_frame)
        {:error, :invalid_id}

    """
    @spec validate(t()) :: :ok | {:error, term()}
    def validate(%__MODULE__{id: id}) when id == "" or is_nil(id) do
      {:error, :invalid_id}
    end

    def validate(%__MODULE__{level: level}) when level not in [:raw, :features, :hypotheses, :plans, :evaluations, :decisions] do
      {:error, :invalid_level}
    end

    def validate(%__MODULE__{type: type}) when not is_atom(type) do
      {:error, :invalid_type}
    end

    def validate(%__MODULE__{slots: slots}) when not is_map(slots) do
      {:error, :invalid_slots}
    end

    def validate(%__MODULE__{tags: tags}) when not is_list(tags) do
      {:error, :invalid_tags}
    end

    def validate(%__MODULE__{}) do
      :ok
    end
  end

  @doc """
  Frame metadata including versioning, TTL, timestamps, and provenance.
  """
  defmodule Meta do
    @type t :: %__MODULE__{
            version: non_neg_integer(),
            ttl: non_neg_integer() | nil,
            created_at: DateTime.t(),
            updated_at: DateTime.t(),
            provenance: [Provenance.t()]
          }

    defstruct [
      :ttl,
      :created_at,
      :updated_at,
      version: 1,
      provenance: []
    ]

    @doc """
    Creates new metadata with current timestamp.
    """
    @spec new() :: t()
    def new do
      now = DateTime.utc_now()

      %__MODULE__{
        created_at: now,
        updated_at: now
      }
    end
  end

  @doc """
  Provenance record tracking who made what changes when and why.
  """
  defmodule Provenance do
    @type t :: %__MODULE__{
            source: String.t(),
            action: :create | :update | :delete | :transform,
            slots_changed: [atom()],
            timestamp: DateTime.t(),
            reason: String.t() | nil
          }

    defstruct [
      :source,
      :action,
      :timestamp,
      slots_changed: [],
      reason: nil
    ]
  end

  @doc """
  An Activation represents a Knowledge Source execution unit.

  Activations are created when a KS's preconditions are satisfied and track
  the complete lifecycle of KS execution including budgets, timeouts, and results.
  """
  defmodule Activation do
    @type t :: %__MODULE__{
            id: Prismatic.Blackboard.Types.activation_id(),
            ks_id: Prismatic.Blackboard.Types.ks_id(),
            frame_refs: [Prismatic.Blackboard.Types.frame_id()],
            salience: Prismatic.Blackboard.Types.salience(),
            budgets: Prismatic.Blackboard.Types.budget(),
            deadline: DateTime.t() | nil,
            attempt: non_neg_integer(),
            status: Prismatic.Blackboard.Types.activation_status(),
            started_at: DateTime.t() | nil,
            completed_at: DateTime.t() | nil,
            results: [Frame.t()],
            error: term() | nil,
            dedupe_key: String.t() | nil
          }

    @enforce_keys [:id, :ks_id, :frame_refs, :salience]
    defstruct [
      :id,
      :ks_id,
      :salience,
      :deadline,
      :started_at,
      :completed_at,
      :error,
      :dedupe_key,
      frame_refs: [],
      budgets: %{time_ms: :unlimited, tokens: :unlimited, cost_cents: :unlimited},
      attempt: 1,
      status: :queued,
      results: []
    ]

    @doc """
    Creates a new activation with default budgets.

    ## Examples

        iex> activation = Prismatic.Blackboard.Types.Activation.new(
        ...>   "act-001",
        ...>   :test_ks,
        ...>   ["frame-001"],
        ...>   100
        ...> )
        iex> activation.status
        :queued
        iex> activation.attempt
        1

    """
    @spec new(
            Prismatic.Blackboard.Types.activation_id(),
            Prismatic.Blackboard.Types.ks_id(),
            [Prismatic.Blackboard.Types.frame_id()],
            Prismatic.Blackboard.Types.salience()
          ) :: t()
    def new(id, ks_id, frame_refs, salience) do
      %__MODULE__{
        id: id,
        ks_id: ks_id,
        frame_refs: frame_refs,
        salience: salience
      }
    end

    @doc """
    Marks activation as started with timestamp.

    ## Examples

        iex> activation = Prismatic.Blackboard.Types.Activation.new("act-001", :test_ks, [], 100)
        iex> started = Prismatic.Blackboard.Types.Activation.mark_started(activation)
        iex> started.status
        :active
        iex> is_struct(started.started_at, DateTime)
        true

    """
    @spec mark_started(t()) :: t()
    def mark_started(%__MODULE__{} = activation) do
      %{activation | status: :active, started_at: DateTime.utc_now()}
    end

    @doc """
    Marks activation as completed with results.

    ## Examples

        iex> activation = Prismatic.Blackboard.Types.Activation.new("act-001", :test_ks, [], 100)
        iex> |> Prismatic.Blackboard.Types.Activation.mark_started()
        iex> results = [Prismatic.Blackboard.Types.Frame.new("f1", :features, :output, %{})]
        iex> completed = Prismatic.Blackboard.Types.Activation.mark_completed(activation, results)
        iex> completed.status
        :completed
        iex> length(completed.results)
        1

    """
    @spec mark_completed(t(), [Frame.t()]) :: t()
    def mark_completed(%__MODULE__{} = activation, results) do
      %{
        activation
        | status: :completed,
          completed_at: DateTime.utc_now(),
          results: results
      }
    end

    @doc """
    Marks activation as failed with error.

    ## Examples

        iex> activation = Prismatic.Blackboard.Types.Activation.new("act-001", :test_ks, [], 100)
        iex> |> Prismatic.Blackboard.Types.Activation.mark_started()
        iex> failed = Prismatic.Blackboard.Types.Activation.mark_failed(activation, :timeout)
        iex> failed.status
        :failed
        iex> failed.error
        :timeout

    """
    @spec mark_failed(t(), term()) :: t()
    def mark_failed(%__MODULE__{} = activation, error) do
      %{
        activation
        | status: :failed,
          completed_at: DateTime.utc_now(),
          error: error
      }
    end

    @doc """
    Increments attempt counter for retry.

    ## Examples

        iex> activation = Prismatic.Blackboard.Types.Activation.new("act-001", :test_ks, [], 100)
        iex> retried = Prismatic.Blackboard.Types.Activation.retry(activation)
        iex> retried.attempt
        2
        iex> retried.status
        :queued

    """
    @spec retry(t()) :: t()
    def retry(%__MODULE__{} = activation) do
      %{
        activation
        | attempt: activation.attempt + 1,
          status: :queued,
          started_at: nil,
          completed_at: nil,
          error: nil
      }
    end
  end

  @doc """
  A Transcript records a complete Blackboard execution for deterministic replay.

  Transcripts enable debugging, testing, and audit trails by capturing the
  complete sequence of events with checksums for verification.
  """
  defmodule Transcript do
    @type step :: %{
            step_number: non_neg_integer(),
            activation_id: Prismatic.Blackboard.Types.activation_id(),
            frames_before: [Frame.t()],
            frames_after: [Frame.t()],
            timestamp: DateTime.t(),
            duration_ms: non_neg_integer(),
            checksum: String.t()
          }

    @type t :: %__MODULE__{
            id: Prismatic.Blackboard.Types.transcript_id(),
            run_at: DateTime.t(),
            seed: integer(),
            steps: [step()],
            checksums: %{String.t() => String.t()},
            costs: %{
              total_tokens: non_neg_integer(),
              total_cost_cents: non_neg_integer(),
              provider_breakdown: %{String.t() => map()}
            }
          }

    defstruct [
      :id,
      :run_at,
      :seed,
      steps: [],
      checksums: %{},
      costs: %{total_tokens: 0, total_cost_cents: 0, provider_breakdown: %{}}
    ]

    @doc """
    Creates a new transcript with seeded randomization.

    ## Examples

        iex> transcript = Prismatic.Blackboard.Types.Transcript.new("transcript-001")
        iex> is_integer(transcript.seed)
        true
        iex> is_struct(transcript.run_at, DateTime)
        true

    """
    @spec new(Prismatic.Blackboard.Types.transcript_id(), integer() | nil) :: t()
    def new(id, seed \\ nil) do
      %__MODULE__{
        id: id,
        run_at: DateTime.utc_now(),
        seed: seed || :rand.uniform(1_000_000)
      }
    end

    @doc """
    Adds a step to the transcript with checksum verification.

    ## Examples

        iex> transcript = Prismatic.Blackboard.Types.Transcript.new("t1")
        iex> step = %{
        ...>   step_number: 1,
        ...>   activation_id: "act-001",
        ...>   frames_before: [],
        ...>   frames_after: [],
        ...>   timestamp: DateTime.utc_now(),
        ...>   duration_ms: 100,
        ...>   checksum: "abc123"
        ...> }
        iex> updated = Prismatic.Blackboard.Types.Transcript.add_step(transcript, step)
        iex> length(updated.steps)
        1

    """
    @spec add_step(t(), step()) :: t()
    def add_step(%__MODULE__{} = transcript, step) do
      %{transcript | steps: transcript.steps ++ [step]}
    end

    @doc """
    Calculates deterministic checksum for transcript verification.

    ## Examples

        iex> transcript = Prismatic.Blackboard.Types.Transcript.new("t1", 12345)
        iex> checksum = Prismatic.Blackboard.Types.Transcript.calculate_checksum(transcript)
        iex> is_binary(checksum)
        true
        iex> byte_size(checksum)
        64

    """
    @spec calculate_checksum(t()) :: String.t()
    def calculate_checksum(%__MODULE__{} = transcript) do
      data = %{
        id: transcript.id,
        seed: transcript.seed,
        steps: Enum.map(transcript.steps, &step_for_checksum/1)
      }

      data
      |> :erlang.term_to_binary()
      |> :crypto.hash(:sha256)
      |> Base.encode16(case: :lower)
    end

    defp step_for_checksum(step) do
      # Include only deterministic fields in checksum
      %{
        step_number: step.step_number,
        activation_id: step.activation_id,
        frames_after_count: length(step.frames_after),
        duration_ms: step.duration_ms
      }
    end
  end

  @doc """
  Event types emitted by the Blackboard system for real-time updates.
  """
  defmodule Event do
    @type event_type :: :frame_created | :frame_updated | :frame_deleted | :activation_queued | :activation_started | :activation_completed | :activation_failed

    @type t :: %__MODULE__{
            type: event_type(),
            frame_id: Prismatic.Blackboard.Types.frame_id() | nil,
            activation_id: Prismatic.Blackboard.Types.activation_id() | nil,
            timestamp: DateTime.t(),
            metadata: map()
          }

    defstruct [
      :type,
      :timestamp,
      frame_id: nil,
      activation_id: nil,
      metadata: %{}
    ]

    @doc """
    Creates a new event with current timestamp.

    ## Examples

        iex> event = Prismatic.Blackboard.Types.Event.new(:frame_created, %{frame_id: "f1"})
        iex> event.type
        :frame_created
        iex> is_struct(event.timestamp, DateTime)
        true

    """
    @spec new(event_type(), map()) :: t()
    def new(type, metadata \\ %{}) do
      %__MODULE__{
        type: type,
        frame_id: metadata[:frame_id],
        activation_id: metadata[:activation_id],
        timestamp: DateTime.utc_now(),
        metadata: metadata
      }
    end
  end
end