defmodule PrismaticPluginKit.Generator.ModuleNaming do
  @moduledoc """
  Utilities for plugin module naming and path generation.

  Provides consistent naming conventions for plugin modules, files,
  and paths across the plugin generation system.
  """

  @doc """
  Convert plugin name to proper module name.

  ## Examples

      iex> ModuleNaming.name_to_module("my_source")
      "MySource"

      iex> ModuleNaming.name_to_module("github_api_adapter")
      "GitHubApiAdapter"

      iex> ModuleNaming.name_to_module("MyCustomPlugin")
      "MyCustomPlugin"
  """
  @spec name_to_module(String.t()) :: String.t()
  def name_to_module(name) when is_binary(name) do
    name
    |> String.split(~r/[_\-\s]+/)
    |> Enum.map(&String.capitalize/1)
    |> Enum.join("")
  end

  @doc """
  Convert app name to module name.

  ## Examples

      iex> ModuleNaming.app_to_module(:my_app)
      "MyApp"

      iex> ModuleNaming.app_to_module(:prismatic_plugins)
      "PrismaticPlugins"
  """
  @spec app_to_module(atom()) :: String.t()
  def app_to_module(app_name) when is_atom(app_name) do
    app_name
    |> Atom.to_string()
    |> name_to_module()
  end

  @doc """
  Convert module name to file path.

  ## Examples

      iex> ModuleNaming.module_to_path("MyApp.Plugins.MySource")
      "lib/my_app/plugins/my_source.ex"

      iex> ModuleNaming.module_to_path("MyCustomPlugin")
      "lib/my_custom_plugin.ex"
  """
  @spec module_to_path(String.t()) :: String.t()
  def module_to_path(module_name) when is_binary(module_name) do
    path =
      module_name
      |> String.split(".")
      |> Enum.map(&module_part_to_underscore/1)
      |> Path.join()

    Path.join("lib", path <> ".ex")
  end

  @doc """
  Convert module name to test file path.

  ## Examples

      iex> ModuleNaming.module_to_test_path("MyApp.Plugins.MySource")
      "test/my_app/plugins/my_source_test.exs"
  """
  @spec module_to_test_path(String.t()) :: String.t()
  def module_to_test_path(module_name) when is_binary(module_name) do
    path =
      module_name
      |> String.split(".")
      |> Enum.map(&module_part_to_underscore/1)
      |> Path.join()

    Path.join("test", path <> "_test.exs")
  end

  @doc """
  Convert plugin name to example file path.

  ## Examples

      iex> ModuleNaming.module_to_example_path("MySource")
      "examples/my_source_example.exs"
  """
  @spec module_to_example_path(String.t()) :: String.t()
  def module_to_example_path(plugin_name) when is_binary(plugin_name) do
    file_name =
      plugin_name
      |> module_part_to_underscore()
      |> Kernel.<>("_example.exs")

    Path.join("examples", file_name)
  end

  @doc """
  Convert plugin name to snake_case identifier.

  ## Examples

      iex> ModuleNaming.name_to_identifier("MySource")
      "my_source"

      iex> ModuleNaming.name_to_identifier("GitHubApiAdapter")
      "git_hub_api_adapter"
  """
  @spec name_to_identifier(String.t()) :: String.t()
  def name_to_identifier(name) when is_binary(name) do
    module_part_to_underscore(name)
  end

  @doc """
  Generate plugin module atom from name and type.

  ## Examples

      iex> ModuleNaming.plugin_atom("MySource", :source)
      :my_source

      iex> ModuleNaming.plugin_atom("EmailValidator", :validation)
      :email_validator
  """
  @spec plugin_atom(String.t(), atom()) :: atom()
  def plugin_atom(plugin_name, _type) when is_binary(plugin_name) do
    identifier = name_to_identifier(plugin_name)

    try do
      String.to_existing_atom(identifier)
    rescue
      ArgumentError ->
        # SAFE: Plugin generator - controlled atom creation during development only
        # credo:disable-next-line Credo.Check.Warning.UnsafeToAtom
        String.to_existing_atom(identifier)
    end
  end

  @doc """
  Validate module name format.

  ## Examples

      iex> ModuleNaming.valid_module_name?("MyApp.Plugins.MySource")
      true

      iex> ModuleNaming.valid_module_name?("invalid_module")
      false

      iex> ModuleNaming.valid_module_name?("MyApp.123Invalid")
      false
  """
  @spec valid_module_name?(String.t()) :: boolean()
  def valid_module_name?(module_name) when is_binary(module_name) do
    parts = String.split(module_name, ".")

    Enum.all?(parts, fn part ->
      # Each part must start with uppercase letter and contain only alphanumeric
      Regex.match?(~r/^[A-Z][a-zA-Z0-9]*$/, part)
    end)
  end

  @doc """
  Validate plugin name format.

  ## Examples

      iex> ModuleNaming.valid_plugin_name?("MySource")
      true

      iex> ModuleNaming.valid_plugin_name?("my_source")
      true

      iex> ModuleNaming.valid_plugin_name?("GitHub-API")
      true

      iex> ModuleNaming.valid_plugin_name?("123Invalid")
      false
  """
  @spec valid_plugin_name?(String.t()) :: boolean()
  def valid_plugin_name?(plugin_name) when is_binary(plugin_name) do
    # Allow letters, numbers, underscores, hyphens, and spaces
    # Must not start with number
    Regex.match?(~r/^[a-zA-Z][a-zA-Z0-9_\-\s]*$/, plugin_name)
  end

  ## Private Functions

  defp module_part_to_underscore(part) when is_binary(part) do
    part
    |> String.replace(~r/([a-z])([A-Z])/, "\\1_\\2")
    |> String.downcase()
  end
end
