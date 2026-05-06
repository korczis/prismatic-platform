defmodule Prismatic.Blackboard.Store do
  @moduledoc """
  Behaviour contract for Blackboard persistence backends.

  Implementations must be transactional with respect to entry/event pairs:
  appending an entry must atomically commit the corresponding `:entry_appended`
  event and bump the parent board's `last_event_sequence`. The Ecto store
  uses `Repo.transaction/2`; the ETS store uses a single in-process critical
  section.

  All callback returns use `{:ok, value}` / `{:error, reason}` tuples.
  Domain types (Board, Entry, Event, Snapshot) are exposed; raw schema rows
  are an implementation detail.
  """

  alias Prismatic.Blackboard.{Board, Entry, Event, Snapshot}

  @type list_meta :: %{
          has_more: boolean(),
          next_cursor: String.t() | nil,
          total: non_neg_integer() | nil
        }

  @callback create_board(map()) :: {:ok, Board.t(), Event.t()} | {:error, term()}
  @callback get_board(Ecto.UUID.t()) :: {:ok, Board.t()} | {:error, :not_found}
  @callback list_boards(map(), keyword()) :: {:ok, [Board.t()], list_meta()}
  @callback update_board(Ecto.UUID.t(), map()) :: {:ok, Board.t()} | {:error, term()}

  @callback append_entry(Ecto.UUID.t(), map()) ::
              {:ok, Entry.t(), Event.t()} | {:error, term()}
  @callback update_entry(Ecto.UUID.t(), Ecto.UUID.t(), map()) ::
              {:ok, Entry.t(), Event.t()} | {:error, term()}
  @callback resolve_entry(Ecto.UUID.t(), Ecto.UUID.t(), map()) ::
              {:ok, Entry.t(), Event.t()} | {:error, term()}
  @callback get_entry(Ecto.UUID.t(), Ecto.UUID.t()) :: {:ok, Entry.t()} | {:error, :not_found}
  @callback list_entries(Ecto.UUID.t(), map(), keyword()) ::
              {:ok, [Entry.t()], list_meta()}
  @callback find_entry_by_idempotency(Ecto.UUID.t(), String.t()) ::
              {:ok, Entry.t()} | {:error, :not_found}

  @callback append_event(Ecto.UUID.t(), map()) :: {:ok, Event.t()} | {:error, term()}
  @callback list_events(Ecto.UUID.t(), map(), keyword()) ::
              {:ok, [Event.t()], list_meta()}
  @callback last_event_sequence(Ecto.UUID.t()) :: {:ok, non_neg_integer()} | {:error, :not_found}

  @callback create_snapshot(Ecto.UUID.t(), map()) :: {:ok, Snapshot.t()} | {:error, term()}
  @callback latest_snapshot(Ecto.UUID.t()) :: {:ok, Snapshot.t() | nil} | {:error, :not_found}

  @doc "Returns the configured store implementation, defaulting to `Prismatic.Blackboard.Store.Ecto`."
  @spec impl() :: module()
  def impl do
    Application.get_env(:prismatic, :blackboard_store, Prismatic.Blackboard.Store.Ecto)
  end
end
