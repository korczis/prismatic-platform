defmodule Prismatic.Version do
  @moduledoc """
  Prismatic platform version management and utilities.

  Provides version information, release metadata, and compatibility checking
  for the Prismatic platform ecosystem. Includes Fly.io deployment metadata
  for production environment awareness.
  """

  @version Mix.Project.config()[:version]

  @doc "Get the current version of the Prismatic platform."
  @spec current() :: String.t()
  def current, do: @version

  @doc """
  Get the current version formatted for display.

  On Fly.io: shows the Fly release number (e.g., "v542").
  In development: shows the mix.exs version with git commit.

  ## Examples

      iex> is_binary(Prismatic.Version.to_display())
      true
  """
  @spec to_display() :: String.t()
  def to_display do
    case fly_release_number() do
      nil -> format_version("v#{@version}", nil, get_build_metadata())
      release -> "v#{release}"
    end
  end

  @doc "Get version information as a map with detailed metadata."
  @spec info() :: map()
  def info, do: build_info_map()

  @doc "Check if the current version is compatible with the given version requirement."
  @spec compatible?(String.t()) :: boolean()
  def compatible?(requirement) when is_binary(requirement), do: safe_version_match(requirement)

  # --- Private implementation functions ---

  @spec format_version(String.t(), String.t() | nil, String.t() | nil) :: String.t()
  defp format_version(base, nil, nil), do: base
  defp format_version(base, deploy, nil), do: "#{base} (#{deploy})"
  defp format_version(base, nil, build), do: "#{base} (#{build})"
  defp format_version(base, deploy, build), do: "#{base} (#{deploy}, #{build})"

  @spec safe_version_match(String.t()) :: boolean()
  defp safe_version_match(requirement) do
    try do
      Version.match?(@version, requirement)
    rescue
      _ -> false
    end
  end

  @spec build_info_map() :: map()
  defp build_info_map do
    %{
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
  end

  @spec get_deployment_metadata() :: String.t() | nil
  defp get_deployment_metadata do
    fly_version = System.get_env("FLY_MACHINE_VERSION")
    fly_release = System.get_env("FLY_RELEASE_VERSION")
    fly_region = System.get_env("FLY_REGION")
    resolve_deployment_meta(fly_version, fly_release, fly_region)
  end

  @spec resolve_deployment_meta(String.t() | nil, String.t() | nil, String.t() | nil) ::
          String.t() | nil
  defp resolve_deployment_meta(nil, nil, nil), do: nil

  defp resolve_deployment_meta(version, _release, _region) when is_binary(version),
    do: "fly:#{version}"

  defp resolve_deployment_meta(nil, release, _region) when is_binary(release),
    do: "release:#{release}"

  defp resolve_deployment_meta(nil, nil, region) when is_binary(region), do: region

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
  defp get_deployment_info do
    [
      fly_app: "FLY_APP_NAME",
      fly_region: "FLY_REGION",
      fly_machine_id: "FLY_MACHINE_ID",
      fly_machine_version: "FLY_MACHINE_VERSION",
      fly_release_version: "FLY_RELEASE_VERSION",
      fly_public_ip: "FLY_PUBLIC_IP",
      fly_private_ip: "FLY_PRIVATE_IP"
    ]
    |> Enum.map(fn {key, env_var} -> {key, System.get_env(env_var)} end)
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  # Returns the Fly.io release number (e.g., "542") from the FLY_RELEASE_NUMBER
  # env var. This is set by the deploy wrapper or can be derived from the image ref.
  @spec fly_release_number() :: String.t() | nil
  defp fly_release_number do
    case System.get_env("FLY_RELEASE_NUMBER") do
      nil -> extract_release_from_image_ref()
      number -> number
    end
  end

  # Extracts a short deployment ID from FLY_IMAGE_REF for display.
  # FLY_IMAGE_REF format: "registry.fly.io/app:deployment-01KMXYZ..."
  # We extract the last 6 chars of the deployment ID for a short identifier.
  defp extract_release_from_image_ref do
    case System.get_env("FLY_IMAGE_REF") do
      nil ->
        nil

      ref ->
        case Regex.run(~r/deployment-(\w+)$/, ref) do
          [_, id] -> String.slice(id, -6, 6)
          _ -> nil
        end
    end
  end

  @spec get_git_commit_short() :: String.t() | nil
  defp get_git_commit_short do
    try do
      {result, exit_code} =
        System.cmd("git", ["rev-parse", "--short", "HEAD"], stderr_to_stdout: true)

      if exit_code == 0, do: String.trim(result), else: nil
    rescue
      _ -> nil
    end
  end
end
