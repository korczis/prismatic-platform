defmodule Prismatic.Blackboard.Store.Composite do
  @moduledoc """
  Composite store: writes go to the durable backend (`primary`); reads can be
  served by either backend with optional fallback. v1 implementation simply
  delegates to the primary store but reports `:store_unavailable` on
  exceptions, so callers can degrade gracefully.

  Wire it via:

      config :prismatic, :blackboard_store, Prismatic.Blackboard.Store.Composite
      config :prismatic, :blackboard_composite,
        primary: Prismatic.Blackboard.Store.Ecto,
        fallback: Prismatic.Blackboard.Store.ETS
  """

  @behaviour Prismatic.Blackboard.Store

  require Logger

  alias Prismatic.Blackboard.Telemetry

  @default_primary Prismatic.Blackboard.Store.Ecto
  @default_fallback nil

  Enum.each(
    [
      {:create_board, 1},
      {:get_board, 1},
      {:list_boards, 2},
      {:update_board, 2},
      {:append_entry, 2},
      {:update_entry, 3},
      {:resolve_entry, 3},
      {:get_entry, 2},
      {:list_entries, 3},
      {:find_entry_by_idempotency, 2},
      {:append_event, 2},
      {:list_events, 3},
      {:last_event_sequence, 1},
      {:create_snapshot, 2},
      {:latest_snapshot, 1}
    ],
    fn {fun, arity} ->
      args = Macro.generate_arguments(arity, __MODULE__)

      def unquote(fun)(unquote_splicing(args)) do
        delegate(unquote(fun), [unquote_splicing(args)])
      end
    end
  )

  defp delegate(fun, args) do
    primary =
      Application.get_env(:prismatic, :blackboard_composite, [])[:primary] || @default_primary

    fallback =
      Application.get_env(:prismatic, :blackboard_composite, [])[:fallback] || @default_fallback

    try do
      apply(primary, fun, args)
    rescue
      error ->
        Telemetry.store_error(%{count: 1}, %{operation: fun, reason: inspect(error.__struct__)})

        Logger.warning(
          "[blackboard.store.composite] primary #{inspect(primary)} raised on #{fun}: " <>
            Exception.format(:error, error, __STACKTRACE__)
        )

        case fun do
          read
          when read in [
                 :get_board,
                 :list_boards,
                 :get_entry,
                 :list_entries,
                 :list_events,
                 :latest_snapshot,
                 :last_event_sequence,
                 :find_entry_by_idempotency
               ] ->
            if fallback do
              try do
                apply(fallback, fun, args)
              rescue
                _ -> {:error, :store_unavailable}
              end
            else
              {:error, :store_unavailable}
            end

          _write ->
            {:error, :store_unavailable}
        end
    end
  end
end
