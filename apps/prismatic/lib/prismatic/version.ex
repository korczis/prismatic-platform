defmodule Prismatic.Version do
  @moduledoc """
  Prismatic platform version management and utilities.

  Provides version information, release metadata, and compatibility checking
  for the Prismatic platform ecosystem.
  """

  @version Mix.Project.config()[:version]

  @doc """
  Get the current version of the Prismatic platform.
  """
  @spec current() :: String.t()
  def current do
    @version
  end

  @doc """
  Get the current version formatted for display.
  Includes version number with optional build metadata.
  """
  @spec to_display() :: String.t()
  def to_display do
    case get_build_metadata() do
      nil -> "v#{@version}"
      metadata -> "v#{@version} (#{metadata})"
    end
  end

  @doc """
  Get version information as a map with detailed metadata.
  """
  @spec info() :: map()
  def info do
    %{
      version: @version,
      display: to_display(),
      build_metadata: get_build_metadata(),
      elixir_version: System.version(),
      otp_version: System.otp_release(),
      build_date: get_build_date(),
      git_commit: get_git_commit()
    }
  end

  @doc """
  Check if the current version is compatible with the given version requirement.
  """
  @spec compatible?(String.t()) :: boolean()
  def compatible?(requirement) when is_binary(requirement) do
    case Version.match?(@version, requirement) do
      true -> true
      false -> false
    end
  rescue
    _ -> false
  end

  # Private helper functions

  defp get_build_metadata do
    case System.get_env("BUILD_METADATA") do
      nil -> get_git_commit_short()
      metadata -> metadata
    end
  end

  defp get_build_date do
    case System.get_env("BUILD_DATE") do
      nil -> DateTime.utc_now() |> DateTime.to_iso8601()
      date -> date
    end
  end

  defp get_git_commit do
    case System.cmd("git", ["rev-parse", "HEAD"], stderr_to_stdout: true) do
      {commit, 0} -> String.trim(commit)
      _ -> "unknown"
    end
  rescue
    _ -> "unknown"
  end

  defp get_git_commit_short do
    case System.cmd("git", ["rev-parse", "--short", "HEAD"], stderr_to_stdout: true) do
      {commit, 0} -> String.trim(commit)
      _ -> nil
    end
  rescue
    _ -> nil
  end
end
