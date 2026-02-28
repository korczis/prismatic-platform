defmodule PrismaticCzechCourts do
  @moduledoc """
  Czech Courts OSINT Intelligence Platform.

  Provides comprehensive intelligence gathering, storage, and analysis
  of Czech court system data (106 courts).

  ## Main Features

  - **Court Monitoring**: Track all 106 Czech courts via InfoDeska.justice.cz
  - **Document Collection**: Automatic download and parsing of court documents
  - **Entity Extraction**: Identify persons, companies, IČO from documents
  - **Relationship Mapping**: Build entity relationship graphs
  - **Full-text Search**: Instant search across all documents
  - **Real-time Alerts**: Monitor specific entities or cases

  ## Quick Start

      # Fetch bulletin for a court (e.g., OS Praha 1)
      PrismaticCzechCourts.fetch_court_bulletin("201001")

      # List all documents
      PrismaticCzechCourts.list_documents("201001")

      # Download specific document
      PrismaticCzechCourts.download_document("201001", "doc-id")

  ## Architecture

  The system consists of several key components:

  - **Clients**: HTTP clients for Czech court systems (InfoDeska, InfoSoud, ISIR)
  - **Crawlers**: Background jobs for systematic data collection
  - **Parsers**: Document parsing and entity extraction
  - **Storage**: PostgreSQL + ETS + Meilisearch multi-backend
  - **Intel**: Intelligence correlation and analysis
  - **API**: IEx, GraphQL, and REST interfaces
  - **UI**: Phoenix LiveView dashboards

  See individual modules for detailed documentation.
  """

  alias PrismaticCzechCourts.Clients.InfoDeskaClient

  @doc """
  Fetches the bulletin board for a specific court.

  ## Parameters
    * `subjkod` - 6-digit court code (e.g., "201001" for OS Praha 1)
    * `opts` - Optional filters
      * `:from_date` - Filter from date (Date or "YYYY-MM-DD")
      * `:to_date` - Filter to date
      * `:document_type` - Filter by document type

  ## Examples

      PrismaticCzechCourts.fetch_court_bulletin("201001")
      PrismaticCzechCourts.fetch_court_bulletin("201001", from_date: ~D[2025-01-01])
  """
  @spec fetch_court_bulletin(term(), term()) :: {:ok, term()} | {:error, term()}
  def fetch_court_bulletin(subjkod, opts \\ []) do
    InfoDeskaClient.get_court_bulletin(subjkod, opts)
  end

  @doc """
  Lists all documents for a court.

  ## Examples

      PrismaticCzechCourts.list_documents("201001")
  """
  @spec list_documents(term(), term()) :: list()
  def list_documents(subjkod, opts \\ []) do
    InfoDeskaClient.list_documents(subjkod, opts)
  end

  @doc """
  Downloads a specific document.

  ## Parameters
    * `subjkod` - Court code
    * `document_id` - Document ID from bulletin
    * `local_path` - Optional path to save file

  ## Examples

      # Download to memory
      {:ok, %{content: binary}} = PrismaticCzechCourts.download_document("201001", "doc-123")

      # Download to file
      :ok = PrismaticCzechCourts.download_document("201001", "doc-123", "/tmp/doc.pdf")
  """
  @spec download_document(term(), term(), term()) :: term()
  def download_document(subjkod, document_id, local_path \\ nil) do
    InfoDeskaClient.download_document(subjkod, document_id, local_path)
  end

  @doc """
  Returns system health status.

  Checks:
  - HTTP client connectivity (test InfoDeska access)

  ## Examples

      PrismaticCzechCourts.health_check()
      #=> %{status: :healthy, components: %{http: :ok}}
  """
  @spec health_check() :: term()
  def health_check do
    %{
      status: :healthy,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      components: %{
        http: check_http()
      }
    }
  end

  # Private functions

  defp check_http do
    case InfoDeskaClient.get_court_bulletin("201001") do
      {:ok, _} -> :ok
      {:error, _} -> :error
    end
  end
end
