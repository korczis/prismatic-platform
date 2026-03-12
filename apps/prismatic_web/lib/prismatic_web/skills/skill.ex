defmodule PrismaticWeb.Skills.Skill do
  @moduledoc """
  Behaviour for defining platform operational skills with automatic registration.

  Skills are self-registering components that encapsulate operational knowledge
  and procedures. Each skill defines its capabilities, dependencies, and execution interface.

  ## Usage

      defmodule MySkill do
        use PrismaticWeb.Skills.Skill,
          category: :core,
          authority_level: :cosmic,
          usage_frequency: 0.85

        def name, do: "My Awesome Skill"
        def description, do: "Performs awesome operations with excellence"
        def dependencies, do: ["other-skill", "foundation-skill"]

        def execute(params) do
          # Implementation
          {:ok, %{result: "success", data: params}}
        end
      end
  """

  @type category :: :core | :specialized | :foundation
  @type authority_level :: :cosmic | :enterprise | :technical | :foundation
  @type execution_result :: {:ok, map()} | {:error, String.t()}

  @doc """
  Returns the human-readable name of the skill.
  """
  @callback name() :: String.t()

  @doc """
  Returns a description of what the skill accomplishes.
  """
  @callback description() :: String.t()

  @doc """
  Returns the category this skill belongs to.
  """
  @callback category() :: category()

  @doc """
  Returns the authority level required to execute this skill.
  """
  @callback authority_level() :: authority_level()

  @doc """
  Returns the usage frequency (0.0-1.0) based on session analysis.
  """
  @callback usage_frequency() :: float()

  @doc """
  Returns a list of skill slugs this skill depends on.
  """
  @callback dependencies() :: [String.t()]

  @doc """
  Executes the skill with given parameters.
  """
  @callback execute(params :: map()) :: execution_result()

  @doc """
  Returns patterns and examples for this skill.
  """
  @callback patterns() :: [map()]

  @doc """
  Returns key commands associated with this skill.
  """
  @callback commands() :: [map()]

  @doc """
  Returns the skill slug (filename without extension).
  """
  @callback slug() :: String.t()

  @optional_callbacks [patterns: 0, commands: 0]

  defmacro __using__(opts) do
    quote do
      @behaviour PrismaticWeb.Skills.Skill

      # Extract configuration from options
      @skill_config Keyword.merge(
                      [
                        category: :foundation,
                        authority_level: :technical,
                        usage_frequency: 0.1
                      ],
                      unquote(opts)
                    )

      # Auto-register skill after compilation
      @after_compile {PrismaticWeb.Skills.SkillRegistry, :register_skill}

      # Default implementations
      def category, do: @skill_config[:category]
      def authority_level, do: @skill_config[:authority_level]
      def usage_frequency, do: @skill_config[:usage_frequency]
      def dependencies, do: []
      def patterns, do: []
      def commands, do: []
      def slug, do: __MODULE__ |> Module.split() |> List.last() |> Macro.underscore()

      # Allow overriding defaults
      defoverridable category: 0,
                     authority_level: 0,
                     usage_frequency: 0,
                     dependencies: 0,
                     patterns: 0,
                     commands: 0,
                     slug: 0
    end
  end

  @doc """
  Converts authority level to display text.
  """
  def authority_text(:cosmic), do: "COSMIC CLEARANCE"
  def authority_text(:enterprise), do: "ENTERPRISE"
  def authority_text(:technical), do: "TECHNICAL"
  def authority_text(:foundation), do: "FOUNDATION"

  @doc """
  Converts category to display text.
  """
  def category_text(:core), do: "Core"
  def category_text(:specialized), do: "Specialized"
  def category_text(:foundation), do: "Foundation"

  @doc """
  Returns CSS classes for authority level styling.
  """
  def authority_classes(:cosmic), do: "bg-purple-900 text-purple-200 border-purple-700"
  def authority_classes(:enterprise), do: "bg-blue-900 text-blue-200 border-blue-700"
  def authority_classes(:technical), do: "bg-green-900 text-green-200 border-green-700"
  def authority_classes(:foundation), do: "bg-gray-900 text-gray-200 border-gray-700"

  @doc """
  Returns CSS classes for category styling.
  """
  def category_classes(:core), do: "bg-indigo-900 text-indigo-200 border-indigo-700"
  def category_classes(:specialized), do: "bg-amber-900 text-amber-200 border-amber-700"
  def category_classes(:foundation), do: "bg-gray-900 text-gray-200 border-gray-700"
end
