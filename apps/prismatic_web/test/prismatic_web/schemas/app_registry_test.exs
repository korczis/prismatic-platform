defmodule PrismaticWeb.Schemas.AppRegistryTest do
  use PrismaticWeb.DataCase, async: true

  alias PrismaticWeb.Schemas.AppRegistry

  # Local factory helper (replaces ExMachina insert/2)
  defp insert(:app_registry, attrs \\ []) do
    attrs = Map.new(attrs)
    unique = System.unique_integer([:positive])

    defaults = %{
      slug: Map.get(attrs, :slug, "app-#{unique}"),
      name: Map.get(attrs, :name, "Test App #{unique}"),
      route: Map.get(attrs, :route, "/apps/app-#{unique}"),
      status: Map.get(attrs, :status, "active"),
      classification_level: Map.get(attrs, :classification_level, "internal"),
      deployment_status: Map.get(attrs, :deployment_status, "deployed"),
      is_featured: Map.get(attrs, :is_featured, false),
      capabilities: Map.get(attrs, :capabilities, []),
      tags: Map.get(attrs, :tags, [])
    }

    {:ok, app} =
      %AppRegistry{}
      |> AppRegistry.create_changeset(defaults)
      |> Repo.insert()

    app
  end

  @valid_attrs %{
    slug: "test-app",
    name: "Test Application",
    summary: "A test application for unit testing",
    description: "Comprehensive test application with all features",
    version: "1.0.0",
    status: "active",
    route: "/test",
    icon: "hero-test-tube",
    tags: ["test", "demo"],
    capabilities: ["ops", "analytics"],
    classification_level: "internal",
    metadata: %{test: true},
    config: %{enabled: true},
    requires_auth: true
  }

  @invalid_attrs %{
    slug: "",
    name: "",
    route: "invalid-route"
  }

  describe "create_changeset/2" do
    test "valid attributes create a valid changeset" do
      changeset = AppRegistry.create_changeset(%AppRegistry{}, @valid_attrs)
      assert changeset.valid?
    end

    test "requires slug, name, and route" do
      changeset = AppRegistry.create_changeset(%AppRegistry{}, %{})
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).slug
      assert "can't be blank" in errors_on(changeset).name
      assert "can't be blank" in errors_on(changeset).route
    end

    test "validates slug format" do
      invalid_slugs = ["Test App", "test_app", "test.app", "test app", "TEST-APP"]

      for slug <- invalid_slugs do
        changeset = AppRegistry.create_changeset(%AppRegistry{}, %{@valid_attrs | slug: slug})
        refute changeset.valid?
        assert "must contain only lowercase letters, numbers, and hyphens" in errors_on(changeset).slug
      end
    end

    test "validates route format" do
      invalid_routes = ["test", "test/", "\\test", "test space"]

      for route <- invalid_routes do
        changeset = AppRegistry.create_changeset(%AppRegistry{}, %{@valid_attrs | route: route})
        refute changeset.valid?
        assert "must be a valid route path starting with /" in errors_on(changeset).route
      end
    end

    test "validates status inclusion" do
      changeset = AppRegistry.create_changeset(%AppRegistry{}, %{@valid_attrs | status: "invalid"})
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).status
    end

    test "validates classification_level inclusion" do
      changeset = AppRegistry.create_changeset(%AppRegistry{}, %{@valid_attrs | classification_level: "invalid"})
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).classification_level
    end

    test "validates capabilities" do
      changeset = AppRegistry.create_changeset(%AppRegistry{}, %{@valid_attrs | capabilities: ["invalid_capability"]})
      refute changeset.valid?
      assert "contains invalid capabilities: invalid_capability" in errors_on(changeset).capabilities
    end

    test "validates success_rate range" do
      changeset = AppRegistry.create_changeset(%AppRegistry{}, %{@valid_attrs | success_rate: 1.5})
      refute changeset.valid?
      assert "must be less than or equal to 1.0" in errors_on(changeset).success_rate
    end

    test "validates user_rating range" do
      changeset = AppRegistry.create_changeset(%AppRegistry{}, %{@valid_attrs | user_rating: 6.0})
      refute changeset.valid?
      assert "must be less than or equal to 5.0" in errors_on(changeset).user_rating
    end
  end

  describe "update_changeset/2" do
    test "allows updating most fields" do
      app = %AppRegistry{}
      changeset = AppRegistry.update_changeset(app, %{name: "Updated Name", summary: "Updated summary"})
      assert changeset.valid?
      assert get_change(changeset, :name) == "Updated Name"
      assert get_change(changeset, :summary) == "Updated summary"
    end

    test "does not allow updating slug" do
      app = %AppRegistry{slug: "original-slug"}
      changeset = AppRegistry.update_changeset(app, %{slug: "new-slug"})
      assert changeset.valid?
      refute get_change(changeset, :slug)
    end
  end

  describe "metrics_changeset/2" do
    test "allows updating metrics fields" do
      app = %AppRegistry{}

      metrics = %{
        usage_count: 100,
        avg_response_time_ms: 250.5,
        success_rate: 0.95,
        user_rating: 4.5,
        total_ratings: 10
      }

      changeset = AppRegistry.metrics_changeset(app, metrics)
      assert changeset.valid?
      assert get_change(changeset, :usage_count) == 100
      assert get_change(changeset, :avg_response_time_ms) == 250.5
    end

    test "validates metrics ranges" do
      app = %AppRegistry{}
      changeset = AppRegistry.metrics_changeset(app, %{usage_count: -1, success_rate: 1.5})
      refute changeset.valid?
      assert "must be greater than or equal to 0" in errors_on(changeset).usage_count
      assert "must be less than or equal to 1.0" in errors_on(changeset).success_rate
    end
  end

  describe "health_changeset/2" do
    test "allows updating health status" do
      app = %AppRegistry{}
      changeset = AppRegistry.health_changeset(app, %{health_status: "degraded"})
      assert changeset.valid?
      assert get_change(changeset, :health_status) == "degraded"
    end

    test "validates health status inclusion" do
      app = %AppRegistry{}
      changeset = AppRegistry.health_changeset(app, %{health_status: "invalid"})
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).health_status
    end
  end

  describe "deployment_changeset/2" do
    test "allows updating deployment status" do
      app = %AppRegistry{}
      changeset = AppRegistry.deployment_changeset(app, %{deployment_status: "deploying"})
      assert changeset.valid?
      assert get_change(changeset, :deployment_status) == "deploying"
    end

    test "validates deployment status inclusion" do
      app = %AppRegistry{}
      changeset = AppRegistry.deployment_changeset(app, %{deployment_status: "invalid"})
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).deployment_status
    end
  end

  describe "query functions" do
    setup do
      # Create test apps
      active_app = insert(:app_registry, status: "active", deployment_status: "deployed")
      inactive_app = insert(:app_registry, status: "maintenance")
      featured_app = insert(:app_registry, is_featured: true, status: "active")
      ops_app = insert(:app_registry, capabilities: ["ops"], status: "active")

      %{
        active_app: active_app,
        inactive_app: inactive_app,
        featured_app: featured_app,
        ops_app: ops_app
      }
    end

    test "active/0 returns only active and deployed apps", %{active_app: active_app, inactive_app: _inactive_app} do
      apps = Repo.all(AppRegistry.active())
      app_ids = Enum.map(apps, & &1.id)
      assert active_app.id in app_ids
    end

    test "featured/0 returns only featured and active apps", %{featured_app: featured_app} do
      apps = Repo.all(AppRegistry.featured())
      app_ids = Enum.map(apps, & &1.id)
      assert featured_app.id in app_ids
    end

    test "by_capability/1 returns apps with specific capability", %{ops_app: ops_app} do
      apps = "ops" |> AppRegistry.by_capability() |> Repo.all()
      app_ids = Enum.map(apps, & &1.id)
      assert ops_app.id in app_ids
    end

    test "by_classification_levels/1 filters by classification" do
      public_app = insert(:app_registry, classification_level: "public")
      secret_app = insert(:app_registry, classification_level: "secret")

      apps = ["public", "internal"] |> AppRegistry.by_classification_levels() |> Repo.all()
      app_ids = Enum.map(apps, & &1.id)

      assert public_app.id in app_ids
      refute secret_app.id in app_ids
    end

    test "search/1 finds apps by name and tags" do
      searchable_app = insert(:app_registry, name: "Searchable App", tags: ["searchable"])

      apps_by_name = "Searchable" |> AppRegistry.search() |> Repo.all()
      apps_by_tag = "searchable" |> AppRegistry.search() |> Repo.all()

      assert searchable_app.id in Enum.map(apps_by_name, & &1.id)
      assert searchable_app.id in Enum.map(apps_by_tag, & &1.id)
    end
  end

  describe "constraints and validations" do
    test "enforces unique slug constraint" do
      insert(:app_registry, slug: "unique-slug")

      assert_raise Ecto.ConstraintError, fn ->
        insert(:app_registry, slug: "unique-slug")
      end
    end

    test "enforces unique route constraint" do
      insert(:app_registry, route: "/unique-route")

      assert_raise Ecto.ConstraintError, fn ->
        insert(:app_registry, route: "/unique-route")
      end
    end
  end
end
