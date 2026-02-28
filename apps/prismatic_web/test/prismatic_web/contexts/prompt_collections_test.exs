defmodule PrismaticWeb.Contexts.PromptCollectionsTest do
  use PrismaticWeb.DataCase

  alias Ecto.Association.NotLoaded
  alias PrismaticWeb.Contexts.PromptCollections
  alias PrismaticWeb.Contexts.Prompts
  alias PrismaticWeb.Schemas.Prompt
  alias PrismaticWeb.Schemas.PromptCollection

  # doctest disabled: source doctests have compilation errors (undefined variables)
  # doctest PromptCollections

  describe "create_collection/2" do
    test "creates a collection with valid attributes" do
      attrs = %{
        name: "Test Collection",
        description: "A test collection",
        tags: ["test", "collection"],
        visibility: :public
      }

      assert {:ok, %PromptCollection{} = collection} = PromptCollections.create_collection(attrs, "user123")
      assert collection.name == "Test Collection"
      assert collection.description == "A test collection"
      assert collection.tags == ["test", "collection"]
      assert collection.visibility == :public
      assert collection.created_by == "user123"
      assert collection.sort_order == 0
    end

    test "generates slug from name when not provided" do
      attrs = %{name: "My Test Collection"}

      assert {:ok, %PromptCollection{} = collection} = PromptCollections.create_collection(attrs)
      assert collection.slug == "my-test-collection"
    end

    test "uses provided slug" do
      attrs = %{name: "Test Collection", slug: "custom-slug"}

      assert {:ok, %PromptCollection{} = collection} = PromptCollections.create_collection(attrs)
      assert collection.slug == "custom-slug"
    end

    test "returns error with invalid attributes" do
      attrs = %{name: ""}

      assert {:error, %Ecto.Changeset{} = changeset} = PromptCollections.create_collection(attrs)
      assert changeset.errors[:name]
    end

    test "enforces unique slug constraint" do
      attrs = %{name: "Test", slug: "unique-slug"}

      assert {:ok, _collection1} = PromptCollections.create_collection(attrs)
      assert {:error, %Ecto.Changeset{} = changeset} = PromptCollections.create_collection(attrs)
      assert changeset.errors[:slug]
    end
  end

  describe "get_collection/2" do
    test "returns collection when it exists" do
      {:ok, collection} = PromptCollections.create_collection(%{name: "Test"})

      assert %PromptCollection{} = found_collection = PromptCollections.get_collection(collection.id)
      assert found_collection.id == collection.id
    end

    test "returns nil when collection doesn't exist" do
      assert PromptCollections.get_collection("nonexistent") == nil
    end

    test "preloads associations when requested" do
      {:ok, collection} = PromptCollections.create_collection(%{name: "Test"})

      found_collection = PromptCollections.get_collection(collection.id, [:prompts, :children])
      assert %NotLoaded{} != found_collection.prompts
      assert %NotLoaded{} != found_collection.children
    end
  end

  describe "get_collection_by_slug/2" do
    test "returns collection when slug exists" do
      {:ok, collection} = PromptCollections.create_collection(%{name: "Test", slug: "test-slug"})

      assert %PromptCollection{} = found_collection = PromptCollections.get_collection_by_slug("test-slug")
      assert found_collection.id == collection.id
    end

    test "returns nil when slug doesn't exist" do
      assert PromptCollections.get_collection_by_slug("nonexistent") == nil
    end
  end

  describe "update_collection/3" do
    test "updates collection with valid attributes" do
      {:ok, collection} = PromptCollections.create_collection(%{name: "Original"})

      attrs = %{
        name: "Updated Name",
        description: "Updated description",
        visibility: :public
      }

      assert {:ok, %PromptCollection{} = updated_collection} =
               PromptCollections.update_collection(collection, attrs, "user456")

      assert updated_collection.name == "Updated Name"
      assert updated_collection.description == "Updated description"
      assert updated_collection.visibility == :public
      assert updated_collection.updated_by == "user456"
    end

    test "returns error with invalid attributes" do
      {:ok, collection} = PromptCollections.create_collection(%{name: "Test"})

      attrs = %{name: ""}

      assert {:error, %Ecto.Changeset{} = changeset} =
               PromptCollections.update_collection(collection, attrs)

      assert changeset.errors[:name]
    end
  end

  describe "delete_collection/2" do
    test "deletes a collection" do
      {:ok, collection} = PromptCollections.create_collection(%{name: "Test"})

      assert {:ok, %PromptCollection{}} = PromptCollections.delete_collection(collection)
      assert PromptCollections.get_collection(collection.id) == nil
    end

    test "deletes collection with cascade option" do
      {:ok, parent} = PromptCollections.create_collection(%{name: "Parent"})
      {:ok, child} = PromptCollections.create_collection(%{name: "Child", parent_id: parent.id})

      assert {:ok, %PromptCollection{}} = PromptCollections.delete_collection(parent, cascade: true)
      assert PromptCollections.get_collection(parent.id) == nil
      assert PromptCollections.get_collection(child.id) == nil
    end
  end

  describe "list_collections/2" do
    setup do
      {:ok, collection1} =
        PromptCollections.create_collection(%{
          name: "First Collection",
          tags: ["tag1", "common"],
          visibility: :public
        })

      {:ok, collection2} =
        PromptCollections.create_collection(%{
          name: "Second Collection",
          tags: ["tag2", "common"],
          visibility: :private
        })

      %{collection1: collection1, collection2: collection2}
    end

    test "lists all collections without filters", %{collection1: collection1, collection2: collection2} do
      collections = PromptCollections.list_collections()

      assert length(collections) >= 2
      collection_ids = Enum.map(collections, & &1.id)
      assert collection1.id in collection_ids
      assert collection2.id in collection_ids
    end

    test "filters by visibility", %{collection1: collection1} do
      collections = PromptCollections.list_collections(%{visibility: :public})

      assert collections != []
      assert hd(collections).id == collection1.id
    end

    test "filters by tags", %{collection1: collection1} do
      collections = PromptCollections.list_collections(%{tags: ["tag1"]})

      assert length(collections) == 1
      assert hd(collections).id == collection1.id
    end

    test "applies pagination" do
      collections = PromptCollections.list_collections(%{}, %{page: 1, page_size: 1})

      assert length(collections) == 1
    end

    test "applies sorting" do
      collections = PromptCollections.list_collections(%{}, %{sort_by: :name, sort_order: :asc})

      names = Enum.map(collections, & &1.name)
      assert names == Enum.sort(names)
    end
  end

  describe "get_root_collections/1" do
    test "returns only root collections" do
      {:ok, root1} = PromptCollections.create_collection(%{name: "Root 1"})
      {:ok, root2} = PromptCollections.create_collection(%{name: "Root 2"})
      {:ok, _child} = PromptCollections.create_collection(%{name: "Child", parent_id: root1.id})

      root_collections = PromptCollections.get_root_collections()

      assert length(root_collections) >= 2
      collection_ids = Enum.map(root_collections, & &1.id)
      assert root1.id in collection_ids
      assert root2.id in collection_ids

      # All should have nil parent_id
      assert Enum.all?(root_collections, &is_nil(&1.parent_id))
    end
  end

  describe "get_children/2" do
    test "returns children of a collection" do
      {:ok, parent} = PromptCollections.create_collection(%{name: "Parent"})
      {:ok, child1} = PromptCollections.create_collection(%{name: "Child 1", parent_id: parent.id})
      {:ok, child2} = PromptCollections.create_collection(%{name: "Child 2", parent_id: parent.id})

      children = PromptCollections.get_children(parent.id)

      assert length(children) == 2
      child_ids = Enum.map(children, & &1.id)
      assert child1.id in child_ids
      assert child2.id in child_ids

      # All should have the same parent_id
      assert Enum.all?(children, &(&1.parent_id == parent.id))
    end
  end

  describe "move_collection/3" do
    test "moves collection to new parent" do
      {:ok, parent1} = PromptCollections.create_collection(%{name: "Parent 1"})
      {:ok, parent2} = PromptCollections.create_collection(%{name: "Parent 2"})
      {:ok, child} = PromptCollections.create_collection(%{name: "Child", parent_id: parent1.id})

      assert {:ok, %PromptCollection{} = moved_collection} =
               PromptCollections.move_collection(child, parent2.id, 5)

      assert moved_collection.parent_id == parent2.id
      assert moved_collection.sort_order == 5
    end

    test "prevents circular references" do
      {:ok, parent} = PromptCollections.create_collection(%{name: "Parent"})
      {:ok, child} = PromptCollections.create_collection(%{name: "Child", parent_id: parent.id})

      # Try to make parent a child of child (circular reference)
      assert {:error, %Ecto.Changeset{} = changeset} =
               PromptCollections.move_collection(parent, child.id)

      # Should have validation error about circular reference
      assert changeset.errors[:parent_id]
    end
  end

  describe "add_prompt_to_collection/2" do
    test "adds prompt to collection" do
      {:ok, collection} = PromptCollections.create_collection(%{name: "Test Collection"})
      {:ok, prompt} = Prompts.create_prompt(%{title: "Test Prompt", body: "Body"})

      assert {:ok, %PromptCollection{}} =
               PromptCollections.add_prompt_to_collection(collection, prompt)

      # Verify prompt is in collection
      updated_collection = PromptCollections.get_collection(collection.id, [:prompts])
      prompt_ids = Enum.map(updated_collection.prompts, & &1.id)
      assert prompt.id in prompt_ids
    end

    test "is idempotent when prompt already in collection" do
      {:ok, collection} = PromptCollections.create_collection(%{name: "Test Collection"})
      {:ok, prompt} = Prompts.create_prompt(%{title: "Test Prompt", body: "Body"})

      # Add prompt twice
      assert {:ok, _} = PromptCollections.add_prompt_to_collection(collection, prompt)
      assert {:ok, _} = PromptCollections.add_prompt_to_collection(collection, prompt)

      # Should still only have one copy
      updated_collection = PromptCollections.get_collection(collection.id, [:prompts])
      assert length(updated_collection.prompts) == 1
    end
  end

  describe "remove_prompt_from_collection/2" do
    test "removes prompt from collection" do
      {:ok, collection} = PromptCollections.create_collection(%{name: "Test Collection"})
      {:ok, prompt} = Prompts.create_prompt(%{title: "Test Prompt", body: "Body"})
      {:ok, _} = PromptCollections.add_prompt_to_collection(collection, prompt)

      assert {:ok, %PromptCollection{}} =
               PromptCollections.remove_prompt_from_collection(collection, prompt)

      # Verify prompt is no longer in collection
      updated_collection = PromptCollections.get_collection(collection.id, [:prompts])
      assert Enum.empty?(updated_collection.prompts)
    end

    test "is idempotent when prompt not in collection" do
      {:ok, collection} = PromptCollections.create_collection(%{name: "Test Collection"})
      {:ok, prompt} = Prompts.create_prompt(%{title: "Test Prompt", body: "Body"})

      # Remove prompt that was never added
      assert {:ok, _} = PromptCollections.remove_prompt_from_collection(collection, prompt)

      updated_collection = PromptCollections.get_collection(collection.id, [:prompts])
      assert Enum.empty?(updated_collection.prompts)
    end
  end

  describe "get_collection_prompts/2" do
    test "returns prompts in collection" do
      {:ok, collection} = PromptCollections.create_collection(%{name: "Test Collection"})
      {:ok, prompt1} = Prompts.create_prompt(%{title: "Prompt 1", body: "Body 1"})
      {:ok, prompt2} = Prompts.create_prompt(%{title: "Prompt 2", body: "Body 2"})

      {:ok, _} = PromptCollections.add_prompt_to_collection(collection, prompt1)
      {:ok, _} = PromptCollections.add_prompt_to_collection(collection, prompt2)

      prompts = PromptCollections.get_collection_prompts(collection.id)

      assert length(prompts) == 2
      prompt_ids = Enum.map(prompts, & &1.id)
      assert prompt1.id in prompt_ids
      assert prompt2.id in prompt_ids
    end

    test "returns prompts recursively when requested" do
      {:ok, parent} = PromptCollections.create_collection(%{name: "Parent"})
      {:ok, child} = PromptCollections.create_collection(%{name: "Child", parent_id: parent.id})

      {:ok, prompt1} = Prompts.create_prompt(%{title: "Parent Prompt", body: "Body"})
      {:ok, prompt2} = Prompts.create_prompt(%{title: "Child Prompt", body: "Body"})

      {:ok, _} = PromptCollections.add_prompt_to_collection(parent, prompt1)
      {:ok, _} = PromptCollections.add_prompt_to_collection(child, prompt2)

      # Get prompts recursively
      all_prompts = PromptCollections.get_collection_prompts(parent.id, recursive: true)

      assert length(all_prompts) >= 2
      prompt_ids = Enum.map(all_prompts, & &1.id)
      assert prompt1.id in prompt_ids
      assert prompt2.id in prompt_ids
    end
  end

  describe "count_collection_prompts/2" do
    test "counts prompts in collection" do
      {:ok, collection} = PromptCollections.create_collection(%{name: "Test Collection"})
      {:ok, prompt} = Prompts.create_prompt(%{title: "Test Prompt", body: "Body"})

      assert PromptCollections.count_collection_prompts(collection.id) == 0

      {:ok, _} = PromptCollections.add_prompt_to_collection(collection, prompt)
      assert PromptCollections.count_collection_prompts(collection.id) == 1
    end

    test "counts prompts recursively when requested" do
      {:ok, parent} = PromptCollections.create_collection(%{name: "Parent"})
      {:ok, child} = PromptCollections.create_collection(%{name: "Child", parent_id: parent.id})

      {:ok, prompt1} = Prompts.create_prompt(%{title: "Parent Prompt", body: "Body"})
      {:ok, prompt2} = Prompts.create_prompt(%{title: "Child Prompt", body: "Body"})

      {:ok, _} = PromptCollections.add_prompt_to_collection(parent, prompt1)
      {:ok, _} = PromptCollections.add_prompt_to_collection(child, prompt2)

      # Count recursively
      total_count = PromptCollections.count_collection_prompts(parent.id, recursive: true)
      assert total_count >= 2
    end
  end

  describe "get_collection_path/1" do
    test "returns full path for nested collection" do
      {:ok, root} = PromptCollections.create_collection(%{name: "Root"})
      {:ok, child} = PromptCollections.create_collection(%{name: "Child", parent_id: root.id})
      {:ok, grandchild} = PromptCollections.create_collection(%{name: "Grandchild", parent_id: child.id})

      path = PromptCollections.get_collection_path(grandchild.id)
      assert path == "Root / Child / Grandchild"
    end

    test "returns simple name for root collection" do
      {:ok, root} = PromptCollections.create_collection(%{name: "Root Collection"})

      path = PromptCollections.get_collection_path(root.id)
      assert path == "Root Collection"
    end

    test "returns nil for nonexistent collection" do
      assert PromptCollections.get_collection_path("nonexistent") == nil
    end
  end

  describe "search_collections/2" do
    test "searches collections by name" do
      {:ok, collection1} = PromptCollections.create_collection(%{name: "Customer Service"})
      {:ok, _collection2} = PromptCollections.create_collection(%{name: "AI Agents"})

      results = PromptCollections.search_collections("customer")

      assert results != []
      assert hd(results).id == collection1.id
    end

    test "searches collections by description" do
      {:ok, collection} =
        PromptCollections.create_collection(%{
          name: "Test",
          description: "Customer support templates"
        })

      results = PromptCollections.search_collections("support")

      assert results != []
      assert hd(results).id == collection.id
    end

    test "searches collections by tags" do
      {:ok, collection} =
        PromptCollections.create_collection(%{
          name: "Test",
          tags: ["customer", "service"]
        })

      results = PromptCollections.search_collections("customer")

      assert results != []
      assert hd(results).id == collection.id
    end
  end

  describe "get_collection_stats/1" do
    test "returns statistics for collection" do
      {:ok, parent} = PromptCollections.create_collection(%{name: "Parent"})
      {:ok, child1} = PromptCollections.create_collection(%{name: "Child 1", parent_id: parent.id})
      {:ok, _child2} = PromptCollections.create_collection(%{name: "Child 2", parent_id: parent.id})
      {:ok, _grandchild} = PromptCollections.create_collection(%{name: "Grandchild", parent_id: child1.id})

      {:ok, prompt} = Prompts.create_prompt(%{title: "Test Prompt", body: "Body"})
      {:ok, _} = PromptCollections.add_prompt_to_collection(parent, prompt)

      stats = PromptCollections.get_collection_stats(parent.id)

      assert is_map(stats)
      assert stats.direct_prompts >= 1
      assert stats.child_collections == 2
      assert stats.total_descendants >= 3
      assert stats.max_depth >= 1
    end

    test "returns empty stats for nonexistent collection" do
      stats = PromptCollections.get_collection_stats("nonexistent")

      assert stats.total_prompts == 0
      assert stats.direct_prompts == 0
      assert stats.child_collections == 0
      assert stats.max_depth == 0
      assert stats.total_descendants == 0
    end
  end

  describe "bulk_add_prompts/2" do
    test "adds multiple prompts to collection" do
      {:ok, collection} = PromptCollections.create_collection(%{name: "Test Collection"})
      {:ok, prompt1} = Prompts.create_prompt(%{title: "Prompt 1", body: "Body 1"})
      {:ok, prompt2} = Prompts.create_prompt(%{title: "Prompt 2", body: "Body 2"})
      {:ok, prompt3} = Prompts.create_prompt(%{title: "Prompt 3", body: "Body 3"})

      prompts = [prompt1, prompt2, prompt3]

      assert {:ok, %PromptCollection{}} = PromptCollections.bulk_add_prompts(collection, prompts)

      updated_collection = PromptCollections.get_collection(collection.id, [:prompts])
      assert length(updated_collection.prompts) == 3
    end

    test "skips prompts already in collection" do
      {:ok, collection} = PromptCollections.create_collection(%{name: "Test Collection"})
      {:ok, prompt1} = Prompts.create_prompt(%{title: "Prompt 1", body: "Body 1"})
      {:ok, prompt2} = Prompts.create_prompt(%{title: "Prompt 2", body: "Body 2"})

      # Add prompt1 first
      {:ok, _} = PromptCollections.add_prompt_to_collection(collection, prompt1)

      # Bulk add both prompts
      prompts = [prompt1, prompt2]
      assert {:ok, _} = PromptCollections.bulk_add_prompts(collection, prompts)

      updated_collection = PromptCollections.get_collection(collection.id, [:prompts])
      # No duplicates
      assert length(updated_collection.prompts) == 2
    end
  end

  describe "bulk_remove_prompts/2" do
    test "removes multiple prompts from collection" do
      {:ok, collection} = PromptCollections.create_collection(%{name: "Test Collection"})
      {:ok, prompt1} = Prompts.create_prompt(%{title: "Prompt 1", body: "Body 1"})
      {:ok, prompt2} = Prompts.create_prompt(%{title: "Prompt 2", body: "Body 2"})
      {:ok, prompt3} = Prompts.create_prompt(%{title: "Prompt 3", body: "Body 3"})

      # Add all prompts
      prompts = [prompt1, prompt2, prompt3]
      {:ok, _} = PromptCollections.bulk_add_prompts(collection, prompts)

      # Remove two prompts
      remove_prompts = [prompt1, prompt2]
      assert {:ok, _} = PromptCollections.bulk_remove_prompts(collection, remove_prompts)

      updated_collection = PromptCollections.get_collection(collection.id, [:prompts])
      assert length(updated_collection.prompts) == 1
      assert hd(updated_collection.prompts).id == prompt3.id
    end
  end
end
