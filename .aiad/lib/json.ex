defmodule AIAD.JSON do
  @moduledoc """
  Simple JSON encoder/decoder for AIAD.

  This is a minimal implementation for the indexer.
  In production, use the Jason library.
  """

  @doc """
  Encode Elixir data to JSON string.
  """
  def encode!(data) do
    encode_value(data)
  end

  @doc """
  Decode JSON string to Elixir data.
  """
  def decode(json_string) when is_binary(json_string) do
    try do
      # Try to use Jason if it's loaded
      if Code.ensure_loaded?(Jason) do
        apply(Jason, :decode, [json_string])
      else
        # Fallback to simple decoder
        {:ok, decode_value(String.trim(json_string))}
      end
    rescue
      _ -> {:error, :decode_failed}
    end
  end

  # Simple JSON decoder for JSONL registry files
  defp decode_value("{" <> rest) do
    decode_object(rest, %{})
  end

  defp decode_value("[" <> rest) do
    decode_array(rest, [])
  end

  defp decode_value("\"" <> rest) do
    decode_string(rest, "")
  end

  defp decode_value("true" <> _), do: true
  defp decode_value("false" <> _), do: false
  defp decode_value("null" <> _), do: nil

  defp decode_value(str) do
    # Try to parse as number
    case Integer.parse(str) do
      {num, _} -> num
      :error ->
        case Float.parse(str) do
          {num, _} -> num
          :error -> str
        end
    end
  end

  defp decode_object("}" <> _, acc), do: acc

  defp decode_object(str, acc) do
    str = String.trim_leading(str)

    # Parse key
    case String.split(str, "\"", parts: 3) do
      ["", key, rest] ->
        rest = String.trim_leading(rest)

        # Expect colon
        case rest do
          ":" <> value_str ->
            value_str = String.trim_leading(value_str)

            # Parse value
            {value, remaining} = parse_json_value(value_str)

            remaining = String.trim_leading(remaining)

            # Check for comma or closing brace
            case remaining do
              "," <> rest_str ->
                decode_object(rest_str, Map.put(acc, key, value))

              "}" <> _ ->
                Map.put(acc, key, value)

              _ ->
                decode_object(remaining, Map.put(acc, key, value))
            end

          _ ->
            acc
        end

      _ ->
        acc
    end
  end

  defp decode_array("]" <> _, acc), do: Enum.reverse(acc)

  defp decode_array(str, acc) do
    str = String.trim_leading(str)

    {value, remaining} = parse_json_value(str)

    remaining = String.trim_leading(remaining)

    case remaining do
      "," <> rest ->
        decode_array(rest, [value | acc])

      "]" <> _ ->
        Enum.reverse([value | acc])

      _ ->
        decode_array(remaining, [value | acc])
    end
  end

  defp decode_string("\"" <> rest, acc), do: {acc, rest}

  defp decode_string("\\" <> <<char::8, rest::binary>>, acc) do
    unescaped =
      case char do
        ?n -> "\n"
        ?r -> "\r"
        ?t -> "\t"
        ?\\ -> "\\"
        ?" -> "\""
        _ -> <<char>>
      end

    decode_string(rest, acc <> unescaped)
  end

  defp decode_string(<<char::8, rest::binary>>, acc) do
    decode_string(rest, acc <> <<char>>)
  end

  defp parse_json_value("{" <> rest) do
    obj = decode_object(rest, %{})
    # Find closing brace
    remaining = find_after_closing(rest, "{", "}")
    {obj, remaining}
  end

  defp parse_json_value("[" <> rest) do
    arr = decode_array(rest, [])
    # Find closing bracket
    remaining = find_after_closing(rest, "[", "]")
    {arr, remaining}
  end

  defp parse_json_value("\"" <> rest) do
    decode_string(rest, "")
  end

  defp parse_json_value("true" <> rest), do: {true, rest}
  defp parse_json_value("false" <> rest), do: {false, rest}
  defp parse_json_value("null" <> rest), do: {nil, rest}

  defp parse_json_value(str) do
    # Parse number or until delimiter
    case Regex.run(~r/^(-?\d+\.?\d*)(.*)/, str) do
      [_, num_str, rest] ->
        num =
          if String.contains?(num_str, ".") do
            String.to_float(num_str)
          else
            String.to_integer(num_str)
          end

        {num, rest}

      _ ->
        {nil, str}
    end
  end

  defp find_after_closing(str, open, close) do
    find_after_closing(str, open, close, 1, "")
  end

  defp find_after_closing("", _, _, _, acc), do: acc

  defp find_after_closing(str, open, close, depth, _acc) do
    case str do
      <<^open::binary-size(1), rest::binary>> ->
        find_after_closing(rest, open, close, depth + 1, "")

      <<^close::binary-size(1), rest::binary>> ->
        if depth == 1 do
          rest
        else
          find_after_closing(rest, open, close, depth - 1, "")
        end

      <<_::8, rest::binary>> ->
        find_after_closing(rest, open, close, depth, "")
    end
  end

  defp encode_value(nil), do: "null"
  defp encode_value(true), do: "true"
  defp encode_value(false), do: "false"
  defp encode_value(value) when is_integer(value), do: Integer.to_string(value)
  defp encode_value(value) when is_float(value), do: Float.to_string(value)

  defp encode_value(value) when is_binary(value) do
    escaped =
      value
      |> String.replace("\\", "\\\\")
      |> String.replace("\"", "\\\"")
      |> String.replace("\n", "\\n")
      |> String.replace("\r", "\\r")
      |> String.replace("\t", "\\t")

    "\"#{escaped}\""
  end

  defp encode_value(value) when is_list(value) do
    elements = Enum.map(value, &encode_value/1)
    "[#{Enum.join(elements, ",")}]"
  end

  defp encode_value(%DateTime{} = value) do
    encode_value(DateTime.to_iso8601(value))
  end

  defp encode_value(value) when is_map(value) do
    # Check if it's a struct with __struct__ key
    if Map.has_key?(value, :__struct__) do
      # Convert struct to map, removing __struct__ key
      value
      |> Map.from_struct()
      |> encode_value()
    else
      pairs =
        value
        |> Enum.map(fn {k, v} ->
          key = if is_atom(k), do: Atom.to_string(k), else: k
          "#{encode_value(key)}:#{encode_value(v)}"
        end)

      "{#{Enum.join(pairs, ",")}}"
    end
  end

  defp encode_value(value) when is_atom(value) do
    encode_value(Atom.to_string(value))
  end

  defp encode_value(_value), do: "null"
end
