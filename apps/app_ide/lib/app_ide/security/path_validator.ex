defmodule AppIde.Security.PathValidator do
  @moduledoc """
  Validates file system paths for security.

  Prevents path traversal attacks, access to sensitive files,
  and operations outside of allowed workspace boundaries.

  ## Blocked Patterns

  - Path traversal (`../`, `..\\`)
  - Absolute paths outside workspace
  - Symlink escape attempts
  - Access to sensitive files (`.env`, `.ssh/`, credentials)
  """

  @sensitive_patterns [
    ~r/\.env$/,
    ~r/\.ssh\//,
    ~r/\.gnupg\//,
    ~r/\.aws\//,
    ~r/credentials/i,
    ~r/\.git\/config$/,
    ~r/id_rsa/,
    ~r/id_ed25519/,
    ~r/\.pem$/,
    ~r/\.key$/,
    ~r/secrets?\.(ya?ml|json|toml)$/i
  ]

  @blocked_path_components [
    "..",
    "~"
  ]

  @doc """
  Validates that a path is safe to access within the given workspace.

  Returns `:ok` if the path is valid, or `{:error, reason}` with a
  descriptive error.
  """
  @spec validate(String.t(), String.t()) :: :ok | {:error, atom()}
  def validate(path, workspace) do
    with :ok <- check_path_components(path),
         :ok <- check_within_workspace(path, workspace),
         :ok <- check_sensitive_patterns(path),
         :ok <- check_symlink_escape(path, workspace) do
      :ok
    end
  end

  @doc """
  Checks if a filename matches any sensitive file patterns.
  """
  @spec sensitive_file?(String.t()) :: boolean()
  def sensitive_file?(path) do
    Enum.any?(@sensitive_patterns, fn pattern ->
      Regex.match?(pattern, path)
    end)
  end

  # Private validation steps

  defp check_path_components(path) do
    components = Path.split(path)

    if Enum.any?(components, &(&1 in @blocked_path_components)) do
      {:error, :blocked_path_component}
    else
      :ok
    end
  end

  defp check_within_workspace(path, workspace) do
    resolved = Path.join(workspace, path) |> Path.expand()
    workspace_expanded = Path.expand(workspace)

    if String.starts_with?(resolved, workspace_expanded) do
      :ok
    else
      {:error, :path_outside_workspace}
    end
  end

  defp check_sensitive_patterns(path) do
    if sensitive_file?(path) do
      {:error, :sensitive_file_blocked}
    else
      :ok
    end
  end

  defp check_symlink_escape(path, workspace) do
    resolved = Path.join(workspace, path) |> Path.expand()

    case File.read_link(resolved) do
      {:ok, target} ->
        target_resolved = Path.expand(target, Path.dirname(resolved))
        workspace_expanded = Path.expand(workspace)

        if String.starts_with?(target_resolved, workspace_expanded) do
          :ok
        else
          {:error, :symlink_escape_blocked}
        end

      {:error, _} ->
        # Not a symlink - that is fine
        :ok
    end
  end
end
