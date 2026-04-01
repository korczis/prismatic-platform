defmodule Prismatic.LLM.TaskProfileTest do
  use ExUnit.Case, async: true

  alias Prismatic.LLM.TaskProfile

  describe "get/1" do
    test "returns profile for :draft" do
      profile = TaskProfile.get(:draft)

      assert %TaskProfile{} = profile
      assert profile.id == :draft
      assert profile.name == "Quick Draft"
      assert profile.prefer_local == true
      assert :chat_completion in profile.required_capabilities
    end

    test "returns profile for :review" do
      profile = TaskProfile.get(:review)

      assert profile.id == :review
      assert profile.prefer_local == false
      assert :high_reasoning in profile.required_capabilities
      assert :code_review in profile.required_capabilities
    end

    test "returns profile for :embed" do
      profile = TaskProfile.get(:embed)

      assert profile.id == :embed
      assert :embeddings in profile.required_capabilities
      assert profile.prefer_local == true
    end

    test "returns profile for :chat" do
      profile = TaskProfile.get(:chat)

      assert profile.id == :chat
      assert profile.name == "General Chat"
      assert :chat_completion in profile.required_capabilities
    end

    test "returns profile for all known IDs" do
      known_ids = [
        :draft,
        :review,
        :summarize,
        :classify,
        :extract,
        :reason,
        :tool_orchestrate,
        :refactor,
        :test_generate,
        :embed,
        :chat
      ]

      for id <- known_ids do
        profile = TaskProfile.get(id)
        assert %TaskProfile{} = profile, "Expected profile for #{id}"
        assert profile.id == id
      end
    end

    test "returns nil for unknown profile ID" do
      assert TaskProfile.get(:nonexistent) == nil
    end

    test "returns nil for unknown atom" do
      assert TaskProfile.get(:fantasy_profile) == nil
    end
  end

  describe "get!/1" do
    test "returns profile for known ID" do
      profile = TaskProfile.get!(:draft)

      assert %TaskProfile{} = profile
      assert profile.id == :draft
    end

    test "returns :chat default for unknown ID" do
      profile = TaskProfile.get!(:nonexistent)

      assert %TaskProfile{} = profile
      assert profile.id == :chat
      assert profile.name == "General Chat"
    end

    test "returns same result as get/1 for known profiles" do
      for id <- [:draft, :review, :embed, :chat] do
        assert TaskProfile.get!(id) == TaskProfile.get(id)
      end
    end
  end

  describe "list/0" do
    test "returns all profile IDs" do
      ids = TaskProfile.list()

      assert is_list(ids)
      assert :draft in ids
      assert :review in ids
      assert :chat in ids
      assert :embed in ids
      assert :summarize in ids
      assert :classify in ids
      assert :extract in ids
      assert :reason in ids
      assert :tool_orchestrate in ids
      assert :refactor in ids
      assert :test_generate in ids
    end

    test "returns 11 built-in profiles" do
      assert length(TaskProfile.list()) == 11
    end

    test "all listed IDs have corresponding profiles" do
      for id <- TaskProfile.list() do
        assert TaskProfile.get(id) != nil, "Profile for #{id} should exist"
      end
    end
  end

  describe "local_preferred/0" do
    test "returns profiles with prefer_local: true" do
      profiles = TaskProfile.local_preferred()

      assert is_list(profiles)
      assert length(profiles) > 0

      for profile <- profiles do
        assert %TaskProfile{} = profile

        assert profile.prefer_local == true,
               "Expected #{profile.id} to have prefer_local: true"
      end
    end

    test "includes :draft, :summarize, :classify, :extract, :embed" do
      ids = TaskProfile.local_preferred() |> Enum.map(& &1.id)

      assert :draft in ids
      assert :summarize in ids
      assert :classify in ids
      assert :extract in ids
      assert :embed in ids
    end

    test "does not include remote-preferred profiles" do
      ids = TaskProfile.local_preferred() |> Enum.map(& &1.id)

      refute :review in ids
      refute :reason in ids
      refute :tool_orchestrate in ids
    end
  end

  describe "remote_required/0" do
    test "returns profiles without prefer_local" do
      profiles = TaskProfile.remote_required()

      assert is_list(profiles)
      assert length(profiles) > 0

      for profile <- profiles do
        assert %TaskProfile{} = profile

        assert profile.prefer_local == false,
               "Expected #{profile.id} to have prefer_local: false"
      end
    end

    test "includes :review, :reason, :tool_orchestrate" do
      ids = TaskProfile.remote_required() |> Enum.map(& &1.id)

      assert :review in ids
      assert :reason in ids
      assert :tool_orchestrate in ids
    end

    test "local_preferred and remote_required cover all profiles" do
      local_ids = TaskProfile.local_preferred() |> Enum.map(& &1.id) |> MapSet.new()
      remote_ids = TaskProfile.remote_required() |> Enum.map(& &1.id) |> MapSet.new()
      all_ids = TaskProfile.list() |> MapSet.new()

      assert MapSet.union(local_ids, remote_ids) == all_ids
    end

    test "local_preferred and remote_required are disjoint" do
      local_ids = TaskProfile.local_preferred() |> Enum.map(& &1.id) |> MapSet.new()
      remote_ids = TaskProfile.remote_required() |> Enum.map(& &1.id) |> MapSet.new()

      assert MapSet.intersection(local_ids, remote_ids) == MapSet.new()
    end
  end
end
