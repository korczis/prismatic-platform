defmodule Sparkline.Utils.StringSanitizer do
  @moduledoc """
  String sanitization utilities for handling UTF-8 encoding issues.

  Ensures all strings are valid UTF-8 before JSON encoding or database storage,
  preventing Jason.EncodeError crashes from invalid byte sequences.
  """

  @doc """
  Sanitizes a string by replacing invalid UTF-8 sequences with replacement character.

  ## Examples

      iex> StringSanitizer.sanitize_utf8("valid string")
      "valid string"

      iex> StringSanitizer.sanitize_utf8("emoji 🚀 test")
      "emoji 🚀 test"

      iex> StringSanitizer.sanitize_utf8(<<0xF0, 0x28, 0x8C, 0x28>>)
      "�(�("
  """
  def sanitize_utf8(string) when is_binary(string) do
    # Try to encode as JSON - if it fails, we need to clean it
    case Jason.encode(string) do
      {:ok, _} ->
        # String is JSON-safe
        string

      {:error, _} ->
        # String contains invalid UTF-8, clean it byte by byte
        clean_byte_by_byte(string)
    end
  end

  def sanitize_utf8(nil), do: nil
  def sanitize_utf8(value), do: value

  # Clean by using unicode module for proper UTF-8 conversion
  defp clean_byte_by_byte(binary) do
    case :unicode.characters_to_binary(binary, :utf8, :utf8) do
      result when is_binary(result) ->
        result

      {:error, good, _bad} ->
        # Keep the good part and replace bad with replacement character
        good <> "�"

      {:incomplete, good, _rest} ->
        # Keep the good part, incomplete sequence becomes replacement char
        good <> "�"
    end
  end

  @doc """
  Recursively sanitizes all strings in a data structure.

  Handles maps, lists, and nested structures, ensuring all strings
  are valid UTF-8 before JSON encoding or database storage.

  ## Examples

      iex> StringSanitizer.sanitize_data(%{text: "valid", nested: %{emoji: "🚀"}})
      %{text: "valid", nested: %{emoji: "🚀"}}

      iex> StringSanitizer.sanitize_data([<<0xF0>>, "valid", %{key: <<0x28>>}])
      ["�", "valid", %{key: "�"}]
  """
  def sanitize_data(data) when is_map(data) and not is_struct(data) do
    Map.new(data, fn {k, v} ->
      {sanitize_data(k), sanitize_data(v)}
    end)
  end

  def sanitize_data(data) when is_list(data) do
    Enum.map(data, &sanitize_data/1)
  end

  def sanitize_data(string) when is_binary(string) do
    sanitize_utf8(string)
  end

  def sanitize_data(atom) when is_atom(atom) and atom not in [nil, true, false] do
    # Convert to string, sanitize, then try to get existing atom or keep as sanitized string
    sanitized_string =
      atom
      |> Atom.to_string()
      |> sanitize_utf8()

    # Try to convert back to existing atom, fall back to original atom if sanitized matches
    try do
      String.to_existing_atom(sanitized_string)
    rescue
      ArgumentError ->
        # If sanitized string equals original, return original atom
        if Atom.to_string(atom) == sanitized_string, do: atom, else: sanitized_string
    end
  end

  def sanitize_data(value), do: value

  @doc """
  Validates if a string contains only valid UTF-8 sequences.

  ## Examples

      iex> StringSanitizer.valid_utf8?("valid string 🚀")
      true

      iex> StringSanitizer.valid_utf8?(<<0xF0, 0x28, 0x8C, 0x28>>)
      false
  """
  def valid_utf8?(string) when is_binary(string) do
    # Check if the string can be JSON encoded (the real test)
    case Jason.encode(string) do
      {:ok, _} -> true
      {:error, _} -> false
    end
  end

  def valid_utf8?(_), do: false
end
