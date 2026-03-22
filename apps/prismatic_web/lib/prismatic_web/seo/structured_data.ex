defmodule PrismaticWeb.SEO.StructuredData do
  @moduledoc """
  Schema.org structured data generator for SEO optimization.

  Provides functions to generate JSON-LD structured data for:
  - Articles and blog posts
  - Educational courses
  - Breadcrumb navigation
  - Organization information
  - Person profiles
  - FAQ sections
  """

  @doc "Generate JSON-LD structured data for articles"
  def article(attrs) do
    filter_nil_values(%{
      "@context" => "https://schema.org",
      "@type" => "Article",
      "headline" => Map.get(attrs, :title),
      "description" => Map.get(attrs, :description),
      "author" => %{"@type" => "Person", "name" => attrs[:author] || "Prismatic Platform"},
      "publisher" => %{
        "@type" => "Organization",
        "name" => "Prismatic Platform",
        "url" => "https://korczis.github.io/prismatic-promo"
      },
      "datePublished" => attrs[:published_at] || DateTime.to_iso8601(DateTime.utc_now()),
      "dateModified" => attrs[:updated_at] || DateTime.to_iso8601(DateTime.utc_now()),
      "url" => Map.get(attrs, :url),
      "image" => Map.get(attrs, :image)
    })
  end

  @doc "Generate JSON-LD structured data for courses"
  def course(attrs) do
    filter_nil_values(%{
      "@context" => "https://schema.org",
      "@type" => "Course",
      "name" => Map.get(attrs, :title),
      "description" => Map.get(attrs, :description),
      "provider" => %{
        "@type" => "Organization",
        "name" => "Prismatic Academy",
        "url" => attrs[:provider_url] || "/academy"
      },
      "courseCode" => Map.get(attrs, :code),
      "educationalLevel" => attrs[:level] || "intermediate",
      "timeRequired" => Map.get(attrs, :duration),
      "coursePrerequisites" => Map.get(attrs, :prerequisites),
      "learningResourceType" => attrs[:type] || "Interactive Course",
      "url" => Map.get(attrs, :url)
    })
  end

  @doc """
  Generate JSON-LD structured data for breadcrumb navigation.

  Accepts items as either tuples `{name, url}` or maps `%{name: name, url: url}`.
  """
  def breadcrumbs(items) when is_list(items) do
    list_items =
      items
      |> Enum.with_index(1)
      |> Enum.map(fn
        {{name, url}, position} ->
          %{
            "@type" => "ListItem",
            "position" => position,
            "name" => name,
            "item" => url
          }

        {item, position} when is_map(item) ->
          %{
            "@type" => "ListItem",
            "position" => position,
            "name" => Map.get(item, :name),
            "item" => Map.get(item, :url)
          }
      end)

    %{
      "@context" => "https://schema.org",
      "@type" => "BreadcrumbList",
      "itemListElement" => list_items
    }
  end

  @doc "Generate JSON-LD structured data for organization"
  def organization(attrs \\ %{}) do
    filter_nil_values(%{
      "@context" => "https://schema.org",
      "@type" => "Organization",
      "name" => attrs[:name] || "Prismatic Platform",
      "description" => attrs[:description] || "Advanced intelligence platform with comprehensive OSINT capabilities",
      "url" => attrs[:url] || "https://korczis.github.io/prismatic-promo",
      "logo" => Map.get(attrs, :logo),
      "contactPoint" => %{
        "@type" => "ContactPoint",
        "contactType" => "technical support",
        "email" => attrs[:email] || "korczis@gmail.com"
      },
      "founder" => %{"@type" => "Person", "name" => "Tomáš Korčák", "url" => "https://linkedin.com/in/korczis"},
      "sameAs" => ["https://github.com/korczis/prismatic-platform", "https://linkedin.com/in/korczis"]
    })
  end

  @doc "Generate JSON-LD structured data for person profiles"
  def person(attrs) do
    filter_nil_values(%{
      "@context" => "https://schema.org",
      "@type" => "Person",
      "name" => Map.get(attrs, :name),
      "description" => Map.get(attrs, :description),
      "url" => Map.get(attrs, :url),
      "image" => Map.get(attrs, :image),
      "jobTitle" => Map.get(attrs, :job_title),
      "worksFor" => attrs[:organization] && %{"@type" => "Organization", "name" => attrs[:organization]},
      "sameAs" => attrs[:social_links] || []
    })
  end

  @doc "Generate JSON-LD structured data for FAQ sections"
  def faq(questions) when is_list(questions) do
    main_entities =
      Enum.map(questions, fn q ->
        %{
          "@type" => "Question",
          "name" => Map.get(q, :question),
          "acceptedAnswer" => %{
            "@type" => "Answer",
            "text" => Map.get(q, :answer)
          }
        }
      end)

    %{
      "@context" => "https://schema.org",
      "@type" => "FAQPage",
      "mainEntity" => main_entities
    }
  end

  @doc "Generate JSON-LD structured data for software applications"
  def software_application(attrs) do
    filter_nil_values(%{
      "@context" => "https://schema.org",
      "@type" => "SoftwareApplication",
      "name" => Map.get(attrs, :name),
      "description" => Map.get(attrs, :description),
      "url" => Map.get(attrs, :url),
      "applicationCategory" => attrs[:category] || "Intelligence Platform",
      "operatingSystem" => attrs[:os] || "Cross-platform",
      "softwareVersion" => Map.get(attrs, :version),
      "offers" =>
        Map.get(attrs, :pricing) &&
          %{
            "@type" => "Offer",
            "price" => attrs[:pricing][:price],
            "priceCurrency" => attrs[:pricing][:currency] || "USD"
          }
    })
  end

  @doc "Convert structured data to JSON-LD script tag"
  def json_ld(structured_data) do
    json_content = Jason.encode!(structured_data, pretty: false)

    {:safe,
     """
     <script type="application/ld+json">
     #{json_content}
     </script>
     """}
  end

  # Remove nil values from maps to keep JSON clean
  defp filter_nil_values(map) when is_map(map) do
    map
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
    |> Map.new(fn {k, v} ->
      {k, if(is_map(v), do: filter_nil_values(v), else: v)}
    end)
  end
end
