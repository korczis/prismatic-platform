defmodule PrismaticLean.Runner do
  @moduledoc """
  A simple runner for executing Lean 4 code.
  """

  @doc """
  Runs a string of Lean 4 code and returns the result.

  ## Examples

      iex> PrismaticLean.Runner.run("theorem hello_world : 2 + 2 = 4 := rfl")
      {:ok, "theorem hello_world : 2 + 2 = 4 := rfl"}

  """
  @spec run(String.t()) ::
          {:ok, String.t()} | {:error, String.t() | :lean_not_found | :lean_version_unsupported}
  def run(code) when is_binary(code) do
    lean_path = find_lean_executable()

    case lean_path do
      nil ->
        {:error, :lean_not_found}

      lean_executable ->
        # Check if this is Lean 4
        unless lean_version_is_4?(lean_executable) do
          {:error, :lean_version_unsupported}
        else
          # Get the project root directory
          project_root =
            case File.cwd() do
              {:ok, cwd} ->
                # If we're in the project root or any subdirectory, find the apps directory
                if String.contains?(cwd, "/apps/") do
                  # We're in an app directory, go up to project root
                  String.split(cwd, "/apps/") |> hd()
                else
                  # We're in project root
                  cwd
                end

              _ ->
                # fallback
                "/Users/korczis/dev/prismatic-platform"
            end

          temp_file_path =
            Path.join([
              project_root,
              "apps",
              "prismatic_lean",
              "prismatic_verification",
              "PrismaticVerification",
              "Temp.lean"
            ])

          # Ensure the directory exists
          temp_dir = Path.dirname(temp_file_path)
          File.mkdir_p!(temp_dir)

          File.write!(temp_file_path, code)

          try do
            case System.cmd(lean_executable, [temp_file_path]) do
              {output, 0} ->
                # Use rm/1 instead of rm!/1 to avoid crash on missing file
                File.rm(temp_file_path)
                {:ok, output}

              {error, _exit_code} ->
                # Use rm/1 instead of rm!/1 to avoid crash on missing file
                File.rm(temp_file_path)
                {:error, error}
            end
          rescue
            e in ErlangError ->
              # Clean up on error
              File.rm(temp_file_path)
              {:error, "Failed to execute lean: #{inspect(e)}"}
          end
        end
    end
  end

  def run(_code) do
    {:error, "code must be a string"}
  end

  defp find_lean_executable do
    # Check for Lean 4 first (preferred)
    lean4_candidates = [
      Path.expand("~/.elan/bin/lean"),
      System.find_executable("lean4"),
      "/opt/homebrew/bin/lean4",
      "/usr/local/bin/lean4"
    ]

    lean4_path =
      Enum.find(lean4_candidates, fn path ->
        path && File.exists?(path) && lean_version_is_4?(path)
      end)

    if lean4_path do
      lean4_path
    else
      # Fall back to any lean, but it might not work with our Lean 4 syntax
      candidates = [
        System.find_executable("lean"),
        "/opt/homebrew/bin/lean",
        "/usr/local/bin/lean",
        "/usr/bin/lean"
      ]

      Enum.find(candidates, fn path ->
        path && File.exists?(path) && File.stat!(path).type == :regular
      end)
    end
  end

  defp lean_version_is_4?(path) do
    try do
      case System.cmd(path, ["--version"]) do
        {output, 0} ->
          String.contains?(output, "Lean (version 4")

        _ ->
          false
      end
    rescue
      _ -> false
    end
  end
end
