defmodule Prismatic.LLM.PromptLibraryTest do
  use ExUnit.Case, async: false

  alias Prismatic.LLM.PromptLibrary

  doctest Prismatic.LLM.PromptLibrary

  setup do
    # Start the PromptLibrary for each test
    {:ok, _pid} = start_supervised(PromptLibrary)

    # Clear any existing data
    :ets.delete_all_objects(:prompt_library)

    :ok
  end

  describe "get/1" do
    test "returns error for nonexistent prompt" do
      assert {:error, :not_found} = PromptLibrary.get("nonexistent")
    end

    test "returns prompt when it exists" do
      prompt = %{key: "test", content: "Test content", metadata: %{}}
      :ok = PromptLibrary.put("test", prompt)

      assert {:ok, ^prompt} = PromptLibrary.get("test")
    end

    test "returns stable map structure" do
      prompt = %{key: "stable_test", content: "Content", metadata: %{tags: ["test"]}}
      :ok = PromptLibrary.put("stable_test", prompt)

      assert {:ok, result} = PromptLibrary.get("stable_test")
      assert is_map(result)
      assert result.key == "stable_test"
      assert result.content == "Content"
      assert is_map(result.metadata)
    end
  end

  describe "search/1" do
    test "returns empty list when no matches" do
      assert {:ok, []} = PromptLibrary.search("nonexistent_term")
    end

    test "finds prompts by key" do
      prompt1 = %{key: "analysis_prompt", content: "Content", metadata: %{}}
      prompt2 = %{key: "synthesis_prompt", content: "Content", metadata: %{}}
      :ok = PromptLibrary.put("analysis_prompt", prompt1)
      :ok = PromptLibrary.put("synthesis_prompt", prompt2)

      assert {:ok, results} = PromptLibrary.search("analysis")
      assert length(results) == 1
      assert hd(results).key == "analysis_prompt"
    end

    test "finds prompts by content" do
      prompt = %{key: "test", content: "This is for data analysis", metadata: %{}}
      :ok = PromptLibrary.put("test", prompt)

      assert {:ok, results} = PromptLibrary.search("analysis")
      assert length(results) == 1
    end

    test "finds prompts by metadata" do
      prompt = %{key: "test", content: "Content", metadata: %{category: "analysis"}}
      :ok = PromptLibrary.put("test", prompt)

      assert {:ok, results} = PromptLibrary.search("analysis")
      assert length(results) == 1
    end

    test "search is case insensitive" do
      prompt = %{key: "TEST", content: "Content", metadata: %{}}
      :ok = PromptLibrary.put("TEST", prompt)

      assert {:ok, results} = PromptLibrary.search("test")
      assert length(results) == 1
    end

    test "returns list of maps" do
      prompt = %{key: "test", content: "Content", metadata: %{}}
      :ok = PromptLibrary.put("test", prompt)

      assert {:ok, results} = PromptLibrary.search("test")
      assert is_list(results)
      assert Enum.all?(results, &is_map/1)
    end
  end

  describe "list/1" do
    test "returns empty list when no prompts exist" do
      assert {:ok, []} = PromptLibrary.list()
    end

    test "returns all prompts" do
      prompt1 = %{key: "prompt1", content: "Content 1", metadata: %{}}
      prompt2 = %{key: "prompt2", content: "Content 2", metadata: %{}}
      :ok = PromptLibrary.put("prompt1", prompt1)
      :ok = PromptLibrary.put("prompt2", prompt2)

      assert {:ok, results} = PromptLibrary.list()
      assert length(results) == 2
    end

    test "respects limit option" do
      for i <- 1..10 do
        prompt = %{key: "prompt#{i}", content: "Content #{i}", metadata: %{}}
        :ok = PromptLibrary.put("prompt#{i}", prompt)
      end

      assert {:ok, results} = PromptLibrary.list(limit: 5)
      assert length(results) == 5
    end

    test "respects offset option" do
      for i <- 1..10 do
        prompt = %{key: "prompt#{i}", content: "Content #{i}", metadata: %{}}
        :ok = PromptLibrary.put("prompt#{i}", prompt)
      end

      assert {:ok, results} = PromptLibrary.list(offset: 5, limit: 10)
      assert length(results) == 5
    end

    test "returns stable list structure" do
      prompt = %{key: "test", content: "Content", metadata: %{}}
      :ok = PromptLibrary.put("test", prompt)

      assert {:ok, results} = PromptLibrary.list()
      assert is_list(results)
      assert Enum.all?(results, &is_map/1)
    end
  end

  describe "put/2" do
    test "stores prompt successfully" do
      prompt = %{key: "new_prompt", content: "New content", metadata: %{}}
      assert :ok = PromptLibrary.put("new_prompt", prompt)

      assert {:ok, ^prompt} = PromptLibrary.get("new_prompt")
    end

    test "overwrites existing prompt" do
      prompt1 = %{key: "test", content: "Original", metadata: %{}}
      prompt2 = %{key: "test", content: "Updated", metadata: %{}}

      :ok = PromptLibrary.put("test", prompt1)
      :ok = PromptLibrary.put("test", prompt2)

      assert {:ok, result} = PromptLibrary.get("test")
      assert result.content == "Updated"
    end
  end

  describe "delete/1" do
    test "removes prompt from library" do
      prompt = %{key: "to_delete", content: "Content", metadata: %{}}
      :ok = PromptLibrary.put("to_delete", prompt)

      assert {:ok, _} = PromptLibrary.get("to_delete")

      :ok = PromptLibrary.delete("to_delete")

      assert {:error, :not_found} = PromptLibrary.get("to_delete")
    end

    test "succeeds even if prompt doesn't exist" do
      assert :ok = PromptLibrary.delete("nonexistent")
    end
  end

  describe "type stability" do
    test "get/1 always returns {:ok, map()} or {:error, :not_found}" do
      # Empty state
      result = PromptLibrary.get("test")
      assert {:error, :not_found} = result

      # With data
      prompt = %{key: "test", content: "Content", metadata: %{}}
      :ok = PromptLibrary.put("test", prompt)

      result = PromptLibrary.get("test")
      assert {:ok, data} = result
      assert is_map(data)
    end

    test "search/1 always returns {:ok, list(map())}" do
      # Empty state
      assert {:ok, results} = PromptLibrary.search("anything")
      assert is_list(results)
      assert Enum.empty?(results)

      # With data
      prompt = %{key: "test", content: "Content", metadata: %{}}
      :ok = PromptLibrary.put("test", prompt)

      assert {:ok, results} = PromptLibrary.search("test")
      assert is_list(results)
      assert Enum.all?(results, &is_map/1)
    end

    test "list/1 always returns {:ok, list(map())}" do
      # Empty state
      assert {:ok, results} = PromptLibrary.list()
      assert is_list(results)
      assert Enum.empty?(results)

      # With data
      prompt = %{key: "test", content: "Content", metadata: %{}}
      :ok = PromptLibrary.put("test", prompt)

      assert {:ok, results} = PromptLibrary.list()
      assert is_list(results)
      assert Enum.all?(results, &is_map/1)
    end
  end
end
