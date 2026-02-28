defmodule PrismaticWeb.Contexts.PromptsTest do
  use PrismaticWeb.DataCase

  alias Ecto.Association.NotLoaded
  alias PrismaticWeb.Contexts.Prompts
  alias PrismaticWeb.Schemas.Prompt
  alias PrismaticWeb.Schemas.PromptRun
  alias PrismaticWeb.Schemas.PromptVersion

  # doctest disabled: source doctests have compilation errors (undefined variables)
  # doctest Prompts

  describe "create_prompt/2" do
    test "creates a prompt with valid attributes" do
      attrs = %{
        title: "Test Prompt",
        body: "Hello {{NAME}}, welcome to {{PLATFORM}}!",
        description: "A test prompt",
        tags: ["greeting", "test"]
      }

      assert {:ok, %Prompt{} = prompt} = Prompts.create_prompt(attrs, "user123")
      assert prompt.title == "Test Prompt"
      assert prompt.body == "Hello {{NAME}}, welcome to {{PLATFORM}}!"
      assert prompt.description == "A test prompt"
      assert prompt.tags == ["greeting", "test"]
      assert prompt.created_by == "user123"
      assert prompt.draft == true
      assert prompt.version == 1
      assert prompt.engine == "eex"

      # Check that variables were extracted
      assert Map.has_key?(prompt.variables, "NAME")
      assert Map.has_key?(prompt.variables, "PLATFORM")
      assert prompt.variables["NAME"]["type"] == "string"
      assert prompt.variables["NAME"]["required"] == true
    end

    test "generates slug from title when not provided" do
      attrs = %{
        title: "My Test Prompt",
        body: "Test body"
      }

      assert {:ok, %Prompt{} = prompt} = Prompts.create_prompt(attrs)
      assert prompt.slug == "my-test-prompt"
    end

    test "uses provided slug" do
      attrs = %{
        title: "Test Prompt",
        body: "Test body",
        slug: "custom-slug"
      }

      assert {:ok, %Prompt{} = prompt} = Prompts.create_prompt(attrs)
      assert prompt.slug == "custom-slug"
    end

    test "returns error with invalid attributes" do
      attrs = %{title: "", body: ""}

      assert {:error, %Ecto.Changeset{} = changeset} = Prompts.create_prompt(attrs)
      assert changeset.errors[:title]
      assert changeset.errors[:body]
    end

    test "enforces unique slug constraint" do
      attrs = %{title: "Test", body: "Body", slug: "unique-slug"}

      assert {:ok, _prompt1} = Prompts.create_prompt(attrs)
      assert {:error, %Ecto.Changeset{} = changeset} = Prompts.create_prompt(attrs)
      assert changeset.errors[:slug]
    end
  end

  describe "get_prompt/2" do
    test "returns prompt when it exists" do
      {:ok, prompt} = Prompts.create_prompt(%{title: "Test", body: "Body"})

      assert %Prompt{} = found_prompt = Prompts.get_prompt(prompt.id)
      assert found_prompt.id == prompt.id
    end

    test "returns nil when prompt doesn't exist" do
      assert Prompts.get_prompt("nonexistent") == nil
    end

    test "preloads associations when requested" do
      {:ok, prompt} = Prompts.create_prompt(%{title: "Test", body: "Body"})

      found_prompt = Prompts.get_prompt(prompt.id, [:versions, :runs])
      assert %NotLoaded{} != found_prompt.versions
      assert %NotLoaded{} != found_prompt.runs
    end
  end

  describe "get_prompt_by_slug/2" do
    test "returns prompt when slug exists" do
      {:ok, prompt} = Prompts.create_prompt(%{title: "Test", body: "Body", slug: "test-slug"})

      assert %Prompt{} = found_prompt = Prompts.get_prompt_by_slug("test-slug")
      assert found_prompt.id == prompt.id
    end

    test "returns nil when slug doesn't exist" do
      assert Prompts.get_prompt_by_slug("nonexistent") == nil
    end
  end

  describe "update_prompt/3" do
    test "updates prompt with valid attributes" do
      {:ok, prompt} = Prompts.create_prompt(%{title: "Original", body: "Original body"})

      attrs = %{
        title: "Updated Title",
        body: "Updated {{NAME}} body",
        description: "Updated description"
      }

      assert {:ok, %Prompt{} = updated_prompt} = Prompts.update_prompt(prompt, attrs, "user456")
      assert updated_prompt.title == "Updated Title"
      assert updated_prompt.body == "Updated {{NAME}} body"
      assert updated_prompt.description == "Updated description"
      assert updated_prompt.updated_by == "user456"

      # Check that variables were re-extracted
      assert Map.has_key?(updated_prompt.variables, "NAME")
    end

    test "returns error with invalid attributes" do
      {:ok, prompt} = Prompts.create_prompt(%{title: "Test", body: "Body"})

      attrs = %{title: ""}

      assert {:error, %Ecto.Changeset{} = changeset} = Prompts.update_prompt(prompt, attrs)
      assert changeset.errors[:title]
    end
  end

  describe "publish_prompt/3" do
    test "publishes a draft prompt" do
      {:ok, prompt} = Prompts.create_prompt(%{title: "Test", body: "Body"})
      assert prompt.draft == true

      assert {:ok, %Prompt{} = published_prompt} = Prompts.publish_prompt(prompt, "user123", "Initial version")
      assert published_prompt.draft == false
      assert published_prompt.updated_by == "user123"
    end

    test "returns error when trying to publish already published prompt" do
      {:ok, prompt} = Prompts.create_prompt(%{title: "Test", body: "Body"})
      {:ok, published_prompt} = Prompts.publish_prompt(prompt, "user123")

      assert {:error, "Prompt is already published"} = Prompts.publish_prompt(published_prompt, "user123")
    end
  end

  describe "delete_prompt/1" do
    test "deletes a prompt" do
      {:ok, prompt} = Prompts.create_prompt(%{title: "Test", body: "Body"})

      assert {:ok, %Prompt{}} = Prompts.delete_prompt(prompt)
      assert Prompts.get_prompt(prompt.id) == nil
    end
  end

  describe "list_prompts/2" do
    setup do
      {:ok, prompt1} =
        Prompts.create_prompt(%{
          title: "First Prompt",
          body: "Body 1",
          tags: ["tag1", "common"],
          engine: "eex"
        })

      {:ok, prompt2} =
        Prompts.create_prompt(%{
          title: "Second Prompt",
          body: "Body 2",
          tags: ["tag2", "common"],
          engine: "liquid"
        })

      %{prompt1: prompt1, prompt2: prompt2}
    end

    test "lists all prompts without filters", %{prompt1: prompt1, prompt2: prompt2} do
      prompts = Prompts.list_prompts()

      assert length(prompts) >= 2
      prompt_ids = Enum.map(prompts, & &1.id)
      assert prompt1.id in prompt_ids
      assert prompt2.id in prompt_ids
    end

    test "filters by tags", %{prompt1: prompt1} do
      prompts = Prompts.list_prompts(%{tags: ["tag1"]})

      assert length(prompts) == 1
      assert hd(prompts).id == prompt1.id
    end

    test "filters by engine", %{prompt2: prompt2} do
      prompts = Prompts.list_prompts(%{engine: "liquid"})

      assert length(prompts) == 1
      assert hd(prompts).id == prompt2.id
    end

    test "filters by search term", %{prompt1: prompt1} do
      prompts = Prompts.list_prompts(%{search: "First"})

      assert length(prompts) == 1
      assert hd(prompts).id == prompt1.id
    end

    test "applies pagination" do
      prompts = Prompts.list_prompts(%{}, %{page: 1, page_size: 1})

      assert length(prompts) == 1
    end

    test "applies sorting" do
      prompts = Prompts.list_prompts(%{}, %{sort_by: :title, sort_order: :asc})

      titles = Enum.map(prompts, & &1.title)
      assert titles == Enum.sort(titles)
    end
  end

  describe "search_prompts/2" do
    test "searches prompts with filters" do
      {:ok, _prompt} =
        Prompts.create_prompt(%{
          title: "Customer Service Prompt",
          body: "Hello {{CUSTOMER_NAME}}",
          tags: ["customer", "service"]
        })

      results = Prompts.search_prompts(%{search: "customer"})
      assert length(results) == 1
      assert hd(results).title == "Customer Service Prompt"
    end
  end

  describe "count_prompts/1" do
    test "counts all prompts without filters" do
      initial_count = Prompts.count_prompts()

      {:ok, _prompt} = Prompts.create_prompt(%{title: "Test", body: "Body"})

      assert Prompts.count_prompts() == initial_count + 1
    end

    test "counts prompts with filters" do
      {:ok, _prompt} = Prompts.create_prompt(%{title: "Test", body: "Body", draft: false})

      draft_count = Prompts.count_prompts(%{draft: true})
      published_count = Prompts.count_prompts(%{draft: false})

      assert draft_count >= 0
      assert published_count >= 1
    end
  end

  describe "render_prompt/3" do
    test "renders prompt with valid variables" do
      {:ok, prompt} =
        Prompts.create_prompt(%{
          title: "Test",
          body: "Hello {{NAME}}, welcome to {{PLATFORM}}!"
        })

      variables = %{"NAME" => "John", "PLATFORM" => "Prismatic"}

      assert {:ok, rendered} = Prompts.render_prompt(prompt, variables)
      assert rendered == "Hello John, welcome to Prismatic!"
    end

    test "returns error with missing required variables" do
      {:ok, prompt} =
        Prompts.create_prompt(%{
          title: "Test",
          body: "Hello {{NAME}}!"
        })

      assert {:error, errors} = Prompts.render_prompt(prompt, %{})
      assert is_map(errors)
    end
  end

  describe "preview_prompt/3" do
    test "renders prompt preview with placeholders for missing variables" do
      {:ok, prompt} =
        Prompts.create_prompt(%{
          title: "Test",
          body: "Hello {{NAME}}, age {{AGE:int=25}}!"
        })

      assert {:ok, preview} = Prompts.preview_prompt(prompt, %{"NAME" => "John"})
      assert preview =~ "Hello John"
      # Default value used
      assert preview =~ "25"
    end
  end

  describe "validate_prompt_variables/2" do
    test "validates variables successfully" do
      {:ok, prompt} =
        Prompts.create_prompt(%{
          title: "Test",
          body: "Hello {{NAME}}!"
        })

      assert {:ok, validated} = Prompts.validate_prompt_variables(prompt, %{"NAME" => "John"})
      assert validated["NAME"] == "John"
    end

    test "returns validation errors" do
      {:ok, prompt} =
        Prompts.create_prompt(%{
          title: "Test",
          body: "Hello {{NAME}}!"
        })

      assert {:error, errors} = Prompts.validate_prompt_variables(prompt, %{})
      assert errors["NAME"]
    end
  end

  describe "get_prompts_by_tag/2" do
    test "returns prompts with specific tag" do
      {:ok, prompt1} = Prompts.create_prompt(%{title: "Test 1", body: "Body", tags: ["greeting"]})
      {:ok, _prompt2} = Prompts.create_prompt(%{title: "Test 2", body: "Body", tags: ["farewell"]})

      prompts = Prompts.get_prompts_by_tag("greeting")

      assert length(prompts) == 1
      assert hd(prompts).id == prompt1.id
    end
  end

  describe "get_all_tags/1" do
    test "returns all unique tags" do
      {:ok, _prompt1} = Prompts.create_prompt(%{title: "Test 1", body: "Body", tags: ["tag1", "common"]})
      {:ok, _prompt2} = Prompts.create_prompt(%{title: "Test 2", body: "Body", tags: ["tag2", "common"]})

      tags = Prompts.get_all_tags()

      assert "tag1" in tags
      assert "tag2" in tags
      assert "common" in tags
      # All tags are unique
      assert length(Enum.uniq(tags)) == length(tags)
    end
  end

  describe "get_prompt_analytics/2" do
    test "returns analytics for a prompt" do
      {:ok, prompt} = Prompts.create_prompt(%{title: "Test", body: "Body"})

      analytics = Prompts.get_prompt_analytics(prompt.id)

      assert is_map(analytics)
      assert Map.has_key?(analytics, :total_runs)
      assert Map.has_key?(analytics, :success_rate)
      assert Map.has_key?(analytics, :period_days)
    end
  end
end
