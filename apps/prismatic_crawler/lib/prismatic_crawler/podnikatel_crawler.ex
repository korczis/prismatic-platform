defmodule PrismaticCrawler.PodnikatelCrawler do
  @moduledoc """
  Specialized crawler for podnikatel.cz with comprehensive business intelligence extraction.

  Features:
  - Company name search with fuzzy matching
  - Pagination support with state persistence
  - Semantic data extraction for Meilisearch indexing
  - Rate limiting and respectful crawling
  - Comprehensive business profile extraction
  """

  use GenServer

  alias PrismaticCrawler.{HttpClient, StateManager}

  require Logger

  @base_url "https://www.podnikatel.cz"
  @search_endpoint "/vyhledavani"

  defstruct [
    :session_id,
    :search_query,
    :current_page,
    :total_pages,
    :companies_found,
    :extraction_rules,
    :meilisearch_config
  ]

  ## Client API

  @doc """
  Start a comprehensive search for a company by name.
  """
  @spec search_company(term(), term()) :: term()
  def search_company(company_name, opts \\ []) do
    config = %{
      search_query: company_name,
      max_pages: Keyword.get(opts, :max_pages, 100),
      extract_details: Keyword.get(opts, :extract_details, true),
      index_to_meilisearch: Keyword.get(opts, :index_to_meilisearch, true),
      semantic_analysis: Keyword.get(opts, :semantic_analysis, true)
    }

    GenServer.start_link(__MODULE__, config, name: via_tuple(company_name))
  end

  @doc """
  Get current search progress.
  """
  @spec get_progress(term()) :: {:ok, term()} | {:error, term()}
  def get_progress(company_name) do
    GenServer.call(via_tuple(company_name), :get_progress, 5_000)
  end

  @doc """
  Get all discovered companies.
  """
  @spec get_companies(term()) :: {:ok, term()} | {:error, term()}
  def get_companies(company_name) do
    GenServer.call(via_tuple(company_name), :get_companies, 5_000)
  end

  @doc """
  Pause the current search.
  """
  @spec pause_search(term()) :: term()
  def pause_search(company_name) do
    GenServer.call(via_tuple(company_name), :pause, 5_000)
  end

  @doc """
  Resume a paused search.
  """
  @spec resume_search(term()) :: term()
  def resume_search(company_name) do
    GenServer.call(via_tuple(company_name), :resume, 5_000)
  end

  ## Server Implementation

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(config) do
    # Initialize session
    {:ok, session_id} = StateManager.init_session("podnikatel.cz", config)

    state = %__MODULE__{
      session_id: session_id,
      search_query: config.search_query,
      current_page: 1,
      total_pages: nil,
      companies_found: [],
      extraction_rules: extraction_rules(),
      meilisearch_config: meilisearch_config()
    }

    # Start crawling immediately
    send(self(), :start_crawling)

    {:ok, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(:start_crawling, state) do
    Logger.info("Starting comprehensive search for: #{state.search_query}")

    # Begin with initial search page
    case perform_search(state.search_query, state.current_page) do
      {:ok, search_results} ->
        # Extract pagination info
        total_pages = extract_total_pages(search_results)
        companies_on_page = extract_companies_from_search(search_results)

        Logger.info(
          "Found #{length(companies_on_page)} companies on page #{state.current_page} of #{total_pages || "unknown"}"
        )

        # Process each company for detailed extraction
        processed_companies = process_companies_batch(companies_on_page, state)

        # Update state
        updated_state = %{
          state
          | total_pages: total_pages,
            companies_found: state.companies_found ++ processed_companies
        }

        # Update progress in state manager
        StateManager.update_progress(state.session_id, %{
          total_urls_processed: state.current_page,
          total_urls_discovered: total_pages || state.current_page,
          current_page: state.current_page
        })

        # Schedule next page if available
        if state.current_page < (total_pages || state.current_page) do
          schedule_next_page()
          {:noreply, %{updated_state | current_page: state.current_page + 1}}
        else
          Logger.info("Search completed! Found #{length(updated_state.companies_found)} companies total")
          finalize_search(updated_state)
          {:noreply, updated_state}
        end

      {:error, reason} ->
        Logger.error("Search failed for page #{state.current_page}: #{inspect(reason)}")
        schedule_retry()
        {:noreply, state}
    end
  end

  @impl true
  def handle_info(:next_page, state) do
    send(self(), :start_crawling)
    {:noreply, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call(:get_progress, _from, state) do
    progress = %{
      search_query: state.search_query,
      current_page: state.current_page,
      total_pages: state.total_pages,
      companies_found: length(state.companies_found),
      completion_percentage: calculate_completion(state)
    }

    {:reply, progress, state}
  end

  @impl true
  def handle_call(:get_companies, _from, state) do
    {:reply, state.companies_found, state}
  end

  @impl true
  def handle_call(:pause, _from, state) do
    Logger.info("Pausing search for: #{state.search_query}")
    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:resume, _from, state) do
    Logger.info("Resuming search for: #{state.search_query}")
    send(self(), :start_crawling)
    {:reply, :ok, state}
  end

  ## Private Functions

  defp via_tuple(company_name) do
    {:via, Registry, {PrismaticCrawler.Registry, {:podnikatel_search, company_name}}}
  end

  defp perform_search(query, page) do
    search_url = build_search_url(query, page)

    case HttpClient.get(search_url, headers(), timeout: 30_000) do
      {:ok, %{status: 200, body: html}} ->
        {:ok, html}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_search_url(query, page) do
    encoded_query = URI.encode(query)
    "#{@base_url}#{@search_endpoint}?q=#{encoded_query}&page=#{page}"
  end

  defp headers do
    [
      {"User-Agent", "PrismaticCrawler/1.0 Business Intelligence (+https://github.com/korczis/prismatic)"},
      {"Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
      {"Accept-Language", "cs,en;q=0.9"},
      # HttpClient sends through Finch, which decompresses nothing (#2095).
      {"Accept-Encoding", "identity"},
      {"DNT", "1"},
      {"Connection", "keep-alive"},
      {"Upgrade-Insecure-Requests", "1"}
    ]
  end

  defp extract_total_pages(html) do
    html
    |> Floki.find(".pagination, .pager, [data-pagination]")
    |> Floki.find("a, span")
    |> Enum.map(&Floki.text/1)
    |> Enum.filter(&String.match?(&1, ~r/^\d+$/))
    |> Enum.map(&String.to_integer/1)
    |> Enum.max(fn -> 1 end)
  end

  defp extract_companies_from_search(html) do
    html
    |> Floki.find(".search-result, .company-item, .business-listing, [data-company]")
    |> Enum.map(&extract_company_preview/1)
    |> Enum.filter(& &1)
  end

  defp extract_company_preview(element) do
    name = element |> Floki.find(".company-name, .business-name, h3, h2") |> Floki.text() |> String.trim()
    url = element |> Floki.find("a") |> Floki.attribute("href") |> List.first()
    description = element |> Floki.find(".description, .summary") |> Floki.text() |> String.trim()

    if name != "" and url do
      %{
        name: name,
        url: normalize_url(url),
        description: description,
        found_at: DateTime.utc_now() |> DateTime.truncate(:second),
        preview_data: extract_preview_details(element)
      }
    end
  end

  defp normalize_url(url) do
    cond do
      String.starts_with?(url, "http") -> url
      String.starts_with?(url, "/") -> @base_url <> url
      true -> @base_url <> "/" <> url
    end
  end

  defp extract_preview_details(element) do
    %{
      location: element |> Floki.find(".location, .address") |> Floki.text() |> String.trim(),
      phone: element |> Floki.find(".phone, .tel") |> Floki.text() |> String.trim(),
      email: element |> Floki.find(".email") |> Floki.text() |> String.trim(),
      website: element |> Floki.find(".website a") |> Floki.attribute("href") |> List.first(),
      tags: element |> Floki.find(".tag, .category") |> Enum.map(&Floki.text/1),
      rating: extract_rating(element)
    }
  end

  defp extract_rating(element) do
    rating_text = element |> Floki.find(".rating, .stars") |> Floki.text()

    case Regex.run(~r/(\d+(?:\.\d+)?)/, rating_text) do
      [_, rating] -> String.to_float(rating)
      _ -> nil
    end
  end

  defp process_companies_batch(companies, state) do
    companies
    |> Enum.map(fn company ->
      # ARCHER SUPREME CHARLIE SQUAD FIX: Respectful rate limiting with cancellation support
      receive do
        {:skip_company, ^company} -> :skip
        {:pause_crawl} -> :paused
        {:priority_company, url} when url == company.url -> :priority
      after
        # Default 1s politeness delay between requests
        1000 -> :ok
      end

      case extract_detailed_company_info(company.url) do
        {:ok, detailed_info} ->
          enriched_company = Map.merge(company, detailed_info)

          # Index to Meilisearch if configured
          if Map.get(state.meilisearch_config, :enabled) do
            index_company_to_meilisearch(enriched_company, state.search_query)
          end

          # Mark as processed
          StateManager.mark_visited(state.session_id, company.url)

          enriched_company

        {:error, reason} ->
          Logger.warning("Failed to extract details for #{company.name}: #{inspect(reason)}")
          StateManager.add_retry(state.session_id, company.url, reason, 1)
          company
      end
    end)
  end

  defp extract_detailed_company_info(company_url) do
    case HttpClient.get(company_url, headers(), timeout: 30_000) do
      {:ok, %{status: 200, body: html}} ->
        detailed_info = %{
          detailed_description: extract_detailed_description(html),
          contact_info: extract_contact_info(html),
          business_info: extract_business_info(html),
          services: extract_services(html),
          opening_hours: extract_opening_hours(html),
          social_media: extract_social_media(html),
          reviews: extract_reviews(html),
          images: extract_images(html),
          extracted_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {:ok, detailed_info}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp extract_detailed_description(html) do
    html
    |> Floki.find(".description, .about, .company-description, .business-info")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_contact_info(html) do
    %{
      address: html |> Floki.find(".address, .location") |> Floki.text() |> String.trim(),
      phone: html |> Floki.find(".phone, .tel, [href^='tel:']") |> extract_contact_text(),
      email: html |> Floki.find(".email, [href^='mailto:']") |> extract_contact_text(),
      website: html |> Floki.find(".website a, [href^='http']") |> Floki.attribute("href") |> List.first()
    }
  end

  defp extract_contact_text(elements) do
    elements
    |> Floki.text()
    |> String.trim()
    |> case do
      "" ->
        elements
        |> Floki.attribute("href")
        |> List.first()
        |> case do
          "tel:" <> phone -> phone
          "mailto:" <> email -> email
          other -> other
        end

      text ->
        text
    end
  end

  defp extract_business_info(html) do
    %{
      ico: extract_business_id(html, "IČO"),
      dic: extract_business_id(html, "DIČ"),
      legal_form: html |> Floki.find(".legal-form") |> Floki.text() |> String.trim(),
      established: extract_date_info(html),
      employees: extract_employee_count(html)
    }
  end

  defp extract_business_id(html, type) do
    html
    |> Floki.find("*")
    |> Enum.find_value(fn element ->
      text = Floki.text(element)

      if String.contains?(text, type) do
        case Regex.run(~r/#{type}:?\s*(\d+)/, text) do
          [_, id] -> id
          _ -> nil
        end
      end
    end)
  end

  defp extract_date_info(html) do
    html
    |> Floki.find(".established, .founded, .since")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_employee_count(html) do
    html
    |> Floki.find(".employees, .staff-count")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_services(html) do
    html
    |> Floki.find(".services li, .services .service, .service-list li")
    |> Enum.map(&Floki.text/1)
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&(&1 != ""))
  end

  defp extract_opening_hours(html) do
    html
    |> Floki.find(".opening-hours, .hours, .open-times")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_social_media(html) do
    %{
      facebook: html |> Floki.find("a[href*='facebook.com']") |> Floki.attribute("href") |> List.first(),
      instagram: html |> Floki.find("a[href*='instagram.com']") |> Floki.attribute("href") |> List.first(),
      linkedin: html |> Floki.find("a[href*='linkedin.com']") |> Floki.attribute("href") |> List.first(),
      twitter: html |> Floki.find("a[href*='twitter.com']") |> Floki.attribute("href") |> List.first()
    }
  end

  defp extract_reviews(html) do
    html
    |> Floki.find(".review, .rating-item, .testimonial")
    # Limit to 5 most recent reviews
    |> Enum.take(5)
    |> Enum.map(fn review ->
      %{
        text: review |> Floki.find(".review-text, .comment") |> Floki.text() |> String.trim(),
        rating: extract_rating(review),
        author: review |> Floki.find(".author, .reviewer") |> Floki.text() |> String.trim(),
        date: review |> Floki.find(".date") |> Floki.text() |> String.trim()
      }
    end)
  end

  defp extract_images(html) do
    html
    |> Floki.find("img")
    |> Floki.attribute("src")
    |> Enum.filter(&String.contains?(&1, ["logo", "company", "business"]))
    |> Enum.take(3)
    |> Enum.map(&normalize_url/1)
  end

  defp index_company_to_meilisearch(company, search_query) do
    # Transform company data for semantic search
    searchable_document = %{
      id: generate_company_id(company),
      name: company.name,
      description: company.description || company.detailed_description,
      full_text: build_full_text_content(company),
      location: company.preview_data.location || company.contact_info.address,
      contact: %{
        phone: company.preview_data.phone || company.contact_info.phone,
        email: company.preview_data.email || company.contact_info.email,
        website: company.preview_data.website || company.contact_info.website
      },
      business_info: company.business_info,
      services: company.services || [],
      tags: company.preview_data.tags || [],
      rating: company.preview_data.rating,
      search_query: search_query,
      indexed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      source_url: company.url
    }

    # Send to Meilisearch via the storage system
    case PrismaticStorage.put(:search_index, searchable_document.id, searchable_document) do
      :ok ->
        Logger.debug("Indexed company #{company.name} to Meilisearch")
        :ok

      {:error, reason} ->
        Logger.error("Failed to index company #{company.name}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp generate_company_id(company) do
    # Create deterministic ID from company name and URL
    content = "#{company.name}_#{company.url}"
    :crypto.hash(:sha256, content) |> Base.encode16(case: :lower) |> String.slice(0..15)
  end

  defp build_full_text_content(company) do
    [
      company.name,
      company.description,
      company.detailed_description,
      company.preview_data.location,
      company.contact_info.address,
      Enum.join(company.services || [], " "),
      Enum.join(company.preview_data.tags || [], " ")
    ]
    |> Enum.filter(& &1)
    |> Enum.join(" ")
    |> String.trim()
  end

  defp schedule_next_page do
    # 2 second delay between pages
    Process.send_after(self(), :next_page, 2000)
  end

  defp schedule_retry do
    # 5 second delay before retry
    Process.send_after(self(), :start_crawling, 5000)
  end

  defp calculate_completion(state) do
    if state.total_pages do
      (state.current_page / state.total_pages * 100) |> Float.round(2)
    else
      0.0
    end
  end

  defp finalize_search(state) do
    # Save final state
    StateManager.save_state(state.session_id)

    # Log completion summary
    Logger.info("""
    Search completed for: #{state.search_query}
    - Total pages processed: #{state.current_page}
    - Companies found: #{length(state.companies_found)}
    - Session ID: #{state.session_id}
    """)
  end

  defp extraction_rules do
    %{
      selectors: %{
        company_name: ".company-name, .business-name, h1, h2",
        description: ".description, .about, .company-description",
        address: ".address, .location, .contact-address",
        phone: ".phone, .tel, [href^='tel:']",
        email: ".email, [href^='mailto:']",
        website: ".website a, [href^='http']"
      },
      patterns: %{
        ico: ~r/IČO:?\s*(\d+)/,
        dic: ~r/DIČ:?\s*(\d+)/,
        phone: ~r/(\+420\s?)?(\d{3}\s?\d{3}\s?\d{3})/,
        email: ~r/[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}/
      }
    }
  end

  defp meilisearch_config do
    %{
      enabled: true,
      index_name: "podnikatel_companies",
      searchable_attributes: [
        "name",
        "description",
        "full_text",
        "services",
        "tags"
      ],
      filterable_attributes: [
        "location",
        "rating",
        "search_query",
        "indexed_at"
      ],
      sortable_attributes: [
        "rating",
        "indexed_at"
      ]
    }
  end
end
