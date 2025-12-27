defmodule Prismatic.AIAD.Quality.DigestCalculator do
  @moduledoc """
  Cryptographic digest calculator for tamper-evident quality evidence.

  Provides standardized digest calculation using SHA-256 for all
  tamper detection and evidence integrity verification.

  ## Canonical Digest Algorithm

  The MQO uses SHA-256 as the canonical digest algorithm:
  - Consistent across all evidence generation
  - Cryptographically secure for tamper detection
  - Fast enough for real-time quality gate execution
  - Industry standard with broad tool support

  ## Usage

      # Calculate digest of string content
      digest = DigestCalculator.calculate_digest("content", :sha256)

      # Calculate digest of file
      digest = DigestCalculator.calculate_file_digest("/path/to/file", :sha256)

      # Verify digest matches content
      :ok = DigestCalculator.verify_digest("content", expected_digest, :sha256)
  """

  def calculate_digest(content, algorithm \\ :sha256) when is_binary(content) do
    :crypto.hash(algorithm, content)
    |> Base.encode16(case: :lower)
  end

  def calculate_file_digest(file_path, algorithm \\ :sha256) do
    content = File.read!(file_path)
    calculate_digest(content, algorithm)
  end

  def verify_digest(content, expected_digest, algorithm \\ :sha256) when is_binary(content) do
    actual_digest = calculate_digest(content, algorithm)

    if actual_digest == expected_digest do
      :ok
    else
      {:error, :digest_mismatch, %{expected: expected_digest, actual: actual_digest}}
    end
  end

  def verify_file_digest(file_path, expected_digest, algorithm \\ :sha256) do
    actual_digest = calculate_file_digest(file_path, algorithm)

    if actual_digest == expected_digest do
      :ok
    else
      {:error, :digest_mismatch, %{
        file: file_path,
        expected: expected_digest,
        actual: actual_digest
      }}
    end
  end

  def parse_digest_file(digest_file_path) do
    content = File.read!(digest_file_path)

    content
    |> String.trim()
    |> String.split("\n")
    |> Enum.map(&parse_digest_line/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_digest_line(line) do
    case String.split(line, ~r/\s+/, parts: 2) do
      [digest, file] -> {digest, file}
      _ -> nil
    end
  end

  def calculate_directory_manifest(directory_path, algorithm \\ :sha256) do
    directory_path
    |> Path.join("**")
    |> Path.wildcard()
    |> Enum.filter(&File.regular?/1)
    |> Enum.sort()
    |> Enum.map(fn file_path ->
      relative_path = Path.relative_to(file_path, directory_path)
      digest = calculate_file_digest(file_path, algorithm)
      "#{digest}  #{relative_path}"
    end)
    |> Enum.join("\n")
  end

  def verify_directory_manifest(directory_path, manifest_content, algorithm \\ :sha256) do
    manifest_content
    |> String.trim()
    |> String.split("\n")
    |> Enum.map(&parse_digest_line/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.reduce_while(:ok, fn {expected_digest, relative_path}, acc ->
      file_path = Path.join(directory_path, relative_path)

      case verify_file_digest(file_path, expected_digest, algorithm) do
        :ok -> {:cont, acc}
        error -> {:halt, error}
      end
    end)
  end
end