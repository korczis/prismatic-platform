defmodule Prismatic3NL.L3Language.ContextManagerTest do
  use ExUnit.Case, async: false

  alias Prismatic3NL.L3Language.ContextManager

  setup do
    # Start the ContextManager.Store for ETS
    case GenServer.whereis(ContextManager.Store) do
      nil ->
        {:ok, _} = ContextManager.Store.start_link([])
        :ok
      _pid ->
        :ok
    end

    # Start the ContextManager
    case GenServer.whereis(ContextManager) do
      nil ->
        {:ok, _pid} = ContextManager.start_link([])
        :ok
      _pid ->
        :ok
    end

    # Generate unique context ID for each test
    context_id = "test_context_#{:erlang.unique_integer([:positive])}"
    {:ok, context_id: context_id}
  end

  describe "create/2" do
    test "creates a new context with default options", %{context_id: context_id} do
      {:ok, context} = ContextManager.create(context_id)

      assert context.id == context_id
      assert context.language == :en
      assert context.history == []
      assert context.entities == []
    end

    test "creates a context with custom language", %{context_id: context_id} do
      {:ok, context} = ContextManager.create(context_id, language: :cs)

      assert context.language == :cs
    end

    test "creates a context with user profile", %{context_id: context_id} do
      profile = %{name: "Test User", preferences: %{theme: "dark"}}
      {:ok, context} = ContextManager.create(context_id, user_profile: profile)

      assert context.user_profile == profile
    end

    test "creates a context with system prompt", %{context_id: context_id} do
      prompt = "You are a helpful assistant."
      {:ok, context} = ContextManager.create(context_id, system_prompt: prompt)

      assert context.system_prompt == prompt
    end

    test "creates a context with domain", %{context_id: context_id} do
      {:ok, context} = ContextManager.create(context_id, domain: :travel)

      assert context.domain == :travel
    end
  end

  describe "get/1" do
    test "returns existing context", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id)
      {:ok, context} = ContextManager.get(context_id)

      assert context.id == context_id
    end

    test "returns error for non-existent context" do
      result = ContextManager.get("non_existent_context")

      assert result == {:error, :not_found}
    end
  end

  describe "update/2" do
    test "updates context fields", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id)
      {:ok, updated} = ContextManager.update(context_id, %{language: :de})

      assert updated.language == :de
    end

    test "updates timestamp on update", %{context_id: context_id} do
      {:ok, original} = ContextManager.create(context_id)
      Process.sleep(10)
      {:ok, updated} = ContextManager.update(context_id, %{language: :fr})

      assert updated.updated_at > original.updated_at
    end

    test "returns error for non-existent context" do
      result = ContextManager.update("non_existent", %{language: :de})

      assert result == {:error, :not_found}
    end
  end

  describe "add_turn/4" do
    test "adds user turn to history", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id)
      {:ok, context} = ContextManager.add_turn(context_id, :user, "Hello")

      assert length(context.history) == 1
      assert hd(context.history).role == :user
      assert hd(context.history).content == "Hello"
    end

    test "adds assistant turn to history", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id)
      {:ok, context} = ContextManager.add_turn(context_id, :assistant, "Hi there!")

      assert hd(context.history).role == :assistant
    end

    test "includes metadata in turn", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id)
      metadata = %{intent: :greeting, confidence: 0.95}
      {:ok, context} = ContextManager.add_turn(context_id, :user, "Hello", metadata)

      assert hd(context.history).metadata == metadata
    end

    test "includes timestamp in turn", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id)
      {:ok, context} = ContextManager.add_turn(context_id, :user, "Hello")

      assert is_integer(hd(context.history).timestamp)
    end

    test "estimates token count", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id)
      {:ok, context} = ContextManager.add_turn(context_id, :user, "Hello world")

      assert hd(context.history).token_count > 0
    end

    test "prunes history when exceeding max_history", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id, max_history: 3)

      # Add 5 turns
      for i <- 1..5 do
        ContextManager.add_turn(context_id, :user, "Message #{i}")
      end

      {:ok, context} = ContextManager.get(context_id)

      assert length(context.history) <= 3
    end
  end

  describe "get_history/2" do
    test "returns history in chronological order", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id)
      ContextManager.add_turn(context_id, :user, "First")
      ContextManager.add_turn(context_id, :assistant, "Second")
      ContextManager.add_turn(context_id, :user, "Third")

      {:ok, history} = ContextManager.get_history(context_id)

      assert length(history) == 3
      assert Enum.at(history, 0).content == "First"
      assert Enum.at(history, 2).content == "Third"
    end

    test "limits history by count", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id)

      for i <- 1..5 do
        ContextManager.add_turn(context_id, :user, "Message #{i}")
      end

      {:ok, history} = ContextManager.get_history(context_id, limit: 2)

      assert length(history) == 2
    end

    test "filters by role", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id)
      ContextManager.add_turn(context_id, :user, "User message")
      ContextManager.add_turn(context_id, :assistant, "Assistant message")
      ContextManager.add_turn(context_id, :user, "Another user message")

      {:ok, history} = ContextManager.get_history(context_id, role: :user)

      assert length(history) == 2
      assert Enum.all?(history, &(&1.role == :user))
    end
  end

  describe "store_entity/2" do
    test "stores a new entity", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id)
      entity = %{type: :person, value: "John Doe"}
      {:ok, context} = ContextManager.store_entity(context_id, entity)

      assert length(context.entities) == 1
      assert hd(context.entities).value == "John Doe"
    end

    test "updates existing entity", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id)
      ContextManager.store_entity(context_id, %{type: :person, value: "John"})
      {:ok, context} = ContextManager.store_entity(context_id, %{type: :person, value: "John", extra: "data"})

      assert length(context.entities) == 1
      assert hd(context.entities).extra == "data"
    end

    test "adds timestamp to entity", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id)
      {:ok, context} = ContextManager.store_entity(context_id, %{type: :location, value: "Prague"})

      assert is_integer(hd(context.entities).stored_at)
    end
  end

  describe "get_entities/2" do
    test "returns all entities", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id)
      ContextManager.store_entity(context_id, %{type: :person, value: "John"})
      ContextManager.store_entity(context_id, %{type: :location, value: "Prague"})

      {:ok, entities} = ContextManager.get_entities(context_id)

      assert length(entities) == 2
    end

    test "filters by entity type", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id)
      ContextManager.store_entity(context_id, %{type: :person, value: "John"})
      ContextManager.store_entity(context_id, %{type: :location, value: "Prague"})

      {:ok, entities} = ContextManager.get_entities(context_id, type: :person)

      assert length(entities) == 1
      assert hd(entities).type == :person
    end
  end

  describe "set_user_profile/2" do
    test "sets user profile", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id)
      profile = %{name: "Test User"}
      {:ok, context} = ContextManager.set_user_profile(context_id, profile)

      assert context.user_profile.name == "Test User"
    end

    test "merges with existing profile", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id, user_profile: %{name: "John"})
      {:ok, context} = ContextManager.set_user_profile(context_id, %{email: "john@example.com"})

      assert context.user_profile.name == "John"
      assert context.user_profile.email == "john@example.com"
    end
  end

  describe "get_context_window/2" do
    test "builds context window with history", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id)
      ContextManager.add_turn(context_id, :user, "Hello")
      ContextManager.add_turn(context_id, :assistant, "Hi there!")

      {:ok, window} = ContextManager.get_context_window(context_id)

      assert String.contains?(window, "Hello")
      assert String.contains?(window, "Hi there!")
    end

    test "includes system prompt", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id, system_prompt: "You are helpful.")
      {:ok, window} = ContextManager.get_context_window(context_id)

      assert String.contains?(window, "You are helpful.")
    end

    test "includes entities when requested", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id)
      ContextManager.store_entity(context_id, %{type: :person, value: "John"})

      {:ok, window} = ContextManager.get_context_window(context_id, include_entities: true)

      assert String.contains?(window, "John")
    end

    test "excludes system when requested", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id, system_prompt: "System prompt")
      {:ok, window} = ContextManager.get_context_window(context_id, include_system: false)

      refute String.contains?(window, "System prompt")
    end
  end

  describe "delete/1" do
    test "deletes existing context", %{context_id: context_id} do
      {:ok, _} = ContextManager.create(context_id)
      :ok = ContextManager.delete(context_id)

      result = ContextManager.get(context_id)
      assert result == {:error, :not_found}
    end
  end

  describe "list_contexts/1" do
    test "lists all context IDs" do
      id1 = "list_test_#{:erlang.unique_integer([:positive])}"
      id2 = "list_test_#{:erlang.unique_integer([:positive])}"

      {:ok, _} = ContextManager.create(id1)
      {:ok, _} = ContextManager.create(id2)

      {:ok, contexts} = ContextManager.list_contexts()

      assert id1 in contexts
      assert id2 in contexts
    end
  end

  describe "info/0" do
    test "returns manager information" do
      info = ContextManager.info()

      assert Map.has_key?(info, :started_at)
      assert Map.has_key?(info, :uptime_ms)
      assert Map.has_key?(info, :context_count)
      assert Map.has_key?(info, :max_history_default)
    end
  end
end
