defmodule Mix.ReleaseConfigurationTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Regression tests for release configuration to prevent production deployment issues.

  This test suite ensures that critical applications are properly included in
  production releases and that release configurations are valid.
  """

  describe "main prismatic release configuration" do
    test "includes all required applications" do
      # Load the mix.exs configuration
      Code.ensure_loaded(Prismatic.Umbrella.MixProject)

      # Get the release configuration
      releases = Prismatic.Umbrella.MixProject.project()[:releases]
      assert is_map(releases), "Release configuration should be a map"

      # Get the main prismatic release
      main_release = releases[:prismatic]
      assert main_release, "Main prismatic release should be defined"

      applications = main_release[:applications]
      assert is_list(applications), "Applications should be a list"

      # Convert to a map for easier testing
      app_map = Map.new(applications)

      # Test critical applications are included
      required_apps = [
        :prismatic,
        :prismatic_web,
        :prismatic_api,  # REGRESSION TEST: This caused port 4004 health check failure
        :prismatic_crawler,
        :prismatic_agents,
        :prismatic_kernel
      ]

      for app <- required_apps do
        assert Map.has_key?(app_map, app),
          "Application #{app} must be included in main prismatic release"

        assert app_map[app] in [:permanent, :transient, :temporary],
          "Application #{app} must have a valid start type"
      end
    end

    test "prismatic_api is set to permanent" do
      releases = Prismatic.Umbrella.MixProject.project()[:releases]
      main_release = releases[:prismatic]
      app_map = Map.new(main_release[:applications])

      # REGRESSION TEST: Ensure PrismaticAPI starts permanently
      # This prevents the port 4004 "connection refused" health check failure
      assert app_map[:prismatic_api] == :permanent,
        "prismatic_api must be set to :permanent to serve port 4004 in production"
    end

    test "release configuration is valid" do
      releases = Prismatic.Umbrella.MixProject.project()[:releases]
      main_release = releases[:prismatic]

      # Test required release configuration keys
      assert main_release[:include_executables_for], "Must include executables"
      assert main_release[:version], "Must have version"
      assert main_release[:steps], "Must have build steps"
      assert main_release[:include_erts], "Must include ERTS"
    end

    test "no duplicate applications in release" do
      releases = Prismatic.Umbrella.MixProject.project()[:releases]
      main_release = releases[:prismatic]
      applications = main_release[:applications]

      app_names = Enum.map(applications, fn {app, _mode} -> app end)
      unique_apps = Enum.uniq(app_names)

      assert length(app_names) == length(unique_apps),
        "Release should not contain duplicate applications"
    end
  end

  describe "fly.toml service configuration alignment" do
    test "services in fly.toml have corresponding applications" do
      # Read fly.toml to check service definitions
      fly_toml_path = Path.join(File.cwd!(), "fly.toml")

      if File.exists?(fly_toml_path) do
        fly_content = File.read!(fly_toml_path)

        # Check for port 4004 service definition
        if String.contains?(fly_content, "internal_port = 4004") do
          releases = Prismatic.Umbrella.MixProject.project()[:releases]
          main_release = releases[:prismatic]
          app_map = Map.new(main_release[:applications])

          # If fly.toml expects port 4004, prismatic_api must be included
          assert Map.has_key?(app_map, :prismatic_api),
            "fly.toml expects port 4004 service but prismatic_api is not in main release"
        end
      end
    end
  end
end
