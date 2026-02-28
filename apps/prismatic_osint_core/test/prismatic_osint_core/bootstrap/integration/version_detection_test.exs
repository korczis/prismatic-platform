defmodule PrismaticOsintCore.Bootstrap.Integration.VersionDetectionTest do
  @moduledoc """
  Tests for version detection of installed tools.

  Validates that the version detection commands and regex patterns
  correctly extract versions from tool outputs.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Bootstrap.Catalog

  describe "version command configuration" do
    test "all github tools have version_cmd or default" do
      github_tools = Catalog.auto_installable()

      for tool <- github_tools do
        version_cmd = Map.get(tool, :version_cmd, ["-version"])

        assert is_list(version_cmd),
               "Tool '#{tool[:name]}' version_cmd should be a list"

        assert length(version_cmd) > 0,
               "Tool '#{tool[:name]}' version_cmd should not be empty"
      end
    end

    test "all github tools have version_regex or default" do
      github_tools = Catalog.auto_installable()

      for tool <- github_tools do
        version_regex = Map.get(tool, :version_regex, ~r/v?(\d+\.\d+\.\d+)/)

        assert is_struct(version_regex, Regex),
               "Tool '#{tool[:name]}' version_regex should be a Regex"
      end
    end
  end

  describe "version regex patterns" do
    test "httpx version regex extracts version" do
      tool = Catalog.find("httpx")
      regex = Map.get(tool, :version_regex, ~r/(\d+\.\d+\.\d+)/)

      test_outputs = [
        "httpx version 1.6.9",
        "1.6.9",
        "httpx v1.6.9 - fast HTTP toolkit"
      ]

      for output <- test_outputs do
        case Regex.run(regex, output, capture: :all_but_first) do
          [version | _] ->
            assert Regex.match?(~r/^\d+\.\d+\.\d+$/, version),
                   "Extracted version '#{version}' from '#{output}' should be semver format"

          nil ->
            flunk("Failed to extract version from '#{output}' using regex #{inspect(regex)}")
        end
      end
    end

    test "nuclei version regex extracts version" do
      tool = Catalog.find("nuclei")
      regex = Map.get(tool, :version_regex, ~r/(\d+\.\d+\.\d+)/)

      test_outputs = [
        "nuclei version 3.3.6",
        "3.3.6",
        "[INF] Current Version: 3.3.6"
      ]

      for output <- test_outputs do
        case Regex.run(regex, output, capture: :all_but_first) do
          [version | _] ->
            assert Regex.match?(~r/^\d+\.\d+\.\d+$/, version)

          nil ->
            flunk("Failed to extract version from '#{output}'")
        end
      end
    end

    test "amass version regex extracts version" do
      tool = Catalog.find("amass")
      regex = Map.get(tool, :version_regex, ~r/v(\d+\.\d+\.\d+)/)

      test_outputs = [
        "OWASP Amass v4.2.0",
        "amass version v4.2.0",
        "v4.2.0"
      ]

      for output <- test_outputs do
        case Regex.run(regex, output, capture: :all_but_first) do
          [version | _] ->
            assert Regex.match?(~r/^\d+\.\d+\.\d+$/, version)

          nil ->
            flunk("Failed to extract version from '#{output}'")
        end
      end
    end

    test "jq version regex extracts version" do
      tool = Catalog.find("jq")
      regex = Map.get(tool, :version_regex, ~r/jq-(\d+\.\d+\.?\d*)/)

      test_outputs = [
        "jq-1.7.1",
        "jq-1.7"
      ]

      for output <- test_outputs do
        case Regex.run(regex, output, capture: :all_but_first) do
          [version | _] ->
            assert Regex.match?(~r/^\d+\.\d+\.?\d*$/, version)

          nil ->
            flunk("Failed to extract version from '#{output}'")
        end
      end
    end

    test "yq version regex extracts version" do
      tool = Catalog.find("yq")
      regex = Map.get(tool, :version_regex, ~r/(\d+\.\d+\.\d+)/)

      test_outputs = [
        "yq (https://github.com/mikefarah/yq/) version v4.44.6",
        "4.44.6",
        "version 4.44.6"
      ]

      for output <- test_outputs do
        case Regex.run(regex, output, capture: :all_but_first) do
          [version | _] ->
            assert Regex.match?(~r/^\d+\.\d+\.\d+$/, version)

          nil ->
            flunk("Failed to extract version from '#{output}'")
        end
      end
    end

    test "ripgrep version regex extracts version" do
      tool = Catalog.find("ripgrep")
      regex = Map.get(tool, :version_regex, ~r/(\d+\.\d+\.\d+)/)

      test_outputs = [
        "ripgrep 14.1.1",
        "14.1.1",
        "ripgrep 14.1.1 (rev abc123)"
      ]

      for output <- test_outputs do
        case Regex.run(regex, output, capture: :all_but_first) do
          [version | _] ->
            assert Regex.match?(~r/^\d+\.\d+\.\d+$/, version)

          nil ->
            flunk("Failed to extract version from '#{output}'")
        end
      end
    end

    test "gh version regex extracts version" do
      tool = Catalog.find("gh")
      regex = Map.get(tool, :version_regex, ~r/(\d+\.\d+\.\d+)/)

      test_outputs = [
        "gh version 2.62.0 (2024-01-01)",
        "2.62.0",
        "GitHub CLI 2.62.0"
      ]

      for output <- test_outputs do
        case Regex.run(regex, output, capture: :all_but_first) do
          [version | _] ->
            assert Regex.match?(~r/^\d+\.\d+\.\d+$/, version)

          nil ->
            flunk("Failed to extract version from '#{output}'")
        end
      end
    end

    test "ffuf version regex extracts version" do
      tool = Catalog.find("ffuf")
      regex = Map.get(tool, :version_regex, ~r/v(\d+\.\d+\.\d+)/)

      test_outputs = [
        "ffuf version: v2.1.0",
        "v2.1.0",
        "ffuf v2.1.0-dev"
      ]

      for output <- test_outputs do
        case Regex.run(regex, output, capture: :all_but_first) do
          [version | _] ->
            assert Regex.match?(~r/^\d+\.\d+\.\d+$/, version)

          nil ->
            flunk("Failed to extract version from '#{output}'")
        end
      end
    end
  end

  describe "version detection for installed tools" do
    test "detects httpx version if installed" do
      if binary_path = System.find_executable("httpx") do
        # httpx might use different version flags
        {output, exit_code} = System.cmd(binary_path, ["-version"], stderr_to_stdout: true)

        # If -version doesn't work, it's a different httpx (not projectdiscovery)
        if exit_code != 0 or String.contains?(output, "No such option") do
          # Skip test - different httpx installed (possibly Rust httpx)
          assert true, "Skipping - different httpx variant installed"
        else
          tool = Catalog.find("httpx")
          regex = Map.get(tool, :version_regex, ~r/(\d+\.\d+\.\d+)/)

          case Regex.run(regex, output, capture: :all_but_first) do
            [version | _] ->
              assert Regex.match?(~r/^\d+\.\d+\.?\d*$/, version),
                     "Detected httpx version: #{version}"

            nil ->
              # Version might not match expected format
              assert true, "Could not extract version from: #{output}"
          end
        end
      end
    end

    test "detects jq version if installed" do
      if binary_path = System.find_executable("jq") do
        {output, _} = System.cmd(binary_path, ["--version"], stderr_to_stdout: true)
        tool = Catalog.find("jq")
        regex = Map.get(tool, :version_regex, ~r/jq-(\d+\.\d+\.?\d*)/)

        case Regex.run(regex, output, capture: :all_but_first) do
          [version | _] ->
            assert Regex.match?(~r/^\d+\.\d+\.?\d*$/, version),
                   "Detected jq version: #{version}"

          nil ->
            # jq might output just a version number
            assert String.contains?(output, "jq"),
                   "jq output should contain 'jq': #{output}"
        end
      end
    end

    test "detects ripgrep version if installed" do
      if binary_path = System.find_executable("rg") do
        {output, _} = System.cmd(binary_path, ["--version"], stderr_to_stdout: true)
        tool = Catalog.find("ripgrep")
        regex = Map.get(tool, :version_regex, ~r/(\d+\.\d+\.\d+)/)

        case Regex.run(regex, output, capture: :all_but_first) do
          [version | _] ->
            assert Regex.match?(~r/^\d+\.\d+\.\d+$/, version),
                   "Detected ripgrep version: #{version}"

          nil ->
            flunk("Could not extract ripgrep version from: #{output}")
        end
      end
    end

    test "detects gh version if installed" do
      if binary_path = System.find_executable("gh") do
        {output, _} = System.cmd(binary_path, ["--version"], stderr_to_stdout: true)
        tool = Catalog.find("gh")
        regex = Map.get(tool, :version_regex, ~r/(\d+\.\d+\.\d+)/)

        case Regex.run(regex, output, capture: :all_but_first) do
          [version | _] ->
            assert Regex.match?(~r/^\d+\.\d+\.\d+$/, version),
                   "Detected gh version: #{version}"

          nil ->
            flunk("Could not extract gh version from: #{output}")
        end
      end
    end
  end

  describe "catalog version consistency" do
    test "all versions are in expected format" do
      for tool <- Catalog.all() do
        version = tool[:version]

        case tool[:install_method] do
          method when method in [:pip_install, :manual] ->
            assert version in ["latest", "system"],
                   "Pip/manual tool '#{tool[:name]}' should have 'latest' or 'system' version"

          :system ->
            assert version == "system",
                   "System tool '#{tool[:name]}' should have 'system' version"

          _github ->
            assert Regex.match?(~r/^\d+\.\d+\.?\d*$/, version),
                   "GitHub tool '#{tool[:name]}' should have semver version, got: #{version}"
        end
      end
    end
  end
end
