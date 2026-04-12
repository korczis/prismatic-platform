defmodule PrismaticDd.Extraction.PropertyTracker do
  @moduledoc """
  Extract and parse Czech land registry (katastr nemovitostí) references from text.

  Handles three types of references:
  - **LV (List Vlastnictví)** - ownership record numbers (e.g., "LV č. 927")
  - **Parcels** - parcel numbers with optional cadastral unit (e.g., "parc. č. 197/1, k.ú. Zeleneč")
  - **Encumbrances** - věcné břemeno, zástavní právo, předkupní právo

  Ported from REDACTED-ai-transformation/src/agents/property_tracker.py.

  ## Examples

      iex> PrismaticDd.Extraction.PropertyTracker.parse("LV č. 927 k.ú. Zeleneč")
      [%{ref_type: :lv, lv_number: "927", parcel_number: nil, cadastral_unit: "Zeleneč"}]

      iex> PrismaticDd.Extraction.PropertyTracker.parse("parc. č. 197/1, 198/2 k.ú. Zeleneč")
      [
        %{ref_type: :parcel, lv_number: nil, parcel_number: "197/1", cadastral_unit: "Zeleneč"},
        %{ref_type: :parcel, lv_number: nil, parcel_number: "198/2", cadastral_unit: "Zeleneč"}
      ]
  """

  @type ref_type :: :lv | :parcel | :encumbrance
  @type property_ref :: %{
          ref_type: ref_type(),
          lv_number: String.t() | nil,
          parcel_number: String.t() | nil,
          cadastral_unit: String.t() | nil
        }

  # Cadastral unit: word(s) after k.ú. — Czech diacritics, hyphens, spaces
  @ku_pattern ~r/[kK]\.ú\.\s*([A-Za-záčďéěíňóřšťúůýžÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][A-Za-záčďéěíňóřšťúůýžÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ\s\-]*?)(?:[,;.]|$|\sv\s)/u

  # LV reference: "LV č. 927" or "LV 927"
  @lv_pattern ~r/LV\s*(?:č\.\s*)?(\d+)/

  # Parcel lead: "parc. č. 197/1" or "pozemek č. 197/1"
  @parcel_pattern ~r/(?:pozemky?|pa(?:rc))\.\s*č\.\s*([\d\/]+)((?:\s*,\s*[\d\/]+|\s+a\s+[\d\/]+)*)/iu

  # Encumbrance types
  @encumbrance_pattern ~r/(?:věcné\s+břemeno|zástavní\s+právo|předkupní\s+právo)/iu

  @doc """
  Parse Czech land registry references from a text string.

  Returns a list of property reference maps.

  ## Examples

      iex> PrismaticDd.Extraction.PropertyTracker.parse("LV č. 1326")
      [%{ref_type: :lv, lv_number: "1326", parcel_number: nil, cadastral_unit: nil}]

      iex> PrismaticDd.Extraction.PropertyTracker.parse("")
      []

      iex> PrismaticDd.Extraction.PropertyTracker.parse(nil)
      []
  """
  @spec parse(String.t() | nil) :: [property_ref()]
  def parse(nil), do: []
  def parse(""), do: []

  def parse(text) when is_binary(text) do
    lv_refs = extract_lv_refs(text)
    parcel_refs = extract_parcel_refs(text)
    encumbrance_refs = extract_encumbrances(text)

    lv_refs ++ parcel_refs ++ encumbrance_refs
  end

  @doc """
  Extract all property references from a structured summary map.

  Scans the `related_entities`, `key_conditions`, and `key_obligations` fields.

  ## Examples

      iex> summary = %{"related_entities" => ["LV č. 927 k.ú. Zeleneč"]}
      iex> PrismaticDd.Extraction.PropertyTracker.parse_structured(summary)
      [%{ref_type: :lv, lv_number: "927", parcel_number: nil, cadastral_unit: "Zeleneč"}]
  """
  @spec parse_structured(map()) :: [property_ref()]
  def parse_structured(structured) when is_map(structured) do
    fields = ["related_entities", "key_conditions", "key_obligations"]

    fields
    |> Enum.flat_map(fn field ->
      structured
      |> Map.get(field, [])
      |> List.wrap()
      |> Enum.filter(&is_binary/1)
    end)
    |> Enum.flat_map(&parse/1)
    |> Enum.uniq()
  end

  def parse_structured(_), do: []

  @doc """
  Find LV numbers that appear in multiple documents.

  Takes a list of `{doc_id, [property_ref()]}` tuples and returns
  LV numbers referenced by 2+ documents.

  ## Examples

      iex> refs = [
      ...>   {1, [%{ref_type: :lv, lv_number: "927", parcel_number: nil, cadastral_unit: nil}]},
      ...>   {2, [%{ref_type: :lv, lv_number: "927", parcel_number: nil, cadastral_unit: nil}]}
      ...> ]
      iex> PrismaticDd.Extraction.PropertyTracker.cross_referenced_lvs(refs)
      %{"927" => [1, 2]}
  """
  @spec cross_referenced_lvs([{integer(), [property_ref()]}]) :: %{
          String.t() => [integer()]
        }
  def cross_referenced_lvs(doc_refs) do
    doc_refs
    |> Enum.flat_map(fn {doc_id, refs} ->
      refs
      |> Enum.filter(&(&1.ref_type == :lv and &1.lv_number != nil))
      |> Enum.map(&{&1.lv_number, doc_id})
    end)
    |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))
    |> Enum.filter(fn {_lv, doc_ids} -> length(Enum.uniq(doc_ids)) > 1 end)
    |> Enum.into(%{}, fn {lv, doc_ids} -> {lv, Enum.uniq(doc_ids)} end)
  end

  # Private extraction functions

  defp extract_lv_refs(text) do
    Regex.scan(@lv_pattern, text, return: :index)
    |> Enum.map(fn [{start, _len} | _] ->
      [[_ | _] = captures] = Regex.scan(@lv_pattern, String.slice(text, start, 100))

      lv_number = Enum.at(captures, 1)
      # Look for cadastral unit after the LV match
      rest = String.slice(text, start, 200)
      ku = extract_cadastral_unit(rest)

      %{
        ref_type: :lv,
        lv_number: lv_number,
        parcel_number: nil,
        cadastral_unit: ku
      }
    end)
  end

  defp extract_parcel_refs(text) do
    Regex.scan(@parcel_pattern, text)
    |> Enum.flat_map(fn captures ->
      lead = Enum.at(captures, 1)
      tail = Enum.at(captures, 2, "")

      # Find cadastral unit near the match
      ku =
        case Regex.run(@parcel_pattern, text, return: :index) do
          [{start, len} | _] ->
            extract_cadastral_unit(String.slice(text, start, len + 200))

          _ ->
            extract_cadastral_unit(text)
        end

      # Collect all parcel numbers
      additional =
        tail
        |> String.split(~r/,\s*|\s+a\s+/)
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&String.match?(&1, ~r/^[\d\/]+$/))

      [lead | additional]
      |> Enum.map(fn parcel ->
        %{
          ref_type: :parcel,
          lv_number: nil,
          parcel_number: parcel,
          cadastral_unit: ku
        }
      end)
    end)
  end

  defp extract_encumbrances(text) do
    Regex.scan(@encumbrance_pattern, text)
    |> Enum.map(fn [_match] ->
      %{
        ref_type: :encumbrance,
        lv_number: nil,
        parcel_number: nil,
        cadastral_unit: nil
      }
    end)
  end

  defp extract_cadastral_unit(text) do
    case Regex.run(@ku_pattern, text) do
      [_, ku] -> String.trim(ku)
      _ -> nil
    end
  end
end
