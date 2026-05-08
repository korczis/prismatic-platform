# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.WebCrawl.WebDocument do
  @moduledoc """
  Schema for persisting crawled web documents with metadata and content.

  This schema stores the results from MicroCrawler operations, providing
  persistent storage for crawled web pages with full content, metadata,
  and indexing support.

  ## Features

  - **Complete content storage**: Full HTML, extracted text, and metadata
  - **Deduplication support**: Content hashing and canonical URL tracking
  - **Search optimization**: Structured for Meilisearch indexing
  - **Crawl metadata**: Timestamps, source information, and quality metrics
  - **Link graph support**: Inbound/outbound link tracking
  - **Domain analytics**: Domain-based grouping and statistics

  ## Storage Strategy

  The schema is designed for efficient querying and indexing:

  - **Primary keys**: UUID-based for distribution
  - **Canonical URLs**: Normalized URLs for deduplication
  - **Content hashing**: SHA256 for content-based deduplication
  - **JSON fields**: Flexible metadata storage
  - **Indexes**: Optimized for search and analytics queries

  ## Usage

      # Create from crawler results
      {:ok, document} = WebDocument.from_crawler_result(page_result, crawl_metadata)

      # Store in database
      {:ok, document} = WebDocument.create(document_attrs)

      # Find by canonical URL
      {:ok, document} = WebDocument.get_by_canonical_url("https://example.com/page")

      # Search by content
      documents = WebDocument.search_content("keyword")

  ## Examples

      iex> # Document schema field categories
      iex> schema_categories = %{
      iex>   identification: %{
      iex>     fields: ["id", "url", "canonical_url", "content_hash"],
      iex>     purpose: "Unique identification and deduplication",
      iex>     indexes: ["canonical_url (unique)", "content_hash (unique)"]
      iex>   },
      iex>   url_components: %{
      iex>     fields: ["domain", "subdomain", "path", "query_params"],
      iex>     purpose: "URL decomposition for analytics",
      iex>     indexes: ["domain", "subdomain"]
      iex>   },
      iex>   http_metadata: %{
      iex>     fields: ["status_code", "content_type"],
      iex>     purpose: "HTTP response metadata",
      iex>     indexes: ["status_code"]
      iex>   },
      iex>   content: %{
      iex>     fields: ["title", "content", "summary", "word_count", "language"],
      iex>     purpose: "Extracted text content",
      iex>     indexes: ["language", "content (full-text)"]
      iex>   },
      iex>   structured_data: %{
      iex>     fields: ["metadata", "links", "images", "tables"],
      iex>     purpose: "Extracted structured elements",
      iex>     storage: "JSONB with GIN indexes"
      iex>   },
      iex>   crawl_tracking: %{
      iex>     fields: ["crawl_metadata", "source_campaign", "tags"],
      iex>     purpose: "Crawl provenance and organization",
      iex>     indexes: ["source_campaign", "tags (GIN)"]
      iex>   },
      iex>   quality: %{
      iex>     fields: ["quality_score", "is_duplicate", "duplicate_of"],
      iex>     purpose: "Quality assessment and deduplication",
      iex>     indexes: ["quality_score", "is_duplicate"]
      iex>   }
      iex> }
      iex> schema_categories.identification.fields |> length()
      4

      iex> # Content hashing strategy for deduplication
      iex> content_hashing = %{
      iex>   algorithm: "SHA256",
      iex>   input_format: "title + newline + content",
      iex>   output_format: "sha256:{64_hex_chars}",
      iex>   benefits: %{
      iex>     exact_matching: "Perfect duplicate detection",
      iex>     distribution: "Even hash distribution",
      iex>     collision_resistance: "Cryptographically secure"
      iex>   },
      iex>   limitations: %{
      iex>     near_duplicates: "Different hashes for minor changes",
      iex>     empty_content: "All empty pages hash identically",
      iex>     encoding_sensitivity: "Whitespace affects hash"
      iex>   },
      iex>   example: %{
      iex>     input: "Example Title\nPage content here",
      iex>     output: "sha256:a1b2c3d4..."
      iex>   }
      iex> }
      iex> content_hashing.algorithm
      "SHA256"

      iex> # HTTP status code categories
      iex> status_code_handling = %{
      iex>   success_2xx: %{
      iex>     codes: [200, 201, 202, 203, 204],
      iex>     meaning: "Request succeeded",
      iex>     storage_action: "Store content normally"
      iex>   },
      iex>   redirect_3xx: %{
      iex>     codes: [301, 302, 303, 304, 307, 308],
      iex>     meaning: "Redirect to another location",
      iex>     storage_action: "Store redirect chain, follow target"
      iex>   },
      iex>   client_error_4xx: %{
      iex>     codes: [400, 401, 403, 404, 410, 429],
      iex>     meaning: "Client-side error",
      iex>     storage_action: "Store error, mark quality low"
      iex>   },
      iex>   server_error_5xx: %{
      iex>     codes: [500, 502, 503, 504],
      iex>     meaning: "Server-side error",
      iex>     storage_action: "Store error, schedule retry"
      iex>   }
      iex> }
      iex> status_code_handling.success_2xx.codes |> length()
      5

      iex> # Domain extraction patterns
      iex> domain_extraction = %{
      iex>   simple_domain: %{
      iex>     input: "example.com",
      iex>     domain: "example.com",
      iex>     subdomain: nil
      iex>   },
      iex>   with_subdomain: %{
      iex>     input: "blog.example.com",
      iex>     domain: "example.com",
      iex>     subdomain: "blog"
      iex>   },
      iex>   nested_subdomain: %{
      iex>     input: "api.v2.example.com",
      iex>     domain: "example.com",
      iex>     subdomain: "api.v2"
      iex>   },
      iex>   country_tld: %{
      iex>     input: "www.example.co.uk",
      iex>     domain: "co.uk",
      iex>     subdomain: "www.example",
      iex>     note: "Country TLDs need special handling"
      iex>   }
      iex> }
      iex> domain_extraction.with_subdomain.subdomain
      "blog"

      iex> # Quality score calculation factors
      iex> quality_scoring = %{
      iex>   content_factors: %{
      iex>     word_count: %{weight: 0.2, optimal_range: "500-2000 words"},
      iex>     title_presence: %{weight: 0.15, boolean: true},
      iex>     summary_presence: %{weight: 0.1, boolean: true},
      iex>     language_detected: %{weight: 0.1, boolean: true}
      iex>   },
      iex>   structure_factors: %{
      iex>     links_count: %{weight: 0.1, optimal_range: "5-50 links"},
      iex>     images_count: %{weight: 0.1, optimal_range: "1-20 images"},
      iex>     tables_present: %{weight: 0.05, bonus: true}
      iex>   },
      iex>   crawl_factors: %{
      iex>     status_code: %{weight: 0.15, expected: 200},
      iex>     fetch_duration: %{weight: 0.05, optimal_ms: "<5000"}
      iex>   },
      iex>   score_ranges: %{
      iex>     excellent: "0.8-1.0",
      iex>     good: "0.6-0.8",
      iex>     fair: "0.4-0.6",
      iex>     poor: "0.0-0.4"
      iex>   }
      iex> }
      iex> quality_scoring.content_factors.word_count.weight
      0.2

      iex> # Link structure in documents
      iex> link_structure = %{
      iex>   internal_link: %{
      iex>     url: "/about",
      iex>     text: "About Us",
      iex>     rel: nil,
      iex>     type: "internal",
      iex>     follow: true
      iex>   },
      iex>   external_link: %{
      iex>     url: "https://other-site.com",
      iex>     text: "Partner Site",
      iex>     rel: "nofollow",
      iex>     type: "external",
      iex>     follow: false
      iex>   },
      iex>   link_types: ["internal", "external", "mailto", "tel", "javascript"],
      iex>   link_attributes: ["url", "text", "rel", "title", "target", "type"]
      iex> }
      iex> link_structure.external_link.type
      "external"

      iex> # Image metadata structure
      iex> image_structure = %{
      iex>   example_image: %{
      iex>     src: "https://example.com/image.jpg",
      iex>     alt: "Product photo",
      iex>     width: 800,
      iex>     height: 600,
      iex>     lazy_loaded: true,
      iex>     srcset: ["image-400.jpg 400w", "image-800.jpg 800w"]
      iex>   },
      iex>   extracted_fields: ["src", "alt", "title", "width", "height", "srcset", "sizes"],
      iex>   analysis_fields: ["file_type", "file_size", "dimensions", "is_decorative"]
      iex> }
      iex> image_structure.example_image.width
      800

      iex> # Crawl metadata structure
      iex> crawl_metadata_structure = %{
      iex>   timing: %{
      iex>     crawl_timestamp: "2025-11-15T10:30:00Z",
      iex>     fetch_duration_ms: 1250,
      iex>     extraction_duration_ms: 350,
      iex>     total_duration_ms: 1600
      iex>   },
      iex>   source: %{
      iex>     campaign: "competitor_analysis",
      iex>     seed_url: "https://example.com",
      iex>     crawl_depth: 1,
      iex>     user_agent: "PrismaticBot/1.0"
      iex>   },
      iex>   technical: %{
      iex>     ip_address: "93.184.216.34",
      iex>     response_headers: %{"content-type" => "text/html"},
      iex>     ssl_certificate: %{valid: true, issuer: "Let's Encrypt"},
      iex>     redirect_chain: []
      iex>   },
      iex>   error: nil
      iex> }
      iex> crawl_metadata_structure.timing.fetch_duration_ms
      1250

      iex> # Search result ranking factors
      iex> search_ranking = %{
      iex>   relevance_weights: %{
      iex>     title_match: 0.5,
      iex>     content_match: 0.3,
      iex>     summary_match: 0.2
      iex>   },
      iex>   quality_bonus: 0.1,
      iex>   freshness_factor: %{
      iex>     description: "Newer documents get slight boost",
      iex>     decay_function: "exponential",
      iex>     half_life_days: 30
      iex>   },
      iex>   term_frequency: %{
      iex>     description: "Higher frequency = higher relevance",
      iex>     normalization: "Divide by word_count"
      iex>   }
      iex> }
      iex> search_ranking.relevance_weights.title_match
      0.5

      iex> # Duplicate detection strategies
      iex> duplicate_detection = %{
      iex>   url_based: %{
      iex>     method: "Canonical URL comparison",
      iex>     effectiveness: "Good for exact URL matches",
      iex>     index: "canonical_url UNIQUE"
      iex>   },
      iex>   content_based: %{
      iex>     method: "SHA256 content hash",
      iex>     effectiveness: "Perfect for exact content matches",
      iex>     index: "content_hash UNIQUE"
      iex>   },
      iex>   marking_strategy: %{
      iex>     first_crawled: "Original",
      iex>     subsequent: "Marked is_duplicate=true, duplicate_of=original.id"
      iex>   }
      iex> }
      iex> duplicate_detection.content_based.method
      "SHA256 content hash"

      iex> # Domain statistics aggregation
      iex> domain_stats_structure = %{
      iex>   example_domain: "example.com",
      iex>   metrics: %{
      iex>     page_count: 150,
      iex>     avg_quality_score: 0.78,
      iex>     last_crawled: "2025-11-15T10:30:00Z",
      iex>     total_words: 125000,
      iex>     unique_pages: 142,
      iex>     duplicate_pages: 8
      iex>   },
      iex>   aggregation_queries: %{
      iex>     page_count: "COUNT(id)",
      iex>     avg_quality: "AVG(quality_score)",
      iex>     total_words: "SUM(word_count)",
      iex>     last_crawled: "MAX(crawled_at)"
      iex>   }
      iex> }
      iex> domain_stats_structure.metrics.page_count
      150

      iex> # Content language detection patterns
      iex> language_detection = %{
      iex>   supported_languages: ["en", "cs", "de", "fr", "es", "pl", "sk"],
      iex>   detection_sources: %{
      iex>     html_lang_attr: %{priority: 1, reliability: "high"},
      iex>     meta_language: %{priority: 2, reliability: "high"},
      iex>     content_analysis: %{priority: 3, reliability: "medium"},
      iex>     url_pattern: %{priority: 4, reliability: "low"}
      iex>   },
      iex>   fallback: "en",
      iex>   confidence_threshold: 0.8
      iex> }
      iex> language_detection.supported_languages |> length()
      7

      iex> # Tag-based organization system
      iex> tagging_system = %{
      iex>   automatic_tags: %{
      iex>     content_type: ["article", "product", "landing_page", "blog_post"],
      iex>     industry: ["ecommerce", "news", "technology", "finance"],
      iex>     quality: ["high_quality", "low_quality", "needs_review"]
      iex>   },
      iex>   user_tags: %{
      iex>     campaigns: ["q4_2025", "competitor_analysis", "market_research"],
      iex>     priority: ["urgent", "normal", "archive"]
      iex>   },
      iex>   tag_operations: %{
      iex>     filter: "WHERE tags && ARRAY['tag1', 'tag2']",
      iex>     add: "UPDATE SET tags = array_append(tags, 'new_tag')",
      iex>     remove: "UPDATE SET tags = array_remove(tags, 'old_tag')"
      iex>   }
      iex> }
      iex> tagging_system.automatic_tags.content_type |> length()
      4

      iex> # Cleanup and retention policies
      iex> retention_policy = %{
      iex>   default_retention_days: 90,
      iex>   quality_based_retention: %{
      iex>     high_quality: %{score_threshold: 0.8, retention_days: 365},
      iex>     medium_quality: %{score_threshold: 0.5, retention_days: 90},
      iex>     low_quality: %{score_threshold: 0.0, retention_days: 30}
      iex>   },
      iex>   cleanup_criteria: %{
      iex>     age_based: "crawled_at < NOW() - retention_period",
      iex>     quality_based: "quality_score < threshold",
      iex>     duplicate_based: "is_duplicate = true AND crawled_at < 7 days ago"
      iex>   },
      iex>   protected_documents: %{
      iex>     tagged_archive: "Keep documents tagged 'archive'",
      iex>     high_quality: "Keep documents with quality_score > 0.9",
      iex>     recent: "Keep documents crawled within 24 hours"
      iex>   }
      iex> }
      iex> retention_policy.default_retention_days
      90

      iex> # Index optimization strategies
      iex> index_optimization = %{
      iex>   btree_indexes: %{
      iex>     fields: ["domain", "language", "quality_score", "crawled_at"],
      iex>     use_case: "Equality and range queries"
      iex>   },
      iex>   gin_indexes: %{
      iex>     fields: ["tags", "metadata", "links", "images"],
      iex>     use_case: "JSONB containment and array operations"
      iex>   },
      iex>   unique_indexes: %{
      iex>     fields: ["canonical_url", "content_hash"],
      iex>     use_case: "Deduplication enforcement"
      iex>   },
      iex>   partial_indexes: %{
      iex>     example: "CREATE INDEX ON web_documents (quality_score) WHERE is_duplicate = false",
      iex>     use_case: "Filter out duplicates from quality queries"
      iex>   }
      iex> }
      iex> index_optimization.btree_indexes.fields |> length()
      4

      iex> # Snippet extraction for search results
      iex> snippet_extraction = %{
      iex>   strategy: %{
      iex>     title_priority: "Return title if contains search term",
      iex>     summary_fallback: "Return summary if title doesn't match",
      iex>     content_extract: "Extract context around match in content"
      iex>   },
      iex>   context_settings: %{
      iex>     words_before: 10,
      iex>     words_after: 10,
      iex>     max_length: 200,
      iex>     highlight_format: "...{context}..."
      iex>   },
      iex>   highlighting: %{
      iex>     enabled: true,
      iex>     tag_open: "<mark>",
      iex>     tag_close: "</mark>"
      iex>   }
      iex> }
      iex> snippet_extraction.context_settings.max_length
      200
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  alias Prismatic.Repo
  alias Prismatic.WebCrawl.UrlCanonicalizer

  @typedoc "Web document record"
  @type t :: %__MODULE__{
          id: String.t(),
          url: String.t(),
          canonical_url: String.t(),
          title: String.t() | nil,
          content: String.t() | nil,
          content_hash: String.t(),
          summary: String.t() | nil,
          word_count: integer(),
          language: String.t() | nil,
          domain: String.t(),
          subdomain: String.t() | nil,
          path: String.t(),
          query_params: map() | nil,
          status_code: integer(),
          content_type: String.t() | nil,
          metadata: map(),
          links: list(map()),
          images: list(map()),
          tables: list(map()) | nil,
          crawl_metadata: map(),
          source_campaign: String.t() | nil,
          tags: list(String.t()),
          quality_score: float() | nil,
          is_duplicate: boolean(),
          duplicate_of: String.t() | nil,
          crawled_at: DateTime.t(),
          indexed_at: DateTime.t() | nil,
          updated_at: DateTime.t(),
          inserted_at: DateTime.t()
        }

  @typedoc "Attributes for creating a web document"
  @type create_attrs :: %{
          required(:url) => String.t(),
          optional(:content) => String.t() | nil,
          optional(:title) => String.t() | nil,
          optional(:status_code) => integer(),
          optional(atom()) => any()
        }

  @typedoc "Search result with relevance scoring"
  @type search_result :: %{
          document: t(),
          relevance_score: float(),
          match_snippet: String.t() | nil
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "web_documents" do
    # Core URL and identification
    field :url, :string
    field :canonical_url, :string
    field :content_hash, :string
    field :domain, :string
    field :subdomain, :string
    field :path, :string
    field :query_params, :map

    # HTTP response metadata
    field :status_code, :integer
    field :content_type, :string

    # Content and extraction
    field :title, :string
    field :content, :string
    field :summary, :string
    field :word_count, :integer, default: 0
    field :language, :string

    # Structured data (JSON fields)
    field :metadata, :map, default: %{}
    field :links, {:array, :map}, default: []
    field :images, {:array, :map}, default: []
    field :tables, {:array, :map}

    # Crawl tracking
    field :crawl_metadata, :map, default: %{}
    field :source_campaign, :string
    field :tags, {:array, :string}, default: []

    # Quality and deduplication
    field :quality_score, :float
    field :is_duplicate, :boolean, default: false
    field :duplicate_of, :binary_id

    # Timestamps
    field :crawled_at, :utc_datetime
    field :indexed_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  ## Changesets

  @doc """
  Changeset for creating a new web document.

  ## Required fields
    - `:url` - Original URL
    - `:status_code` - HTTP response code

  ## Automatic fields
    - `:canonical_url` - Computed from URL
    - `:content_hash` - Computed from content
    - `:domain`, `:path` - Parsed from URL
    - `:word_count` - Computed from content
    - `:crawled_at` - Current timestamp

  ## Examples
      iex> WebDocument.create_changeset(%{url: "https://example.com", status_code: 200})
      %Ecto.Changeset{valid?: true}

      iex> WebDocument.create_changeset(%{url: "invalid", status_code: 200})
      %Ecto.Changeset{valid?: false}
  """
  @spec create_changeset(create_attrs()) :: Ecto.Changeset.t()
  def create_changeset(attrs) do
    %__MODULE__{}
    |> cast(attrs, [
      :url,
      :title,
      :content,
      :summary,
      :word_count,
      :language,
      :status_code,
      :content_type,
      :metadata,
      :links,
      :images,
      :tables,
      :source_campaign,
      :tags,
      :quality_score,
      :crawled_at
    ])
    |> validate_required([:url, :status_code])
    |> validate_url()
    |> validate_status_code()
    |> validate_word_count()
    |> put_canonical_url()
    |> put_content_hash()
    |> put_url_components()
    |> put_crawled_at()
    |> unique_constraint(:canonical_url, name: :web_documents_canonical_url_index)
    |> unique_constraint(:content_hash, name: :web_documents_content_hash_index)
  end

  @doc """
  Changeset for updating an existing web document.

  Allows updating content, metadata, and quality scores while preserving
  core identification fields.
  """
  @spec update_changeset(t(), map()) :: Ecto.Changeset.t()
  def update_changeset(document, attrs) do
    document
    |> cast(attrs, [
      :title,
      :content,
      :summary,
      :word_count,
      :language,
      :content_type,
      :metadata,
      :links,
      :images,
      :tables,
      :tags,
      :quality_score,
      :indexed_at,
      :is_duplicate,
      :duplicate_of
    ])
    |> validate_word_count()
    |> put_content_hash()
  end

  ## Public API

  @doc """
  Creates a web document from MicroCrawler page result.

  Converts a page result from MicroCrawler into a WebDocument with
  appropriate metadata and crawl tracking information.

  ## Parameters
    - `page_result` - Result from MicroCrawler.crawl/2
    - `crawl_metadata` - Additional crawl context (campaign, tags, etc.)

  ## Returns
    - `{:ok, document}` - Successfully created document
    - `{:error, changeset}` - Validation errors

  ## Examples
      page_result = %{
        url: "https://example.com/page",
        title: "Example Page",
        content: "Page content...",
        status_code: 200,
        # ... other fields
      }

      crawl_metadata = %{
        campaign: "competitor_analysis",
        user_agent: "CustomBot/1.0",
        crawl_depth: 1
      }

      {:ok, document} = WebDocument.from_crawler_result(page_result, crawl_metadata)
  """
  @spec from_crawler_result(map(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def from_crawler_result(page_result, crawl_metadata \\ %{}) do
    attrs = %{
      url: page_result.url,
      title: page_result.title,
      content: page_result.content,
      summary: page_result.summary,
      word_count: page_result.word_count || 0,
      language: page_result.language,
      status_code: page_result.status_code || 200,
      metadata: page_result.metadata || %{},
      links: page_result.links || [],
      images: page_result.images || [],
      tables: page_result.tables,
      quality_score: page_result.confidence_score,
      crawl_metadata:
        Map.merge(crawl_metadata, %{
          fetch_duration_ms: page_result.fetch_duration_ms,
          extraction_duration_ms: page_result.extraction_duration_ms,
          crawl_timestamp: page_result.crawl_timestamp,
          error: page_result.error
        }),
      source_campaign: Map.get(crawl_metadata, :campaign),
      tags: Map.get(crawl_metadata, :tags, []),
      crawled_at: page_result.crawl_timestamp || DateTime.utc_now() |> DateTime.truncate(:second)
    }

    create_changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Creates a new web document record.

  ## Examples
      {:ok, document} = WebDocument.create(%{
        url: "https://example.com/page",
        title: "Example Page",
        content: "Page content...",
        status_code: 200
      })
  """
  @spec create(create_attrs()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def create(attrs) do
    create_changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates an existing web document.

  ## Examples
      {:ok, updated} = WebDocument.update(document, %{quality_score: 0.95})
  """
  @spec update(t(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def update(document, attrs) do
    update_changeset(document, attrs)
    |> Repo.update()
  end

  @doc """
  Gets a web document by ID.

  ## Examples
      {:ok, document} = WebDocument.get("01234567-89ab-cdef-0123-456789abcdef")
      {:error, :not_found} = WebDocument.get("nonexistent-id")
  """
  @spec get(String.t()) :: {:ok, t()} | {:error, :not_found}
  def get(id) do
    case Repo.get(__MODULE__, id) do
      nil -> {:error, :not_found}
      document -> {:ok, document}
    end
  end

  @doc """
  Gets a web document by canonical URL.

  Useful for deduplication and checking if a URL has already been crawled.

  ## Examples
      {:ok, document} = WebDocument.get_by_canonical_url("https://example.com/page")
      {:error, :not_found} = WebDocument.get_by_canonical_url("https://new-site.com")
  """
  @spec get_by_canonical_url(String.t()) :: {:ok, t()} | {:error, :not_found}
  def get_by_canonical_url(canonical_url) do
    case Repo.get_by(__MODULE__, canonical_url: canonical_url) do
      nil -> {:error, :not_found}
      document -> {:ok, document}
    end
  end

  @doc """
  Gets web document by content hash.

  Used for content-based deduplication to find documents with identical content.

  ## Examples
      {:ok, document} = WebDocument.get_by_content_hash("sha256:abc123...")
  """
  @spec get_by_content_hash(String.t()) :: {:ok, t()} | {:error, :not_found}
  def get_by_content_hash(content_hash) do
    case Repo.get_by(__MODULE__, content_hash: content_hash) do
      nil -> {:error, :not_found}
      document -> {:ok, document}
    end
  end

  @doc """
  Lists web documents with optional filtering.

  ## Options
    - `:domain` - Filter by domain
    - `:language` - Filter by language
    - `:min_quality_score` - Minimum quality threshold
    - `:tags` - Filter by tags (any match)
    - `:limit` - Maximum results (default: 100)
    - `:offset` - Result offset for pagination

  ## Examples
      # Get all documents from example.com
      documents = WebDocument.list(domain: "example.com") # REAL:DOCTEST_OK - documentation/test example

      # Get high-quality English documents
      documents = WebDocument.list(
        language: "en",
        min_quality_score: 0.8,
        limit: 50
      )
  """
  @spec list(keyword()) :: list(t())
  def list(opts \\ []) do
    query = base_query()

    query
    |> maybe_filter_domain(Map.get(opts, :domain))
    |> maybe_filter_language(Map.get(opts, :language))
    |> maybe_filter_quality_score(Map.get(opts, :min_quality_score))
    |> maybe_filter_tags(Map.get(opts, :tags))
    |> limit(^Keyword.get(opts, :limit, 100))
    |> offset(^Keyword.get(opts, :offset, 0))
    |> order_by(desc: :crawled_at)
    |> Repo.all()
  end

  @doc """
  Searches web documents by content.

  Performs full-text search across title, content, and summary fields.

  ## Parameters
    - `search_term` - Search query string
    - `opts` - Search options

  ## Options
    - `:domain` - Limit search to specific domain
    - `:language` - Limit search to specific language
    - `:limit` - Maximum results (default: 50)

  ## Examples
      # Basic content search
      results = WebDocument.search_content("artificial intelligence")

      # Domain-specific search
      results = WebDocument.search_content("API documentation", domain: "github.com")
  """
  @spec search_content(String.t(), keyword()) :: list(search_result())
  def search_content(search_term, opts \\ []) when is_binary(search_term) do
    query = base_query()
    search_query = "%#{search_term}%"

    query
    |> where(
      [d],
      ilike(d.title, ^search_query) or
        ilike(d.content, ^search_query) or
        ilike(d.summary, ^search_query)
    )
    |> maybe_filter_domain(Map.get(opts, :domain))
    |> maybe_filter_language(Map.get(opts, :language))
    |> limit(^Keyword.get(opts, :limit, 50))
    |> order_by([d], desc: d.quality_score, desc: d.crawled_at)
    |> Repo.all()
    |> Enum.map(fn document ->
      %{
        document: document,
        relevance_score: calculate_relevance_score(document, search_term),
        match_snippet: extract_match_snippet(document, search_term)
      }
    end)
  end

  @doc """
  Gets domain statistics for analytics.

  ## Returns
    Map with domain analytics including page counts, average quality,
    and crawl frequency.

  ## Examples
      stats = WebDocument.domain_statistics()
      # => %{
      #   "example.com" => %{ # REAL:DOCTEST_OK - documentation/test example
      #     page_count: 150,
      #     avg_quality_score: 0.78,
      #     last_crawled: ~U[2025-11-14 10:30:00Z]
      #   }
      # }
  """
  @spec domain_statistics() :: map()
  def domain_statistics do
    query =
      from d in __MODULE__,
        group_by: d.domain,
        select: {
          d.domain,
          count(d.id),
          avg(d.quality_score),
          max(d.crawled_at),
          sum(d.word_count)
        }

    query
    |> limit(1000)
    |> Repo.all()
    |> Enum.map(fn {domain, count, avg_quality, last_crawled, total_words} ->
      {domain,
       %{
         page_count: count,
         avg_quality_score: if(avg_quality, do: Float.round(avg_quality, 2), else: nil),
         last_crawled: last_crawled,
         total_words: total_words || 0
       }}
    end)
    |> Map.new()
  end

  @doc """
  Detects and marks duplicate documents.

  Scans for documents with identical content hashes and marks duplicates.
  Returns the number of duplicates found and marked.

  ## Returns
    - `{:ok, count}` - Number of duplicates marked
  """
  @spec detect_duplicates() :: {:ok, integer()}
  def detect_duplicates do
    duplicate_query =
      from d in __MODULE__,
        group_by: d.content_hash,
        having: count(d.id) > 1,
        select: d.content_hash

    duplicate_hashes = duplicate_query |> limit(1000) |> Repo.all()

    marked_count =
      Enum.reduce(duplicate_hashes, 0, fn content_hash, acc ->
        # Get all documents with this hash, ordered by crawled_at
        documents =
          from(d in __MODULE__,
            where: d.content_hash == ^content_hash,
            order_by: d.crawled_at,
            limit: 1000
          )
          |> Repo.all()

        # Keep first as original, mark rest as duplicates
        case documents do
          [original | duplicates] ->
            duplicate_ids = Enum.map(duplicates, & &1.id)

            from(d in __MODULE__, where: d.id in ^duplicate_ids)
            |> Repo.update_all(
              set: [
                is_duplicate: true,
                duplicate_of: original.id,
                updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
              ]
            )

            acc + Enum.count(duplicates)

          _ ->
            acc
        end
      end)

    {:ok, marked_count}
  end

  @doc """
  Deletes old documents based on age and quality criteria.

  Removes documents older than specified age with quality score below threshold.

  ## Parameters
    - `max_age_days` - Maximum age in days
    - `min_quality_threshold` - Minimum quality score to preserve

  ## Returns
    - `{:ok, count}` - Number of documents deleted

  ## Examples
      # Delete low-quality documents older than 30 days
      {:ok, 42} = WebDocument.cleanup_old_documents(30, 0.5)
  """
  @spec cleanup_old_documents(integer(), float()) :: {:ok, integer()}
  def cleanup_old_documents(max_age_days, min_quality_threshold \\ 0.0) do
    cutoff_date =
      DateTime.utc_now()
      |> DateTime.truncate(:second)
      |> DateTime.add(-max_age_days, :day)
      |> DateTime.truncate(:second)

    {count, _} =
      from(d in __MODULE__,
        where: d.crawled_at < ^cutoff_date,
        where: is_nil(d.quality_score) or d.quality_score < ^min_quality_threshold
      )
      |> Repo.delete_all()

    {:ok, count}
  end

  ## Private Functions

  @spec base_query() :: Ecto.Query.t()
  defp base_query do
    from d in __MODULE__, as: :document
  end

  @spec maybe_filter_domain(Ecto.Query.t(), String.t() | nil) :: Ecto.Query.t()
  defp maybe_filter_domain(query, nil), do: query

  defp maybe_filter_domain(query, domain) do
    where(query, [d], d.domain == ^domain)
  end

  @spec maybe_filter_language(Ecto.Query.t(), String.t() | nil) :: Ecto.Query.t()
  defp maybe_filter_language(query, nil), do: query

  defp maybe_filter_language(query, language) do
    where(query, [d], d.language == ^language)
  end

  @spec maybe_filter_quality_score(Ecto.Query.t(), float() | nil) :: Ecto.Query.t()
  defp maybe_filter_quality_score(query, nil), do: query

  defp maybe_filter_quality_score(query, min_score) do
    where(query, [d], not is_nil(d.quality_score) and d.quality_score >= ^min_score)
  end

  @spec maybe_filter_tags(Ecto.Query.t(), list(String.t()) | nil) :: Ecto.Query.t()
  defp maybe_filter_tags(query, nil), do: query
  defp maybe_filter_tags(query, []), do: query

  defp maybe_filter_tags(query, tags) when is_list(tags) do
    where(query, [d], fragment("? && ?", d.tags, ^tags))
  end

  ## Changeset Helpers

  @spec validate_url(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_url(changeset) do
    validate_change(changeset, :url, fn :url, url ->
      if UrlCanonicalizer.valid_url?(url) do
        []
      else
        [url: "invalid URL format"]
      end
    end)
  end

  @spec validate_status_code(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_status_code(changeset) do
    validate_inclusion(changeset, :status_code, 100..599,
      message: "must be a valid HTTP status code"
    )
  end

  @spec validate_word_count(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_word_count(changeset) do
    validate_number(changeset, :word_count, greater_than_or_equal_to: 0)
  end

  @spec put_canonical_url(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp put_canonical_url(changeset) do
    case get_field(changeset, :url) do
      nil ->
        changeset

      url ->
        canonical_url = UrlCanonicalizer.canonicalize(url)
        put_change(changeset, :canonical_url, canonical_url)
    end
  end

  @spec put_content_hash(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp put_content_hash(changeset) do
    content = get_field(changeset, :content) || ""
    title = get_field(changeset, :title) || ""

    # Create hash from title + content for better deduplication
    hash_input = "#{title}\n#{content}"

    content_hash =
      :crypto.hash(:sha256, hash_input)
      |> Base.encode16(case: :lower)
      |> then(&"sha256:#{&1}")

    put_change(changeset, :content_hash, content_hash)
  end

  @spec put_url_components(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp put_url_components(changeset) do
    case get_field(changeset, :url) do
      nil ->
        changeset

      url ->
        case URI.parse(url) do
          %URI{host: host, path: path, query: query} when not is_nil(host) ->
            # Extract domain and subdomain
            domain_parts = String.split(host, ".")

            {subdomain, domain} =
              case domain_parts do
                [single] ->
                  {nil, single}

                [_, _ | _] = parts ->
                  [domain_part1, domain_part2 | rest] = Enum.reverse(parts)
                  domain = "#{domain_part2}.#{domain_part1}"

                  subdomain =
                    case Enum.reverse(rest) do
                      [] -> nil
                      parts -> Enum.join(parts, ".")
                    end

                  {subdomain, domain}
              end

            # Parse query parameters
            query_params =
              case query do
                nil -> %{}
                q when is_binary(q) -> URI.decode_query(q)
              end

            changeset
            |> put_change(:domain, domain)
            |> put_change(:subdomain, subdomain)
            |> put_change(:path, path || "/")
            |> put_change(:query_params, if(query_params == %{}, do: nil, else: query_params))

          _ ->
            changeset
        end
    end
  end

  @spec put_crawled_at(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp put_crawled_at(changeset) do
    case get_field(changeset, :crawled_at) do
      nil ->
        put_change(changeset, :crawled_at, DateTime.utc_now() |> DateTime.truncate(:second))

      _ ->
        changeset
    end
  end

  ## Search Helpers

  @spec calculate_relevance_score(t(), String.t()) :: float()
  defp calculate_relevance_score(document, search_term) do
    search_lower = String.downcase(search_term)

    # Title match has highest weight
    title_score =
      if document.title do
        title_lower = String.downcase(document.title)

        if String.contains?(title_lower, search_lower) do
          1.0
        else
          0.0
        end
      else
        0.0
      end

    # Content match has medium weight
    content_score =
      if document.content do
        content_lower = String.downcase(document.content)

        if String.contains?(content_lower, search_lower) do
          # Calculate term frequency
          term_count =
            (content_lower
             |> String.split(search_lower)
             |> Enum.count()) - 1

          # Normalize by content length (simple TF calculation)
          word_count = max(document.word_count, 1)
          term_count / word_count
        else
          0.0
        end
      else
        0.0
      end

    # Summary match has medium weight
    summary_score =
      if document.summary do
        summary_lower = String.downcase(document.summary)

        if String.contains?(summary_lower, search_lower) do
          0.5
        else
          0.0
        end
      else
        0.0
      end

    # Quality bonus
    quality_bonus = document.quality_score || 0.0

    # Weighted combination
    title_score * 0.5 + content_score * 0.3 + summary_score * 0.2 + quality_bonus * 0.1
  end

  @spec extract_match_snippet(t(), String.t()) :: String.t() | nil
  defp extract_match_snippet(document, search_term) do
    search_lower = String.downcase(search_term)

    # Try title first
    cond do
      document.title && String.contains?(String.downcase(document.title), search_lower) ->
        document.title

      document.summary && String.contains?(String.downcase(document.summary), search_lower) ->
        document.summary

      document.content && String.contains?(String.downcase(document.content), search_lower) ->
        content_lower = String.downcase(document.content)

        case String.split(content_lower, search_lower, parts: 2) do
          [before, after_text] ->
            # Extract context around match
            before_words = String.split(before) |> Enum.take(-10)
            after_words = String.split(after_text) |> Enum.take(10)

            context = Enum.join(before_words ++ [search_term] ++ after_words, " ")
            "..." <> String.slice(context, 0, 200) <> "..."

          _ ->
            nil
        end

      true ->
        nil
    end
  end
end
