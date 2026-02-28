defmodule Prismatic.Prompts.Core.Types.Fragment do
  @moduledoc """
  Reusable prompt fragment with optional parameter scope.
  """

  @type param_type :: :string | :integer | :float | :boolean | :enum | :list | :map

  @type param_constraint :: %{
          optional(:regex) => Regex.t(),
          optional(:min) => number(),
          optional(:max) => number(),
          optional(:enum_values) => [term()],
          optional(:custom_validator) => function()
        }

  @type param_def :: %{
          type: param_type(),
          required: boolean(),
          default: term(),
          description: String.t(),
          constraints: param_constraint()
        }

  @type t :: %__MODULE__{
          id: String.t(),
          title: String.t(),
          description: String.t(),
          tags: [String.t()],
          params: %{String.t() => param_def()},
          content: String.t(),
          created_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @enforce_keys [:id, :title, :content]
  defstruct [
    :id,
    :title,
    :description,
    :content,
    tags: [],
    params: %{},
    created_at: nil,
    updated_at: nil
  ]
end
