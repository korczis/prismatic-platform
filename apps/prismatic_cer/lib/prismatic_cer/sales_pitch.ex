defmodule PrismaticCer.SalesPitch do
  @moduledoc """
  Sales pitch generator for HP4 revenue execution.

  Provides structured sales scripts, objection handling,
  and ROI calculators for all 3 products.
  """

  @doc """
  Generate elevator pitch for product
  """
  def elevator_pitch(:osint_dossier) do
    """
    "We automate comprehensive background investigation reports that typically take 2-5 days
    and deliver them in under 24 hours. Instead of manually searching 3-5 sources,
    we integrate 15+ Czech registries plus digital OSINT. Our pilot includes 10 full
    dossiers for 49,000 CZK - that's under 5,000 per report vs 15,000 CZK industry standard."
    """
  end

  def elevator_pitch(:corporate_dd) do
    """
    "We compress investment due diligence from 1-2 weeks to under 24 hours.
    Our system automatically discovers beneficial ownership chains 5 levels deep,
    screens against EU/OFAC sanctions, and provides investment readiness scoring.
    Our pilot is 89,000 CZK for 5 complete DD reports - that's 18,000 per report
    vs 50,000+ CZK for manual DD by Big 4 firms."
    """
  end

  def elevator_pitch(:hr_screening) do
    """
    "We provide CER-compliant employee screening in 15 minutes vs 2-5 days industry standard.
    Critical for companies needing mandatory CER compliance. Our basic screening is 500 CZK
    vs 3,000+ CZK competitors, with comprehensive Czech registry integration.
    Pilot: 29,000 CZK for 30 screenings plus training."
    """
  end

  @doc """
  Get ROI calculator data for CFO conversations
  """
  def roi_calculator(product, company_size \\ :medium) do
    case product do
      :osint_dossier ->
        %{
          manual_cost_per_report: 15_000,
          manual_time_days: 3,
          prismatic_cost_per_report: 3_500,
          prismatic_time_hours: 4,
          monthly_reports: get_monthly_volume(company_size, :investigation),
          annual_savings: calculate_savings(:osint_dossier, company_size)
        }

      :corporate_dd ->
        %{
          manual_cost_per_dd: 50_000,
          manual_time_days: 7,
          prismatic_cost_per_dd: 12_000,
          prismatic_time_hours: 4,
          monthly_dd_reports: get_monthly_volume(company_size, :dd),
          annual_savings: calculate_savings(:corporate_dd, company_size)
        }

      :hr_screening ->
        %{
          manual_cost_per_screening: 3_000,
          manual_time_days: 2,
          prismatic_cost_per_screening: 800,
          prismatic_time_hours: 2,
          monthly_screenings: get_monthly_volume(company_size, :hr),
          annual_savings: calculate_savings(:hr_screening, company_size)
        }
    end
  end

  defp get_monthly_volume(:small, :investigation), do: 2
  defp get_monthly_volume(:medium, :investigation), do: 8
  defp get_monthly_volume(:large, :investigation), do: 20

  defp get_monthly_volume(:small, :dd), do: 1
  defp get_monthly_volume(:medium, :dd), do: 3
  defp get_monthly_volume(:large, :dd), do: 8

  defp get_monthly_volume(:small, :hr), do: 10
  defp get_monthly_volume(:medium, :hr), do: 40
  defp get_monthly_volume(:large, :hr), do: 150

  defp calculate_savings(product, company_size) do
    roi = roi_calculator(product, company_size)
    case product do
      :osint_dossier ->
        monthly_savings = (roi.manual_cost_per_report - roi.prismatic_cost_per_report) * roi.monthly_reports
        monthly_savings * 12

      :corporate_dd ->
        monthly_savings = (roi.manual_cost_per_dd - roi.prismatic_cost_per_dd) * roi.monthly_dd_reports
        monthly_savings * 12

      :hr_screening ->
        monthly_savings = (roi.manual_cost_per_screening - roi.prismatic_cost_per_screening) * roi.monthly_screenings
        monthly_savings * 12
    end
  end

  @doc """
  Handle common objections
  """
  def handle_objection("too expensive") do
    """
    "I understand cost is a concern. Let's look at the ROI:
    - Manual research: 15,000 CZK per report, 3 days
    - Our solution: 3,500 CZK per report, 4 hours
    - That's 76% cost reduction plus 18x faster delivery
    - For most clients, we pay for ourselves in the first month"
    """
  end

  def handle_objection("already have solution") do
    """
    "That's great! What sources are you currently using? Most solutions only access
    ARES registry. We integrate 15+ sources including ISIR insolvency, InfoSoud court cases,
    Exekuce enforcement, plus digital OSINT that others don't provide.
    Our pilot lets you compare directly with your current process."
    """
  end

  def handle_objection("need to think about it") do
    """
    "Absolutely, this is an important decision. What specific information would help
    you make the best choice? I can arrange a custom demo with your actual use case,
    or provide references from similar companies. Our pilot program has a satisfaction
    guarantee, so there's minimal risk to test our capabilities."
    """
  end

  @doc """
  Generate urgency drivers
  """
  def urgency_drivers do
    [
      "Pilot pricing ends December 31st - January rates increase 40%",
      "Limited to 5 pilot customers for technical capacity",
      "CER compliance deadlines in 2025 create urgency for critical infrastructure companies",
      "Be our first Czech case study - includes additional support and future discounts"
    ]
  end

  @doc """
  Get closing questions by sales stage
  """
  def closing_questions(:qualification) do
    [
      "How many background checks do you currently do per month?",
      "What's your biggest pain point with your current process?",
      "What would solving this problem be worth to your organization?",
      "Who else would be involved in evaluating a solution like this?"
    ]
  end

  def closing_questions(:demo) do
    [
      "How does this compare to your current process?",
      "What would it mean to get these results in 4 hours vs 3 days?",
      "Which of our three products would have the biggest impact for you?",
      "What concerns do you have about implementing this?"
    ]
  end

  def closing_questions(:close) do
    [
      "Based on what you've seen, would you like to move forward with a pilot?",
      "Which pilot package makes the most sense for your needs?",
      "When would be the ideal time to start the pilot program?",
      "What do you need from me to get approval for the pilot?"
    ]
  end
end
