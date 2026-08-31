defmodule Prismatic.Milestones.Attrs do
  @moduledoc """
  Key-agnostic, atom-safe accessors for milestone specification input.

  Specifications arrive from YAML/JSON (string keys) or from Elixir callers
  (atom keys). These helpers read either shape and coerce values into the
  bounded vocabularies the planning plane understands. Unbounded input is
  never turned into atoms: enumerations are resolved by lookup against an
  explicit allow-list, so an unknown value surfaces as `{:error, value}` for
  the validator to report instead of leaking into the atom table.
  """

  @typedoc "Result of coercing a value into a bounded enumeration."
  @type enum_result :: {:ok, atom()} | {:error, term()}

  @doc """
  Reads `key` from `map`, accepting the atom key or its string form.

  ## Examples

      iex> Prismatic.Milestones.Attrs.get(%{"title" => "x"}, :title)
      "x"
      iex> Prismatic.Milestones.Attrs.get(%{title: "y"}, :title)
      "y"
      iex> Prismatic.Milestones.Attrs.get(%{}, :title, "default")
      "default"
      iex> Prismatic.Milestones.Attrs.get(nil, :title, :none)
      :none

  """
  @spec get(term(), atom(), term()) :: term()
  def get(map, key, default \\ nil)

  def get(map, key, default) when is_map(map) and is_atom(key) do
    case Map.fetch(map, key) do
      {:ok, value} -> value
      :error -> Map.get(map, Atom.to_string(key), default)
    end
  end

  def get(_not_a_map, _key, default), do: default

  @doc """
  Resolves `value` against the `allowed` atoms without creating atoms.

  `nil` yields `{:ok, default}`. Strings are matched by their atom's text.

  ## Examples

      iex> Prismatic.Milestones.Attrs.enum("high", [:low, :high], :low)
      {:ok, :high}
      iex> Prismatic.Milestones.Attrs.enum(nil, [:low, :high], :low)
      {:ok, :low}
      iex> Prismatic.Milestones.Attrs.enum("extreme", [:low, :high], :low)
      {:error, "extreme"}
      iex> Prismatic.Milestones.Attrs.enum(:low, [:low, :high], :high)
      {:ok, :low}

  """
  @spec enum(term(), [atom()], atom() | nil) :: enum_result()
  def enum(nil, _allowed, default), do: {:ok, default}

  def enum(value, allowed, _default) when is_atom(value) do
    if value in allowed, do: {:ok, value}, else: {:error, value}
  end

  def enum(value, allowed, _default) when is_binary(value) do
    normalized = value |> String.trim() |> String.downcase()

    case Enum.find(allowed, &(Atom.to_string(&1) == normalized)) do
      nil -> {:error, value}
      atom -> {:ok, atom}
    end
  end

  def enum(value, _allowed, _default), do: {:error, value}

  @doc """
  Coerces `value` into a trimmed string, or returns `default` for `nil`.

  ## Examples

      iex> Prismatic.Milestones.Attrs.string("  hello ", nil)
      "hello"
      iex> Prismatic.Milestones.Attrs.string(nil, "d")
      "d"
      iex> Prismatic.Milestones.Attrs.string(42, nil)
      "42"

  """
  @spec string(term(), String.t() | nil) :: String.t() | nil
  def string(nil, default), do: default
  def string(value, _default) when is_binary(value), do: String.trim(value)
  def string(value, _default) when is_atom(value), do: Atom.to_string(value)
  def string(value, _default) when is_number(value), do: to_string(value)
  def string(value, _default), do: inspect(value)

  @doc """
  Coerces `value` into a list of trimmed, non-empty strings.

  ## Examples

      iex> Prismatic.Milestones.Attrs.string_list(["a", " b ", "", nil])
      ["a", "b"]
      iex> Prismatic.Milestones.Attrs.string_list("solo")
      ["solo"]
      iex> Prismatic.Milestones.Attrs.string_list(nil)
      []

  """
  @spec string_list(term()) :: [String.t()]
  def string_list(nil), do: []

  def string_list(list) when is_list(list) do
    list
    |> Enum.map(&string(&1, nil))
    |> Enum.reject(&(is_nil(&1) or &1 == ""))
  end

  def string_list(single), do: string_list([single])

  @doc """
  Returns `value` when it is a map, otherwise an empty map.

  ## Examples

      iex> Prismatic.Milestones.Attrs.map(%{a: 1})
      %{a: 1}
      iex> Prismatic.Milestones.Attrs.map("nope")
      %{}

  """
  @spec map(term()) :: map()
  def map(value) when is_map(value), do: value
  def map(_value), do: %{}

  @doc """
  Returns `value` as a list: lists pass through, `nil` becomes `[]`, and a
  scalar becomes a one-element list.

  ## Examples

      iex> Prismatic.Milestones.Attrs.list([1, 2])
      [1, 2]
      iex> Prismatic.Milestones.Attrs.list(nil)
      []
      iex> Prismatic.Milestones.Attrs.list(%{k: 1})
      [%{k: 1}]

  """
  @spec list(term()) :: list()
  def list(value) when is_list(value), do: value
  def list(nil), do: []
  def list(value), do: [value]

  @doc """
  Coerces an integer-like value; non-integers yield `{:error, value}`.

  ## Examples

      iex> Prismatic.Milestones.Attrs.integer(3, 1)
      {:ok, 3}
      iex> Prismatic.Milestones.Attrs.integer("12", 1)
      {:ok, 12}
      iex> Prismatic.Milestones.Attrs.integer(nil, 1)
      {:ok, 1}
      iex> Prismatic.Milestones.Attrs.integer("many", 1)
      {:error, "many"}

  """
  @spec integer(term(), integer() | nil) :: {:ok, integer() | nil} | {:error, term()}
  def integer(nil, default), do: {:ok, default}
  def integer(value, _default) when is_integer(value), do: {:ok, value}

  def integer(value, _default) when is_binary(value) do
    case Integer.parse(String.trim(value)) do
      {int, ""} -> {:ok, int}
      _ -> {:error, value}
    end
  end

  def integer(value, _default), do: {:error, value}

  @doc """
  Parses an ISO-8601 date (`Date.t()` passes through); invalid input yields
  `{:error, value}`.

  ## Examples

      iex> Prismatic.Milestones.Attrs.date("2026-09-15")
      {:ok, ~D[2026-09-15]}
      iex> Prismatic.Milestones.Attrs.date(nil)
      {:ok, nil}
      iex> Prismatic.Milestones.Attrs.date("tomorrow")
      {:error, "tomorrow"}

  """
  @spec date(term()) :: {:ok, Date.t() | nil} | {:error, term()}
  def date(nil), do: {:ok, nil}
  def date(%Date{} = date), do: {:ok, date}

  def date(value) when is_binary(value) do
    case Date.from_iso8601(String.trim(value)) do
      {:ok, date} -> {:ok, date}
      {:error, _reason} -> {:error, value}
    end
  end

  def date(value), do: {:error, value}
end
