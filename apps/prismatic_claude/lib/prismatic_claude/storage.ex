defmodule PrismaticClaude.Storage do
  @moduledoc """
  Jednoduchý file-based fallback pro ukládání Mendel plánů a artefaktů.
  Nenahrazuje BlackBoard; jen umožní okamžitý persist mimo `Prismatic.*`.
  """
  require Logger

  @root Path.expand(System.get_env("PRISMATIC_TMP", "./tmp/prismatic"))

  @spec write(scope :: String.t(), key :: String.t(), content :: iodata()) :: :ok | {:error, term()}
  def write(scope, key, content) do
    dir = Path.join(@root, scope)
    file_path = Path.join(dir, key)

    with :ok <- File.mkdir_p(dir),
         :ok <- File.write(file_path, content) do
      Logger.debug("Storage write: #{scope}/#{key} (#{byte_size(content)} bytes)")
      :ok
    else
      {:error, reason} = error ->
        Logger.error("Storage write failed: #{scope}/#{key} - #{inspect(reason)}")
        error
    end
  end

  @spec read(scope :: String.t(), key :: String.t()) :: {:ok, binary()} | {:error, term()}
  def read(scope, key) do
    file_path = Path.join([@root, scope, key])

    case File.read(file_path) do
      {:ok, content} ->
        Logger.debug("Storage read: #{scope}/#{key} (#{byte_size(content)} bytes)")
        {:ok, content}
      {:error, reason} = error ->
        Logger.debug("Storage read failed: #{scope}/#{key} - #{inspect(reason)}")
        error
    end
  end

  @spec exists?(scope :: String.t(), key :: String.t()) :: boolean()
  def exists?(scope, key) do
    file_path = Path.join([@root, scope, key])
    File.exists?(file_path)
  end

  @spec list_keys(scope :: String.t()) :: {:ok, [String.t()]} | {:error, term()}
  def list_keys(scope) do
    dir = Path.join(@root, scope)

    case File.ls(dir) do
      {:ok, files} ->
        keys = Enum.filter(files, fn file ->
          path = Path.join(dir, file)
          File.regular?(path)
        end)
        {:ok, keys}
      {:error, reason} = error ->
        Logger.debug("Storage list_keys failed: #{scope} - #{inspect(reason)}")
        error
    end
  end

  @spec delete(scope :: String.t(), key :: String.t()) :: :ok | {:error, term()}
  def delete(scope, key) do
    file_path = Path.join([@root, scope, key])

    case File.rm(file_path) do
      :ok ->
        Logger.debug("Storage delete: #{scope}/#{key}")
        :ok
      {:error, reason} = error ->
        Logger.debug("Storage delete failed: #{scope}/#{key} - #{inspect(reason)}")
        error
    end
  end

  @spec root_path() :: String.t()
  def root_path, do: @root

  @spec clear_scope(scope :: String.t()) :: :ok | {:error, term()}
  def clear_scope(scope) do
    dir = Path.join(@root, scope)

    case File.rm_rf(dir) do
      {:ok, _deleted} ->
        Logger.debug("Storage clear_scope: #{scope}")
        :ok
      {:error, reason, _path} ->
        Logger.error("Storage clear_scope failed: #{scope} - #{inspect(reason)}")
        {:error, reason}
    end
  end
end