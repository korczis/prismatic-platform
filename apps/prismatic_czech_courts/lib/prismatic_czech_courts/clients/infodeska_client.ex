defmodule PrismaticCzechCourts.Clients.InfoDeskaClient do
  @moduledoc """
  Client for InfoDeska.justice.cz - Czech court electronic bulletin board system.

  InfoDeska is the centralized electronic bulletin board system for all Czech courts.
  Each court has a unique subjkod (6-digit code) for accessing their bulletin board.

  ## Examples

      iex> InfoDeskaClient.get_court_bulletin("201001")
      {:ok, %{documents: [...], metadata: %{}}}

      iex> InfoDeskaClient.download_document("201001", "document-id")
      {:ok, %{content: <<...>>, content_type: "application/pdf"}}

  ## Base URL
  https://infodeska.justice.cz/subjekt.aspx?subjkod={SUBJKOD}
  """

  alias PrismaticCzechCourts.Clients.ReqClient
  require Logger

  @base_url "https://infodeska.justice.cz"

  @doc """
  Fetches the bulletin board for a specific court by subjkod.

  ## Parameters
    * `subjkod` - 6-digit court code (e.g., "201001" for OS Praha 1)
    * `opts` - Optional parameters
      * `:from_date` - Filter documents from this date (Date or string "YYYY-MM-DD")
      * `:to_date` - Filter documents to this date
      * `:document_type` - Filter by document type

  ## Returns
    * `{:ok, map}` - Success with bulletin data
    * `{:error, term}` - Error details

  ## Examples

      InfoDeskaClient.get_court_bulletin("201001")
      InfoDeskaClient.get_court_bulletin("201001", from_date: ~D[2025-01-01])
  """
  @spec get_court_bulletin(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_court_bulletin(subjkod, opts \\ []) do
    url = build_bulletin_url(subjkod, opts)

    Logger.info("Fetching InfoDeska bulletin for court #{subjkod}")

    case ReqClient.get(url, rate_limit: 0.2) do
      {:ok, %{status: 200, body: body}} ->
        parse_bulletin_page(body, subjkod)

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Lists all documents on the bulletin board for a court.

  Returns a list of document metadata without downloading the actual files.
  """
  @spec list_documents(term(), term()) :: list()
  def list_documents(subjkod, opts \\ []) do
    case get_court_bulletin(subjkod, opts) do
      {:ok, %{documents: documents}} ->
        {:ok, documents}

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Downloads a specific document from InfoDeska.

  ## Parameters
    * `subjkod` - Court code
    * `document_id` - Document identifier from the bulletin board
    * `local_path` - Optional local path to save the file

  ## Returns
    * `{:ok, map}` - Success with file content or path
    * `{:error, term}` - Error details
  """
  @spec download_document(term(), term(), term()) :: term()
  def download_document(subjkod, document_id, local_path \\ nil) do
    url = build_document_url(subjkod, document_id)

    Logger.info("Downloading document #{document_id} from court #{subjkod}")

    if local_path do
      ReqClient.download(url, local_path, rate_limit: 0.2)
    else
      case ReqClient.get(url, rate_limit: 0.2) do
        {:ok, %{status: 200, body: body, headers: headers}} ->
          content_type = get_content_type(headers)
          {:ok, %{content: body, content_type: content_type, document_id: document_id}}

        {:ok, %{status: status}} ->
          {:error, {:http_error, status}}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  Checks if there are new documents on the bulletin board since last check.

  ## Parameters
    * `subjkod` - Court code
    * `last_check_timestamp` - DateTime of last successful check

  ## Returns
    * `{:ok, list}` - List of new documents
    * `{:error, term}` - Error details
  """
  @spec check_new_documents(term(), term()) :: term()
  def check_new_documents(subjkod, last_check_timestamp) do
    case list_documents(subjkod) do
      {:ok, documents} ->
        new_docs =
          Enum.filter(documents, fn doc ->
            doc.published_at && DateTime.compare(doc.published_at, last_check_timestamp) == :gt
          end)

        {:ok, new_docs}

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Fetches bulletins for multiple courts in parallel.

  ## Parameters
    * `subjkods` - List of court codes
    * `opts` - Options passed to get_court_bulletin/2

  ## Returns
    * `{:ok, map}` - Map of subjkod => bulletin data
    * `{:error, map}` - Map of subjkod => error for failed fetches
  """
  @spec get_multiple_bulletins(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_multiple_bulletins(subjkods, opts \\ []) do
    results =
      subjkods
      |> Task.async_stream(
        fn subjkod ->
          {subjkod, get_court_bulletin(subjkod, opts)}
        end,
        max_concurrency: 5,
        timeout: 60_000
      )
      |> Enum.map(fn
        {:ok, {subjkod, result}} -> {subjkod, result}
        {:exit, reason} -> {:error, reason}
      end)
      |> Enum.into(%{})

    successes = Enum.filter(results, fn {_k, v} -> match?({:ok, _}, v) end) |> Enum.into(%{})
    failures = Enum.filter(results, fn {_k, v} -> match?({:error, _}, v) end) |> Enum.into(%{})

    if map_size(failures) == 0 do
      {:ok, successes}
    else
      {:error, %{successes: successes, failures: failures}}
    end
  end

  # Private functions

  defp build_bulletin_url(subjkod, opts) do
    query_params =
      opts
      |> Enum.map(fn
        {:from_date, %Date{} = date} -> {"datumod", Date.to_iso8601(date)}
        {:from_date, date_string} -> {"datumod", date_string}
        {:to_date, %Date{} = date} -> {"datumdo", Date.to_iso8601(date)}
        {:to_date, date_string} -> {"datumdo", date_string}
        {:document_type, type} -> {"typ", type}
        _ -> nil
      end)
      |> Enum.reject(&is_nil/1)
      |> URI.encode_query()

    base = "#{@base_url}/subjekt.aspx?subjkod=#{subjkod}"

    if query_params != "" do
      "#{base}&#{query_params}"
    else
      base
    end
  end

  defp build_document_url(subjkod, document_id) do
    "#{@base_url}/document.aspx?subjkod=#{subjkod}&docid=#{document_id}"
  end

  defp parse_bulletin_page(html, subjkod) do
    # Parse HTML using Floki
    case Floki.parse_document(html) do
      {:ok, document} ->
        documents = extract_documents(document)
        metadata = extract_metadata(document, subjkod)

        {:ok, %{documents: documents, metadata: metadata, subjkod: subjkod}}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  defp extract_documents(document) do
    # InfoDeska uses tables for document listings
    # Table class is "bezskupin" (without groups) or could have other structures
    # Try multiple selectors
    rows =
      case Floki.find(document, "table.bezskupin tr") do
        [] -> Floki.find(document, "table.dokumenty tr")
        rows -> rows
      end

    rows
    |> Enum.drop(1)
    |> Enum.map(&parse_document_row/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_document_row(row) do
    cells = Floki.find(row, "td")

    # InfoDeska table structure: Od | Popis | Značka | Agenda | Soubory | Umístění
    case cells do
      [date_cell, desc_cell, case_number_cell, agenda_cell, files_cell | _rest] ->
        %{
          published_at: parse_date(Floki.text(date_cell)),
          description: Floki.text(desc_cell) |> String.trim(),
          case_number: Floki.text(case_number_cell) |> String.trim(),
          agenda: Floki.text(agenda_cell) |> String.trim(),
          document_id: extract_vyveseni_id(date_cell),
          file_url: extract_document_url(files_cell),
          file_name: extract_file_name(files_cell)
        }

      # Fallback for older structure with 3 columns
      [date_cell, title_cell, type_cell | _] ->
        %{
          published_at: parse_date(Floki.text(date_cell)),
          title: Floki.text(title_cell) |> String.trim(),
          document_type: Floki.text(type_cell) |> String.trim(),
          document_id: extract_document_id(title_cell),
          url: extract_document_url(title_cell)
        }

      _ ->
        nil
    end
  end

  defp extract_vyveseni_id(cell) do
    case Floki.find(cell, "a") do
      [{_, attrs, _} | _] ->
        Enum.find_value(attrs, fn
          {"href", href} ->
            # Extract vyveseniid from URL like "vyveseni.aspx?vyveseniid=9198767"
            case Regex.run(~r/vyveseniid=(\d+)/, href) do
              [_, id] -> id
              _ -> nil
            end

          _ ->
            nil
        end)

      _ ->
        nil
    end
  end

  defp extract_file_name(cell) do
    cell
    |> Floki.find("a")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_document_id(cell) do
    case Floki.find(cell, "a") do
      [{_, attrs, _} | _] ->
        attrs
        |> Enum.find(fn {name, _} -> name == "href" end)
        |> case do
          {_, href} ->
            URI.parse(href).query
            |> URI.decode_query()
            |> Map.get("docid")

          nil ->
            nil
        end

      _ ->
        nil
    end
  end

  defp extract_document_url(cell) do
    case Floki.find(cell, "a") do
      [{_, attrs, _} | _] ->
        Enum.find_value(attrs, fn
          {"href", href} -> href
          _ -> nil
        end)

      _ ->
        nil
    end
  end

  defp parse_date(date_string) do
    case String.trim(date_string) do
      "" ->
        nil

      date ->
        # Czech date format: "DD.MM.YYYY"
        case String.split(date, ".") do
          [day, month, year] ->
            with {day_int, ""} <- Integer.parse(day),
                 {month_int, ""} <- Integer.parse(month),
                 {year_int, ""} <- Integer.parse(year),
                 {:ok, date} <- Date.new(year_int, month_int, day_int) do
              DateTime.new!(date, ~T[00:00:00], "Europe/Prague")
            else
              _ -> nil
            end

          _ ->
            nil
        end
    end
  end

  defp extract_metadata(document, subjkod) do
    %{
      subjkod: subjkod,
      fetched_at: DateTime.utc_now() |> DateTime.truncate(:second),
      page_title: extract_page_title(document),
      court_name: extract_court_name(document)
    }
  end

  defp extract_page_title(document) do
    case Floki.find(document, "title") do
      [{_, _, [title]} | _] -> title
      _ -> nil
    end
  end

  defp extract_court_name(document) do
    case Floki.find(document, "h1") do
      [{_, _, [name]} | _] -> name
      _ -> nil
    end
  end

  defp get_content_type(headers) do
    Enum.find_value(headers, "application/octet-stream", fn
      {"content-type", value} -> value
      {"Content-Type", value} -> value
      _ -> nil
    end)
  end
end
