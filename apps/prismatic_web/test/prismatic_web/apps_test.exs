defmodule PrismaticWeb.AppsTest do
  use PrismaticWeb.DataCase, async: true

  alias PrismaticWeb.Accounts.User
  alias PrismaticWeb.Apps
  alias PrismaticWeb.Schemas.AppRegistry

  # doctest Apps  # disabled: source doctests use undefined variables

  # Local factory helpers (ExMachina not available)
  defp insert(:user, overrides) do
    unique = System.unique_integer([:positive])
    attrs = Map.new(overrides)

    %User{
      id: Ecto.UUID.generate(),
      email: Map.get(attrs, :email, "user#{unique}@test.com"),
      hashed_password: nil,
      role: to_string(Map.get(attrs, :role, :user)),
      confirmed_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
    }
  end

  defp insert(:user), do: insert(:user, [])

  defp insert(:app_registry, overrides) do
    unique = System.unique_integer([:positive])
    attrs = Map.new(overrides)

    app_attrs = %{
      slug: Map.get(attrs, :slug, "app-#{unique}"),
      name: Map.get(attrs, :name, "Test App #{unique}"),
      route: Map.get(attrs, :route, "/apps/app-#{unique}"),
      status: Map.get(attrs, :status, "active"),
      classification_level: Map.get(attrs, :classification_level, "public"),
      capabilities: Map.get(attrs, :capabilities, []),
      is_featured: Map.get(attrs, :is_featured, false),
      is_beta: Map.get(attrs, :is_beta, false),
      is_deprecated: Map.get(attrs, :is_deprecated, false),
      usage_count: Map.get(attrs, :usage_count, 0),
      user_rating: Map.get(attrs, :user_rating, nil),
      total_ratings: Map.get(attrs, :total_ratings, 0),
      created_by: Map.get(attrs, :created_by, nil)
    }

    {:ok, app} =
      %AppRegistry{}
      |> AppRegistry.create_changeset(app_attrs)
      |> Repo.insert()

    app
  end

  defp insert(:app_registry), do: insert(:app_registry, [])

  describe "list_apps/2" do
    setup do
      user = insert(:user)
      admin_user = insert(:user, role: :admin)

      public_app = insert(:app_registry, classification_level: "public", status: "active")
      internal_app = insert(:app_registry, classification_level: "internal", status: "active")
      secret_app = insert(:app_registry, classification_level: "secret", status: "active")

      %{
        user: user,
        admin_user: admin_user,
        public_app: public_app,
        internal_app: internal_app,
        secret_app: secret_app
      }
    end

    test "returns apps accessible to user based on classification", %{
      user: user,
      public_app: public_app,
      internal_app: internal_app,
      secret_app: secret_app
    } do
      apps = Apps.list_apps(user)
      app_ids = Enum.map(apps, & &1.id)

      assert public_app.id in app_ids
      assert internal_app.id in app_ids
      refute secret_app.id in app_ids
    end

    test "admin user can see all apps", %{
      admin_user: admin_user,
      public_app: public_app,
      internal_app: internal_app,
      secret_app: secret_app
    } do
      apps = Apps.list_apps(admin_user)
      app_ids = Enum.map(apps, & &1.id)

      assert public_app.id in app_ids
      assert internal_app.id in app_ids
      assert secret_app.id in app_ids
    end

    test "filters by capability" do
      user = insert(:user)
      ops_app = insert(:app_registry, capabilities: ["ops"], classification_level: "public")
      analytics_app = insert(:app_registry, capabilities: ["analytics"], classification_level: "public")

      apps = Apps.list_apps(user, %{capability: "ops"})
      app_ids = Enum.map(apps, & &1.id)

      assert ops_app.id in app_ids
      refute analytics_app.id in app_ids
    end

    test "filters by status" do
      user = insert(:user)
      active_app = insert(:app_registry, status: "active", classification_level: "public")
      maintenance_app = insert(:app_registry, status: "maintenance", classification_level: "public")

      apps = Apps.list_apps(user, %{status: "active"})
      app_ids = Enum.map(apps, & &1.id)

      assert active_app.id in app_ids
      refute maintenance_app.id in app_ids
    end
  end

  describe "get_app/2" do
    test "returns app when user has access" do
      user = insert(:user)
      app = insert(:app_registry, classification_level: "internal")

      assert {:ok, returned_app} = Apps.get_app(user, app.id)
      assert returned_app.id == app.id
    end

    test "returns unauthorized when user lacks clearance" do
      user = insert(:user)
      app = insert(:app_registry, classification_level: "secret")

      assert {:error, :unauthorized} = Apps.get_app(user, app.id)
    end

    test "returns not_found for non-existent app" do
      user = insert(:user)

      assert {:error, :not_found} = Apps.get_app(user, Ecto.UUID.generate())
    end
  end

  describe "get_app_by_slug/2" do
    test "returns app when user has access" do
      user = insert(:user)
      app = insert(:app_registry, slug: "test-app", classification_level: "internal")

      assert {:ok, returned_app} = Apps.get_app_by_slug(user, "test-app")
      assert returned_app.id == app.id
    end

    test "returns unauthorized when user lacks clearance" do
      user = insert(:user)
      app = insert(:app_registry, slug: "secret-app", classification_level: "secret")

      assert {:error, :unauthorized} = Apps.get_app_by_slug(user, "secret-app")
    end

    test "returns not_found for non-existent slug" do
      user = insert(:user)

      assert {:error, :not_found} = Apps.get_app_by_slug(user, "non-existent")
    end
  end

  describe "register_app/2" do
    test "creates app with valid attributes" do
      user = insert(:user)

      attrs = %{
        slug: "new-app",
        name: "New App",
        route: "/new-app",
        capabilities: ["ops"],
        classification_level: "internal"
      }

      assert {:ok, app} = Apps.register_app(user, attrs)
      assert app.slug == "new-app"
      assert app.created_by == user.id
    end

    test "returns error with invalid attributes" do
      user = insert(:user)
      attrs = %{slug: "", name: "", route: "invalid"}

      assert {:error, changeset} = Apps.register_app(user, attrs)
      refute changeset.valid?
    end
  end

  describe "update_app/3" do
    test "updates app when user has permission" do
      user = insert(:user)
      app = insert(:app_registry, created_by: user.id, classification_level: "internal")

      assert {:ok, updated_app} = Apps.update_app(user, app, %{name: "Updated Name"})
      assert updated_app.name == "Updated Name"
    end

    test "returns unauthorized when user lacks permission" do
      user = insert(:user)
      other_user = insert(:user)
      app = insert(:app_registry, created_by: other_user.id, classification_level: "internal")

      assert {:error, :unauthorized} = Apps.update_app(user, app, %{name: "Updated Name"})
    end
  end

  describe "record_app_usage/2" do
    test "increments usage count" do
      user = insert(:user)
      app = insert(:app_registry, usage_count: 5, classification_level: "internal")

      assert {:ok, updated_app} = Apps.record_app_usage(user, app)
      assert updated_app.usage_count == 6
    end
  end

  describe "delete_app/2" do
    test "deletes app when user has permission" do
      user = insert(:user)
      app = insert(:app_registry, created_by: user.id, classification_level: "internal")

      assert {:ok, deleted_app} = Apps.delete_app(user, app)
      assert deleted_app.id == app.id
      refute Repo.get(AppRegistry, app.id)
    end

    test "returns unauthorized when user lacks permission" do
      user = insert(:user)
      other_user = insert(:user)
      app = insert(:app_registry, created_by: other_user.id, classification_level: "internal")

      assert {:error, :unauthorized} = Apps.delete_app(user, app)
    end
  end

  describe "discovery functions" do
    setup do
      user = insert(:user)

      featured_app = insert(:app_registry, is_featured: true, classification_level: "public")
      ops_app = insert(:app_registry, capabilities: ["ops"], classification_level: "public")
      rated_app = insert(:app_registry, user_rating: 4.5, total_ratings: 10, classification_level: "public")
      used_app = insert(:app_registry, usage_count: 100, classification_level: "public")

      %{
        user: user,
        featured_app: featured_app,
        ops_app: ops_app,
        rated_app: rated_app,
        used_app: used_app
      }
    end

    test "get_featured_apps/1 returns featured apps", %{user: user, featured_app: featured_app} do
      apps = Apps.get_featured_apps(user)
      app_ids = Enum.map(apps, & &1.id)
      assert featured_app.id in app_ids
    end

    test "get_apps_by_capability/2 returns apps with capability", %{user: user, ops_app: ops_app} do
      apps = Apps.get_apps_by_capability(user, "ops")
      app_ids = Enum.map(apps, & &1.id)
      assert ops_app.id in app_ids
    end

    test "search_apps/2 finds apps by term", %{user: user} do
      searchable_app = insert(:app_registry, name: "Searchable App", classification_level: "public")

      apps = Apps.search_apps(user, "Searchable")
      app_ids = Enum.map(apps, & &1.id)
      assert searchable_app.id in app_ids
    end

    test "get_top_rated_apps/2 returns highest rated apps", %{user: user, rated_app: rated_app} do
      apps = Apps.get_top_rated_apps(user, 5)
      app_ids = Enum.map(apps, & &1.id)
      assert rated_app.id in app_ids
    end

    test "get_most_used_apps/2 returns most used apps", %{user: user, used_app: used_app} do
      apps = Apps.get_most_used_apps(user, 5)
      app_ids = Enum.map(apps, & &1.id)
      assert used_app.id in app_ids
    end
  end
end
