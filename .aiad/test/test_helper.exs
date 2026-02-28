# Configure ExUnit for AIAD tests
ExUnit.start()

# Test configuration
ExUnit.configure(
  exclude: [:skip],
  timeout: 30_000
)

defmodule AIAD.TestHelpers do
  @moduledoc """
  Helper functions for AIAD tests.
  """

  @doc """
  Create a temporary directory for test files.
  """
  def tmp_dir do
    path = Path.join([System.tmp_dir!(), "aiad_test_#{:erlang.unique_integer([:positive])}"])
    File.mkdir_p!(path)
    path
  end

  @doc """
  Clean up temporary directory.
  """
  def cleanup_tmp_dir(path) do
    if File.exists?(path) do
      File.rm_rf!(path)
    end
  end

  @doc """
  Create a sample AIAD manifest for testing.
  """
  def sample_manifest do
    %{
      "project" => %{
        "name" => "Test Project",
        "version" => "1.0.0"
      },
      "autoload" => %{
        "enabled" => true,
        "priority" => ["aiad", "claude", "agents"]
      },
      "kernel" => %{
        "min_requirements" => %{
          "capabilities" => ["read", "write", "execute"]
        }
      }
    }
  end

  @doc """
  Create a sample agent spec for testing.
  """
  def sample_agent_spec do
    %{
      "id" => "test-agent",
      "version" => "1.0.0",
      "roles" => ["test"],
      "tags" => ["testing"],
      "aiad_version" => "1.0.0"
    }
  end

  @doc """
  Create a sample command spec for testing.
  """
  def sample_command_spec do
    %{
      "id" => "test-command",
      "name" => "test",
      "version" => "1.0.0",
      "agent" => "test-agent",
      "aiad_version" => "1.0.0"
    }
  end

  @doc """
  Create a sample YAML agent spec document.
  """
  def sample_yaml_agent_doc do
    """
    # Test Agent

    ```agent-spec yaml
    id: test-agent
    version: 1.0.0
    roles:
      - test
      - example
    tags:
      - testing
    ```
    """
  end

  @doc """
  Create a sample YAML command spec document with YAML header format.
  """
  def sample_yaml_command_doc do
    """
    # Test Command

    ```yaml
    command-spec:
      id: test-command
      name: test
      version: 1.0.0
      agent: test-agent
    ```
    """
  end

  @doc """
  Write content to a temporary file.
  """
  def write_tmp_file(dir, filename, content) do
    path = Path.join(dir, filename)
    File.write!(path, content)
    path
  end
end
