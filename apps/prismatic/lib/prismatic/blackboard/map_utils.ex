defmodule Prismatic.Blackboard.MapUtils do
  @moduledoc """
  Small helpers for working with maps that may have either atom or string
  keys for the same logical attribute.

  This pattern shows up across the Blackboard subsystem because external
  callers (LiveViews, controllers, JSON payloads) typically supply
  string-keyed attrs, while internal callers prefer atoms. Rather than
  forcing one side to convert (which loses information or risks atom
  exhaustion via `String.to_atom/1`), we look up the atom key first and
  fall back to its string form.
  """

  @doc """
  Read an attribute under either atom or string key, returning `default`
  when neither is present.

  The key argument MUST be an atom — passing arbitrary strings would defeat
  the safety property of this helper.

  ## Examples

      iex> Prismatic.Blackboard.MapUtils.fetch_attr(%{name: "x"}, :name, nil)
      "x"

      iex> Prismatic.Blackboard.MapUtils.fetch_attr(%{"name" => "x"}, :name, nil)
      "x"

      iex> Prismatic.Blackboard.MapUtils.fetch_attr(%{}, :name, "default")
      "default"

      iex> Prismatic.Blackboard.MapUtils.fetch_attr(%{name: nil, "name" => "x"}, :name, nil)
      "x"
  """
  @spec fetch_attr(map(), atom(), term()) :: term()
  def fetch_attr(map, key, default) when is_atom(key) and is_map(map) do
    case Map.get(map, key) do
      nil -> Map.get(map, Atom.to_string(key), default)
      value -> value
    end
  end
end
