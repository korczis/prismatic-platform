defmodule PrismaticOsintSources.Adapters.Czech.InfoDeska do
  @moduledoc """
  InfoDeska.justice.cz adapter - Czech court electronic bulletin board.

  Self-contained OSINT adapter that queries infodeska.justice.cz directly
  using Req HTTP client. Implements PrismaticOsintCore.Behaviours.Source
  for integration with the OSINT investigation pipeline.

  InfoDeska provides access to electronic bulletin boards of all Czech courts,
  including posted documents, legal notices, and court announcements.

  ## Features

  - Search across major Czech courts for company/person mentions
  - Retrieve specific court bulletin details
  - Rate limiting integration
  - Health monitoring

  ## Default Courts Searched

  When searching, the adapter queries bulletins from major courts:
  - Mestsky soud v Praze (201001)
  - Krajsky soud v Brne (216001)
  - Krajsky soud v Ostrave (213001)
  - Krajsky soud v Plzni (209001)
  - Krajsky soud v Praze (203001)
  - Krajsky soud v Hradci Kralove (206001)
  - Krajsky soud v Usti nad Labem (211001)
  - Krajsky soud v Cesk Budejovicich (204001)

  ## Examples

      {:ok, results} = InfoDeska.search("Acme Corp s.r.o.")
      {:ok, details} = InfoDeska.get_details("201001")
      :ok = InfoDeska.health_check()
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-infodeska",
    name: "Czech InfoDeska",
    description:
      "Czech public information board aggregator with official announcements and notices",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Company or Entity",
        placeholder: "Company name or entity",
        required: true
      },
      %{name: :limit, type: :text, label: "Result Limit", placeholder: "20", required: false}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "public-notices", "information", "announcements", "infodeska"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @source_name "czech_infodeska"
  @base_url "https://infodeska.justice.cz"
  @request_timeout 30_000

  @default_courts [
    {"201001", "Mestsky soud v Praze"},
    {"216001", "Krajsky soud v Brne"},
    {"213001", "Krajsky soud v Ostrave"},
    {"209001", "Krajsky soud v Plzni"},
    {"203001", "Krajsky soud v Praze"},
    {"206001", "Krajsky soud v Hradci Kralove"},
    {"211001", "Krajsky soud v Usti nad Labem"},
    {"204001", "Krajsky soud v Cesk Budejovicich"}
  ]

  @impl Source
  @spec search(String.t(), keyword()) ::
          {:ok, [Source.search_result()]} | {:error, Source.error_reason()}
  def search(query, opts \\ []) do
    courts = Keyword.get(opts, :courts, @default_courts)

    with :ok <- RateLimiter.check_rate_limit(@source_name) do
      results =
        courts
        |> Task.async_stream(
          fn {subjkod, court_name} ->
            {subjkod, court_name, fetch_bulletin(subjkod)}
          end,
          max_concurrency: 5,
          timeout: @request_timeout + 5_000
        )
        |> Enum.flat_map(fn
          {:ok, {subjkod, court_name, {:ok, bulletin}}} ->
            filter_and_format(bulletin, subjkod, court_name, query)

          {:ok, {_subjkod, _court_name, {:error, reason}}} ->
            Logger.warning("InfoDeska fetch failed: #{inspect(reason)}")
            []

          {:exit, reason} ->
            Logger.warning("InfoDeska task exited: #{inspect(reason)}")
            []
        end)

      {:ok, results}
    end
  end

  @impl Source
  @spec get_details(String.t(), keyword()) ::
          {:ok, Source.details()} | {:error, Source.error_reason()}
  def get_details(source_id, opts \\ []) do
    with :ok <- RateLimiter.check_rate_limit(@source_name) do
      fetch_bulletin(source_id, opts)
    end
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    case Req.get("#{@base_url}/subjekt.aspx?subjkod=201001",
           receive_timeout: @request_timeout,
           retry: false
         ) do
      {:ok, %{status: 200}} -> :ok
      {:ok, %{status: status}} -> {:error, {:http_error, status}}
      {:error, reason} -> {:error, reason}
    end
  end

  @impl Source
  @spec rate_limit_info() :: Source.RateLimitStatus.t()
  def rate_limit_info do
    case RateLimiter.get_status(@source_name) do
      %{max_tokens: max_tokens, current_tokens: current_tokens} ->
        %Source.RateLimitStatus{
          limit: max_tokens,
          remaining: trunc(current_tokens),
          reset_at: DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), 60, :second),
          current_usage:
            if(max_tokens > 0, do: (max_tokens - current_tokens) / max_tokens, else: 0.0)
        }

      _ ->
        %Source.RateLimitStatus{
          limit: 5,
          remaining: 5,
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: 0.0
        }
    end
  end

  # Private: fetch a single court bulletin via direct HTTP

  @spec fetch_bulletin(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  defp fetch_bulletin(subjkod, opts \\ []) do
    url = build_bulletin_url(subjkod, opts)

    case Req.get(url, receive_timeout: @request_timeout, retry: false) do
      {:ok, %{status: 200, body: body}} when is_binary(body) ->
        parse_bulletin_html(body, subjkod)

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_bulletin_url(subjkod, opts) do
    query_params =
      opts
      |> Enum.flat_map(fn
        {:from_date, %Date{} = date} -> [{"datumod", Date.to_iso8601(date)}]
        {:from_date, date_string} when is_binary(date_string) -> [{"datumod", date_string}]
        {:to_date, %Date{} = date} -> [{"datumdo", Date.to_iso8601(date)}]
        {:to_date, date_string} when is_binary(date_string) -> [{"datumdo", date_string}]
        _ -> []
      end)
      |> URI.encode_query()

    base = "#{@base_url}/subjekt.aspx?subjkod=#{subjkod}"

    if query_params != "" do
      "#{base}&#{query_params}"
    else
      base
    end
  end

  defp parse_bulletin_html(html, subjkod) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        documents = extract_documents(document)
        court_name = extract_court_name(document)

        {:ok,
         %{
           documents: documents,
           metadata: %{
             subjkod: subjkod,
             court_name: court_name,
             fetched_at: DateTime.utc_now() |> DateTime.truncate(:second)
           }
         }}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  defp extract_documents(document) do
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

    case cells do
      [date_cell, desc_cell, case_cell, agenda_cell | _rest] ->
        %{
          published_at: Floki.text(date_cell) |> String.trim(),
          description: Floki.text(desc_cell) |> String.trim(),
          case_number: Floki.text(case_cell) |> String.trim(),
          agenda: Floki.text(agenda_cell) |> String.trim(),
          document_id: extract_vyveseni_id(date_cell)
        }

      [date_cell, title_cell, type_cell | _] ->
        %{
          published_at: Floki.text(date_cell) |> String.trim(),
          title: Floki.text(title_cell) |> String.trim(),
          document_type: Floki.text(type_cell) |> String.trim(),
          document_id: extract_document_id(title_cell)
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

  defp extract_document_id(cell) do
    case Floki.find(cell, "a") do
      [{_, attrs, _} | _] ->
        Enum.find_value(attrs, fn
          {"href", href} ->
            case URI.parse(href) do
              %{query: query} when is_binary(query) ->
                URI.decode_query(query) |> Map.get("docid")

              _ ->
                nil
            end

          _ ->
            nil
        end)

      _ ->
        nil
    end
  end

  defp extract_court_name(document) do
    case Floki.find(document, "h1") do
      [{_, _, children} | _] -> Floki.text(children) |> String.trim()
      _ -> nil
    end
  end

  defp filter_and_format(%{documents: documents, metadata: metadata}, subjkod, court_name, query) do
    query_lower = String.downcase(query)
    effective_court = court_name || Map.get(metadata, :court_name)

    documents
    |> Enum.filter(fn doc ->
      text =
        [
          Map.get(doc, :description, ""),
          Map.get(doc, :title, ""),
          Map.get(doc, :case_number, ""),
          Map.get(doc, :agenda, "")
        ]
        |> Enum.join(" ")
        |> String.downcase()

      String.contains?(text, query_lower)
    end)
    |> Enum.map(fn doc ->
      %{
        source: :czech_infodeska,
        source_id: Map.get(doc, :document_id) || "#{subjkod}_unknown",
        title: Map.get(doc, :description) || Map.get(doc, :title) || "Court document",
        url: "#{@base_url}/subjekt.aspx?subjkod=#{subjkod}",
        data: Map.merge(doc, %{court_name: effective_court, subjkod: subjkod}),
        confidence: 0.75,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        metadata: %{
          court_name: effective_court,
          subjkod: subjkod,
          case_number: Map.get(doc, :case_number),
          agenda: Map.get(doc, :agenda),
          published_at: Map.get(doc, :published_at)
        }
      }
    end)
  end

  defp filter_and_format(_, _subjkod, _court_name, _query), do: []
end
