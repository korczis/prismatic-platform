# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticOsintCore.Hypothesis.DSL do
  @moduledoc """
  Parser and encoder for Hypothesis DSL format.

  ## DSL Format

  ```
  H{id=H-001,type=existence,subject=domain#example.com}:
    resolves(domain#example.com)?
    "Is this domain alive now?"
    @tenant=t1,case=c42,ttl=7d
  ```

  ## Grammar

  - `H{...}:` - Hypothesis header with key=value pairs
  - Predicate line ending with `?` - The testable claim
  - Quoted string - Human-readable description
  - `@key=value,...` - Metadata annotations

  ## Parsing

  The parser is intentionally strict. Invalid DSL should fail loudly.
  """

  alias PrismaticOsintCore.Hypothesis

  @type parse_result :: {:ok, Hypothesis.t()} | {:error, String.t()}

  @doc """
  Parse DSL string into a Hypothesis struct.

  ## Example

      iex> DSL.parse(\"""
      ...> H{type=existence,subject=domain#example.com}:
      ...>   resolves(domain#example.com)?
      ...>   "Is this domain alive now?"
      ...>   @tenant=t1,case=c42,ttl=7d
      ...> \""")
      {:ok, %Hypothesis{...}}
  """
  @spec parse(String.t()) :: parse_result()
  def parse(dsl) when is_binary(dsl) do
    dsl
    |> String.trim()
    |> parse_header()
    |> parse_body()
    |> build_hypothesis()
  rescue
    e in [
      RuntimeError,
      ArgumentError,
      FunctionClauseError,
      MatchError,
      KeyError,
      Regex.CompileError,
      ErlangError
    ] ->
      {:error, "Parse error: #{Exception.message(e)}"}
  end

  @doc """
  Encode a Hypothesis struct back to DSL format.

  ## Example

      iex> hypothesis = Hypothesis.new(:existence, "domain#example.com", tenant_id: "t1", case_id: "c42")
      iex> DSL.encode(hypothesis)
      "H{id=H-...,type=existence,subject=domain#example.com}:\\n  ...\\n  @tenant=t1,case=c42"
  """
  @spec encode(Hypothesis.t()) :: String.t()
  def encode(%Hypothesis{} = h) do
    header = encode_header(h)
    predicate = if h.predicate, do: "  #{h.predicate}", else: nil
    description = if h.description, do: "  \"#{h.description}\"", else: nil
    annotations = encode_annotations(h)

    [header, predicate, description, annotations]
    |> Enum.reject(&is_nil/1)
    |> Enum.join("\n")
  end

  @doc """
  Validate DSL syntax without building a hypothesis.
  """
  @spec validate(String.t()) :: :ok | {:error, String.t()}
  def validate(dsl) when is_binary(dsl) do
    case parse(dsl) do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  # Private: Parse header

  defp parse_header(dsl) do
    case Regex.run(~r/^H\{([^}]+)\}:(.*)$/s, dsl) do
      [_, header_content, body] ->
        attrs = parse_header_attrs(header_content)
        {:ok, attrs, String.trim(body)}

      nil ->
        {:error, "Invalid DSL format: missing H{...}: header"}
    end
  end

  defp parse_header_attrs(content) do
    content
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&parse_key_value/1)
    |> Enum.into(%{})
  end

  defp parse_key_value(pair) do
    case String.split(pair, "=", parts: 2) do
      [key, value] -> {String.trim(key), String.trim(value)}
      _ -> raise "Invalid key=value pair: #{pair}"
    end
  end

  # Private: Parse body

  defp parse_body({:error, _} = error), do: error

  defp parse_body({:ok, attrs, body}) do
    lines = String.split(body, "\n") |> Enum.map(&String.trim/1) |> Enum.reject(&(&1 == ""))

    {predicate, description, annotations} = extract_body_parts(lines)

    merged_attrs =
      attrs
      |> Map.merge(annotations)
      |> Map.put("predicate", predicate)
      |> Map.put("description", description)

    {:ok, merged_attrs}
  end

  defp extract_body_parts(lines) do
    predicate = Enum.find(lines, fn l -> String.ends_with?(l, "?") end)
    description = Enum.find(lines, fn l -> String.starts_with?(l, "\"") end) |> extract_quoted()
    annotation_line = Enum.find(lines, fn l -> String.starts_with?(l, "@") end)
    annotations = if annotation_line, do: parse_annotations(annotation_line), else: %{}

    {predicate, description, annotations}
  end

  defp extract_quoted(nil), do: nil

  defp extract_quoted(quoted) do
    case Regex.run(~r/^"(.+)"$/, quoted) do
      [_, content] -> content
      nil -> nil
    end
  end

  defp parse_annotations(line) do
    line
    |> String.trim_leading("@")
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&parse_key_value/1)
    |> Enum.into(%{})
  end

  # Private: Build hypothesis

  defp build_hypothesis({:error, _} = error), do: error

  defp build_hypothesis({:ok, attrs}) do
    type = parse_type(Map.get(attrs, "type"))
    subject = Map.get(attrs, "subject")
    tenant_id = Map.get(attrs, "tenant")
    case_id = Map.get(attrs, "case")

    cond do
      is_nil(type) ->
        {:error, "Missing or invalid 'type' attribute"}

      is_nil(subject) ->
        {:error, "Missing 'subject' attribute"}

      is_nil(tenant_id) ->
        {:error, "Missing 'tenant' annotation"}

      is_nil(case_id) ->
        {:error, "Missing 'case' annotation"}

      true ->
        opts = [
          tenant_id: tenant_id,
          case_id: case_id,
          predicate: Map.get(attrs, "predicate"),
          description: Map.get(attrs, "description")
        ]

        opts = add_ttl_opts(opts, attrs)

        {:ok, Hypothesis.new(type, subject, opts)}
    end
  end

  defp parse_type("existence"), do: :existence
  defp parse_type("identity"), do: :identity
  defp parse_type("relation"), do: :relation
  defp parse_type("control"), do: :control
  defp parse_type("behavior"), do: :behavior
  defp parse_type("risk"), do: :risk
  defp parse_type(_), do: nil

  defp add_ttl_opts(opts, attrs) do
    case Map.get(attrs, "ttl") do
      nil ->
        opts

      ttl_str ->
        case Regex.run(~r/^(\d+)([dhms])$/, ttl_str) do
          [_, num, "d"] -> Keyword.put(opts, :ttl_days, String.to_integer(num))
          [_, num, "h"] -> Keyword.put(opts, :ttl_hours, String.to_integer(num))
          [_, num, "m"] -> Keyword.put(opts, :ttl_seconds, String.to_integer(num) * 60)
          [_, num, "s"] -> Keyword.put(opts, :ttl_seconds, String.to_integer(num))
          _ -> opts
        end
    end
  end

  # Private: Encode

  defp encode_header(%Hypothesis{} = h) do
    parts = [
      "id=#{h.id}",
      "type=#{h.type}",
      "subject=#{h.subject}"
    ]

    "H{#{Enum.join(parts, ",")}}:"
  end

  defp encode_annotations(%Hypothesis{} = h) do
    parts = [
      "tenant=#{h.tenant_id}",
      "case=#{h.case_id}"
    ]

    parts =
      if h.ttl_seconds do
        parts ++ ["ttl=#{encode_ttl(h.ttl_seconds)}"]
      else
        parts
      end

    "  @#{Enum.join(parts, ",")}"
  end

  defp encode_ttl(seconds) when seconds >= 86_400, do: "#{div(seconds, 86_400)}d"
  defp encode_ttl(seconds) when seconds >= 3_600, do: "#{div(seconds, 3_600)}h"
  defp encode_ttl(seconds) when seconds >= 60, do: "#{div(seconds, 60)}m"
  defp encode_ttl(seconds), do: "#{seconds}s"
end
