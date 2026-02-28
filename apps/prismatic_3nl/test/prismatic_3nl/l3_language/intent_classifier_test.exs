defmodule Prismatic3NL.L3Language.IntentClassifierTest do
  use ExUnit.Case, async: false

  alias Prismatic3NL.L3Language.IntentClassifier

  setup do
    # Start the IntentClassifier for testing
    case GenServer.whereis(IntentClassifier) do
      nil ->
        {:ok, _pid} = IntentClassifier.start_link([])
        :ok
      _pid ->
        :ok
    end

    :ok
  end

  describe "classify/2 - greetings and farewells" do
    test "classifies hello as greeting" do
      {:ok, result} = IntentClassifier.classify("Hello!")

      assert result.intent == :greeting
      assert result.confidence >= 0.9
    end

    test "classifies hi as greeting" do
      {:ok, result} = IntentClassifier.classify("Hi there")

      assert result.intent == :greeting
    end

    test "classifies good morning as greeting" do
      {:ok, result} = IntentClassifier.classify("Good morning")

      assert result.intent == :greeting
    end

    test "classifies goodbye as farewell" do
      {:ok, result} = IntentClassifier.classify("Goodbye")

      assert result.intent == :farewell
    end

    test "classifies bye as farewell" do
      {:ok, result} = IntentClassifier.classify("Bye!")

      assert result.intent == :farewell
    end

    test "classifies see you as farewell" do
      {:ok, result} = IntentClassifier.classify("See you later")

      assert result.intent == :farewell
    end
  end

  describe "classify/2 - questions" do
    test "classifies what is as query_what" do
      {:ok, result} = IntentClassifier.classify("What is the weather?")

      assert result.intent == :query_what
    end

    test "classifies who is as query_who" do
      {:ok, result} = IntentClassifier.classify("Who is the CEO?")

      assert result.intent == :query_who
    end

    test "classifies where is as query_where" do
      {:ok, result} = IntentClassifier.classify("Where is the nearest store?")

      assert result.intent == :query_where
    end

    test "classifies when is as query_when" do
      {:ok, result} = IntentClassifier.classify("When is the meeting?")

      assert result.intent == :query_when
    end

    test "classifies why is as query_why" do
      {:ok, result} = IntentClassifier.classify("Why is the sky blue?")

      assert result.intent == :query_why
    end

    test "classifies how to as query_how" do
      {:ok, result} = IntentClassifier.classify("How to cook pasta?")

      assert result.intent == :query_how
    end
  end

  describe "classify/2 - commands" do
    test "classifies create as command_create" do
      {:ok, result} = IntentClassifier.classify("Create a new document")

      assert result.intent == :command_create
    end

    test "classifies delete as command_delete" do
      {:ok, result} = IntentClassifier.classify("Delete this file")

      assert result.intent == :command_delete
    end

    test "classifies update as command_update" do
      {:ok, result} = IntentClassifier.classify("Update the settings")

      assert result.intent == :command_update
    end

    test "classifies show as command_show" do
      {:ok, result} = IntentClassifier.classify("Show me the results")

      assert result.intent == :command_show
    end
  end

  describe "classify/2 - confirmations" do
    test "classifies yes as confirm_yes" do
      {:ok, result} = IntentClassifier.classify("Yes")

      assert result.intent == :confirm_yes
    end

    test "classifies sure as confirm_yes" do
      {:ok, result} = IntentClassifier.classify("Sure, go ahead")

      assert result.intent == :confirm_yes
    end

    test "classifies no as confirm_no" do
      {:ok, result} = IntentClassifier.classify("No")

      assert result.intent == :confirm_no
    end

    test "classifies nope as confirm_no" do
      {:ok, result} = IntentClassifier.classify("Nope, not that")

      assert result.intent == :confirm_no
    end
  end

  describe "classify/2 - social intents" do
    test "classifies thanks" do
      {:ok, result} = IntentClassifier.classify("Thank you!")

      assert result.intent == :thanks
    end

    test "classifies sorry as apology" do
      {:ok, result} = IntentClassifier.classify("Sorry about that")

      assert result.intent == :apology
    end

    test "classifies help request" do
      {:ok, result} = IntentClassifier.classify("Help me with this")

      assert result.intent == :help_request
    end

    test "classifies cancel request" do
      {:ok, result} = IntentClassifier.classify("Cancel the order")

      assert result.intent == :cancel
    end
  end

  describe "classify/2 - domain-specific" do
    test "classifies weather query" do
      {:ok, result} = IntentClassifier.classify("What's the weather like?")

      assert result.intent == :weather_query
    end

    test "classifies travel booking" do
      {:ok, result} = IntentClassifier.classify("Book a flight to Paris")

      assert result.intent == :travel_booking
    end

    test "classifies translation request" do
      {:ok, result} = IntentClassifier.classify("Translate hello to Spanish")

      assert result.intent == :translation
    end
  end

  describe "classify/2 - options" do
    test "returns alternatives" do
      {:ok, result} = IntentClassifier.classify("Show me the weather")

      assert is_list(result.alternatives)
    end

    test "respects min_confidence threshold" do
      {:ok, result} = IntentClassifier.classify("Some random text", min_confidence: 0.8)

      alternatives_above_threshold = Enum.filter(result.alternatives, &(&1.confidence >= 0.8))
      assert length(alternatives_above_threshold) == length(result.alternatives)
    end

    test "respects top_k limit" do
      {:ok, result} = IntentClassifier.classify("Hello world", top_k: 2)

      assert length(result.alternatives) <= 1  # top_k - 1 for alternatives
    end

    test "boosts domain-specific intents" do
      {:ok, result} = IntentClassifier.classify("Book something", domain: :travel)

      # With travel domain, travel-related intents should be boosted
      assert result.confidence > 0.5
    end
  end

  describe "classify_with_entities/2" do
    test "extracts destination entity from travel query" do
      {:ok, result} = IntentClassifier.classify_with_entities("Book a flight to London")

      destination = Enum.find(result.entities, &(&1.slot == :destination))
      assert destination != nil
      assert destination.value == "London"
    end

    test "extracts date entity" do
      {:ok, result} = IntentClassifier.classify_with_entities("Meeting tomorrow at 3pm")

      date = Enum.find(result.entities, &(&1.slot == :date))
      assert date != nil
    end

    test "fills slots based on entities" do
      {:ok, result} = IntentClassifier.classify_with_entities("Book a flight to Paris tomorrow")

      assert Map.has_key?(result.slots, :destination)
    end
  end

  describe "get_slots/1" do
    test "returns slots for travel_booking" do
      slots = IntentClassifier.get_slots(:travel_booking)

      assert :destination in slots
      assert :departure in slots
      assert :date in slots
    end

    test "returns slots for booking" do
      slots = IntentClassifier.get_slots(:booking)

      assert :date in slots
      assert :time in slots
    end

    test "returns empty list for unknown intent" do
      slots = IntentClassifier.get_slots(:unknown_intent)

      assert slots == []
    end
  end

  describe "fill_slots/2" do
    test "fills slots from matching entities" do
      entities = [
        %{type: :destination, value: "Paris", slot: :destination},
        %{type: :date, value: "tomorrow", slot: :date}
      ]

      slots = IntentClassifier.fill_slots(:travel_booking, entities)

      assert slots.destination == "Paris"
      assert slots.date == "tomorrow"
    end

    test "sets nil for unfilled slots" do
      entities = [%{type: :destination, value: "Paris", slot: :destination}]

      slots = IntentClassifier.fill_slots(:travel_booking, entities)

      assert slots.destination == "Paris"
      assert slots.departure == nil
    end
  end

  describe "info/0" do
    test "returns classifier information" do
      info = IntentClassifier.info()

      assert Map.has_key?(info, :started_at)
      assert Map.has_key?(info, :pattern_count)
      assert Map.has_key?(info, :supported_domains)
      assert info.pattern_count > 0
    end

    test "tracks classification count" do
      IntentClassifier.classify("Hello")
      IntentClassifier.classify("Goodbye")

      info = IntentClassifier.info()

      assert info.classification_count >= 2
    end

    test "tracks intent distribution" do
      IntentClassifier.classify("Hello")

      info = IntentClassifier.info()

      assert Map.has_key?(info, :intent_distribution)
    end
  end
end
