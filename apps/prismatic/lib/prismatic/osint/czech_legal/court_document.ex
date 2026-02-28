defmodule Prismatic.OSINT.CzechLegal.CourtDocument do
  @moduledoc """
  Ecto schema for Czech court documents.

  Stores court documents from Czech justice system including petitions, rulings,
  judgments, orders, motions, transcripts, and notices. Supports full-text content,
  OCR processing, entity extraction, and document analysis.

  ## Document Types

  - `:petition` - Initial court petition/complaint
  - `:ruling` - Interlocutory ruling/decision
  - `:judgment` - Final judgment
  - `:order` - Court order
  - `:motion` - Motion filed by party
  - `:transcript` - Hearing transcript
  - `:notice` - Court notice/notification
  - `:other` - Other document types

  ## Processing Status

  ### Download Status
  - `:pending` - Scheduled for download
  - `:downloaded` - Successfully downloaded
  - `:failed` - Download failed
  - `:deleted` - Document deleted/removed

  ### Parse Status
  - `:pending` - Waiting to be parsed
  - `:parsing` - Currently being parsed
  - `:parsed` - Successfully parsed
  - `:failed` - Parsing failed

  ## Fields

  ### Document Identification
  - `document_number` - Official document number
  - `document_type` - Type of document
  - `document_category` - Category classification
  - `ecli` - European Case Law Identifier

  ### Document Metadata
  - `title` - Document title
  - `description` - Brief description
  - `author` - Document author
  - `issuing_authority` - Court/authority that issued document

  ### Dates
  - `document_date` - Date on document
  - `filing_date` - Date filed with court
  - `publication_date` - Date published
  - `effective_date` - Date document becomes effective

  ### Document Content
  - `content_text` - Full text content
  - `content_html` - HTML formatted content
  - `summary` - AI-generated summary
  - `key_points` - Extracted key points

  ### File Storage
  - `file_path` - Local file path
  - `file_url` - Original URL
  - `file_size_bytes` - File size
  - `file_hash` - SHA-256 hash for deduplication
  - `file_format` - File format (PDF, DOC, etc.)
  - `mime_type` - MIME type

  ### Processing Status
  - `download_status` - Download state
  - `parse_status` - Parsing state
  - `parse_confidence` - Parse quality (0.0-1.0)
  - `ocr_applied` - Whether OCR was used
  - `ocr_quality` - OCR quality score

  ### Content Analysis
  - `page_count` - Number of pages
  - `word_count` - Number of words
  - `language` - Document language (default: "cs")
  - `has_attachments` - Whether document has attachments
  - `attachment_count` - Number of attachments

  ### Entities and Relationships
  - `entity_count` - Number of entities mentioned
  - `mentioned_entities` - Map of entity types to names

  ### Security and Privacy
  - `is_public` - Whether document is public
  - `is_redacted` - Whether document contains redactions
  - `redaction_level` - Level of redaction
  - `access_restrictions` - Access control rules

  ### Metadata
  - `raw_metadata` - Original metadata from source
  - `parse_metadata` - Parsing/OCR metadata
  - `ai_metadata` - AI analysis metadata

  ## Examples

      # Create court document
      %CourtDocument{}
      |> CourtDocument.changeset(%{
        investigation_id: investigation.id,
        case_id: court_case.id,
        court_id: court.id,
        document_type: "judgment",
        title: "Final Judgment",
        document_date: ~D[2024-01-15],
        file_url: "https://court.cz/doc/12345.pdf"
      })
      |> Repo.insert()

      # Query public documents
      from(d in CourtDocument,
        where: d.is_public == true and d.parse_status == :parsed)
      |> Repo.all()

      # Full-text search
      CourtDocument.search("bankruptcy proceedings")
      |> Repo.all()
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          investigation_id: Ecto.UUID.t(),
          case_id: Ecto.UUID.t(),
          court_id: Ecto.UUID.t() | nil,
          document_number: String.t() | nil,
          document_type: document_type(),
          document_category: String.t() | nil,
          ecli: String.t() | nil,
          title: String.t() | nil,
          description: String.t() | nil,
          author: String.t() | nil,
          issuing_authority: String.t() | nil,
          document_date: Date.t() | nil,
          filing_date: Date.t() | nil,
          publication_date: Date.t() | nil,
          effective_date: Date.t() | nil,
          content_text: String.t() | nil,
          content_html: String.t() | nil,
          summary: String.t() | nil,
          key_points: map(),
          file_path: String.t() | nil,
          file_url: String.t() | nil,
          file_size_bytes: integer() | nil,
          file_hash: String.t() | nil,
          file_format: String.t() | nil,
          mime_type: String.t() | nil,
          download_status: download_status(),
          parse_status: parse_status(),
          parse_confidence: Decimal.t() | nil,
          ocr_applied: boolean(),
          ocr_quality: Decimal.t() | nil,
          page_count: integer() | nil,
          word_count: integer() | nil,
          language: String.t(),
          has_attachments: boolean(),
          attachment_count: integer(),
          entity_count: integer(),
          mentioned_entities: map(),
          is_public: boolean(),
          is_redacted: boolean(),
          redaction_level: String.t(),
          access_restrictions: map(),
          raw_metadata: map(),
          parse_metadata: map(),
          ai_metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @type document_type ::
          :petition | :ruling | :judgment | :order | :motion | :transcript | :notice | :other
  @type download_status :: :pending | :downloaded | :failed | :deleted
  @type parse_status :: :pending | :parsing | :parsed | :failed

  schema "czech_court_documents" do
    belongs_to :investigation, Prismatic.OSINT.Investigation
    belongs_to :case, Prismatic.OSINT.CzechLegal.CourtCase
    belongs_to :court, Prismatic.OSINT.CzechLegal.Court

    # Document identification
    field :document_number, :string

    field :document_type, Ecto.Enum,
      values: [:petition, :ruling, :judgment, :order, :motion, :transcript, :notice, :other]

    field :document_category, :string
    field :ecli, :string

    # Document metadata
    field :title, :string
    field :description, :string
    field :author, :string
    field :issuing_authority, :string

    # Dates
    field :document_date, :date
    field :filing_date, :date
    field :publication_date, :date
    field :effective_date, :date

    # Document content
    field :content_text, :string
    field :content_html, :string
    field :summary, :string
    field :key_points, :map, default: %{}

    # File storage
    field :file_path, :string
    field :file_url, :string
    field :file_size_bytes, :integer
    field :file_hash, :string
    field :file_format, :string
    field :mime_type, :string

    # Processing status
    field :download_status, Ecto.Enum,
      values: [:pending, :downloaded, :failed, :deleted],
      default: :pending

    field :parse_status, Ecto.Enum,
      values: [:pending, :parsing, :parsed, :failed],
      default: :pending

    field :parse_confidence, :decimal
    field :ocr_applied, :boolean, default: false
    field :ocr_quality, :decimal

    # Content analysis
    field :page_count, :integer
    field :word_count, :integer
    field :language, :string, default: "cs"
    field :has_attachments, :boolean, default: false
    field :attachment_count, :integer, default: 0

    # Entities and relationships
    field :entity_count, :integer, default: 0
    field :mentioned_entities, :map, default: %{}

    # Security and privacy
    field :is_public, :boolean, default: true
    field :is_redacted, :boolean, default: false
    field :redaction_level, :string, default: "none"
    field :access_restrictions, :map, default: %{}

    # Raw data and metadata
    field :raw_metadata, :map, default: %{}
    field :parse_metadata, :map, default: %{}
    field :ai_metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating or updating a court document.

  ## Required Fields
  - `investigation_id` - Parent investigation
  - `case_id` - Related court case
  - `document_type` - Type of document

  ## Optional Fields
  - `court_id` - Issuing court
  - `document_number` - Official document number
  - `title` - Document title
  - `document_date` - Date on document
  - `file_url` - Source URL
  - `file_path` - Local storage path
  - And all other fields

  ## Examples

      iex> alias Prismatic.OSINT.CzechLegal.CourtDocument
      iex> cs = CourtDocument.changeset(%CourtDocument{}, %{
      ...>   investigation_id: "123e4567-e89b-12d3-a456-426614174000",
      ...>   case_id: "223e4567-e89b-12d3-a456-426614174000",
      ...>   document_type: "judgment",
      ...>   title: "Final Judgment"
      ...> })
      iex> cs.valid?
      true
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(document \\ %__MODULE__{}, attrs) do
    document
    |> cast(attrs, [
      :investigation_id,
      :case_id,
      :court_id,
      :document_number,
      :document_type,
      :document_category,
      :ecli,
      :title,
      :description,
      :author,
      :issuing_authority,
      :document_date,
      :filing_date,
      :publication_date,
      :effective_date,
      :content_text,
      :content_html,
      :summary,
      :key_points,
      :file_path,
      :file_url,
      :file_size_bytes,
      :file_hash,
      :file_format,
      :mime_type,
      :download_status,
      :parse_status,
      :parse_confidence,
      :ocr_applied,
      :ocr_quality,
      :page_count,
      :word_count,
      :language,
      :has_attachments,
      :attachment_count,
      :entity_count,
      :mentioned_entities,
      :is_public,
      :is_redacted,
      :redaction_level,
      :access_restrictions,
      :raw_metadata,
      :parse_metadata,
      :ai_metadata
    ])
    |> validate_required([
      :investigation_id,
      :case_id,
      :document_type
    ])
    |> validate_length(:document_number, max: 100)
    |> validate_length(:title, max: 500)
    |> validate_length(:ecli, max: 100)
    |> validate_length(:file_hash, is: 64)
    |> validate_length(:language, max: 10)
    |> validate_number(:file_size_bytes, greater_than: 0)
    |> validate_number(:page_count, greater_than: 0)
    |> validate_number(:word_count, greater_than: 0)
    |> validate_number(:entity_count, greater_than_or_equal_to: 0)
    |> validate_number(:attachment_count, greater_than_or_equal_to: 0)
    |> validate_number(:parse_confidence, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> validate_number(:ocr_quality, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> foreign_key_constraint(:investigation_id)
    |> foreign_key_constraint(:case_id)
    |> foreign_key_constraint(:court_id)
    |> unique_constraint(:file_hash)
  end

  @doc """
  Changeset for marking document as downloaded.
  """
  @spec downloaded_changeset(t(), map()) :: Ecto.Changeset.t()
  def downloaded_changeset(document, attrs \\ %{}) do
    document
    |> change(Map.merge(%{download_status: :downloaded}, attrs))
    |> validate_required([:file_path, :file_size_bytes, :file_hash])
  end

  @doc """
  Changeset for marking document as parsed.
  """
  @spec parsed_changeset(t(), map()) :: Ecto.Changeset.t()
  def parsed_changeset(document, attrs \\ %{}) do
    document
    |> change(Map.merge(%{parse_status: :parsed}, attrs))
    |> validate_required([:content_text])
  end

  @doc """
  Changeset for marking download as failed.
  """
  @spec download_failed_changeset(t()) :: Ecto.Changeset.t()
  def download_failed_changeset(document) do
    document
    |> change(%{download_status: :failed})
  end

  @doc """
  Changeset for marking parsing as failed.
  """
  @spec parse_failed_changeset(t()) :: Ecto.Changeset.t()
  def parse_failed_changeset(document) do
    document
    |> change(%{parse_status: :failed})
  end

  @doc """
  Get documents pending download.
  """
  @spec pending_download() :: Ecto.Query.t()
  def pending_download do
    import Ecto.Query

    from d in __MODULE__,
      where: d.download_status == :pending and not is_nil(d.file_url),
      order_by: [asc: d.inserted_at]
  end

  @doc """
  Get documents pending parsing.
  """
  @spec pending_parse() :: Ecto.Query.t()
  def pending_parse do
    import Ecto.Query

    from d in __MODULE__,
      where: d.download_status == :downloaded and d.parse_status == :pending,
      order_by: [asc: d.inserted_at]
  end

  @doc """
  Get public documents.
  """
  @spec public_documents() :: Ecto.Query.t()
  def public_documents do
    import Ecto.Query

    from d in __MODULE__,
      where: d.is_public == true and d.parse_status == :parsed,
      order_by: [desc: d.document_date]
  end

  @doc """
  Get documents for case.
  """
  @spec for_case(Ecto.UUID.t()) :: Ecto.Query.t()
  def for_case(case_id) do
    import Ecto.Query

    from d in __MODULE__,
      where: d.case_id == ^case_id,
      order_by: [desc: d.document_date, asc: d.document_type]
  end

  @doc """
  Get documents for investigation.
  """
  @spec for_investigation(Ecto.UUID.t()) :: Ecto.Query.t()
  def for_investigation(investigation_id) do
    import Ecto.Query

    from d in __MODULE__,
      where: d.investigation_id == ^investigation_id,
      order_by: [desc: d.document_date]
  end

  @doc """
  Search documents by full-text.

  Uses PostgreSQL full-text search on title, document_number, and content_text.
  """
  @spec search(String.t()) :: Ecto.Query.t()
  def search(search_term) do
    import Ecto.Query

    from d in __MODULE__,
      where:
        fragment(
          "to_tsvector('simple', coalesce(?, '') || ' ' || coalesce(?, '') || ' ' || coalesce(?, '')) @@ websearch_to_tsquery('simple', ?)",
          d.title,
          d.document_number,
          d.content_text,
          ^search_term
        ),
      order_by: [
        desc:
          fragment(
            "ts_rank(to_tsvector('simple', coalesce(?, '') || ' ' || coalesce(?, '')), websearch_to_tsquery('simple', ?))",
            d.title,
            d.content_text,
            ^search_term
          )
      ]
  end

  @doc """
  Get documents by type.
  """
  @spec by_type(document_type()) :: Ecto.Query.t()
  def by_type(document_type) do
    import Ecto.Query

    from d in __MODULE__,
      where: d.document_type == ^document_type and d.parse_status == :parsed,
      order_by: [desc: d.document_date]
  end

  @doc """
  Get documents with entities.
  """
  @spec with_entities() :: Ecto.Query.t()
  def with_entities do
    import Ecto.Query

    from d in __MODULE__,
      where: d.entity_count > 0,
      order_by: [desc: d.entity_count]
  end

  @doc """
  Check if document already exists by hash.
  """
  @spec exists_by_hash?(String.t()) :: boolean()
  def exists_by_hash?(file_hash) do
    import Ecto.Query

    from(d in __MODULE__, where: d.file_hash == ^file_hash, select: count(d.id))
    |> Prismatic.Repo.one()
    |> Kernel.>(0)
  end
end
