defmodule Prismatic.Blackboard.KnowledgeSources.ExampleKS do
  @moduledoc """
  Example Knowledge Source demonstrating basic blackboard functionality.

  This KS processes user input frames and extracts key information,
  serving as a template for implementing custom knowledge sources.

  ## Behavior

  - **Watches for**: User input frames with text content
  - **Produces**: Analysis frames with extracted metadata
  - **Salience**: Based on text length and content complexity

  ## Example Usage

      # This KS will automatically process frames like:
      frame = Frame.new("user-001", :raw, :user_input, %{
        text: "What is the weather like in Prague?",
        user_id: "alice"
      })

      # And produce analysis frames like:
      result = Frame.new("analysis-001", :features, :text_analysis, %{
        intent: "weather_query",
        entities: ["Prague"],
        complexity: :simple,
        confidence: 0.85
      })
  """

  @behaviour Prismatic.Blackboard.KS

  alias Prismatic.Blackboard.Types.Frame

  @impl true
  def id, do: :example_text_analyzer

  @impl true
  def metadata do
    %{
      name: "Example Text Analyzer",
      description: "Analyzes user input text and extracts intent and entities",
      version: "1.0.0",
      author: "Prismatic Team",
      category: :nlp,
      tags: [:text_analysis, :intent_detection, :example]
    }
  end

  @impl true
  def preconditions do
    # Match frames with user input containing text
    {:and, [
      {:frame_exists, level: :raw, type: :user_input},
      {:slot_match, :text, &is_binary/1},
      {:slot_match, :text, &(String.length(&1) > 5)}
    ]}
  end

  @impl true
  def salience(frames) do
    # Calculate salience based on text complexity
    case frames do
      [%Frame{slots: %{text: text}} | _] ->
        base_salience = 100
        length_bonus = min(String.length(text) / 10, 50)
        complexity_bonus = calculate_complexity_bonus(text)

        round(base_salience + length_bonus + complexity_bonus)

      _ ->
        100
    end
  end

  @impl true
  def execute(frames, context) do
    case frames do
      [%Frame{} = input_frame | _] ->
        process_user_input(input_frame, context)

      [] ->
        {:error, :no_frames_provided}

      _ ->
        {:error, :invalid_frame_format}
    end
  end

  @impl true
  def timeout, do: 5_000

  @impl true
  def budgets do
    %{
      tokens: 100,
      cost_cents: 10,
      memory_mb: 50
    }
  end

  @impl true
  def tags, do: [:nlp, :text_analysis, :intent_detection]

  # Private Implementation

  defp process_user_input(%Frame{} = frame, context) do
    %{slots: slots} = frame
    text = Map.get(slots, :text, "")

    try do
      # Extract intent
      intent = extract_intent(text)

      # Extract entities
      entities = extract_entities(text)

      # Calculate confidence
      confidence = calculate_confidence(text, intent, entities)

      # Determine complexity
      complexity = determine_complexity(text)

      # Create result frame
      result_frame = Frame.new(
        "#{frame.id}_analysis",
        :features,
        :text_analysis,
        %{
          original_text: text,
          intent: intent,
          entities: entities,
          complexity: complexity,
          confidence: confidence,
          processed_at: DateTime.utc_now(),
          processed_by: id(),
          user_context: Map.get(context, :user_id)
        },
        [:analysis, :nlp]
      )

      {:ok, [result_frame]}

    rescue
      error ->
        {:error, {:processing_failed, error}}
    end
  end

  defp extract_intent(text) do
    # Simple intent extraction based on keywords
    text_lower = String.downcase(text)

    cond do
      String.contains?(text_lower, ["weather", "temperature", "rain", "sunny"]) ->
        :weather_query

      String.contains?(text_lower, ["time", "clock", "when"]) ->
        :time_query

      String.contains?(text_lower, ["hello", "hi", "greeting"]) ->
        :greeting

      String.contains?(text_lower, ["help", "assist", "support"]) ->
        :help_request

      String.contains?(text_lower, ["?", "what", "how", "why", "where", "when"]) ->
        :question

      true ->
        :unknown
    end
  end

  defp extract_entities(text) do
    # Simple entity extraction using pattern matching
    entities = []

    # Extract potential location names (capitalized words)
    location_entities = Regex.scan(~r/\b[A-Z][a-z]+(?:\s+[A-Z][a-z]+)*\b/, text)
    |> Enum.map(&hd/1)
    |> Enum.filter(&is_likely_location/1)

    # Extract numbers
    number_entities = Regex.scan(~r/\b\d+(?:\.\d+)?\b/, text)
    |> Enum.map(&hd/1)

    entities
    |> add_entities_if_present(location_entities, :location)
    |> add_entities_if_present(number_entities, :number)
  end

  defp is_likely_location(word) do
    # Simple heuristic - could be enhanced with gazetteer
    common_locations = ["Prague", "London", "Paris", "Berlin", "Vienna", "Budapest"]
    word in common_locations or String.length(word) > 3
  end

  defp add_entities_if_present(entities, [], _type), do: entities
  defp add_entities_if_present(entities, new_entities, type) do
    entities ++ Enum.map(new_entities, &{type, &1})
  end

  defp calculate_confidence(text, intent, entities) do
    base_confidence = 0.5

    # Boost confidence based on intent certainty
    intent_boost = case intent do
      :unknown -> 0.0
      _ -> 0.3
    end

    # Boost confidence based on entity extraction
    entity_boost = min(length(entities) * 0.1, 0.2)

    # Adjust based on text length (longer text often more reliable)
    length_boost = min(String.length(text) / 200, 0.1)

    Float.round(base_confidence + intent_boost + entity_boost + length_boost, 2)
  end

  defp determine_complexity(text) do
    word_count = text |> String.split() |> length()
    sentence_count = text |> String.split(~r/[.!?]/) |> length()

    cond do
      word_count < 5 -> :simple
      word_count < 20 and sentence_count <= 2 -> :moderate
      word_count < 50 -> :complex
      true -> :very_complex
    end
  end

  defp calculate_complexity_bonus(text) do
    case determine_complexity(text) do
      :simple -> 0
      :moderate -> 10
      :complex -> 25
      :very_complex -> 40
    end
  end
end

defmodule Prismatic.Blackboard.KnowledgeSources.WeatherKS do
  @moduledoc """
  Weather-specific Knowledge Source for processing weather queries.

  This KS demonstrates how to create specialized knowledge sources that
  focus on specific domains. It processes weather-related queries and
  provides structured weather information.
  """

  @behaviour Prismatic.Blackboard.KS

  alias Prismatic.Blackboard.Types.Frame

  @impl true
  def id, do: :weather_knowledge_source

  @impl true
  def metadata do
    %{
      name: "Weather Knowledge Source",
      description: "Processes weather queries and provides weather information",
      version: "1.0.0",
      author: "Prismatic Team",
      category: :domain_specific,
      tags: [:weather, :api_integration, :structured_data]
    }
  end

  @impl true
  def preconditions do
    # Match analysis frames with weather intent
    {:and, [
      {:frame_exists, level: :features, type: :text_analysis},
      {:slot_match, :intent, &(&1 == :weather_query)}
    ]}
  end

  @impl true
  def salience(_frames), do: 150  # High priority for weather queries

  @impl true
  def execute(frames, context) do
    case frames do
      [%Frame{slots: %{entities: entities, original_text: text}} | _] ->
        process_weather_query(entities, text, context)

      _ ->
        {:error, :invalid_frame_structure}
    end
  end

  @impl true
  def timeout, do: 10_000

  @impl true
  def budgets do
    %{
      tokens: 200,
      cost_cents: 25,
      memory_mb: 30
    }
  end

  @impl true
  def tags, do: [:weather, :api, :structured_data]

  # Private Implementation

  defp process_weather_query(entities, original_text, context) do
    # Extract location from entities
    location = extract_location(entities)

    # Get weather data (simulated)
    weather_data = get_weather_data(location)

    # Create structured response
    result_frame = Frame.new(
      "weather_#{System.unique_integer([:positive])}",
      :analysis,
      :weather_response,
      %{
        query: original_text,
        location: location,
        weather_data: weather_data,
        response_text: format_weather_response(location, weather_data),
        processed_at: DateTime.utc_now(),
        data_source: "simulated_weather_api",
        user_context: Map.get(context, :user_id)
      },
      [:weather, :response, :structured]
    )

    {:ok, [result_frame]}
  end

  defp extract_location(entities) do
    case Enum.find(entities, fn {type, _value} -> type == :location end) do
      {_type, location} -> location
      nil -> "Unknown Location"
    end
  end

  defp get_weather_data(location) do
    # Simulate weather API call
    %{
      location: location,
      temperature: Enum.random(15..25),
      condition: Enum.random(["sunny", "cloudy", "rainy", "partly_cloudy"]),
      humidity: Enum.random(40..80),
      wind_speed: Enum.random(5..20),
      forecast: generate_forecast()
    }
  end

  defp generate_forecast do
    Enum.map(1..3, fn day ->
      %{
        day: day,
        high: Enum.random(20..28),
        low: Enum.random(10..18),
        condition: Enum.random(["sunny", "cloudy", "rainy"])
      }
    end)
  end

  defp format_weather_response(location, weather_data) do
    "The weather in #{location} is currently #{weather_data.condition} with a temperature of #{weather_data.temperature}°C. " <>
    "Humidity is #{weather_data.humidity}% and wind speed is #{weather_data.wind_speed} km/h."
  end
end