defmodule Prismatic.Prompts.Core.Types do
  @moduledoc """
  Core types and schemas for the Prismatic Prompt Library.

  Defines the fundamental data structures used throughout the prompt system:
  - Prompts with parameters, fragments, and overlays
  - Variants for A/B testing and provider-specific tuning
  - Fragments for reusable prompt components
  - Versions for immutable prompt history
  - Metadata following TOML front-matter standards

  ## Examples

      iex> prompt = %Prismatic.Prompts.Core.Types.Prompt{
      ...>   id: "test-prompt",
      ...>   title: "Test Prompt",
      ...>   params: %{"name" => %{type: :string, required: true}}
      ...> }
      iex> prompt.id
      "test-prompt"

  """

  @typedoc "Prompt parameter type"
  @type param_type :: :string | :integer | :float | :boolean | :enum | :list | :map

  @typedoc "Prompt parameter constraint"
  @type param_constraint :: %{
          optional(:regex) => Regex.t(),
          optional(:min) => number(),
          optional(:max) => number(),
          optional(:enum_values) => [term()],
          optional(:custom_validator) => function()
        }

  @typedoc "Prompt parameter definition"
  @type param_def :: %{
          type: param_type(),
          required: boolean(),
          default: term(),
          description: String.t(),
          constraints: param_constraint()
        }

  @typedoc "Prompt overlay types for composition"
  @type overlay_type :: :persona | :trait | :modality | :environment | :mode

  @typedoc "Prompt overlay definition"
  @type overlay :: %{
          type: overlay_type(),
          id: String.t(),
          weight: float()
        }

  @typedoc "Prompt constraint types"
  @type constraint_type :: :safety | :policy | :style | :length | :custom

  @typedoc "Prompt constraint definition"
  @type constraint :: %{
          type: constraint_type(),
          rule: String.t(),
          severity: :error | :warning | :info,
          message: String.t()
        }

  @typedoc "Fragment reference in prompt"
  @type fragment_ref :: %{
          id: String.t(),
          order: integer(),
          params: map()
        }

  #  The following modules have been extracted to separate files to avoid cyclic dependencies:
  #  - Prismatic.Prompts.Core.Types.Prompt
  #  - Prismatic.Prompts.Core.Types.Version
  #  - Prismatic.Prompts.Core.Types.Fragment
  #  - Prismatic.Prompts.Core.Types.Variant
  #  - Prismatic.Prompts.Core.Types.Overlay
  #  - Prismatic.Prompts.Core.Types.Audit
end
