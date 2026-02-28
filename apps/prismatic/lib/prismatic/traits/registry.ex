defmodule Prismatic.Traits.Registry do
  @moduledoc """
  DSL for defining traits and composite traits.

  Provides a declarative way to define behavioral traits with their properties,
  constraints, and relationships. Traits defined here can be seeded into the
  database for use by agents and societies.

  ## Usage

      use Prismatic.Traits.Registry

      deftrait :empathy,
        type: :social,
        name: "Empathy",
        description: "Ability to understand and share feelings of others",
        default: 0.6,
        constraints: %{min: 0.0, max: 1.0, step: 0.05},
        tags: ["prosocial", "emotional"]

      defcomposite :rapport,
        name: "Rapport Building",
        description: "Overall ability to build positive relationships",
        weights: %{empathy: 0.4, openness: 0.35, trust: 0.25}

  ## Built-in Traits

  The registry includes 40+ predefined traits across 4 categories:
  - Cognitive (15 traits)
  - Social (12 traits)
  - Operational (10 traits)
  - Risk (8 traits)
  """

  @doc """
  Defines a new trait.

  ## Options

  - `:type` - Trait category (:cognitive, :social, :operational, :risk, :meta)
  - `:name` - Display name
  - `:description` - Detailed description
  - `:default` - Default strength value (0.0-1.0)
  - `:constraints` - Value constraints map
  - `:tags` - List of tags for categorization
  - `:metadata` - Additional metadata
  """
  defmacro deftrait(slug, opts) do
    quote do
      @traits {unquote(slug), unquote(opts)}
    end
  end

  @doc """
  Defines a composite trait calculated from multiple base traits.

  ## Options

  - `:name` - Display name
  - `:description` - Detailed description
  - `:weights` - Map of trait slugs to weights (must sum to 1.0)
  - `:formula` - Optional custom formula (alternative to weights)
  """
  defmacro defcomposite(slug, opts) do
    quote do
      @composites {unquote(slug), unquote(opts)}
    end
  end

  defmacro __using__(_opts) do
    quote do
      import Prismatic.Traits.Registry

      Module.register_attribute(__MODULE__, :traits, accumulate: true)
      Module.register_attribute(__MODULE__, :composites, accumulate: true)

      @before_compile Prismatic.Traits.Registry
    end
  end

  defmacro __before_compile__(_env) do
    quote do
      def all_traits, do: @traits |> Enum.reverse()
      def all_composites, do: @composites |> Enum.reverse()

      @spec get_trait(term()) :: {:ok, term()} | {:error, term()}
      def get_trait(slug) do
        Enum.find(all_traits(), fn {s, _opts} -> s == slug end)
      end

      @spec get_composite(term()) :: {:ok, term()} | {:error, term()}
      def get_composite(slug) do
        Enum.find(all_composites(), fn {s, _opts} -> s == slug end)
      end
    end
  end
end
