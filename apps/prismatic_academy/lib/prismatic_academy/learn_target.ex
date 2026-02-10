defmodule PrismaticAcademy.LearnTarget do
  @moduledoc """
  Universal learn target model for the Learn/Try system.

  Represents a specific learning target across 8 types with mode resolution,
  availability detection, and AI content generation integration.

  ## Target Types

  - `:glossary` - Term definitions, explanations, related concepts
  - `:case` - Academy case studies with decision scenarios
  - `:lab` - Interactive exercises and code challenges
  - `:prompt` - Prompt engineering tutorials and variations
  - `:api_endpoint` - API usage examples and parameter guides
  - `:concept` - Conceptual frameworks and mental models
  - `:pattern` - Implementation guides and best practices
  - `:algorithm` - Step-by-step breakdowns and complexity analysis

  ## Mode Resolution

  Mode determines which content sources are available:
  - `:auto` - Resolves to best available mode based on content availability
  - `:both` - Academy content + Labs interactive execution
  - `:academy` - Academy content only (no interactive component)
  - `:labs` - Labs interactive execution only (no narrative)

  ## Examples

      iex> target = PrismaticAcademy.LearnTarget.new(:glossary, "bifurkation")
      %PrismaticAcademy.LearnTarget{type: :glossary, slug: "bifurkation", mode: :auto}

      iex> PrismaticAcademy.LearnTarget.resolve_mode(target)
      {:ok, %PrismaticAcademy.LearnTarget{type: :glossary, slug: "bifurkation", mode: :academy}}
  """

  @type target_type ::
          :glossary | :case | :lab | :prompt | :api_endpoint | :concept | :pattern | :algorithm

  @type mode :: :auto | :both | :academy | :labs

  @type t :: %__MODULE__{
          type: target_type(),
          slug: String.t(),
          mode: mode(),
          context: map(),
          metadata: map()
        }

  @enforce_keys [:type, :slug]
  defstruct type: :glossary,
            slug: "",
            mode: :auto,
            context: %{},
            metadata: %{}

  @valid_types [:glossary, :case, :lab, :prompt, :api_endpoint, :concept, :pattern, :algorithm]

  @doc """
  Create a new LearnTarget.

  ## Parameters

  - `type` - One of #{inspect(@valid_types)}
  - `slug` - URL-safe identifier for the target
  - `opts` - Optional keyword list with `:mode`, `:context`, `:metadata`

  ## Examples

      iex> PrismaticAcademy.LearnTarget.new(:glossary, "risk-scoring")
      %PrismaticAcademy.LearnTarget{type: :glossary, slug: "risk-scoring", mode: :auto}

      iex> PrismaticAcademy.LearnTarget.new(:lab, "sql-injection", mode: :labs)
      %PrismaticAcademy.LearnTarget{type: :lab, slug: "sql-injection", mode: :labs}
  """
  @spec new(target_type(), String.t(), keyword()) :: t()
  def new(type, slug, opts \\ []) when type in @valid_types and is_binary(slug) do
    %__MODULE__{
      type: type,
      slug: slug,
      mode: Keyword.get(opts, :mode, :auto),
      context: Keyword.get(opts, :context, %{}),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  @doc """
  Resolve the mode for a target based on content availability.

  When mode is `:auto`, checks which content sources are available
  and resolves to `:both`, `:academy`, or `:labs` accordingly.

  ## Examples

      iex> target = PrismaticAcademy.LearnTarget.new(:glossary, "test")
      iex> {:ok, resolved} = PrismaticAcademy.LearnTarget.resolve_mode(target)
      iex> resolved.mode in [:both, :academy, :labs]
      true
  """
  @spec resolve_mode(t()) :: {:ok, t()} | {:error, :no_content_available}
  def resolve_mode(%__MODULE__{mode: mode} = target) when mode != :auto do
    {:ok, target}
  end

  def resolve_mode(%__MODULE__{type: type, slug: slug} = target) do
    has_academy = has_academy_content?(type, slug)
    has_labs = has_labs_content?(type, slug)

    resolved_mode =
      case {has_academy, has_labs} do
        {true, true} -> :both
        {true, false} -> :academy
        {false, true} -> :labs
        {false, false} -> nil
      end

    case resolved_mode do
      nil -> {:error, :no_content_available}
      mode -> {:ok, %{target | mode: mode}}
    end
  end

  @doc """
  Generate AI-powered content for this target.

  Delegates to `PrismaticAcademy.AIContentGenerator` for dynamic
  content generation based on target type, user level, and format.

  ## Options

  - `:user_level` - `:beginner | :intermediate | :advanced` (default: `:intermediate`)
  - `:format` - `:tutorial | :reference | :interactive | :quick_start` (default: `:tutorial`)
  - `:context` - Additional context map (default: `%{}`)

  ## Examples

      iex> target = PrismaticAcademy.LearnTarget.new(:glossary, "risk-scoring")
      iex> {:ok, content} = PrismaticAcademy.LearnTarget.generate_ai_content(target)
      iex> is_binary(content.title)
      true
  """
  @spec generate_ai_content(t(), keyword()) :: {:ok, map()} | {:error, atom()}
  def generate_ai_content(%__MODULE__{} = target, opts \\ []) do
    user_level = Keyword.get(opts, :user_level, :intermediate)
    format = Keyword.get(opts, :format, :tutorial)
    context = Keyword.get(opts, :context, %{})

    PrismaticAcademy.AIContentGenerator.generate_content(target, user_level, format, context)
  end

  @doc """
  Encode a target to a URL-safe Base64 string for embedding in URLs and attributes.

  ## Examples

      iex> target = PrismaticAcademy.LearnTarget.new(:glossary, "test")
      iex> encoded = PrismaticAcademy.LearnTarget.encode(target)
      iex> is_binary(encoded)
      true
  """
  @spec encode(t()) :: String.t()
  def encode(%__MODULE__{} = target) do
    %{type: target.type, slug: target.slug, mode: target.mode, context: target.context}
    |> Jason.encode!()
    |> Base.url_encode64(padding: false)
  end

  @doc """
  Decode a Base64-encoded target string back to a LearnTarget.

  ## Examples

      iex> target = PrismaticAcademy.LearnTarget.new(:glossary, "test")
      iex> encoded = PrismaticAcademy.LearnTarget.encode(target)
      iex> {:ok, decoded} = PrismaticAcademy.LearnTarget.decode(encoded)
      iex> decoded.slug
      "test"
  """
  @spec decode(String.t()) :: {:ok, t()} | {:error, :invalid_encoding}
  def decode(encoded) when is_binary(encoded) do
    with {:ok, json} <- Base.url_decode64(encoded, padding: false),
         {:ok, data} <- Jason.decode(json),
         {:ok, type} <- parse_type(data["type"]) do
      target = %__MODULE__{
        type: type,
        slug: data["slug"] || "",
        mode: parse_mode(data["mode"]),
        context: data["context"] || %{}
      }

      {:ok, target}
    else
      _ -> {:error, :invalid_encoding}
    end
  end

  @doc """
  Build a URL path for the learn route.

  ## Examples

      iex> target = PrismaticAcademy.LearnTarget.new(:glossary, "risk-scoring")
      iex> PrismaticAcademy.LearnTarget.to_path(target)
      "/learn/glossary/risk-scoring"
  """
  @spec to_path(t()) :: String.t()
  def to_path(%__MODULE__{type: type, slug: slug}) do
    "/learn/#{type}/#{slug}"
  end

  @doc """
  List all valid target types.

  ## Examples

      iex> types = PrismaticAcademy.LearnTarget.valid_types()
      iex> :glossary in types
      true
  """
  @spec valid_types() :: [target_type()]
  def valid_types, do: @valid_types

  # Private helpers

  defp has_academy_content?(type, _slug) do
    type in [:glossary, :case, :concept, :pattern, :algorithm, :prompt]
  end

  defp has_labs_content?(type, _slug) do
    type in [:lab, :case, :api_endpoint, :prompt]
  end

  defp parse_type(type_string) when is_binary(type_string) do
    case String.to_existing_atom(type_string) do
      type when type in @valid_types -> {:ok, type}
      _ -> {:error, :invalid_type}
    end
  rescue
    ArgumentError -> {:error, :invalid_type}
  end

  defp parse_type(_), do: {:error, :invalid_type}

  defp parse_mode("auto"), do: :auto
  defp parse_mode("both"), do: :both
  defp parse_mode("academy"), do: :academy
  defp parse_mode("labs"), do: :labs
  defp parse_mode(_), do: :auto
end
