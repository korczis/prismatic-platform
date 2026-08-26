defmodule Prismatic.Dev.Seed.Event do
  @moduledoc """
  Structured, telemetry-free events for the build-seed layer (E38).

  Every event is one `Logger.info/2` call whose metadata map carries
  `event:` plus flat scalar fields. The metadata never includes source code,
  environment variables, or anything read from the tree — only identifiers
  (keys, shas, paths, counts, durations, reasons).
  """

  require Logger

  @events ~w(cache.publish cache.restore cache.hit cache.miss build.relocate)

  @typedoc "Event name."
  @type name :: String.t()

  @doc "Known event names."
  @spec names() :: [name()]
  def names, do: @events

  @doc """
  Emit `name` with `fields`. Unknown names raise (a typo must not create a
  new event class silently). Returns the metadata map that was logged.
  """
  @spec emit(name(), map() | keyword()) :: map()
  def emit(name, fields) when name in @events do
    metadata =
      fields |> Map.new() |> Map.put(:event, name) |> Map.new(fn {k, v} -> {k, scalar(v)} end)

    Logger.info(name, Map.to_list(metadata))
    metadata
  end

  def emit(name, _fields) do
    raise ArgumentError, "unknown seed event #{inspect(name)}; known: #{Enum.join(@events, ", ")}"
  end

  # Metadata stays flat and printable: atoms, numbers, booleans and strings
  # pass through, everything else is inspected.
  defp scalar(v) when is_binary(v) or is_number(v) or is_boolean(v) or is_atom(v), do: v
  defp scalar(v), do: inspect(v, limit: 20, printable_limit: 200)
end
