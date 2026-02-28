defmodule PrismaticApi.Plugs.Serializer do
  @moduledoc """
  Deep conversion of Elixir values to JSON-safe data structures.

  Handles:
  - Structs -> maps (drops __meta__, __struct__)
  - Pids -> inspect() string representation
  - DateTime -> ISO8601 strings
  - Atoms -> strings
  - References, ports, functions -> inspect() strings
  - Tuples -> lists
  - Preserves JSON-compatible primitives (strings, numbers, booleans, nil)
  """

  @doc """
  Serialize any Elixir term to JSON-safe data.

  ## Examples

      iex> serialize(%User{name: "Alice", __meta__: %{}})
      %{"name" => "Alice"}

      iex> serialize(DateTime.utc_now())
      "2026-01-31T12:00:00Z"

      iex> serialize(self())
      "#PID<0.123.0>"

      iex> serialize(:ok)
      "ok"

  """
  @spec serialize(term()) :: term()
  def serialize(value) when is_struct(value, DateTime) do
    DateTime.to_iso8601(value)
  end

  def serialize(value) when is_struct(value, NaiveDateTime) do
    NaiveDateTime.to_iso8601(value)
  end

  def serialize(value) when is_struct(value, Date) do
    Date.to_iso8601(value)
  end

  def serialize(value) when is_struct(value, Time) do
    Time.to_iso8601(value)
  end

  def serialize(value) when is_struct(value, URI) do
    URI.to_string(value)
  end

  def serialize(%{__struct__: _} = value) do
    value
    |> Map.from_struct()
    |> drop_internal_fields()
    |> serialize()
  end

  def serialize(value) when is_map(value) do
    value
    |> Enum.map(fn {k, v} -> {serialize_key(k), serialize(v)} end)
    |> Map.new()
  end

  def serialize(value) when is_list(value) do
    if Keyword.keyword?(value) and value != [] do
      # Convert keyword list to map
      value
      |> Enum.map(fn {k, v} -> {Atom.to_string(k), serialize(v)} end)
      |> Map.new()
    else
      Enum.map(value, &serialize/1)
    end
  end

  def serialize(value) when is_tuple(value) do
    value
    |> Tuple.to_list()
    |> Enum.map(&serialize/1)
  end

  def serialize(value) when is_atom(value) and value in [true, false, nil] do
    value
  end

  def serialize(value) when is_atom(value) do
    Atom.to_string(value)
  end

  def serialize(value) when is_pid(value) do
    inspect(value)
  end

  def serialize(value) when is_reference(value) do
    inspect(value)
  end

  def serialize(value) when is_port(value) do
    inspect(value)
  end

  def serialize(value) when is_function(value) do
    inspect(value)
  end

  def serialize(value) when is_binary(value) do
    if String.valid?(value) do
      value
    else
      Base.encode64(value)
    end
  end

  def serialize(value) when is_number(value), do: value

  def serialize(value), do: inspect(value)

  @doc """
  Serialize a result from a function call, normalizing common patterns.

  ## Return Value Handling

  - `{:ok, result}` -> `%{ok: true, data: serialize(result)}`
  - `:ok` -> `%{ok: true}`
  - `{:error, reason}` -> `{:error, serialize(reason)}`
  - Other values -> serialize directly

  """
  @spec serialize_result(term()) :: term()
  def serialize_result({:ok, value}) do
    {:ok, serialize(value)}
  end

  def serialize_result(:ok) do
    {:ok, %{status: "ok"}}
  end

  def serialize_result({:error, reason}) do
    {:error, serialize(reason)}
  end

  def serialize_result(value) when is_list(value) or is_map(value) or is_binary(value) do
    {:ok, serialize(value)}
  end

  def serialize_result(value) when is_number(value) or is_boolean(value) do
    {:ok, value}
  end

  def serialize_result(value) when is_atom(value) do
    {:ok, Atom.to_string(value)}
  end

  def serialize_result(value) do
    {:ok, serialize(value)}
  end

  # Private helpers

  defp drop_internal_fields(map) do
    map
    |> Map.drop([:__meta__, :__struct__])
    |> Enum.reject(fn {k, _v} ->
      key_str = if is_atom(k), do: Atom.to_string(k), else: to_string(k)
      String.starts_with?(key_str, "__")
    end)
    |> Map.new()
  end

  defp serialize_key(key) when is_atom(key), do: Atom.to_string(key)
  defp serialize_key(key) when is_binary(key), do: key
  defp serialize_key(key), do: inspect(key)
end
