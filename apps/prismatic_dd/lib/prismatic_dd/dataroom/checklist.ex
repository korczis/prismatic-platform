defmodule PrismaticDd.Dataroom.Checklist do
  @moduledoc """
  Document checklist computation and template generation for DD datarooms.

  Provides completion metrics by category and standard M&A checklist
  templates for quick dataroom setup.
  """

  import Ecto.Query

  alias PrismaticDd.Schemas.DataroomDocument

  @doc """
  Computes completion metrics for a deal's dataroom by category.

  Returns a map of category → %{total, complete, missing, pct_complete}.

  ## Examples

      iex> PrismaticDd.Dataroom.Checklist.completion_by_category(deal_id)
      %{
        "legal" => %{total: 10, complete: 7, missing: 3, pct_complete: 70.0},
        "financial" => %{total: 8, complete: 8, missing: 0, pct_complete: 100.0}
      }

  """
  @spec completion_by_category(Ecto.UUID.t()) :: %{String.t() => map()}
  def completion_by_category(deal_id) do
    results =
      repo().all(
        from(d in DataroomDocument,
          where: d.deal_id == ^deal_id,
          group_by: d.category,
          select: %{
            category: d.category,
            total: count(d.id),
            complete:
              count(
                fragment(
                  "CASE WHEN ? IN ('uploaded', 'under_review', 'approved') THEN 1 END",
                  d.status
                )
              )
          }
        )
      )

    Map.new(results, fn %{category: cat, total: total, complete: complete} ->
      missing = total - complete
      pct = if total > 0, do: Float.round(complete * 100.0 / total, 1), else: 0.0

      {cat, %{total: total, complete: complete, missing: missing, pct_complete: pct}}
    end)
  end

  @doc """
  Computes overall completion for a deal.

  Returns %{total, complete, missing, pct_complete, overdue}.
  """
  @spec overall_completion(Ecto.UUID.t()) :: map()
  def overall_completion(deal_id) do
    today = Date.utc_today()

    result =
      repo().one(
        from(d in DataroomDocument,
          where: d.deal_id == ^deal_id,
          select: %{
            total: count(d.id),
            complete:
              count(
                fragment(
                  "CASE WHEN ? IN ('uploaded', 'under_review', 'approved') THEN 1 END",
                  d.status
                )
              ),
            overdue:
              count(
                fragment(
                  "CASE WHEN ? IS NOT NULL AND ? < ? AND ? NOT IN ('approved', 'uploaded') THEN 1 END",
                  d.deadline,
                  d.deadline,
                  ^today,
                  d.status
                )
              )
          }
        )
      )

    total = result.total
    complete = result.complete
    missing = total - complete
    pct = if total > 0, do: Float.round(complete * 100.0 / total, 1), else: 0.0

    %{
      total: total,
      complete: complete,
      missing: missing,
      pct_complete: pct,
      overdue: result.overdue
    }
  end

  @doc """
  Returns a standard M&A dataroom checklist template.

  Each entry is a map with :title, :title_local (Czech), :category, :subcategory.
  """
  @spec standard_checklist() :: [map()]
  def standard_checklist do
    [
      # Legal
      %{
        title: "Articles of Association",
        title_local: "Stanovy spolecnosti",
        category: "legal",
        subcategory: "corporate"
      },
      %{
        title: "Share Register / Ownership Structure",
        title_local: "Akcionarska kniha",
        category: "legal",
        subcategory: "corporate"
      },
      %{
        title: "Board Resolutions (last 3 years)",
        title_local: "Usneseni predstavenstva",
        category: "legal",
        subcategory: "governance"
      },
      %{
        title: "Material Contracts Summary",
        title_local: "Prehled vyznamnych smluv",
        category: "legal",
        subcategory: "contracts"
      },
      %{
        title: "Litigation Overview",
        title_local: "Prehled soudnich sporu",
        category: "legal",
        subcategory: "litigation"
      },
      %{title: "IP Rights Register", title_local: "Registr dusevniho vlastnictvi", category: "legal", subcategory: "ip"},
      %{
        title: "Regulatory Permits and Licenses",
        title_local: "Regulatorni povoleni a licence",
        category: "legal",
        subcategory: "regulatory"
      },

      # Financial
      %{
        title: "Audited Financial Statements (3 years)",
        title_local: "Auditovane ucetni zaverky",
        category: "financial",
        subcategory: "statements"
      },
      %{
        title: "Management Accounts (current year)",
        title_local: "Manazerske ucetnictvi",
        category: "financial",
        subcategory: "statements"
      },
      %{title: "Budget and Forecast", title_local: "Rozpocet a prognozy", category: "financial", subcategory: "planning"},
      %{
        title: "Debt Schedule and Credit Agreements",
        title_local: "Prehled dluhu a uverovych smluv",
        category: "financial",
        subcategory: "debt"
      },
      %{
        title: "Cash Flow Projections",
        title_local: "Projekce penezních toku",
        category: "financial",
        subcategory: "planning"
      },
      %{
        title: "Accounts Receivable Aging",
        title_local: "Stari pohledavek",
        category: "financial",
        subcategory: "working_capital"
      },

      # Tax
      %{title: "Tax Returns (3 years)", title_local: "Danove priznani", category: "tax", subcategory: "returns"},
      %{title: "Tax Audit History", title_local: "Historie danovych auditu", category: "tax", subcategory: "compliance"},
      %{
        title: "Transfer Pricing Documentation",
        title_local: "Dokumentace k prevodním cenam",
        category: "tax",
        subcategory: "transfer_pricing"
      },
      %{
        title: "VAT Registration and Compliance",
        title_local: "Registrace a plneni DPH",
        category: "tax",
        subcategory: "compliance"
      },

      # Technical
      %{
        title: "Technology Architecture Overview",
        title_local: "Prehled technologicke architektury",
        category: "technical",
        subcategory: "architecture"
      },
      %{
        title: "Key Systems and Infrastructure",
        title_local: "Klicove systemy a infrastruktura",
        category: "technical",
        subcategory: "infrastructure"
      },
      %{
        title: "Cybersecurity Assessment",
        title_local: "Hodnoceni kyberneticke bezpecnosti",
        category: "technical",
        subcategory: "security"
      },
      %{title: "Product Roadmap", title_local: "Produktovy plan", category: "technical", subcategory: "product"},

      # HR
      %{
        title: "Employee Headcount and Organization Chart",
        title_local: "Pocet zamestnancu a organizacni schema",
        category: "hr",
        subcategory: "organization"
      },
      %{
        title: "Key Employee Contracts",
        title_local: "Smlouvy klicovych zamestnancu",
        category: "hr",
        subcategory: "contracts"
      },
      %{
        title: "Compensation and Benefits Summary",
        title_local: "Prehled odmenovani a benefitu",
        category: "hr",
        subcategory: "compensation"
      },
      %{
        title: "Employee Turnover Data",
        title_local: "Data o fluktuaci zamestnancu",
        category: "hr",
        subcategory: "analytics"
      },

      # Commercial
      %{
        title: "Top 20 Customer Analysis",
        title_local: "Analyza top 20 zakazniku",
        category: "commercial",
        subcategory: "customers"
      },
      %{
        title: "Revenue Breakdown by Product/Service",
        title_local: "Rozpad trzeb dle produktu/sluzeb",
        category: "commercial",
        subcategory: "revenue"
      },
      %{
        title: "Key Supplier Contracts",
        title_local: "Smlouvy klicovych dodavatelu",
        category: "commercial",
        subcategory: "suppliers"
      },
      %{
        title: "Market Analysis and Competitive Position",
        title_local: "Analyza trhu a konkurencni pozice",
        category: "commercial",
        subcategory: "market"
      },

      # Compliance
      %{
        title: "GDPR Compliance Documentation",
        title_local: "Dokumentace GDPR",
        category: "compliance",
        subcategory: "data_protection"
      },
      %{title: "AML/KYC Procedures", title_local: "AML/KYC procedury", category: "compliance", subcategory: "aml"},
      %{
        title: "Environmental Compliance",
        title_local: "Environmentalni shoda",
        category: "compliance",
        subcategory: "environmental"
      },
      %{
        title: "Insurance Policies Summary",
        title_local: "Prehled pojistnych smluv",
        category: "compliance",
        subcategory: "insurance"
      },

      # Corporate
      %{
        title: "Corporate Structure Diagram",
        title_local: "Schema korporatni struktury",
        category: "corporate",
        subcategory: "structure"
      },
      %{
        title: "Subsidiary List and Jurisdictions",
        title_local: "Seznam dcerinych spolecnosti",
        category: "corporate",
        subcategory: "structure"
      },
      %{
        title: "Related Party Transactions",
        title_local: "Transakce se spriznenyni stranami",
        category: "corporate",
        subcategory: "related_parties"
      },
      %{
        title: "Powers of Attorney / Signing Rights",
        title_local: "Plne moci a podpisova prava",
        category: "corporate",
        subcategory: "governance"
      }
    ]
  end

  defp repo, do: PrismaticDd.Repo.repo()
end
