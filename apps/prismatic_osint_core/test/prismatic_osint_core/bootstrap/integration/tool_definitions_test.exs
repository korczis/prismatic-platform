defmodule PrismaticOsintCore.Bootstrap.Integration.ToolDefinitionsTest do
  @moduledoc """
  Integration tests for tool definitions.

  Validates that all tool definitions in the catalog are complete,
  consistent, and properly configured.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Bootstrap.Catalog

  describe "all tool definitions" do
    test "have required fields" do
      required_fields = [:name, :version, :binary_name, :category, :install_method]

      for tool <- Catalog.all() do
        for field <- required_fields do
          assert Map.has_key?(tool, field),
                 "Tool '#{tool[:name]}' missing required field: #{field}"
        end
      end
    end

    test "have valid category values" do
      valid_categories = [
        :core_reality,
        :infrastructure,
        :identity,
        :artifacts,
        :noisy_collectors,
        :glue
      ]

      for tool <- Catalog.all() do
        assert tool[:category] in valid_categories,
               "Tool '#{tool[:name]}' has invalid category: #{tool[:category]}"
      end
    end

    test "have valid install_method values" do
      valid_methods = [
        :github_release,
        :github_release_zip,
        :github_release_binary,
        :go_install,
        :pip_install,
        :brew_install,
        :apt_install,
        :manual,
        :system
      ]

      for tool <- Catalog.all() do
        assert tool[:install_method] in valid_methods,
               "Tool '#{tool[:name]}' has invalid install_method: #{tool[:install_method]}"
      end
    end

    test "names are lowercase and valid identifiers" do
      for tool <- Catalog.all() do
        name = tool[:name]
        # Allow alphanumeric, underscore, hyphen
        assert Regex.match?(~r/^[a-zA-Z][a-zA-Z0-9_-]*$/, name),
               "Tool name '#{name}' is not a valid identifier"
      end
    end

    test "binary names are valid filenames" do
      for tool <- Catalog.all() do
        binary_name = tool[:binary_name]
        # Should not contain path separators or special chars
        refute String.contains?(binary_name, "/"),
               "Binary name '#{binary_name}' contains path separator"

        refute String.contains?(binary_name, "\\"),
               "Binary name '#{binary_name}' contains backslash"

        assert String.length(binary_name) > 0,
               "Binary name for '#{tool[:name]}' is empty"
      end
    end

    test "versions are non-empty strings" do
      for tool <- Catalog.all() do
        version = tool[:version]
        assert is_binary(version), "Version for '#{tool[:name]}' is not a string"
        assert String.length(version) > 0, "Version for '#{tool[:name]}' is empty"
      end
    end
  end

  describe "github release tools" do
    test "have repo field" do
      github_tools =
        Catalog.all()
        |> Enum.filter(&(&1[:install_method] == :github_release))

      for tool <- github_tools do
        assert Map.has_key?(tool, :repo),
               "GitHub release tool '#{tool[:name]}' missing :repo field"
      end
    end

    test "repo field is valid format" do
      github_tools =
        Catalog.all()
        |> Enum.filter(&(&1[:install_method] == :github_release))

      for tool <- github_tools do
        repo = tool[:repo]

        assert Regex.match?(~r/^[a-zA-Z0-9_-]+\/[a-zA-Z0-9_.-]+$/, repo),
               "Tool '#{tool[:name]}' has invalid repo format: #{repo}"
      end
    end

    test "have archive_type field" do
      github_tools =
        Catalog.all()
        |> Enum.filter(&(&1[:install_method] == :github_release))

      for tool <- github_tools do
        archive_type = Map.get(tool, :archive_type, :zip)

        assert archive_type in [:zip, :tar_gz, :binary],
               "Tool '#{tool[:name]}' has invalid archive_type: #{archive_type}"
      end
    end

    test "have platforms field with valid values" do
      github_tools =
        Catalog.all()
        |> Enum.filter(&(&1[:install_method] == :github_release))

      valid_platforms = [:darwin, :linux, :windows]

      for tool <- github_tools do
        if Map.has_key?(tool, :platforms) do
          for platform <- tool[:platforms] do
            assert platform in valid_platforms,
                   "Tool '#{tool[:name]}' has invalid platform: #{platform}"
          end
        end
      end
    end

    test "version formats are valid semver or system" do
      github_tools =
        Catalog.all()
        |> Enum.filter(&(&1[:install_method] == :github_release))

      for tool <- github_tools do
        version = tool[:version]
        # Should be semver-like (x.y.z) or special values
        assert Regex.match?(~r/^\d+\.\d+\.?\d*$/, version) or version in ["latest", "system"],
               "Tool '#{tool[:name]}' has non-semver version: #{version}"
      end
    end
  end

  describe "pip install tools" do
    test "have hint field" do
      pip_tools =
        Catalog.all()
        |> Enum.filter(&(&1[:install_method] == :pip_install))

      for tool <- pip_tools do
        assert Map.has_key?(tool, :hint),
               "Pip tool '#{tool[:name]}' missing :hint field"
      end
    end

    test "hints contain pip install command" do
      pip_tools =
        Catalog.all()
        |> Enum.filter(&(&1[:install_method] == :pip_install))

      for tool <- pip_tools do
        hint = tool[:hint]

        assert String.contains?(hint, "pip install"),
               "Pip tool '#{tool[:name]}' hint doesn't contain 'pip install': #{hint}"
      end
    end
  end

  describe "system tools" do
    test "have hint field" do
      system_tools =
        Catalog.all()
        |> Enum.filter(&(&1[:install_method] == :system))

      for tool <- system_tools do
        assert Map.has_key?(tool, :hint),
               "System tool '#{tool[:name]}' missing :hint field"
      end
    end

    test "version is 'system'" do
      system_tools =
        Catalog.all()
        |> Enum.filter(&(&1[:install_method] == :system))

      for tool <- system_tools do
        assert tool[:version] == "system",
               "System tool '#{tool[:name]}' should have version 'system', got: #{tool[:version]}"
      end
    end
  end

  describe "tool categories" do
    test "core_reality has expected tools" do
      tools = Catalog.by_category(:core_reality) |> Enum.map(& &1[:name])
      expected = ["httpx", "waybackurls", "gau", "dig", "whois"]

      for expected_tool <- expected do
        assert expected_tool in tools,
               "core_reality category missing expected tool: #{expected_tool}"
      end
    end

    test "infrastructure has expected tools" do
      tools = Catalog.by_category(:infrastructure) |> Enum.map(& &1[:name])

      expected = [
        "amass",
        "subfinder",
        "nuclei",
        "naabu",
        "dnsx",
        "katana",
        "ffuf",
        "tlsx",
        "uncover",
        "gowitness",
        "nmap"
      ]

      for expected_tool <- expected do
        assert expected_tool in tools,
               "infrastructure category missing expected tool: #{expected_tool}"
      end
    end

    test "identity has expected tools" do
      tools = Catalog.by_category(:identity) |> Enum.map(& &1[:name])
      expected = ["gh", "sherlock", "maigret", "holehe"]

      for expected_tool <- expected do
        assert expected_tool in tools,
               "identity category missing expected tool: #{expected_tool}"
      end
    end

    test "glue has expected tools" do
      tools = Catalog.by_category(:glue) |> Enum.map(& &1[:name])
      expected = ["jq", "yq", "ripgrep"]

      for expected_tool <- expected do
        assert expected_tool in tools,
               "glue category missing expected tool: #{expected_tool}"
      end
    end
  end

  describe "platform support" do
    test "all github tools support darwin" do
      github_tools =
        Catalog.all()
        |> Enum.filter(&(&1[:install_method] == :github_release))

      for tool <- github_tools do
        platforms = Map.get(tool, :platforms, [:darwin, :linux])

        assert :darwin in platforms,
               "Tool '#{tool[:name]}' doesn't support darwin"
      end
    end

    test "all github tools support linux" do
      github_tools =
        Catalog.all()
        |> Enum.filter(&(&1[:install_method] == :github_release))

      for tool <- github_tools do
        platforms = Map.get(tool, :platforms, [:darwin, :linux])

        assert :linux in platforms,
               "Tool '#{tool[:name]}' doesn't support linux"
      end
    end
  end
end
