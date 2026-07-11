defmodule Prismatic.PromptLibrary.ContextTest do
  @moduledoc """
  DB-backed tests for `Prismatic.PromptLibrary.Context` — the Ecto-backed
  implementation of the canonical Prompt Library subsystem (Phase 7).
  """
  use Prismatic.DataCase, async: true

  alias Prismatic.PromptLibrary.Context
  alias Prismatic.PromptLibrary.Definition
  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.Evaluation.Case
  alias Prismatic.PromptLibrary.Evaluation.Run
  alias Prismatic.PromptLibrary.Execution.Result
  alias Prismatic.PromptLibrary.Version

  # --- fixtures -------------------------------------------------------------

  defp uniq, do: System.unique_integer([:positive])

  defp definition_attrs(overrides \\ %{}) do
    Map.merge(
      %{
        slug: "ctx-#{uniq()}",
        name: "Context Test Prompt",
        category: "test",
        tenant_id: "tenant-a"
      },
      overrides
    )
  end

  defp create_definition!(overrides \\ %{}) do
    {:ok, definition} = Context.create_definition(definition_attrs(overrides))
    definition
  end

  defp version_attrs(overrides \\ %{}) do
    Map.merge(
      %{
        version: "1.0.0",
        user_template: "Hello {{name}}",
        variable_schema: %{"name" => %{"type" => "string"}}
      },
      overrides
    )
  end

  defp create_version!(definition, overrides \\ %{}) do
    {:ok, version} = Context.create_version(definition.id, version_attrs(overrides))
    version
  end

  defp publish!(definition, version) do
    {:ok, published} = Context.publish(definition.id, version.version)
    published
  end

  # --- create_definition ----------------------------------------------------

  describe "create_definition/2" do
    test "creates a definition in draft status" do
      assert {:ok, %Definition{} = def} = Context.create_definition(definition_attrs())
      assert def.status == "draft"
      assert def.tenant_id == "tenant-a"
    end

    test "applies owner_id/tenant_id from actor_context" do
      assert {:ok, def} =
               Context.create_definition(
                 definition_attrs(%{tenant_id: nil}),
                 %{owner_id: Ecto.UUID.generate(), tenant_id: "actor-tenant"}
               )

      assert def.tenant_id == "actor-tenant"
      refute is_nil(def.owner_id)
    end

    test "duplicate slug within a tenant is a :conflict error (no raw changeset leaks)" do
      _first = create_definition!(%{slug: "dup-ctx", tenant_id: "tenant-dup"})

      assert {:error, %Error{code: :conflict} = err} =
               Context.create_definition(
                 definition_attrs(%{slug: "dup-ctx", tenant_id: "tenant-dup"})
               )

      assert is_map(err.details.changeset_errors)
    end

    test "invalid attrs return a typed error, not a changeset" do
      assert {:error, %Error{}} = Context.create_definition(%{name: "missing slug"})
    end
  end

  # --- create_version -------------------------------------------------------

  describe "create_version/3" do
    test "creates a draft version" do
      definition = create_definition!()
      assert {:ok, %Version{} = version} = Context.create_version(definition.id, version_attrs())
      assert version.state == "draft"
      assert version.prompt_definition_id == definition.id
    end

    test "resolving by slug works too" do
      definition = create_definition!(%{slug: "by-slug-#{uniq()}"})

      assert {:ok, %Version{}} =
               Context.create_version(definition.slug, version_attrs(), %{})
    end

    test "duplicate (definition, version) is a :conflict" do
      definition = create_definition!()
      _v1 = create_version!(definition, %{version: "1.0.0"})

      assert {:error, %Error{code: :conflict}} =
               Context.create_version(definition.id, version_attrs(%{version: "1.0.0"}))
    end

    test "version of a nonexistent definition is :not_found" do
      assert {:error, %Error{code: :not_found}} =
               Context.create_version(Ecto.UUID.generate(), version_attrs())
    end
  end

  # --- publish --------------------------------------------------------------

  describe "publish/3" do
    test "draft -> published succeeds and computes content_hash" do
      definition = create_definition!()
      version = create_version!(definition)

      assert {:ok, %Version{} = published} = Context.publish(definition.id, version.version)
      assert published.state == "published"
      refute is_nil(published.content_hash)
      refute is_nil(published.published_at)
    end

    test "first publish auto-sets default_version_id" do
      definition = create_definition!()
      version = create_version!(definition)
      published = publish!(definition, version)

      assert {:ok, reloaded} = Context.get(definition.id)
      assert reloaded.default_version_id == published.id
    end

    test "second publish of a different version does NOT change default_version_id" do
      definition = create_definition!()
      v1 = create_version!(definition, %{version: "1.0.0"})
      first = publish!(definition, v1)

      v2 = create_version!(definition, %{version: "2.0.0"})
      _second = publish!(definition, v2)

      assert {:ok, reloaded} = Context.get(definition.id)
      assert reloaded.default_version_id == first.id
    end

    test "publishing an already-published version fails with :invalid_status_transition" do
      definition = create_definition!()
      version = create_version!(definition)
      _published = publish!(definition, version)

      assert {:error, %Error{code: :invalid_status_transition}} =
               Context.publish(definition.id, version.version)
    end

    test "publishing a nonexistent version is :version_not_found" do
      definition = create_definition!()

      assert {:error, %Error{code: :version_not_found}} =
               Context.publish(definition.id, "9.9.9")
    end
  end

  # --- deprecate / archive --------------------------------------------------

  describe "deprecate/4 and archive/2" do
    test "active -> deprecated is legal" do
      definition = create_definition!(%{status: "active"})

      assert {:ok, %Definition{status: "deprecated"}} =
               Context.deprecate(definition.id, "obsolete")
    end

    test "deprecate accepts reason + replacement_ref without persisting them (documented gap)" do
      definition = create_definition!(%{status: "active"})

      assert {:ok, %Definition{status: "deprecated"}} =
               Context.deprecate(definition.id, "superseded", Ecto.UUID.generate())
    end

    test "draft -> deprecated is illegal (:invalid_status_transition)" do
      definition = create_definition!()

      assert {:error, %Error{code: :invalid_status_transition}} =
               Context.deprecate(definition.id, "too soon")
    end

    test "active -> archived is legal" do
      definition = create_definition!(%{status: "active"})
      assert {:ok, %Definition{status: "archived"}} = Context.archive(definition.id)
    end

    test "draft -> archived is illegal (draft can't jump straight to archived)" do
      definition = create_definition!()
      assert {:error, %Error{code: :invalid_status_transition}} = Context.archive(definition.id)
    end
  end

  # --- get ------------------------------------------------------------------

  describe "get/2" do
    test "by UUID id" do
      definition = create_definition!()
      assert {:ok, %Definition{} = found} = Context.get(definition.id)
      assert found.id == definition.id
    end

    test "by slug" do
      definition = create_definition!(%{slug: "findable-#{uniq()}"})
      assert {:ok, found} = Context.get(definition.slug)
      assert found.id == definition.id
    end

    test "tenant-scoped slug isolation: two tenants can share a slug" do
      slug = "shared-#{uniq()}"
      a = create_definition!(%{slug: slug, tenant_id: "tenant-one"})
      b = create_definition!(%{slug: slug, tenant_id: "tenant-two"})

      assert {:ok, found_a} = Context.get(slug, tenant_id: "tenant-one")
      assert {:ok, found_b} = Context.get(slug, tenant_id: "tenant-two")
      assert found_a.id == a.id
      assert found_b.id == b.id
      refute found_a.id == found_b.id
    end

    test "not found" do
      assert {:error, %Error{code: :not_found}} = Context.get(Ecto.UUID.generate())
      assert {:error, %Error{code: :not_found}} = Context.get("no-such-slug-#{uniq()}")
    end

    test "supports preload of :versions" do
      definition = create_definition!()
      _v = create_version!(definition)

      assert {:ok, found} = Context.get(definition.id, preload: [:versions])
      assert [%Version{}] = found.versions
    end
  end

  # --- get_version ----------------------------------------------------------

  describe "get_version/3" do
    test "exact version string" do
      definition = create_definition!()
      version = create_version!(definition, %{version: "3.1.4"})
      _pub = publish!(definition, version)

      assert {:ok, %Version{version: "3.1.4"}} = Context.get_version(definition.id, "3.1.4")
    end

    test "\"default\" ref" do
      definition = create_definition!()
      version = create_version!(definition)
      published = publish!(definition, version)

      assert {:ok, found} = Context.get_version(definition.id, "default")
      assert found.id == published.id
    end

    test "\"latest\" is chronological, not lexicographic" do
      definition = create_definition!()

      # Publish "10.0.0" FIRST, then "9.0.0" LATER. Lexicographically "9.0.0" >
      # "10.0.0" as strings, but chronologically "9.0.0" is the newer publish, so
      # "latest" must return "9.0.0" — proving inserted_at ordering, not string
      # sort.
      v_ten = create_version!(definition, %{version: "10.0.0"})
      _pub_ten = publish!(definition, v_ten)

      v_nine = create_version!(definition, %{version: "9.0.0"})
      _pub_nine = publish!(definition, v_nine)

      assert {:ok, latest} = Context.get_version(definition.id, "latest")
      assert latest.version == "9.0.0"
    end

    test "draft excluded by default, included with allow_draft: true" do
      definition = create_definition!()
      _draft = create_version!(definition, %{version: "0.1.0"})

      assert {:error, %Error{code: :version_not_found}} =
               Context.get_version(definition.id, "0.1.0")

      assert {:ok, %Version{version: "0.1.0", state: "draft"}} =
               Context.get_version(definition.id, "0.1.0", allow_draft: true)
    end

    test "not found" do
      definition = create_definition!()

      assert {:error, %Error{code: :version_not_found}} =
               Context.get_version(definition.id, "does-not-exist")
    end
  end

  # --- list -----------------------------------------------------------------

  describe "list/2" do
    test "filters by status, category, tags and visibility" do
      tenant = "list-#{uniq()}"

      _a =
        create_definition!(%{tenant_id: tenant, status: "active", category: "alpha", tags: ["x"]})

      _b =
        create_definition!(%{tenant_id: tenant, status: "draft", category: "beta", tags: ["y"]})

      assert {:ok, %{items: active}} = Context.list(%{status: "active", category: "alpha"})
      assert Enum.all?(active, &(&1.status == "active" and &1.category == "alpha"))

      assert {:ok, %{items: tagged}} = Context.list(%{tags: ["x"]})
      assert Enum.any?(tagged, &("x" in &1.tags))
      refute Enum.any?(tagged, &("y" in &1.tags and "x" not in &1.tags))
    end

    test "pagination (limit/offset) with stable slug ordering" do
      tenant = "page-#{uniq()}"

      for i <- 1..5 do
        create_definition!(%{tenant_id: tenant, slug: "page-#{tenant}-#{i}", category: tenant})
      end

      assert {:ok, %{items: page1, total: total}} =
               Context.list(%{category: tenant}, %{limit: 2, offset: 0})

      assert {:ok, %{items: page2}} = Context.list(%{category: tenant}, %{limit: 2, offset: 2})

      assert total == 5
      assert length(page1) == 2
      assert length(page2) == 2

      # Stable, non-overlapping, slug-ascending ordering.
      slugs = Enum.map(page1 ++ page2, & &1.slug)
      assert slugs == Enum.sort(slugs)
      assert Enum.uniq(slugs) == slugs
    end
  end

  # --- search ---------------------------------------------------------------

  describe "search/3" do
    test "substring match across name/description/slug, combined with a filter" do
      tenant = "search-#{uniq()}"
      needle = "zeppelin#{uniq()}"

      _hit =
        create_definition!(%{
          tenant_id: tenant,
          category: tenant,
          name: "About #{needle} airships",
          slug: "airship-#{uniq()}"
        })

      _miss = create_definition!(%{tenant_id: tenant, category: tenant, name: "Unrelated"})

      assert {:ok, %{items: items}} = Context.search(needle, %{category: tenant})
      assert length(items) == 1
      assert hd(items).name =~ needle
    end
  end

  # --- validate / render (thin delegation) ----------------------------------

  describe "validate/3 and render/3" do
    test "validate against default version — valid case" do
      definition = create_definition!()
      version = create_version!(definition)
      _pub = publish!(definition, version)

      assert {:ok, %{"name" => "Ada"}} = Context.validate(definition.id, %{"name" => "Ada"})
    end

    test "validate returns underlying missing-variable error" do
      definition = create_definition!()
      version = create_version!(definition)
      _pub = publish!(definition, version)

      assert {:error, %Error{code: :missing_variable}} =
               Context.validate(definition.id, %{})
    end

    test "render substitutes variables into the user message" do
      definition = create_definition!()
      version = create_version!(definition)
      _pub = publish!(definition, version)

      assert {:ok, messages} = Context.render(definition.id, %{"name" => "Grace"})
      assert Enum.any?(messages, &(&1.role == :user and &1.content == "Hello Grace"))
    end

    test "render returns underlying validation error for a bad variable" do
      definition = create_definition!()
      version = create_version!(definition)
      _pub = publish!(definition, version)

      assert {:error, %Error{}} = Context.render(definition.id, %{})
    end
  end

  # --- rollback_default -----------------------------------------------------

  describe "rollback_default/3" do
    test "repoints default to another published version" do
      definition = create_definition!()
      v1 = create_version!(definition, %{version: "1.0.0"})
      _first = publish!(definition, v1)

      v2 = create_version!(definition, %{version: "2.0.0"})
      second = publish!(definition, v2)

      assert {:ok, updated} = Context.rollback_default(definition.id, "2.0.0")
      assert updated.default_version_id == second.id
    end

    test "rolling back to a draft version is rejected" do
      definition = create_definition!()
      v1 = create_version!(definition, %{version: "1.0.0"})
      _pub = publish!(definition, v1)

      _draft = create_version!(definition, %{version: "2.0.0"})

      assert {:error, %Error{code: :invalid_status_transition}} =
               Context.rollback_default(definition.id, "2.0.0")
    end
  end

  # --- execute / evaluate (Phase 4/5/8 wiring) ------------------------------

  # Creates a definition with a published version wired to the deterministic
  # MockAdapter via string-keyed execution_defaults (mirroring the JSONB column
  # reality). `version_overrides` lets a test tweak the version (e.g. add an
  # output_contract or a bogus provider default).
  defp wired_prompt!(version_overrides \\ %{}) do
    definition = create_definition!()

    attrs =
      version_attrs(
        Map.merge(
          %{execution_defaults: %{"provider" => "mock", "model" => "test-model"}},
          version_overrides
        )
      )

    {:ok, version} = Context.create_version(definition.id, attrs)
    {:ok, _published} = Context.publish(definition.id, version.version)
    definition
  end

  describe "execute/3" do
    test "explicit execution_opts[:provider] overrides execution_defaults" do
      # execution_defaults name a bogus provider; the explicit :mock override wins
      # and is what actually runs (proving precedence, not the default).
      definition =
        wired_prompt!(%{
          execution_defaults: %{"provider" => "no_such_provider", "model" => "test-model"}
        })

      assert {:ok, %Result{} = result} =
               Context.execute(definition.id, %{"name" => "Ada"}, provider: :mock)

      assert result.provider == :mock
      assert result.raw_text =~ "Hello Ada"
      assert result.output_valid?
    end

    test "falls back to execution_defaults provider when opts omit it" do
      definition = wired_prompt!()

      assert {:ok, %Result{provider: :mock, model: "test-model"}} =
               Context.execute(definition.id, %{"name" => "Bo"})
    end

    test "no provider in opts or execution_defaults yields a clean :invalid_request" do
      definition = wired_prompt!(%{execution_defaults: %{}})

      assert {:error, %Error{code: :invalid_request}} =
               Context.execute(definition.id, %{"name" => "Ada"})
    end

    test "render failure (missing required variable) bubbles through unchanged" do
      definition = wired_prompt!()

      # Still a Phase-2-shaped :missing_variable error, not wrapped as an
      # execution/provider error.
      assert {:error, %Error{code: :missing_variable}} =
               Context.execute(definition.id, %{})
    end

    test "unknown provider bubbles the Registry's :provider_not_configured error" do
      definition = wired_prompt!()

      assert {:error, %Error{code: :provider_not_configured}} =
               Context.execute(definition.id, %{"name" => "Ada"}, provider: :does_not_exist)
    end

    test "output contract validation failure surfaces as :response_validation_error" do
      definition = wired_prompt!(%{output_contract: %{"type" => "json_object"}})

      # Scripted mock returns text that is not valid JSON; the json_object
      # contract rejects it as a content (non-retryable) validation failure.
      assert {:error, %Error{code: :response_validation_error}} =
               Context.execute(definition.id, %{"name" => "Ada"},
                 response: %{raw_text: "definitely not json"}
               )
    end
  end

  describe "evaluate/3" do
    test "runs multiple cases against a mock-wired version and produces a Summary" do
      definition = wired_prompt!()

      {:ok, c1} =
        Case.new(%{
          "id" => "c1",
          "variables" => %{"name" => "Ada"},
          "assertions" => [%{"type" => "contains", "substring" => "Ada"}]
        })

      {:ok, c2} =
        Case.new(%{
          "id" => "c2",
          "variables" => %{"name" => "Bo"},
          "assertions" => [%{"type" => "response_not_empty"}]
        })

      {:ok, c3} =
        Case.new(%{
          "id" => "c3",
          "variables" => %{"name" => "Cy"},
          "assertions" => [%{"type" => "contains", "substring" => "absent-substring"}]
        })

      assert {:ok, %Run.Summary{} = summary} = Context.evaluate(definition.id, [c1, c2, c3])
      assert summary.total == 3
      assert summary.passed == 2
      assert summary.failed == 1
      assert summary.errored == 0
    end

    test "non-list dataset_ref returns the documented :evaluation_error" do
      definition = wired_prompt!()

      assert {:error, %Error{code: :evaluation_error} = err} =
               Context.evaluate(definition.id, "not-a-list")

      assert err.message =~ "must be a list"
    end
  end
end
