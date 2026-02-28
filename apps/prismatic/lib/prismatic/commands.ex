defmodule Prismatic.Commands do
  @moduledoc """
  Command management module providing access to platform slash commands.

  Commands are the 186+ slash commands available in the platform for
  AI-assisted development, automation, and platform operations.

  Sources:
  - AIAD command definitions from `.aiad/commands/` directory
  - Claude command definitions from `.claude/commands/` directory
  """

  require Logger

  @aiad_commands_path ".aiad/commands"
  @claude_commands_path ".claude/commands"

  @doc """
  Lists all commands from all sources.

  Returns a combined list of commands from:
  1. AIAD command definitions
  2. Claude-specific command definitions

  ## Examples

      iex> commands = Prismatic.Commands.list_all()
      iex> is_list(commands)
      true

  """
  @spec list_all() :: list()
  def list_all do
    aiad_commands = list_aiad_commands()
    claude_commands = list_claude_commands()

    # Merge and deduplicate by command name
    (aiad_commands ++ claude_commands)
    |> Enum.uniq_by(fn cmd -> Map.get(cmd, :id) || Map.get(cmd, :name) end)
  end

  @doc """
  Lists commands from AIAD definitions.
  """
  @spec list_aiad_commands() :: list()
  def list_aiad_commands do
    case File.ls(@aiad_commands_path) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".cmd.md"))
        |> Enum.map(fn file ->
          command_id = file |> String.replace(".cmd.md", "")

          %{
            id: command_id,
            name: "/" <> command_id,
            source: :aiad,
            path: Path.join(@aiad_commands_path, file),
            type: :slash_command
          }
        end)

      {:error, _reason} ->
        []
    end
  end

  @doc """
  Lists commands from Claude definitions.
  """
  @spec list_claude_commands() :: list()
  def list_claude_commands do
    case File.ls(@claude_commands_path) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".md"))
        |> Enum.map(fn file ->
          command_id = file |> String.replace(".md", "")

          %{
            id: command_id,
            name: "/" <> command_id,
            source: :claude,
            path: Path.join(@claude_commands_path, file),
            type: :slash_command
          }
        end)

      {:error, _reason} ->
        []
    end
  end

  @doc """
  Returns count of all commands.
  """
  @spec count() :: non_neg_integer()
  def count do
    length(list_all())
  end

  @doc """
  Gets a command by ID.
  """
  @spec get(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get(command_id) do
    case Enum.find(list_all(), fn c -> c.id == command_id end) do
      nil -> {:error, :not_found}
      command -> {:ok, command}
    end
  end

  @doc """
  Lists commands by category.

  Categories are inferred from command naming conventions:
  - supreme, archer, orchestrate -> coordination
  - test, validate, check -> quality
  - investigate, osint, intel -> intelligence
  - evolve, heal, mega -> evolution
  """
  @spec list_by_category(atom()) :: list()
  def list_by_category(category) do
    category_patterns = %{
      coordination: ~w(supreme archer orchestrate coordinate),
      quality: ~w(test validate check quality credo dialyzer),
      intelligence: ~w(investigate osint intel ghost delta navy),
      evolution: ~w(evolve heal mega auto seadf),
      development: ~w(code fix refactor optimize implement)
    }

    patterns = Map.get(category_patterns, category, [])

    list_all()
    |> Enum.filter(fn cmd ->
      id = String.downcase(cmd.id)
      Enum.any?(patterns, fn pattern -> String.contains?(id, pattern) end)
    end)
  end
end
