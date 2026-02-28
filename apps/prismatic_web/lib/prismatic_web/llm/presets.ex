defmodule PrismaticWeb.LLM.Presets do
  @moduledoc """
  LLM response presets for different use cases.

  Provides three predefined configurations optimized for different response lengths:
  - **Short** (150 tokens): Quick answers, summaries, simple queries
  - **Medium** (1590 tokens): Detailed explanations, moderate complexity
  - **Long** (15000 tokens): Comprehensive analysis, long-form content, complex reasoning

  ## Usage

      # Get preset configuration
      preset = Presets.get(:short)
      # => %{max_tokens: 150, temperature: 0.7, ...}

      # Use with provider
      OpenAIAdapter.chat(messages, Presets.get(:medium))

      # List all available presets
      Presets.list()
  """

  @type preset_name :: :short | :medium | :long
  @type preset_config :: %{
          max_tokens: pos_integer(),
          temperature: float(),
          top_p: float(),
          description: String.t(),
          use_cases: [String.t()]
        }

  @presets %{
    short: %{
      max_tokens: 150,
      temperature: 0.7,
      top_p: 0.9,
      description: "Krátké odpovědi pro rychlé dotazy a shrnutí",
      use_cases: [
        "Jednoduchí dotazy (Ano/Ne)",
        "Rychlá fakta a definice",
        "Krátká shrnutí",
        "Statusové zprávy",
        "Jednoduché instrukce"
      ],
      examples: [
        "Co je hlavní město Česka?",
        "Shrň tento odstavec do jedné věty",
        "Je tento e-mail spam?"
      ]
    },
    medium: %{
      max_tokens: 1590,
      temperature: 0.8,
      top_p: 0.95,
      description: "Střední odpovědi pro detailní vysvětlení",
      use_cases: [
        "Detailní vysvětlení konceptů",
        "Analýza středně dlouhých textů",
        "Generování kódu se zdokumentací",
        "Kreativní psaní (krátké povídky)",
        "Technická dokumentace",
        "Odpovědi na komplexní otázky"
      ],
      examples: [
        "Vysvětli, jak funguje blockchain",
        "Napiš funkci v Elixiru s testy",
        "Analyzuj tento článek a najdi klíčové body"
      ]
    },
    long: %{
      max_tokens: 15_000,
      temperature: 0.9,
      top_p: 1.0,
      description: "Dlouhé odpovědi pro komplexní analýzy a rozsáhlý obsah",
      use_cases: [
        "Komplexní analýzy a výzkum",
        "Dlouhé technické dokumenty",
        "Rozsáhlé code reviews",
        "Detailní návody a tutoriály",
        "Kompletní business plány",
        "Vědecké práce a reporty",
        "Knihy a dlouhé články",
        "Multi-step reasoning"
      ],
      examples: [
        "Napiš kompletní architekturu mikro-service systému",
        "Analyzuj tento codebase a navrhni refaktoring",
        "Vytvoř business plán pro startup"
      ]
    }
  }

  @doc """
  Returns the configuration for the specified preset.

  ## Parameters

  - `name` - Preset name (`:short`, `:medium`, or `:long`)

  ## Returns

  - `{:ok, config}` - Preset configuration map
  - `{:error, :unknown_preset}` - Invalid preset name

  ## Examples

      iex> Presets.get(:short)
      {:ok, %{max_tokens: 150, temperature: 0.7, ...}}

      iex> Presets.get(:invalid)
      {:error, :unknown_preset}
  """
  @spec get(preset_name()) :: {:ok, preset_config()} | {:error, :unknown_preset}
  def get(name) when name in [:short, :medium, :long] do
    {:ok, Map.get(@presets, name)}
  end

  def get(_name), do: {:error, :unknown_preset}

  @doc """
  Returns the configuration for the specified preset, raising on error.

  ## Parameters

  - `name` - Preset name (`:short`, `:medium`, or `:long`)

  ## Returns

  - Preset configuration map

  ## Raises

  - `ArgumentError` - Invalid preset name

  ## Examples

      iex> Presets.get!(:medium)
      %{max_tokens: 1590, temperature: 0.8, ...}

      iex> Presets.get!(:invalid)
      ** (ArgumentError) Unknown preset: :invalid
  """
  @spec get!(preset_name()) :: preset_config()
  def get!(name) do
    case get(name) do
      {:ok, config} -> config
      {:error, :unknown_preset} -> raise ArgumentError, "Unknown preset: #{inspect(name)}"
    end
  end

  @doc """
  Lists all available presets with their configurations.

  ## Returns

  - Map of all presets

  ## Examples

      iex> Presets.list()
      %{
        short: %{max_tokens: 150, ...},
        medium: %{max_tokens: 1590, ...},
        long: %{max_tokens: 15000, ...}
      }
  """
  @spec list() :: %{preset_name() => preset_config()}
  def list do
    @presets
  end

  @doc """
  Returns a list of preset names.

  ## Examples

      iex> Presets.names()
      [:short, :medium, :long]
  """
  @spec names() :: [preset_name()]
  def names do
    Map.keys(@presets)
  end

  @doc """
  Merges preset configuration with custom parameters.

  Custom parameters override preset defaults.

  ## Parameters

  - `preset` - Preset name
  - `custom_params` - Map of custom parameters to override

  ## Returns

  - Merged configuration map

  ## Examples

      iex> Presets.merge(:short, %{temperature: 0.5})
      %{max_tokens: 150, temperature: 0.5, top_p: 0.9, ...}

      iex> Presets.merge(:medium, %{max_tokens: 2000, custom_field: "value"})
      %{max_tokens: 2000, temperature: 0.8, ..., custom_field: "value"}
  """
  @spec merge(preset_name(), map()) :: map()
  def merge(preset, custom_params) when is_map(custom_params) do
    case get(preset) do
      {:ok, config} -> Map.merge(config, custom_params)
      {:error, _} -> custom_params
    end
  end

  @doc """
  Returns human-readable information about a preset.

  ## Parameters

  - `name` - Preset name

  ## Returns

  - `{:ok, info_string}` - Formatted preset information
  - `{:error, :unknown_preset}` - Invalid preset name

  ## Examples

      iex> Presets.info(:short)
      {:ok, "Short (150 tokens): Krátké odpovědi pro rychlé dotazy a shrnutí"}
  """
  @spec info(preset_name()) :: {:ok, String.t()} | {:error, :unknown_preset}
  def info(name) do
    case get(name) do
      {:ok, config} ->
        info_str = """
        #{String.capitalize(to_string(name))} (#{config.max_tokens} tokens)
        #{config.description}

        Use cases:
        #{Enum.map_join(config.use_cases, "\n", &"  • #{&1}")}

        Examples:
        #{Enum.map_join(config.examples, "\n", &"  • #{&1}")}

        Parameters:
          - max_tokens: #{config.max_tokens}
          - temperature: #{config.temperature}
          - top_p: #{config.top_p}
        """

        {:ok, String.trim(info_str)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Compares token limits and suggests appropriate preset for a given token count.

  ## Parameters

  - `estimated_tokens` - Estimated token count needed

  ## Returns

  - Recommended preset name

  ## Examples

      iex> Presets.suggest(100)
      :short

      iex> Presets.suggest(1000)
      :medium

      iex> Presets.suggest(10000)
      :long
  """
  @spec suggest(pos_integer()) :: preset_name()
  def suggest(estimated_tokens) when is_integer(estimated_tokens) and estimated_tokens > 0 do
    cond do
      estimated_tokens <= 150 -> :short
      estimated_tokens <= 1590 -> :medium
      true -> :long
    end
  end

  @doc """
  Validates preset parameters against provider capabilities.

  ## Parameters

  - `preset` - Preset name
  - `provider_max_tokens` - Maximum tokens supported by provider

  ## Returns

  - `:ok` - Preset is valid for provider
  - `{:error, reason}` - Preset exceeds provider limits

  ## Examples

      iex> Presets.validate(:short, 4096)
      :ok

      iex> Presets.validate(:long, 8192)
      {:error, "Preset long (15000 tokens) exceeds provider limit (8192 tokens)"}
  """
  @spec validate(preset_name(), pos_integer()) :: :ok | {:error, String.t()}
  def validate(preset, provider_max_tokens) do
    case get(preset) do
      {:ok, config} ->
        if config.max_tokens <= provider_max_tokens do
          :ok
        else
          {:error,
           "Preset #{preset} (#{config.max_tokens} tokens) exceeds provider limit (#{provider_max_tokens} tokens)"}
        end

      {:error, :unknown_preset} ->
        {:error, "Unknown preset: #{inspect(preset)}"}
    end
  end
end
