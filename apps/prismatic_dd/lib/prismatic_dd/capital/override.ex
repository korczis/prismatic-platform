defmodule PrismaticDd.Capital.Override do
  @moduledoc """
  Append-only human override layer for Capital Executive Frames.

  An override captures a human decision authority's modification
  to an algorithmically generated frame. Overrides never modify
  the base frame in-place — they are layered on top.

  Each override is:
  - Immutable once created (append-only log)
  - Signed by author identity
  - Timestamped with creation time
  - Linked to a specific frame via case_id and inputs_hash
  """

  @type override_field ::
          :recommendation
          | :structural_fragility_score
          | :reputational_instability_score
          | :red_flags
          | :scenarios

  @type t :: %__MODULE__{
          id: String.t(),
          case_id: String.t(),
          inputs_hash: String.t(),
          author: String.t(),
          field: override_field(),
          original_value: term(),
          override_value: term(),
          justification: String.t(),
          created_at: DateTime.t()
        }

  @enforce_keys [
    :id,
    :case_id,
    :inputs_hash,
    :author,
    :field,
    :original_value,
    :override_value,
    :justification,
    :created_at
  ]

  defstruct [
    :id,
    :case_id,
    :inputs_hash,
    :author,
    :field,
    :original_value,
    :override_value,
    :justification,
    :created_at
  ]

  @overridable_fields ~w(recommendation structural_fragility_score reputational_instability_score red_flags scenarios)a

  @doc """
  Returns the list of fields that can be overridden.
  """
  @spec overridable_fields() :: [override_field()]
  def overridable_fields, do: @overridable_fields

  @doc """
  Creates a new override. Validates field is overridable and justification is present.
  """
  @spec new(map()) :: {:ok, t()} | {:error, String.t()}
  def new(attrs) when is_map(attrs) do
    with {:ok, field} <- validate_field(attrs),
         {:ok, justification} <- validate_justification(attrs),
         {:ok, author} <- validate_author(attrs) do
      override = %__MODULE__{
        id: generate_id(),
        case_id: Map.fetch!(attrs, :case_id),
        inputs_hash: Map.fetch!(attrs, :inputs_hash),
        author: author,
        field: field,
        original_value: Map.fetch!(attrs, :original_value),
        override_value: Map.fetch!(attrs, :override_value),
        justification: justification,
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      {:ok, override}
    end
  end

  @doc """
  Serializes an override to a JSON-safe map.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = override) do
    %{
      id: override.id,
      case_id: override.case_id,
      inputs_hash: override.inputs_hash,
      author: override.author,
      field: to_string(override.field),
      original_value: serialize_value(override.original_value),
      override_value: serialize_value(override.override_value),
      justification: override.justification,
      created_at: DateTime.to_iso8601(override.created_at)
    }
  end

  @doc """
  Deserializes a map back to an override struct.
  """
  @spec from_map(map()) :: t()
  def from_map(map) when is_map(map) do
    map = normalize_keys(map)

    %__MODULE__{
      id: map["id"],
      case_id: map["case_id"],
      inputs_hash: map["inputs_hash"],
      author: map["author"],
      field: String.to_existing_atom(map["field"]),
      original_value: map["original_value"],
      override_value: deserialize_value(map["field"], map["override_value"]),
      justification: map["justification"],
      created_at: parse_datetime(map["created_at"])
    }
  end

  defp validate_field(%{field: field}) when field in @overridable_fields, do: {:ok, field}

  defp validate_field(%{field: field}),
    do: {:error, "Field #{inspect(field)} is not overridable. Allowed: #{inspect(@overridable_fields)}"}

  defp validate_field(_), do: {:error, "Field is required"}

  defp validate_justification(%{justification: j}) when is_binary(j) and byte_size(j) >= 10, do: {:ok, j}

  defp validate_justification(%{justification: j}) when is_binary(j),
    do: {:error, "Justification must be at least 10 characters"}

  defp validate_justification(_), do: {:error, "Justification is required"}

  defp validate_author(%{author: a}) when is_binary(a) and byte_size(a) >= 1, do: {:ok, a}
  defp validate_author(_), do: {:error, "Author is required"}

  defp generate_id do
    16
    |> :crypto.strong_rand_bytes()
    |> Base.hex_encode32(case: :lower, padding: false)
    |> String.slice(0, 20)
  end

  defp serialize_value(value) when is_atom(value), do: to_string(value)
  defp serialize_value(value), do: value

  defp deserialize_value("recommendation", value) when is_binary(value), do: String.to_existing_atom(value)

  defp deserialize_value(_, value), do: value

  defp normalize_keys(map) do
    Map.new(map, fn {k, v} -> {to_string(k), v} end)
  end

  defp parse_datetime(dt) when is_binary(dt) do
    case DateTime.from_iso8601(dt) do
      {:ok, parsed, _offset} -> parsed
      _ -> DateTime.truncate(DateTime.utc_now(), :second)
    end
  end

  defp parse_datetime(%DateTime{} = dt), do: dt
end
