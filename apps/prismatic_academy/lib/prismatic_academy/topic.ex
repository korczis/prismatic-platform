defmodule PrismaticAcademy.Topic do
  @moduledoc """
  Behaviour and macro system for self-registering Academy topics.

  This module provides the foundation for a metaprogramming-driven Academy
  architecture where each topic is implemented as a separate module that
  automatically registers itself during application startup.

  ## Usage

      defmodule PrismaticAcademy.Topics.MyTopic do
        use PrismaticAcademy.Topic

        @topic_config %{
          slug: "my-topic",
          title: "My Learning Topic",
          category: :security,
          difficulty: :intermediate,
          interconnections: %{
            labs: ["lab-1", "lab-2"],
            glossary: ["term-1", "term-2"],
            related_topics: ["related-topic-1"]
          }
        }

        register_topic(@topic_config)

        def content do
          # Topic-specific content implementation
        end
      end

  ## Automatic Registration

  Topics are automatically registered in ETS during application startup,
  providing high-performance access to all content without database queries.

  ## Interconnection System

  Each topic declares its connections to:
  - Labs experiments for hands-on practice
  - Glossary terms for concept definitions
  - Related topics for learning path progression
  - Prerequisites for dependency management
  """

  @type difficulty :: :beginner | :intermediate | :advanced
  @type category :: :osint | :security | :engineering | :ai | :compliance | :formal_methods

  @type topic_config :: %{
          slug: String.t(),
          title: String.t(),
          description: String.t(),
          category: category(),
          difficulty: difficulty(),
          estimated_duration: pos_integer(),
          lab_type: String.t(),
          interconnections: %{
            labs: [String.t()],
            glossary: [String.t()],
            related_topics: [String.t()],
            prerequisites: [String.t()]
          },
          content_sections: [String.t()],
          learning_objectives: [String.t()],
          evidence_types: [String.t()],
          success_criteria: map()
        }

  @type topic_module :: atom()

  @doc """
  Callback for retrieving topic configuration.
  """
  @callback get_config() :: topic_config()

  @doc """
  Callback for retrieving topic content sections.
  """
  @callback get_content() :: map()

  @doc """
  Callback for retrieving learning exercises.
  """
  @callback get_exercises() :: [map()]

  @doc """
  Callback for retrieving interactive components configuration.
  """
  @callback get_interactive_components() :: map()

  @doc """
  Callback for retrieving assessment criteria.
  """
  @callback get_assessments() :: [map()]

  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticAcademy.Topic

      # Import the registration macro
      import PrismaticAcademy.Topic, only: [register_topic: 1]

      # Default implementations (can be overridden)
      def get_exercises, do: []
      def get_interactive_components, do: %{}
      def get_assessments, do: []

      defoverridable get_exercises: 0, get_interactive_components: 0, get_assessments: 0
    end
  end

  @doc """
  Macro for registering a topic in the global registry.

  This macro generates the necessary functions and ensures the topic
  is registered in ETS during module compilation.
  """
  defmacro register_topic(config) do
    quote do
      @topic_config unquote(config)

      def get_config, do: @topic_config

      # Register in the topic registry during compilation
      @after_compile PrismaticAcademy.Topic
    end
  end

  @doc """
  After-compile hook to register topics in ETS.
  """
  def __after_compile__(_env, bytecode) do
    # Extract the module name from bytecode
    {module, _} = :beam_lib.chunks(bytecode, [:attributes])

    case :beam_lib.chunks(bytecode, [:attributes]) do
      {:ok, {_module, [{:attributes, attributes}]}} ->
        # Check if this module has topic configuration
        case Keyword.get(attributes, :topic_config) do
          [config] when is_map(config) ->
            PrismaticAcademy.TopicRegistry.register_topic(module, config)

          _ ->
            :ok
        end

      _ ->
        :ok
    end
  end

  @doc """
  Validates topic configuration during compilation.
  """
  def validate_config(%{slug: slug} = config) when is_binary(slug) do
    required_keys = [:slug, :title, :description, :category, :difficulty]

    missing_keys =
      required_keys
      |> Enum.filter(&(not Map.has_key?(config, &1)))

    case missing_keys do
      [] -> :ok
      keys -> {:error, {:missing_keys, keys}}
    end
  end

  def validate_config(_config) do
    {:error, :invalid_config}
  end

  @doc """
  Helper to determine if a topic matches search criteria.
  """
  def matches_search?(topic_config, query) when is_binary(query) and query != "" do
    searchable_text =
      [
        topic_config.title,
        topic_config.description,
        Atom.to_string(topic_config.category),
        Atom.to_string(topic_config.difficulty)
      ]
      |> Enum.join(" ")
      |> String.downcase()

    query_lower = String.downcase(query)
    String.contains?(searchable_text, query_lower)
  end

  def matches_search?(_topic_config, _query), do: true

  @doc """
  Helper to determine if a topic matches filter criteria.
  """
  def matches_filters?(topic_config, filters) do
    Enum.all?(filters, fn
      {:category, :all} ->
        true

      {:category, category} ->
        topic_config.category == category

      {:difficulty, :all} ->
        true

      {:difficulty, difficulty} ->
        topic_config.difficulty == difficulty

      {:duration_range, :all} ->
        true

      {:duration_range, :short} ->
        topic_config.estimated_duration < 60

      {:duration_range, :medium} ->
        topic_config.estimated_duration >= 60 and topic_config.estimated_duration <= 120

      {:duration_range, :long} ->
        topic_config.estimated_duration > 120

      {_key, _value} ->
        true
    end)
  end

  @doc """
  Helper to sort topics by specified criteria.
  """
  def sort_topics(topics, sort_by, sort_order) do
    sorted =
      case sort_by do
        :title ->
          Enum.sort_by(topics, fn {_module, config} -> config.title end)

        :difficulty ->
          Enum.sort_by(topics, fn {_module, config} -> difficulty_order(config.difficulty) end)

        :duration ->
          Enum.sort_by(topics, fn {_module, config} -> config.estimated_duration end)

        :category ->
          Enum.sort_by(topics, fn {_module, config} -> Atom.to_string(config.category) end)

        _ ->
          topics
      end

    case sort_order do
      :desc -> Enum.reverse(sorted)
      _ -> sorted
    end
  end

  defp difficulty_order(:beginner), do: 1
  defp difficulty_order(:intermediate), do: 2
  defp difficulty_order(:advanced), do: 3
end
