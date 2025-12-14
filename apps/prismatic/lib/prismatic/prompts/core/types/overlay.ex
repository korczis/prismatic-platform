defmodule Prismatic.Prompts.Core.Types.Overlay do
  @moduledoc """
  Prompt overlay for theme-based modifications and A/B testing.
  """

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          description: String.t(),
          base_prompt_id: String.t(),
          modifications: map(),
          status: :active | :inactive | :testing,
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          metadata: map()
        }

  @enforce_keys [:id, :name, :base_prompt_id, :modifications]
  defstruct [
    :id,
    :name,
    :description,
    :base_prompt_id,
    :modifications,
    status: :active,
    created_at: nil,
    updated_at: nil,
    metadata: %{}
  ]

  @spec validate(term()) :: term()
  def validate(%__MODULE__{} = overlay) do
    errors = []

    errors =
      if String.length(overlay.id || "") == 0 do
        ["ID cannot be empty" | errors]
      else
        errors
      end

    errors =
      if String.length(overlay.name || "") == 0 do
        ["Name cannot be empty" | errors]
      else
        errors
      end

    errors =
      if String.length(overlay.base_prompt_id || "") == 0 do
        ["Base prompt ID cannot be empty" | errors]
      else
        errors
      end

    errors =
      if map_size(overlay.modifications || %{}) == 0 do
        ["Modifications cannot be empty" | errors]
      else
        errors
      end

    case errors do
      [] -> {:ok, overlay}
      _ -> {:error, Enum.reverse(errors)}
    end
  end
end
