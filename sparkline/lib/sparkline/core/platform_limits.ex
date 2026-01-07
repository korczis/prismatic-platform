defmodule Sparkline.Core.PlatformLimits do
  @moduledoc """
  Single source of truth for all platform character limits and media constraints.
  Centralizes platform-specific requirements to ensure consistency across the entire system.

  ## Design Principles

  1. **Single Source of Truth**: All platform limits defined in ONE place
  2. **Consistent Verdicts**: Exactly ONE verdict per platform
  3. **Clear Aliases**: Platform aliases (twitter -> x) resolved consistently
  4. **Comprehensive Constraints**: Characters, media, hashtags, all in one place

  ## Platform Support

  - X/Twitter: 280 chars, 4 images, 1 video
  - LinkedIn: 3000 chars, 9 images, 1 video
  - Instagram: 2200 chars, 30 hashtags, 10 images
  - TikTok: 2200 chars, 100 hashtags, 1 video
  - Facebook: 63206 chars, 10 hashtags, unlimited media
  """

  # The SINGLE source of truth for all platform limits
  @platform_limits %{
    x: %{
      characters: 280,
      images: 4,
      videos: 1,
      hashtags: 3,
      media_recommended: true,
      optimal_length: {50, 150},
      formats_to_avoid: ["excessive hashtags (>3)", "long unbroken text"]
    },
    linkedin: %{
      characters: 3000,
      images: 9,
      videos: 1,
      hashtags: 5,
      professional_tone: true,
      optimal_length: {200, 1000},
      formats_to_avoid: ["excessive emojis", "all caps", "memes"]
    },
    instagram: %{
      characters: 2200,
      hashtags: 30,
      images: 10,
      videos: 1,
      media_required: true,
      optimal_length: {100, 500},
      formats_to_avoid: ["text-only posts", "low quality images"]
    },
    tiktok: %{
      characters: 2200,
      hashtags: 100,
      videos: 1,
      video_required: true,
      optimal_length: {50, 150},
      formats_to_avoid: ["horizontal video", "no audio"]
    },
    # threads removed - use facebook instead (backward compatibility via aliases)
    facebook: %{
      characters: 63206,
      images: :unlimited,
      videos: :unlimited,
      hashtags: 10,
      media_recommended: true,
      optimal_length: {100, 500},
      formats_to_avoid: ["excessive hashtags", "clickbait"]
    }
  }

  # Platform aliases for backward compatibility
  @platform_aliases %{
    "twitter" => :x,
    "x" => :x,
    "linkedin" => :linkedin,
    "instagram" => :instagram,
    "tiktok" => :tiktok,
    # DEPRECATED: threads now maps to facebook
    "threads" => :facebook,
    "facebook" => :facebook,
    "fb" => :facebook
  }

  @type platform :: :x | :linkedin | :instagram | :tiktok | :threads | :facebook
  @type limit_type :: :characters | :images | :videos | :hashtags

  @doc """
  Normalizes platform names to canonical form.
  IMPORTANT: "threads" is deprecated and maps to "facebook"

  ## Examples

      iex> PlatformLimits.normalize_platform("threads")
      "facebook"

      iex> PlatformLimits.normalize_platform("facebook")
      "facebook"

      iex> PlatformLimits.normalize_platform("twitter")
      "x"
  """
  @spec normalize_platform(String.t() | atom()) :: String.t() | atom()
  def normalize_platform(platform) when is_binary(platform) do
    case String.downcase(platform) do
      "threads" ->
        # Log telemetry for deprecated usage
        require Logger
        Logger.warning("Platform 'threads' is deprecated, using 'facebook' instead")
        "facebook"

      other ->
        # Use existing alias resolution
        case Map.get(@platform_aliases, other) do
          nil -> other
          aliased -> Atom.to_string(aliased)
        end
    end
  end

  def normalize_platform(platform) when is_atom(platform) do
    case platform do
      :threads ->
        require Logger
        Logger.warning("Platform :threads is deprecated, using :facebook instead")
        :facebook

      other ->
        other
    end
  end

  @doc """
  Get all limits for a platform.

  ## Examples

      iex> PlatformLimits.get_limits("twitter")
      %{characters: 280, images: 4, videos: 1, ...}

      iex> PlatformLimits.get_limits(:x)
      %{characters: 280, images: 4, videos: 1, ...}

      iex> PlatformLimits.get_limits("unknown")
      nil
  """
  @spec get_limits(String.t() | atom()) :: map() | nil
  def get_limits(platform) when is_binary(platform) do
    platform
    |> String.downcase()
    |> resolve_platform_alias()
    |> get_limits()
  end

  def get_limits(platform) when is_atom(platform) do
    Map.get(@platform_limits, platform)
  end

  @doc """
  Get character limit for a platform.

  ## Examples

      iex> PlatformLimits.get_character_limit("twitter")
      280

      iex> PlatformLimits.get_character_limit(:linkedin)
      3000

      iex> PlatformLimits.get_character_limit("unknown")
      5000  # Default fallback
  """
  @spec get_character_limit(String.t() | atom()) :: integer()
  def get_character_limit(platform) do
    case get_limits(platform) do
      %{characters: limit} -> limit
      # Safe default for unknown platforms
      nil -> 5000
    end
  end

  @doc """
  Get specific limit for a platform.

  ## Examples

      iex> PlatformLimits.get_limit("instagram", :hashtags)
      30

      iex> PlatformLimits.get_limit(:tiktok, :videos)
      1
  """
  @spec get_limit(String.t() | atom(), limit_type()) :: integer() | atom() | nil
  def get_limit(platform, limit_type) do
    case get_limits(platform) do
      nil -> nil
      limits -> Map.get(limits, limit_type)
    end
  end

  @doc """
  Check if content exceeds platform character limit.

  ## Examples

      iex> PlatformLimits.exceeds_limit?("twitter", "short text")
      false

      iex> PlatformLimits.exceeds_limit?("twitter", String.duplicate("a", 281))
      true
  """
  @spec exceeds_limit?(String.t() | atom(), String.t()) :: boolean()
  def exceeds_limit?(platform, content) when is_binary(content) do
    limit = get_character_limit(platform)
    String.length(content) > limit
  end

  @doc """
  Get optimal content length range for a platform.

  ## Examples

      iex> PlatformLimits.get_optimal_length(:x)
      {50, 150}

      iex> PlatformLimits.get_optimal_length("linkedin")
      {200, 1000}
  """
  @spec get_optimal_length(String.t() | atom()) :: {integer(), integer()} | nil
  def get_optimal_length(platform) do
    case get_limits(platform) do
      %{optimal_length: range} -> range
      _ -> nil
    end
  end

  @doc """
  Check if content is within optimal length for platform.

  ## Examples

      iex> PlatformLimits.is_optimal_length?(:x, "Perfect tweet length")
      true

      iex> PlatformLimits.is_optimal_length?(:x, "a")
      false
  """
  @spec is_optimal_length?(String.t() | atom(), String.t()) :: boolean()
  def is_optimal_length?(platform, content) when is_binary(content) do
    case get_optimal_length(platform) do
      {min, max} ->
        length = String.length(content)
        length >= min and length <= max

      nil ->
        false
    end
  end

  @doc """
  Get formats to avoid for a platform.

  ## Examples

      iex> PlatformLimits.get_formats_to_avoid(:linkedin)
      ["excessive emojis", "all caps", "memes"]
  """
  @spec get_formats_to_avoid(String.t() | atom()) :: list(String.t())
  def get_formats_to_avoid(platform) do
    case get_limits(platform) do
      %{formats_to_avoid: formats} -> formats
      _ -> []
    end
  end

  @doc """
  Check if media is required for a platform.

  ## Examples

      iex> PlatformLimits.media_required?(:instagram)
      true

      iex> PlatformLimits.media_required?(:x)
      false
  """
  @spec media_required?(String.t() | atom()) :: boolean()
  def media_required?(platform) do
    case get_limits(platform) do
      %{media_required: true} -> true
      %{video_required: true} -> true
      _ -> false
    end
  end

  @doc """
  Check if media is recommended for a platform.

  ## Examples

      iex> PlatformLimits.media_recommended?(:x)
      true
  """
  @spec media_recommended?(String.t() | atom()) :: boolean()
  def media_recommended?(platform) do
    case get_limits(platform) do
      %{media_recommended: true} -> true
      %{media_required: true} -> true
      %{video_required: true} -> true
      _ -> false
    end
  end

  @doc """
  Generate platform-specific verdict for content.

  Returns a single, consistent verdict for the platform including:
  - Character limit check
  - Optimal length assessment
  - Media requirements
  - Format recommendations

  ## Examples

      iex> PlatformLimits.get_verdict(:x, "Perfect tweet", has_media: false)
      %{
        platform: :x,
        within_limit: true,
        optimal_length: true,
        character_count: 13,
        character_limit: 280,
        media_status: :recommended_missing,
        recommendations: [...]
      }
  """
  @spec get_verdict(String.t() | atom(), String.t(), keyword()) :: map()
  def get_verdict(platform, content, opts \\ []) when is_binary(content) do
    platform_atom = resolve_platform(platform)
    limits = get_limits(platform_atom)

    if limits do
      char_count = String.length(content)
      has_media = Keyword.get(opts, :has_media, false)

      verdict = %{
        platform: platform_atom,
        character_count: char_count,
        character_limit: limits.characters,
        within_limit: char_count <= limits.characters,
        optimal_length: is_optimal_length?(platform_atom, content),
        limits: limits
      }

      # Add media verdict
      verdict =
        cond do
          Map.get(limits, :media_required) == true and not has_media ->
            Map.put(verdict, :media_status, :required_missing)

          Map.get(limits, :video_required) == true and not has_media ->
            Map.put(verdict, :media_status, :video_required_missing)

          Map.get(limits, :media_recommended) == true and not has_media ->
            Map.put(verdict, :media_status, :recommended_missing)

          has_media ->
            Map.put(verdict, :media_status, :present)

          true ->
            Map.put(verdict, :media_status, :not_required)
        end

      # Add recommendations
      recommendations = build_recommendations(verdict, limits)
      Map.put(verdict, :recommendations, recommendations)
    else
      %{
        platform: platform,
        error: "Unknown platform",
        character_count: String.length(content),
        character_limit: 5000,
        within_limit: String.length(content) <= 5000,
        recommendations: []
      }
    end
  end

  @doc """
  List all supported platforms.

  ## Examples

      iex> PlatformLimits.list_platforms()
      [:x, :linkedin, :instagram, :tiktok, :facebook]
  """
  @spec list_platforms() :: list(platform())
  def list_platforms do
    Map.keys(@platform_limits)
  end

  @doc """
  Get all platform aliases.

  ## Examples

      iex> PlatformLimits.get_aliases()
      %{"twitter" => :x, "fb" => :facebook, ...}
  """
  @spec get_aliases() :: map()
  def get_aliases do
    @platform_aliases
  end

  # Private functions

  defp resolve_platform(platform) when is_binary(platform) do
    platform
    |> String.downcase()
    |> resolve_platform_alias()
  end

  defp resolve_platform(platform) when is_atom(platform), do: platform

  defp resolve_platform_alias(platform_string) do
    case Map.fetch(@platform_aliases, platform_string) do
      {:ok, platform} ->
        platform

      :error ->
        # Use to_existing_atom to prevent atom table exhaustion
        # Only known platform atoms should exist
        try do
          String.to_existing_atom(platform_string)
        rescue
          ArgumentError -> :unknown
        end
    end
  end

  defp build_recommendations(verdict, limits) do
    recommendations = []

    # Character limit recommendations
    recommendations =
      cond do
        not verdict.within_limit ->
          diff = verdict.character_count - verdict.character_limit
          recommendations ++ ["Reduce content by #{diff} characters to fit platform limit"]

        verdict.optimal_length ->
          recommendations ++ ["Content length is optimal for engagement"]

        true ->
          case limits[:optimal_length] do
            {min, _max} when verdict.character_count < min ->
              recommendations ++ ["Consider expanding content for better engagement"]

            {_min, max} when verdict.character_count > max ->
              recommendations ++ ["Consider shortening for optimal engagement"]

            _ ->
              recommendations
          end
      end

    # Media recommendations
    recommendations =
      case verdict.media_status do
        :required_missing ->
          recommendations ++ ["Media is REQUIRED for this platform"]

        :video_required_missing ->
          recommendations ++ ["Video content is REQUIRED for this platform"]

        :recommended_missing ->
          recommendations ++ ["Adding media would boost engagement on this platform"]

        _ ->
          recommendations
      end

    # Format recommendations
    case limits[:formats_to_avoid] do
      formats when is_list(formats) and length(formats) > 0 ->
        recommendations ++ ["Avoid: " <> Enum.join(formats, ", ")]

      _ ->
        recommendations
    end
  end
end
