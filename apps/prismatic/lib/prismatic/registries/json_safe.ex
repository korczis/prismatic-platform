defmodule Prismatic.Registries.JsonSafe do
  @moduledoc """
  Turns registry results into terms `Jason` can encode.

  Registry results carry values `Jason` has no encoder for: `Decimal` amounts
  (this build of `decimal` implements the standard-library `JSON.Encoder`
  only), error reasons that are tuples (`{:api_error, 500}`), and the
  occasional exception struct. Encoding such a result raised
  `Protocol.UndefinedError`, so a search or report that had already succeeded
  could not be written out.

  The conversion keeps the information:

    * `Decimal` becomes its plain decimal string,
    * a tuple becomes a list of its elements,
    * calendar structs (`Date`, `Time`, `DateTime`, `NaiveDateTime`) are left
      to `Jason`,
    * any other struct, and any pid, reference, port or function, becomes its
      `inspect/1` text.
  """

  @calendar_structs [Date, Time, DateTime, NaiveDateTime]

  @doc """
  Converts `term` recursively into a `Jason`-encodable term.

  ## Examples

      iex> Prismatic.Registries.JsonSafe.convert(%{amount: Decimal.new("20000"), error: {:api_error, 500}})
      %{amount: "20000", error: [:api_error, 500]}

      iex> Prismatic.Registries.JsonSafe.convert([~D[1999-01-07], nil, "text", 1.5])
      [~D[1999-01-07], nil, "text", 1.5]
  """
  @spec convert(term()) :: term()
  def convert(%Decimal{} = decimal), do: Decimal.to_string(decimal, :normal)
  def convert(%struct{} = value) when struct in @calendar_structs, do: value
  def convert(%_struct{} = value), do: inspect(value)

  def convert(map) when is_map(map),
    do: Map.new(map, fn {key, value} -> {key(key), convert(value)} end)

  def convert(list) when is_list(list), do: Enum.map(list, &convert/1)
  def convert(tuple) when is_tuple(tuple), do: tuple |> Tuple.to_list() |> convert()

  def convert(value)
      when is_pid(value) or is_reference(value) or is_port(value) or is_function(value),
      do: inspect(value)

  def convert(value), do: value

  # JSON object keys must be strings; atoms and binaries already qualify.
  defp key(key) when is_atom(key) or is_binary(key), do: key
  defp key(key), do: inspect(key)
end
