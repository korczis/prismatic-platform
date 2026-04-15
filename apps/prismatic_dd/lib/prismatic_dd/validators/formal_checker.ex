defmodule PrismaticDd.Validators.FormalChecker do
  @moduledoc """
  Czech law formal compliance checker for due diligence documents.

  Validates documents against občanský zákoník (OZ) requirements:
  - Missing dates on contracts and legal documents
  - Missing parties on bilateral/multilateral instruments
  - Notarial authentication required for property/share transfers (§ 560-561 OZ)
  - Large-amount obligations without collateral mention (>50M CZK threshold)

  Ported from REDACTED-ai-transformation/src/agents/formal_checker.py.

  ## Examples

      iex> doc = %{"document_type" => "smlouva o převodu podílu", "date" => nil, "parties" => ["Firma A"]}
      iex> findings = PrismaticDd.Validators.FormalChecker.check(doc)
      iex> Enum.any?(findings, & &1.issue == :missing_date)
      true
  """

  @type severity :: :critical | :high | :medium | :low
  @type finding :: %{
          issue: atom(),
          severity: severity(),
          detail: String.t()
        }

  # Sentinel values that indicate "data not present" in source documents
  @missing_placeholders MapSet.new([
    "neuvedeno",
    "není uvedeno",
    "neznámý",
    "n/a",
    "—",
    "-",
    ""
  ])

  # Document types that must have a date
  @date_required_types [
    "smlouva",
    "dohoda",
    "dodatek",
    "usnesení",
    "rozhodnutí",
    "plná moc",
    "protokol",
    "oznámení"
  ]

  # Document types requiring notarial authentication (§ 560-561 OZ)
  @notarial_required_types [
    "převod",
    "postoupení",
    "zástavní",
    "kupní smlouva",
    "darovací"
  ]

  # CZK threshold above which collateral should be mentioned
  @large_amount_threshold 50_000_000

  # Keywords indicating collateral/security interest
  @collateral_keywords ["zajištění", "zástavní", "ručení", "zástava", "depozit"]

  @doc """
  Check a single document's structured summary for formal/legal issues.

  Accepts a structured summary map with keys like `"document_type"`, `"date"`,
  `"parties"`, and amount fields.

  Returns a list of finding maps.

  ## Examples

      iex> doc = %{"document_type" => "smlouva", "date" => "neuvedeno", "parties" => ["A s.r.o.", "B a.s."]}
      iex> findings = PrismaticDd.Validators.FormalChecker.check(doc)
      iex> length(findings)
      1
      iex> hd(findings).issue
      :missing_date
  """
  @spec check(map()) :: [finding()]
  def check(structured) when is_map(structured) do
    [
      &check_missing_date/1,
      &check_missing_parties/1,
      &check_notarial_required/1,
      &check_large_amount_no_collateral/1
    ]
    |> Enum.flat_map(fn checker -> checker.(structured) |> List.wrap() end)
    |> Enum.reject(&is_nil/1)
  end

  def check(_), do: []

  @doc """
  Check multiple documents and return all findings.

  Accepts a list of `{doc_id, filename, structured_summary}` tuples.

  ## Examples

      iex> docs = [{1, "smlouva.pdf", %{"document_type" => "smlouva", "date" => nil}}]
      iex> findings = PrismaticDd.Validators.FormalChecker.check_all(docs)
      iex> hd(findings).doc_id
      1
  """
  @spec check_all([{integer(), String.t(), map()}]) :: [map()]
  def check_all(documents) when is_list(documents) do
    Enum.flat_map(documents, fn {doc_id, filename, structured} ->
      structured
      |> check()
      |> Enum.map(&Map.merge(&1, %{doc_id: doc_id, filename: filename}))
    end)
  end

  @doc """
  Filter findings by minimum severity.

  ## Examples

      iex> findings = [%{severity: :low}, %{severity: :critical}, %{severity: :high}]
      iex> PrismaticDd.Validators.FormalChecker.filter_by_severity(findings, :high)
      [%{severity: :critical}, %{severity: :high}]
  """
  @spec filter_by_severity([finding()], severity()) :: [finding()]
  def filter_by_severity(findings, min_severity) do
    priority = %{critical: 0, high: 1, medium: 2, low: 3}
    min_priority = Map.get(priority, min_severity, 3)

    Enum.filter(findings, fn f ->
      Map.get(priority, f.severity, 99) <= min_priority
    end)
  end

  # Private check functions

  defp check_missing_date(structured) do
    doc_type = Map.get(structured, "document_type", "")

    if doc_type_contains?(doc_type, @date_required_types) and
         missing?(Map.get(structured, "date")) do
      %{
        issue: :missing_date,
        severity: :high,
        detail:
          "Dokument typu '#{doc_type}' neobsahuje datum podpisu/vyhotovení."
      }
    end
  end

  defp check_missing_parties(structured) do
    doc_type = Map.get(structured, "document_type", "")

    if doc_type_contains?(doc_type, ["smlouva", "dohoda", "dodatek"]) do
      parties =
        structured
        |> Map.get("parties", [])
        |> List.wrap()
        |> Enum.reject(&missing?/1)

      if length(parties) < 2 do
        %{
          issue: :missing_parties,
          severity: :high,
          detail:
            "Smlouva identifikuje méně než 2 smluvní strany (nalezeno: #{length(parties)})."
        }
      end
    end
  end

  defp check_notarial_required(structured) do
    doc_type = Map.get(structured, "document_type", "")

    if doc_type_contains?(doc_type, @notarial_required_types) do
      %{
        issue: :notarial_required,
        severity: :medium,
        detail:
          "Dokument typu '#{doc_type}' může vyžadovat notářsky ověřený podpis dle § 560-561 OZ. Ověřte formu."
      }
    end
  end

  defp check_large_amount_no_collateral(structured) do
    amount_fields = ["amount", "value", "purchase_price", "loan_amount"]

    amount_text =
      Enum.find_value(amount_fields, fn field ->
        val = Map.get(structured, field)
        if val != nil and not missing?(to_string(val)), do: to_string(val)
      end)

    with text when not is_nil(text) <- amount_text,
         {:ok, amount} when amount > @large_amount_threshold <- parse_amount_czk(text),
         true <- lacks_collateral?(structured) do
      %{
        issue: :large_amount_no_collateral,
        severity: :low,
        detail:
          "Závazek ve výši ~#{amount_text} překračuje 50 M CZK a dokument neobsahuje zmínku o zajištění."
      }
    else
      _ -> nil
    end
  end

  @spec lacks_collateral?(map()) :: boolean()
  defp lacks_collateral?(structured) do
    searchable = structured |> Jason.encode!() |> String.downcase()
    not Enum.any?(@collateral_keywords, &String.contains?(searchable, &1))
  end

  defp doc_type_contains?(doc_type, keywords) do
    lower = String.downcase(doc_type)
    Enum.any?(keywords, &String.contains?(lower, &1))
  end

  defp missing?(nil), do: true

  defp missing?(value) when is_binary(value) do
    trimmed = value |> String.trim() |> String.downcase()

    MapSet.member?(@missing_placeholders, trimmed) or
      Enum.any?(@missing_placeholders, fn ph ->
        ph != "" and String.starts_with?(trimmed, ph)
      end)
  end

  defp missing?(_), do: false

  @doc """
  Parse a Czech monetary amount string to a float in CZK.

  Handles formats like "209 600 000 CZK", "209.6M", "50000000 Kč".

  ## Examples

      iex> PrismaticDd.Validators.FormalChecker.parse_amount_czk("50 000 000 CZK")
      {:ok, 50_000_000.0}

      iex> PrismaticDd.Validators.FormalChecker.parse_amount_czk("209.6M")
      {:ok, 209_600_000.0}

      iex> PrismaticDd.Validators.FormalChecker.parse_amount_czk("invalid")
      :error
  """
  @spec parse_amount_czk(String.t()) :: {:ok, float()} | :error
  def parse_amount_czk(text) when is_binary(text) do
    cleaned =
      text
      |> String.replace(~r/(czk|kč|kc|,-)/iu, "")
      |> String.replace(<<0xA0::utf8>>, " ")

    # Handle "M" suffix (millions)
    case Regex.run(~r/([\d.,]+)\s*[Mm]/, cleaned) do
      [_, num_str] ->
        num_str = String.replace(num_str, ",", ".")

        case Float.parse(num_str) do
          {num, _} -> {:ok, num * 1_000_000}
          :error -> :error
        end

      nil ->
        # Remove spaces (thousands separator), replace comma with dot
        cleaned
        |> String.replace(" ", "")
        |> String.replace(",", ".")
        |> extract_plain_number()
    end
  end

  def parse_amount_czk(_), do: :error

  @spec extract_plain_number(String.t()) :: {:ok, float()} | :error
  defp extract_plain_number(text) do
    with [num_str] <- Regex.run(~r/\d+(?:\.\d+)?/, text),
         {num, _} <- Float.parse(num_str) do
      {:ok, num}
    else
      _ -> :error
    end
  end
end
