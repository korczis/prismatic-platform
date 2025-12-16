defmodule PrismaticOsintCore.Bootstrap.InstallerBehaviour do
  @moduledoc """
  Behaviour for tool installers.

  This behaviour defines the interface that all tool installers must implement.
  Different installer implementations handle various installation methods:
  - GitHub releases (zip, tar.gz, binary)
  - Go install
  - Pip install
  - System package managers
  """

  alias PrismaticOsintCore.Bootstrap.Types

  @doc """
  Returns the installation method this installer handles.
  """
  @callback install_method() :: Types.install_method()

  @doc """
  Installs a tool using this installer.

  Returns an install result with status and details.
  """
  @callback install(Types.tool_definition(), Types.platform()) :: Types.install_result()

  @doc """
  Checks if a tool is already installed and returns its version.

  Returns `{:ok, version}` if installed, `:not_installed` otherwise.
  """
  @callback check_installed(Types.tool_definition()) :: {:ok, String.t()} | :not_installed

  @doc """
  Validates that the installer can handle the given tool on the current platform.
  """
  @callback validate(Types.tool_definition(), Types.platform()) :: :ok | {:error, String.t()}

  @doc """
  Returns installation hints for manual tools.
  """
  @callback install_hint(Types.tool_definition()) :: String.t()

  @optional_callbacks [install_hint: 1]
end
