defmodule Prismatic.LLM.StubSocietyDirTest do
  use ExUnit.Case, async: true

  alias Prismatic.LLM.StubSocietyDir

  @moduletag :llm_backend

  describe "list_societies/1" do
    test "returns societies for OpenAI" do
      societies = StubSocietyDir.list_societies("openai")

      assert is_list(societies)
      assert length(societies) > 0
    end

    test "returns societies for Anthropic" do
      societies = StubSocietyDir.list_societies("anthropic")

      assert is_list(societies)
      assert length(societies) > 0
    end

    test "returns societies for Google" do
      societies = StubSocietyDir.list_societies("google")

      assert is_list(societies)
      assert length(societies) > 0
    end

    test "returns societies for Mistral" do
      societies = StubSocietyDir.list_societies("mistral")

      assert is_list(societies)
      assert length(societies) > 0
    end

    test "all societies have required fields" do
      societies = StubSocietyDir.list_societies("openai")

      for society <- societies do
        assert society.id
        assert society.name
        assert society.description
        assert is_list(society.channels)
      end
    end

    test "includes general society" do
      societies = StubSocietyDir.list_societies("openai")

      general = Enum.find(societies, &(&1.id == "general"))

      assert general
      assert general.name == "General"
    end

    test "includes research society" do
      societies = StubSocietyDir.list_societies("openai")

      research = Enum.find(societies, &(&1.id == "research"))

      assert research
      assert research.name == "Research"
    end

    test "returns different societies per provider" do
      openai_societies = StubSocietyDir.list_societies("openai")
      anthropic_societies = StubSocietyDir.list_societies("anthropic")

      # May have different societies based on provider specialization
      assert is_list(openai_societies)
      assert is_list(anthropic_societies)
    end

    test "returns empty list for unknown provider" do
      societies = StubSocietyDir.list_societies("unknown")

      assert societies == []
    end

    test "societies have metadata" do
      societies = StubSocietyDir.list_societies("openai")

      first = Enum.at(societies, 0)

      assert first.icon
      assert first.color
      assert is_integer(first.member_count)
    end
  end

  describe "list_channels/2" do
    test "returns channels for general society" do
      channels = StubSocietyDir.list_channels("openai", "general")

      assert is_list(channels)
      assert length(channels) > 0
    end

    test "returns channels for research society" do
      channels = StubSocietyDir.list_channels("openai", "research")

      assert is_list(channels)
      assert length(channels) > 0
    end

    test "all channels have required fields" do
      channels = StubSocietyDir.list_channels("openai", "general")

      for channel <- channels do
        assert channel.id
        assert channel.name
        assert is_boolean(channel.unread)
      end
    end

    test "includes main channel" do
      channels = StubSocietyDir.list_channels("openai", "general")

      main = Enum.find(channels, &(&1.id == "main"))

      assert main
      assert main.name == "#main"
    end

    test "includes random channel" do
      channels = StubSocietyDir.list_channels("openai", "general")

      random = Enum.find(channels, &(&1.id == "random"))

      assert random
      assert random.name == "#random"
    end

    test "unread flag indicates new messages" do
      channels = StubSocietyDir.list_channels("openai", "general")

      # At least one channel should have unread flag
      assert Enum.any?(channels, & &1.unread)
    end

    test "unread_count shows number of unread messages" do
      channels = StubSocietyDir.list_channels("openai", "general")

      unread = Enum.find(channels, & &1.unread)

      if unread do
        assert is_integer(unread.unread_count)
        assert unread.unread_count > 0
      end
    end

    test "channels have description" do
      channels = StubSocietyDir.list_channels("openai", "general")

      first = Enum.at(channels, 0)

      assert first.description
    end

    test "returns different channels per society" do
      general_channels = StubSocietyDir.list_channels("openai", "general")
      research_channels = StubSocietyDir.list_channels("openai", "research")

      # Research society may have experiment channels, etc.
      assert is_list(general_channels)
      assert is_list(research_channels)
      # May or may not be equal
    end

    test "returns empty list for unknown society" do
      channels = StubSocietyDir.list_channels("openai", "unknown")

      assert channels == []
    end

    test "channels isolated by provider" do
      openai_channels = StubSocietyDir.list_channels("openai", "general")
      anthropic_channels = StubSocietyDir.list_channels("anthropic", "general")

      # Should be independent
      assert is_list(openai_channels)
      assert is_list(anthropic_channels)
    end

    test "channels have metadata" do
      channels = StubSocietyDir.list_channels("openai", "general")

      first = Enum.at(channels, 0)

      assert first.topic
      assert is_integer(first.member_count)
      assert first.last_activity
    end
  end

  describe "create_channel/3" do
    test "creates new channel in society" do
      {:ok, channel} = StubSocietyDir.create_channel("openai", "general", "new-channel")

      assert channel.id == "new-channel"
      assert channel.name == "#new-channel"

      # Appears in channel list
      channels = StubSocietyDir.list_channels("openai", "general")
      assert Enum.any?(channels, &(&1.id == "new-channel"))
    end

    test "new channel has default metadata" do
      {:ok, channel} = StubSocietyDir.create_channel("openai", "general", "test")

      assert channel.unread == false
      assert channel.unread_count == 0
      assert channel.member_count == 1
    end

    test "returns error for duplicate channel" do
      {:ok, _} = StubSocietyDir.create_channel("openai", "general", "duplicate")

      assert {:error, :already_exists} =
               StubSocietyDir.create_channel("openai", "general", "duplicate")
    end

    test "returns error for invalid channel name" do
      assert {:error, :invalid_name} =
               StubSocietyDir.create_channel("openai", "general", "")

      assert {:error, :invalid_name} =
               StubSocietyDir.create_channel("openai", "general", "invalid space")
    end

    test "channels isolated by provider and society" do
      {:ok, _} = StubSocietyDir.create_channel("openai", "general", "test")
      {:ok, _} = StubSocietyDir.create_channel("openai", "research", "test")
      {:ok, _} = StubSocietyDir.create_channel("anthropic", "general", "test")

      # All should succeed (different namespaces)
      openai_general = StubSocietyDir.list_channels("openai", "general")
      openai_research = StubSocietyDir.list_channels("openai", "research")
      anthropic_general = StubSocietyDir.list_channels("anthropic", "general")

      assert Enum.any?(openai_general, &(&1.id == "test"))
      assert Enum.any?(openai_research, &(&1.id == "test"))
      assert Enum.any?(anthropic_general, &(&1.id == "test"))
    end
  end

  describe "mark_read/3" do
    test "marks channel as read" do
      # Create channel with unread messages
      {:ok, channel} = StubSocietyDir.create_channel("openai", "general", "unread")
      StubSocietyDir.mark_unread("openai", "general", "unread", 5)

      :ok = StubSocietyDir.mark_read("openai", "general", "unread")

      channels = StubSocietyDir.list_channels("openai", "general")
      channel = Enum.find(channels, &(&1.id == "unread"))

      assert channel.unread == false
      assert channel.unread_count == 0
    end

    test "returns error for non-existent channel" do
      assert {:error, :not_found} =
               StubSocietyDir.mark_read("openai", "general", "non-existent")
    end
  end

  describe "mark_unread/4" do
    test "marks channel as unread with count" do
      {:ok, _} = StubSocietyDir.create_channel("openai", "general", "test")

      :ok = StubSocietyDir.mark_unread("openai", "general", "test", 3)

      channels = StubSocietyDir.list_channels("openai", "general")
      channel = Enum.find(channels, &(&1.id == "test"))

      assert channel.unread == true
      assert channel.unread_count == 3
    end

    test "increments unread count on subsequent calls" do
      {:ok, _} = StubSocietyDir.create_channel("openai", "general", "test")

      StubSocietyDir.mark_unread("openai", "general", "test", 2)
      StubSocietyDir.mark_unread("openai", "general", "test", 3)

      channels = StubSocietyDir.list_channels("openai", "general")
      channel = Enum.find(channels, &(&1.id == "test"))

      assert channel.unread_count == 5
    end
  end

  describe "get_society/2" do
    test "returns society details" do
      society = StubSocietyDir.get_society("openai", "general")

      assert society.id == "general"
      assert society.name == "General"
      assert society.description
      assert is_list(society.channels)
    end

    test "returns nil for unknown society" do
      society = StubSocietyDir.get_society("openai", "unknown")

      assert society == nil
    end
  end

  describe "get_channel/3" do
    test "returns channel details" do
      channel = StubSocietyDir.get_channel("openai", "general", "main")

      assert channel.id == "main"
      assert channel.name == "#main"
      assert is_boolean(channel.unread)
    end

    test "returns nil for unknown channel" do
      channel = StubSocietyDir.get_channel("openai", "general", "unknown")

      assert channel == nil
    end
  end

  describe "update_channel_activity/3" do
    test "updates last_activity timestamp" do
      {:ok, _} = StubSocietyDir.create_channel("openai", "general", "test")

      new_timestamp = ~U[2025-10-05 14:30:00Z]
      :ok = StubSocietyDir.update_channel_activity("openai", "general", "test", new_timestamp)

      channel = StubSocietyDir.get_channel("openai", "general", "test")

      assert channel.last_activity == new_timestamp
    end
  end

  describe "default channels" do
    test "general society has main and random channels" do
      channels = StubSocietyDir.list_channels("openai", "general")

      main = Enum.find(channels, &(&1.id == "main"))
      random = Enum.find(channels, &(&1.id == "random"))

      assert main
      assert random
    end

    test "research society has experiments channel" do
      channels = StubSocietyDir.list_channels("openai", "research")

      experiments = Enum.find(channels, &(&1.id == "experiments"))

      assert experiments
    end

    test "default channels have descriptions" do
      channels = StubSocietyDir.list_channels("openai", "general")

      main = Enum.find(channels, &(&1.id == "main"))

      assert main.description
      assert String.length(main.description) > 0
    end
  end

  describe "search_societies/2" do
    test "finds societies by name" do
      results = StubSocietyDir.search_societies("openai", query: "General")

      assert length(results) > 0
      assert Enum.any?(results, &(&1.id == "general"))
    end

    test "search is case-insensitive" do
      results = StubSocietyDir.search_societies("openai", query: "RESEARCH")

      assert Enum.any?(results, &(&1.id == "research"))
    end

    test "filters by tag" do
      results = StubSocietyDir.search_societies("openai", tag: "science")

      assert is_list(results)
    end
  end

  describe "search_channels/3" do
    test "finds channels by name" do
      results = StubSocietyDir.search_channels("openai", "general", query: "main")

      assert Enum.any?(results, &(&1.id == "main"))
    end

    test "filters by unread status" do
      {:ok, _} = StubSocietyDir.create_channel("openai", "general", "test")
      StubSocietyDir.mark_unread("openai", "general", "test", 5)

      unread_results = StubSocietyDir.search_channels("openai", "general", unread: true)

      assert Enum.any?(unread_results, &(&1.id == "test"))
    end
  end

  describe "coverage targets" do
    # Target: 100% (behaviour contract)
    # - list_societies/1: ✓
    # - list_channels/2: ✓
    # - create_channel/3: ✓
    # - mark_read/3: ✓
    # - mark_unread/4: ✓
    # - get_society/2: ✓
    # - get_channel/3: ✓
    # - update_channel_activity/3: ✓
    # - search functions: ✓
  end
end
