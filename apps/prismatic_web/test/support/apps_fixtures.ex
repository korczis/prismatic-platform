defmodule PrismaticWeb.AppsFixtures do
  @moduledoc """
  This module defines test fixtures for the Apps Registry.
  """

  alias PrismaticWeb.Repo
  alias PrismaticWeb.Schemas.AppRegistry

  @doc """
  Generate a unique app slug.
  """
  def unique_app_slug, do: "app-#{System.unique_integer()}"

  @doc """
  Generate a unique app name.
  """
  def unique_app_name, do: "App #{System.unique_integer()}"

  @doc """
  Generate a unique route.
  """
  def unique_route, do: "/app-#{System.unique_integer()}"

  @doc """
  Generate an app registry fixture.
  """
  def app_registry_fixture(attrs \\ %{}) do
    attrs =
      Enum.into(attrs, %{
        slug: unique_app_slug(),
        name: unique_app_name(),
        summary: "Test application summary",
        description: "Test application description for fixtures",
        version: "1.0.0",
        status: "active",
        route: unique_route(),
        icon: "hero-test-tube",
        tags: ["test", "fixture"],
        capabilities: ["ops"],
        classification_level: "internal",
        metadata: %{test: true, fixture: true},
        config: %{enabled: true, test_mode: true},
        usage_count: 0,
        success_rate: 1.0,
        health_status: "healthy",
        deployment_status: "deployed",
        created_by: Map.get(attrs, :created_by),
        maintained_by: Map.get(attrs, :maintained_by),
        is_featured: false,
        is_beta: false,
        is_deprecated: false,
        requires_auth: true
      })

    %AppRegistry{}
    |> AppRegistry.create_changeset(attrs)
    |> Repo.insert!()
  end

  @doc """
  Build an app registry struct without inserting to database.
  """
  def build_app_registry(attrs \\ %{}) do
    attrs =
      Enum.into(attrs, %{
        id: Ecto.UUID.generate(),
        slug: unique_app_slug(),
        name: unique_app_name(),
        summary: "Test application summary",
        description: "Test application description for fixtures",
        version: "1.0.0",
        status: "active",
        route: unique_route(),
        icon: "hero-test-tube",
        tags: ["test", "fixture"],
        capabilities: ["ops"],
        classification_level: "internal",
        metadata: %{test: true, fixture: true},
        config: %{enabled: true, test_mode: true},
        usage_count: 0,
        avg_response_time_ms: nil,
        success_rate: 1.0,
        user_rating: nil,
        total_ratings: 0,
        health_status: "healthy",
        last_health_check_at: nil,
        deployment_status: "deployed",
        last_deployed_at: nil,
        created_by: Map.get(attrs, :created_by),
        maintained_by: Map.get(attrs, :maintained_by),
        is_featured: false,
        is_beta: false,
        is_deprecated: false,
        requires_auth: true,
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      })

    struct!(AppRegistry, attrs)
  end

  @doc """
  Generate a featured app fixture.
  """
  def featured_app_fixture(attrs \\ %{}) do
    attrs = Map.put(attrs, :is_featured, true)
    app_registry_fixture(attrs)
  end

  @doc """
  Generate a beta app fixture.
  """
  def beta_app_fixture(attrs \\ %{}) do
    attrs = Map.put(attrs, :is_beta, true)
    app_registry_fixture(attrs)
  end

  @doc """
  Generate an ops app fixture.
  """
  def ops_app_fixture(attrs \\ %{}) do
    attrs =
      Map.merge(attrs, %{
        capabilities: ["ops", "monitoring"],
        tags: ["operations", "playbooks"],
        route: "/ops"
      })

    app_registry_fixture(attrs)
  end

  @doc """
  Generate an OSINT app fixture.
  """
  def osint_app_fixture(attrs \\ %{}) do
    attrs =
      Map.merge(attrs, %{
        capabilities: ["osint", "intelligence", "analytics"],
        tags: ["osint", "intelligence"],
        classification_level: "confidential",
        route: "/osint"
      })

    app_registry_fixture(attrs)
  end

  @doc """
  Generate a Lean app fixture.
  """
  def lean_app_fixture(attrs \\ %{}) do
    attrs =
      Map.merge(attrs, %{
        capabilities: ["lean", "analytics"],
        tags: ["lean4", "verification", "formal-methods"],
        route: "/labs/lean",
        is_beta: true
      })

    app_registry_fixture(attrs)
  end

  @doc """
  Generate a Smalltalk app fixture.
  """
  def smalltalk_app_fixture(attrs \\ %{}) do
    attrs =
      Map.merge(attrs, %{
        capabilities: ["smalltalk", "analytics"],
        tags: ["smalltalk", "cognitive-modeling"],
        route: "/labs/smalltalk",
        is_beta: true
      })

    app_registry_fixture(attrs)
  end

  @doc """
  Generate an app with high usage.
  """
  def high_usage_app_fixture(attrs \\ %{}) do
    attrs =
      Map.merge(attrs, %{
        usage_count: 1000,
        avg_response_time_ms: 150.5,
        success_rate: 0.98,
        user_rating: 4.7,
        total_ratings: 50
      })

    app_registry_fixture(attrs)
  end

  @doc """
  Generate an app with poor health.
  """
  def unhealthy_app_fixture(attrs \\ %{}) do
    attrs =
      Map.merge(attrs, %{
        health_status: "unhealthy",
        last_health_check_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        success_rate: 0.60,
        avg_response_time_ms: 2500.0
      })

    app_registry_fixture(attrs)
  end
end
