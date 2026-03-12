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
  def current, do: @version

  @doc """
  Get the current version formatted for display.
  Includes version number with deployment metadata and build information.
  """
  @spec to_display() :: String.t()
  def to_display do
    base = "v#{@version}"
    deploy = get_deployment_metadata()
    build = get_build_metadata()

    if deploy && build, do: "#{base} (#{deploy}, #{build})",
       else: if deploy, do: "#{base} (#{deploy})",
             else: if build, do: "#{base} (#{build})",
                   else: base
  end

  @doc """
  Get version information as a map with detailed metadata.
  """
  @spec info() :: map()
  def info do: %{
    version: @version,
    display: to_display(),
    build_metadata: get_build_metadata(),
    deployment_metadata: get_deployment_metadata(),
    deployment_info: get_deployment_info(),
    elixir_version: System.version(),
    otp_version: System.otp_release(),
    build_date: get_build_date(),
    git_commit: get_git_commit()
  }

  @doc """
  Check if the current version is compatible with the given version requirement.
  """
  @spec compatible?(String.t()) :: boolean()
  def compatible?(requirement) when is_binary(requirement) do
    try do
      Version.match?(@version, requirement)
    rescue
      _ -> false
    end
  end

  # Private helper functions

  @spec get_deployment_metadata() :: String.t() | nil
  defp get_deployment_metadata do
    fly_version = System.get_env("FLY_MACHINE_VERSION")
    fly_release = System.get_env("FLY_RELEASE_VERSION")
    fly_region = System.get_env("FLY_REGION")

    cond do
      fly_version != nil -> "fly:#{fly_version}"
      fly_release != nil -> "release:#{fly_release}"
      fly_region != nil -> "#{fly_region}"
      true -> nil
    end
  end

  @spec get_build_metadata() :: String.t() | nil
  defp get_build_metadata do
    build_metadata = System.get_env("BUILD_METADATA")
    if build_metadata, do: build_metadata, else: get_git_commit_short()
  end

  @spec get_build_date() :: String.t()
  defp get_build_date do
    build_date = System.get_env("BUILD_DATE")
    if build_date, do: build_date, else: DateTime.utc_now() |> DateTime.to_iso8601()
  end

  @spec get_git_commit() :: String.t()
  defp get_git_commit do
    try do
      {result, exit_code} = System.cmd("git", ["rev-parse", "HEAD"], stderr_to_stdout: true)
      if exit_code == 0, do: String.trim(result), else: "unknown"
    rescue
      _ -> "unknown"
    end
  end

  @spec get_deployment_info() :: map()
  defp get_deployment_info do: %{
    fly_app: System.get_env("FLY_APP_NAME"),
    fly_region: System.get_env("FLY_REGION"),
    fly_machine_id: System.get_env("FLY_MACHINE_ID"),
    fly_machine_version: System.get_env("FLY_MACHINE_VERSION"),
    fly_release_version: System.get_env("FLY_RELEASE_VERSION"),
    fly_public_ip: System.get_env("FLY_PUBLIC_IP"),
    fly_private_ip: System.get_env("FLY_PRIVATE_IP")
  } |> Enum.reject(fn {_k, v} -> is_nil(v) end) |> Map.new()

  @spec get_git_commit_short() :: String.t() | nil
  defp get_git_commit_short do
    try do
      {result, exit_code} = System.cmd("git", ["rev-parse", "--short", "HEAD"], stderr_to_stdout: true)
      if exit_code == 0, do: String.trim(result), else: nil
    rescue
      _ -> nil
    end
  end
end
