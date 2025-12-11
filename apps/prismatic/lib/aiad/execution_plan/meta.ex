defmodule AIAD.ExecutionPlan.Meta do
  @moduledoc """
  Execution Plan metadata structure.

  Contains plan identification and creation information.
  """

  @derive {Jason.Encoder, only: [:plan_id, :source, :created_at, :created_by]}

  defstruct [
    :plan_id,
    :source,
    :created_at,
    :created_by
  ]

  @type t :: %__MODULE__{
          plan_id: String.t(),
          source: String.t(),
          created_at: String.t(),
          created_by: String.t()
        }

  @doc """
  Create a new meta structure from attributes.
  """
  def new(attrs) when is_map(attrs) do
    meta = %__MODULE__{
      plan_id: get_plan_id(attrs),
      source: attrs["source"] || "conversation",
      created_at: attrs["created_at"] || DateTime.utc_now() |> DateTime.to_iso8601(),
      created_by: attrs["created_by"] || "aiad"
    }

    {:ok, meta}
  end

  defp get_plan_id(%{"plan_id" => plan_id}) when is_binary(plan_id) and byte_size(plan_id) > 0,
    do: plan_id

  defp get_plan_id(_), do: generate_plan_id()

  @doc """
  Validate meta structure.
  """
  def validate(%__MODULE__{} = meta) do
    with :ok <- validate_plan_id(meta.plan_id),
         :ok <- validate_source(meta.source),
         :ok <- validate_created_at(meta.created_at),
         :ok <- validate_created_by(meta.created_by) do
      :ok
    end
  end

  # Private functions

  defp generate_plan_id do
    "plan-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp validate_plan_id(plan_id) when is_binary(plan_id) and byte_size(plan_id) > 0, do: :ok
  defp validate_plan_id(_), do: {:error, "plan_id must be a non-empty string"}

  defp validate_source(source) when source in ["conversation", "template", "manual", "automated"],
    do: :ok

  defp validate_source(_),
    do: {:error, "source must be one of: conversation, template, manual, automated"}

  defp validate_created_at(created_at) when is_binary(created_at) do
    case DateTime.from_iso8601(created_at) do
      {:ok, _, _} -> :ok
      _ -> {:error, "created_at must be a valid ISO8601 datetime string"}
    end
  end

  defp validate_created_at(_), do: {:error, "created_at must be a string"}

  defp validate_created_by(created_by) when is_binary(created_by) and byte_size(created_by) > 0,
    do: :ok

  defp validate_created_by(_), do: {:error, "created_by must be a non-empty string"}
end
