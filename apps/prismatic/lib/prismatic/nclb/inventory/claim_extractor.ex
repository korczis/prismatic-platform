# TACH:EXEMPT - Infrastructure module, not business logic
defmodule Prismatic.NCLB.Inventory.ClaimExtractor do
  @moduledoc """
  Extract current-state count claims from documentation, in Czech and English.

  Four separate extractors previously existed, all English-only and all using
  `[\\d,]+` for numbers. Platform doctrine requires Czech prose in the top-level
  documents, so the extractors could not read the very files they were meant to
  validate — `546 AIAD agentů` does not match `AIAD agents`, and `15 752` does
  not match `[\\d,]+`. Combined with a validator that substituted computed
  values when nothing parsed, the gate passed unconditionally.

  This extractor handles both languages and accepts space, non-breaking space,
  narrow no-break space, comma, and period as thousands separators.

  ## Historical claims

  Claims bound to a date or version are recognised and reported separately.
  "On 2026-05-23 the platform had 92 apps" is a true statement about the past;
  rewriting it to today's number destroys history rather than fixing drift.
  """

  # Space (0x20), NBSP (U+00A0), and narrow NBSP (U+202F) all appear as
  # thousands separators in the Czech documents.
  @sep "[   ,.]"
  @num "(\\d[\\d   ,.]*\\d|\\d)"

  # One optional qualifier may sit between the number and the noun, so
  # "552 active agents" and "115+ umbrella apps" are recognised alongside the
  # bare forms. Bounded to a single word: allowing more would let a number
  # match a noun from an unrelated clause further along the sentence.
  @qual "(?:\\+\\s*)?(?:[A-Za-zÀ-ž][A-Za-zÀ-ž-]*[ \\t]+){0,1}"

  @patterns [
    {"aiad_agents", ~r/#{@num}\s*#{@qual}(?:agent[ůuy]?|agents?)\b/iu},
    # "příkaz"/"command" is overloaded: `just wt-help (17 příkazů)` counts shell
    # recipes, not AIAD commands. Require an explicit AIAD or slash-command
    # qualifier so unrelated command counts are not misread as platform drift.
    {"aiad_commands", ~r/#{@num}[ \t]*#{@qual}(?:p[řr][íi]kaz[ůuy]?|commands?)\b/iu},
    {"umbrella_apps", ~r/#{@num}\s*#{@qual}(?:aplikac[íie]|apps?|applications?)\b/iu},
    {"source_files", ~r/#{@num}\s*#{@qual}(?:zdrojov[ýy]ch\s+soubor[ůu]|source\s+files?)\b/iu},
    {"test_files", ~r/#{@num}\s*#{@qual}(?:testovac[íi]ch\s+soubor[ůu]|test\s+files?)\b/iu},
    {"aiad_workflows", ~r/#{@num}\s*#{@qual}(?:workflow[ůu]?|workflows?)\b/iu},
    {"aiad_policies", ~r/#{@num}\s*#{@qual}(?:politik|policies|policy\s+documents?)\b/iu},
    {"doctrine_pillars", ~r/#{@num}[\s-]*(?:doctrine\s+)?(?:pil[íi][řr][ůu]?|pillars?)\b/iu},
    {"pre_commit_hooks", ~r/#{@num}\s*#{@qual}(?:hook[ůu]?|hooks?)\b/iu}
  ]

  # "Pillar" is overloaded the same way "command" is: "9 pre-commit BLOCKING
  # (9 pillars)", "17 CI pillars" and "3 pillar mix tasks not implemented" all
  # describe subsets. A subset count is not drift against the platform total,
  # so lines carrying these qualifiers are skipped for that fact.
  @pillar_subset ~r/\b(CI|pre-commit|precommit|advisory|blocking|BLOCK|implemented|mix tasks?|enforced|separately|bash hook)\b/iu

  # `just wt-help (17 commands)` counts shell recipes, not AIAD commands. Lines
  # naming a shell entry point are not claims about the platform command set.
  @command_subset ~r/\b(just|mix|npm|yarn|shell|recipe|surface)\b/iu

  # A claim on a line naming a specific date or version is a statement about
  # that revision, not about the tree today.
  @historical ~r/(\b(19|20)\d{2}-\d{2}-\d{2}\b|\bv\d+\.\d+|\bVerze?\s+\d|\bVersion\s+\d|\bGeneration\s+\d)/iu

  @type claim :: %{
          fact: String.t(),
          value: non_neg_integer(),
          line: pos_integer(),
          text: String.t(),
          historical: boolean()
        }

  @doc """
  Extract every count claim from `content`.

  Returns claims in file order. Each records whether it looks historical, so
  callers can validate current-state claims without rewriting dated records.
  """
  @spec extract(String.t()) :: [claim()]
  def extract(content) when is_binary(content) do
    content
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.flat_map(fn {line, lineno} -> extract_line(line, lineno) end)
  end

  @doc """
  Extract only claims about the current state, dropping dated ones.
  """
  @spec extract_current(String.t()) :: [claim()]
  def extract_current(content) do
    content |> extract() |> Enum.reject(& &1.historical)
  end

  @doc """
  Read a file and extract its claims. Returns `[]` when unreadable.
  """
  @spec extract_file(String.t()) :: [claim()]
  def extract_file(path) do
    case File.read(path) do
      {:ok, content} -> extract(content)
      {:error, _} -> []
    end
  end

  @doc """
  Parse a number that may use space, NBSP, comma, or period as a separator.

  ## Examples

      iex> Prismatic.NCLB.Inventory.ClaimExtractor.parse_number("15 752")
      {:ok, 15752}

      iex> Prismatic.NCLB.Inventory.ClaimExtractor.parse_number("1,091")
      {:ok, 1091}

      iex> Prismatic.NCLB.Inventory.ClaimExtractor.parse_number("552")
      {:ok, 552}

  """
  @spec parse_number(String.t()) :: {:ok, non_neg_integer()} | :error
  def parse_number(raw) do
    digits = String.replace(raw, ~r/#{@sep}/u, "")

    case Integer.parse(digits) do
      {n, ""} -> {:ok, n}
      _ -> :error
    end
  end

  @doc """
  The fact keys this extractor recognises.

  ## Examples

      iex> "aiad_agents" in Prismatic.NCLB.Inventory.ClaimExtractor.facts()
      true

  """
  @spec facts() :: [String.t()]
  def facts, do: Enum.map(@patterns, fn {fact, _} -> fact end)

  defp extract_line(line, lineno) do
    historical? = Regex.match?(@historical, line)

    Enum.flat_map(@patterns, fn {fact, pattern} ->
      if subset_claim?(fact, line) do
        []
      else
        scan_fact(fact, pattern, line, lineno, historical?)
      end
    end)
  end

  defp subset_claim?("doctrine_pillars", line), do: Regex.match?(@pillar_subset, line)
  defp subset_claim?("aiad_commands", line), do: Regex.match?(@command_subset, line)
  defp subset_claim?(_fact, _line), do: false

  defp scan_fact(fact, pattern, line, lineno, historical?) do
    pattern
    |> Regex.scan(line, capture: :all_but_first)
    |> Enum.flat_map(fn [raw | _] ->
      case parse_number(raw) do
        {:ok, value} ->
          [
            %{
              fact: fact,
              value: value,
              line: lineno,
              text: String.trim(line),
              historical: historical?
            }
          ]

        :error ->
          []
      end
    end)
  end
end
