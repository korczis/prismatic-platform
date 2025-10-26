defmodule Prismatic.Prompts.Core.Types.Variant do
  @moduledoc """
  Prompt variant for A/B testing and provider-specific tuning.
  """

  @type overlay_type :: :persona | :trait | :modality | :environment | :mode

  @type overlay :: %{
          type: overlay_type(),
          id: String.t(),
          weight: float()
        }

  @type t :: %__MODULE__{
          id: String.t(),
          prompt_id: String.t(),
          name: String.t(),
          description: String.t(),
          params_delta: map(),
          overlays_delta: [overlay()],
          content_delta: String.t(),
          weight: float(),
          created_at: DateTime.t()
        }

  @enforce_keys [:id, :prompt_id, :name]
  defstruct [
    :id,
    :prompt_id,
    :name,
    :description,
    params_delta: %{},
    overlays_delta: [],
    content_delta: "",
    weight: 1.0,
    created_at: nil
  ]
end
