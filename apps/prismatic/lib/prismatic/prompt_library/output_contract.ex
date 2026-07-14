defmodule Prismatic.PromptLibrary.OutputContract do
  @moduledoc """
  Validation of raw LLM output against a version's `output_contract` (Phase 2).

  A contract is one of:

      nil                                          # no contract — anything goes
      %{"type" => "plain_text"}
      %{"type" => "json_object"}
      %{"type" => "json_schema", "schema" => %{...}, "strict" => boolean}

  `validate/2` returns `{:ok, validated}` (the raw string for text contracts,
  the decoded term for JSON contracts) or
  `{:error, %Prismatic.PromptLibrary.Error{code: :output_contract_error}}`.

  This module only validates/rejects — it does NOT attempt the optional bounded
  "repair" pass (that is deliberately out of scope for Phase 2). It never raises:
  a malformed contract, unparseable output, or invalid JSON Schema all come back
  as an `:output_contract_error`.

  Error `message` values are short and fixed; the (bounded, ~200 char) output
  snippet and structured context live in `details`, never in `message`.
  """

  alias Prismatic.PromptLibrary.Error

  @snippet_limit 200

  @doc """
  Validates `raw_text` against `contract`.
  """
  @spec validate(map() | nil, String.t()) :: {:ok, term()} | {:error, Error.t()}
  def validate(contract, raw_text)

  def validate(nil, raw_text) when is_binary(raw_text), do: {:ok, raw_text}

  def validate(%{"type" => "plain_text"}, raw_text) when is_binary(raw_text), do: {:ok, raw_text}

  def validate(%{"type" => "json_object"}, raw_text) when is_binary(raw_text) do
    case Jason.decode(raw_text) do
      {:ok, decoded} ->
        {:ok, decoded}

      {:error, error} ->
        {:error,
         contract_error("output is not valid JSON", raw_text, error, %{
           reason: decode_reason(error)
         })}
    end
  end

  def validate(%{"type" => "json_schema", "schema" => schema} = contract, raw_text)
      when is_map(schema) and is_binary(raw_text) do
    case Jason.decode(raw_text) do
      {:ok, decoded} ->
        validate_against_schema(schema, decoded, raw_text, contract)

      {:error, error} ->
        {:error,
         contract_error("output is not valid JSON", raw_text, error, %{
           reason: decode_reason(error)
         })}
    end
  end

  def validate(%{"type" => "json_schema"}, raw_text) when is_binary(raw_text) do
    {:error,
     contract_error(
       "malformed json_schema contract: missing or invalid \"schema\"",
       raw_text,
       nil,
       %{
         type: "json_schema"
       }
     )}
  end

  def validate(%{"type" => other}, raw_text) when is_binary(raw_text) do
    {:error,
     contract_error("unknown output contract type: #{inspect(other)}", raw_text, nil, %{
       type: other
     })}
  end

  def validate(contract, raw_text) when is_map(contract) and is_binary(raw_text) do
    {:error, contract_error("malformed output contract (missing \"type\")", raw_text, nil, %{})}
  end

  def validate(_contract, raw_text) when not is_binary(raw_text) do
    {:error, Error.new(:output_contract_error, "raw output must be a string")}
  end

  # --- json_schema path ---

  defp validate_against_schema(schema, decoded, raw_text, _contract) do
    case resolve_schema(schema) do
      {:ok, resolved} ->
        case ExJsonSchema.Validator.validate(resolved, decoded) do
          :ok ->
            {:ok, decoded}

          {:error, errors} ->
            {:error,
             contract_error("output does not conform to the JSON schema", raw_text, errors, %{
               schema_errors: format_schema_errors(errors)
             })}
        end

      {:error, error} ->
        {:error,
         contract_error("invalid JSON schema in output contract", raw_text, error, %{
           reason: Exception.message(error)
         })}
    end
  end

  defp resolve_schema(schema) do
    {:ok, ExJsonSchema.Schema.resolve(schema)}
  rescue
    error in [ExJsonSchema.Schema.InvalidSchemaError] -> {:error, error}
  end

  defp format_schema_errors(errors) when is_list(errors) do
    Enum.map(errors, fn
      {message, path} -> %{message: to_string(message), path: to_string(path)}
      other -> %{message: inspect(other), path: nil}
    end)
  end

  defp format_schema_errors(other), do: [%{message: inspect(other), path: nil}]

  # --- helpers ---

  defp decode_reason(%Jason.DecodeError{} = error), do: Exception.message(error)
  defp decode_reason(other), do: inspect(other)

  defp contract_error(message, raw_text, cause, extra_details) do
    details = Map.put(extra_details, :snippet, snippet(raw_text))
    Error.new(:output_contract_error, message, details: details, cause: cause)
  end

  defp snippet(raw_text) when is_binary(raw_text), do: String.slice(raw_text, 0, @snippet_limit)
  defp snippet(_raw_text), do: nil
end
