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
      "headline" => attrs[:title],
      "description" => attrs[:description],
      "author" => %{"@type" => "Person", "name" => attrs[:author] || "Prismatic Platform"},
      "publisher" => %{
        "@type" => "Organization",
        "name" => "Prismatic Platform",
        "url" => "https://korczis.github.io/prismatic-promo"
      },
      "datePublished" => attrs[:published_at] || DateTime.to_iso8601(DateTime.utc_now()),
      "dateModified" => attrs[:updated_at] || DateTime.to_iso8601(DateTime.utc_now()),
      "url" => attrs[:url],
      "image" => attrs[:image]
    })
  end

  @doc "Generate JSON-LD structured data for courses"
  def course(attrs) do
    filter_nil_values(%{
      "@context" => "https://schema.org",
      "@type" => "Course",
      "name" => attrs[:title],
      "description" => attrs[:description],
      "provider" => %{
        "@type" => "Organization",
        "name" => "Prismatic Academy",
        "url" => attrs[:provider_url] || "/academy"
      },
      "courseCode" => attrs[:code],
      "educationalLevel" => attrs[:level] || "intermediate",
      "timeRequired" => attrs[:duration],
      "coursePrerequisites" => attrs[:prerequisites],
      "learningResourceType" => attrs[:type] || "Interactive Course",
      "url" => attrs[:url]
    })
  end

  @doc "Generate JSON-LD structured data for breadcrumb navigation"
  def breadcrumbs(items) when is_list(items) do
    list_items =
      items
      |> Enum.with_index(1)
      |> Enum.map(fn {item, position} ->
        %{
          "@type" => "ListItem",
          "position" => position,
          "name" => item[:name],
          "item" => item[:url]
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
      "logo" => attrs[:logo],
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
      "name" => attrs[:name],
      "description" => attrs[:description],
      "url" => attrs[:url],
      "image" => attrs[:image],
      "jobTitle" => attrs[:job_title],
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
          "name" => q[:question],
          "acceptedAnswer" => %{
            "@type" => "Answer",
            "text" => q[:answer]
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
      "name" => attrs[:name],
      "description" => attrs[:description],
      "url" => attrs[:url],
      "applicationCategory" => attrs[:category] || "Intelligence Platform",
      "operatingSystem" => attrs[:os] || "Cross-platform",
      "softwareVersion" => attrs[:version],
      "offers" =>
        attrs[:pricing] &&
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
