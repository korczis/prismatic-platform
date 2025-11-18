defmodule PrismaticWeb.CustomerDiscovery.TemplateManager do
  @moduledoc """
  Manages email and LinkedIn message templates for customer discovery outreach.

  Provides template loading, variable substitution, and template validation
  for multi-segment outreach campaigns.

  ## Supported Templates

  ### Email Templates
  - `email_law_enforcement` - Law enforcement agencies outreach
  - `email_corporate` - Corporate intelligence teams
  - `email_private_investigation` - Private investigation firms
  - `email_legal_professionals` - Legal firms and compliance
  - `email_journalists` - Investigative journalists
  - `email_generic` - General professional outreach

  ### LinkedIn Templates
  - `linkedin_law_enforcement` - LinkedIn connection + message for LEOs
  - `linkedin_corporate` - Corporate decision-makers
  - `linkedin_private_investigation` - PI firms
  - `linkedin_generic` - General professional connection

  ## Template Variables

  All templates support these variables:
  - `{name}` - Full prospect name
  - `{first_name}` - First name extracted from full name
  - `{company}` - Company name
  - `{segment}` - Customer segment
  - `{platform_url}` - Prismatic platform URL

  ## Examples

      iex> TemplateManager.get_template("email_law_enforcement")
      {:ok, %{subject: "...", html_body: "...", text_body: "..."}}

      iex> TemplateManager.render_template("email_law_enforcement", prospect)
      {:ok, %{subject: "...", html_body: "...", text_body: "..."}}

  """

  alias PrismaticWeb.CustomerDiscovery.Prospect

  require Logger

  @platform_url System.get_env("APP_URL") || "https://app.prismatic.com"

  # Email template definitions
  @email_templates %{
    "email_law_enforcement" => %{
      subject: "Intelligence Platform for Law Enforcement - {company}",
      category: :email,
      segment: "law_enforcement"
    },
    "email_corporate" => %{
      subject: "Advanced Due Diligence & Intelligence Platform",
      category: :email,
      segment: "corporate"
    },
    "email_private_investigation" => %{
      subject: "Professional Investigation Intelligence Tools",
      category: :email,
      segment: "investigators"
    },
    "email_legal_professionals" => %{
      subject: "Legal Intelligence & Compliance Platform",
      category: :email,
      segment: "legal_professionals"
    },
    "email_journalists" => %{
      subject: "Investigative Research Platform for Journalists",
      category: :email,
      segment: "journalists"
    },
    "email_generic" => %{
      subject: "Prismatic Intelligence Platform",
      category: :email,
      segment: "other"
    }
  }

  # LinkedIn template definitions
  @linkedin_templates %{
    "linkedin_law_enforcement" => %{
      connection_message: "Hi {first_name}, I'd like to connect to discuss intelligence tools for law enforcement.",
      follow_up_message: "Thanks for connecting! I wanted to share information about Prismatic Platform...",
      category: :linkedin,
      segment: "law_enforcement"
    },
    "linkedin_corporate" => %{
      connection_message: "Hi {first_name}, I'd like to connect regarding corporate intelligence solutions.",
      follow_up_message: "Thanks for connecting! Prismatic Platform provides advanced due diligence...",
      category: :linkedin,
      segment: "corporate"
    },
    "linkedin_generic" => %{
      connection_message: "Hi {first_name}, I'd like to connect with you on LinkedIn.",
      follow_up_message: "Thanks for connecting! I wanted to share information about our platform...",
      category: :linkedin,
      segment: "other"
    }
  }

  @doc """
  Gets the raw template definition for a template ID.

  ## Parameters

    - `template_id` - String template identifier

  ## Returns

    - `{:ok, template_map}` - Template found
    - `{:error, :template_not_found}` - Template ID doesn't exist

  ## Examples

      iex> get_template("email_law_enforcement")
      {:ok, %{subject: "...", category: :email, segment: "law_enforcement"}}

  """
  @spec get_template(term()) :: {:ok, term()} | {:error, term()}
  def get_template(template_id) when is_binary(template_id) do
    case Map.get(@email_templates, template_id) || Map.get(@linkedin_templates, template_id) do
      nil ->
        Logger.warning("Template not found",
          template_id: template_id,
          available_templates: list_template_ids()
        )

        {:error, :template_not_found}

      template ->
        {:ok, template}
    end
  end

  @doc """
  Renders a template with prospect data, replacing all variables.

  ## Parameters

    - `template_id` - Template identifier
    - `prospect` - %Prospect{} struct with data

  ## Returns

    - `{:ok, rendered_template}` - Successfully rendered
    - `{:error, reason}` - Template not found or rendering failed

  ## Examples

      iex> render_template("email_law_enforcement", prospect)
      {:ok, %{subject: "Intelligence Platform for Law Enforcement - ACME PD", html_body: "...", text_body: "..."}}

  """
  @spec render_template(term(), term()) :: term()
  def render_template(template_id, %Prospect{} = prospect) do
    case get_template(template_id) do
      {:ok, template} ->
        variables = build_variables(prospect)

        rendered =
          case template.category do
            :email ->
              render_email_template(template_id, template, variables)

            :linkedin ->
              render_linkedin_template(template, variables)
          end

        Logger.info("Template rendered successfully",
          template_id: template_id,
          prospect_id: prospect.id,
          prospect_name: prospect.name
        )

        {:ok, rendered}

      {:error, reason} = error ->
        Logger.error("Failed to render template",
          template_id: template_id,
          prospect_id: prospect.id,
          reason: reason
        )

        error
    end
  end

  @doc """
  Returns list of all available template IDs.

  ## Returns

    List of template ID strings

  ## Examples

      iex> list_template_ids()
      ["email_law_enforcement", "email_corporate", ..., "linkedin_law_enforcement", ...]

  """
  @spec list_template_ids() :: list()
  def list_template_ids do
    Map.keys(@email_templates) ++ Map.keys(@linkedin_templates)
  end

  @doc """
  Returns templates matching a specific segment.

  ## Parameters

    - `segment` - Prospect segment (e.g., "law_enforcement")

  ## Returns

    List of template IDs for the segment

  ## Examples

      iex> templates_for_segment("law_enforcement")
      ["email_law_enforcement", "linkedin_law_enforcement"]

  """
  @spec templates_for_segment(term()) :: term()
  def templates_for_segment(segment) when is_binary(segment) do
    all_templates = Map.merge(@email_templates, @linkedin_templates)

    all_templates
    |> Enum.filter(fn {_id, template} -> template.segment == segment end)
    |> Enum.map(fn {id, _template} -> id end)
  end

  @doc """
  Validates that a template ID exists and is appropriate for the prospect segment.

  ## Parameters

    - `template_id` - Template identifier
    - `prospect` - %Prospect{} struct

  ## Returns

    - `:ok` - Template valid for prospect
    - `{:error, :template_not_found}` - Template doesn't exist
    - `{:error, :segment_mismatch}` - Template doesn't match prospect segment

  """
  @spec validate_template(term(), term()) :: :ok | {:error, term()}
  def validate_template(template_id, %Prospect{} = prospect) do
    case get_template(template_id) do
      {:error, :template_not_found} = error ->
        error

      {:ok, template} ->
        if template.segment == prospect.segment or template.segment == "other" do
          :ok
        else
          Logger.warning("Template segment mismatch",
            template_id: template_id,
            template_segment: template.segment,
            prospect_segment: prospect.segment,
            prospect_id: prospect.id
          )

          {:error, :segment_mismatch}
        end
    end
  end

  # Private Functions

  defp build_variables(%Prospect{} = prospect) do
    %{
      name: prospect.name || "",
      first_name: extract_first_name(prospect.name),
      company: prospect.company || "",
      segment: prospect.segment || "",
      platform_url: @platform_url
    }
  end

  defp extract_first_name(nil), do: "there"
  defp extract_first_name(""), do: "there"

  defp extract_first_name(full_name) do
    full_name
    |> String.split(" ", parts: 2)
    |> List.first()
    |> String.trim()
  end

  defp render_email_template(template_id, template, variables) do
    # Load HTML and text body from built-in templates
    {html_body, text_body} = load_email_body(template_id, variables)

    %{
      subject: substitute_variables(template.subject, variables),
      html_body: html_body,
      text_body: text_body
    }
  end

  defp render_linkedin_template(template, variables) do
    %{
      connection_message: substitute_variables(template.connection_message, variables),
      follow_up_message: substitute_variables(template.follow_up_message, variables)
    }
  end

  defp substitute_variables(text, variables) do
    Enum.reduce(variables, text, fn {key, value}, acc ->
      String.replace(acc, "{#{key}}", to_string(value))
    end)
  end

  defp load_email_body("email_law_enforcement", vars) do
    html = """
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="utf-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>Prismatic Platform for Law Enforcement</title>
      <style>
        body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; line-height: 1.6; color: #333; margin: 0; padding: 0; background-color: #f4f4f4; }
        .container { max-width: 600px; margin: 0 auto; background-color: #ffffff; }
        .header { background: linear-gradient(135deg, #1e40af 0%, #3b82f6 100%); padding: 40px 20px; text-align: center; }
        .header h1 { color: #ffffff; margin: 0; font-size: 28px; font-weight: 600; }
        .content { padding: 40px 30px; }
        .highlight-box { background-color: #eff6ff; border-left: 4px solid #3b82f6; padding: 20px; margin: 20px 0; }
        .cta-button { display: inline-block; background: linear-gradient(135deg, #1e40af 0%, #3b82f6 100%); color: #ffffff; padding: 15px 40px; text-decoration: none; border-radius: 5px; font-weight: 600; margin: 20px 0; }
        .feature { margin: 15px 0; padding-left: 30px; position: relative; }
        .feature:before { content: "✓"; position: absolute; left: 0; color: #3b82f6; font-weight: bold; font-size: 20px; }
        .footer { background-color: #f8f9fa; padding: 30px; text-align: center; color: #666; font-size: 14px; }
      </style>
    </head>
    <body>
      <div class="container">
        <div class="header">
          <h1>Intelligence Platform for Law Enforcement</h1>
        </div>
        <div class="content">
          <p>Hello #{vars.first_name},</p>

          <p>I'm reaching out because Prismatic Platform is transforming how law enforcement agencies conduct intelligence gathering and investigations.</p>

          <div class="highlight-box">
            <p style="margin: 0 0 10px 0; font-weight: 600;">Built for Law Enforcement Professionals</p>
            <p style="margin: 10px 0 0 0; color: #1f2937;">Real-time intelligence from 27,000+ Czech legal and business sources, with advanced link analysis and automated monitoring.</p>
          </div>

          <div class="features">
            <p style="font-weight: 600; margin-bottom: 15px;">Key Capabilities:</p>
            <div class="feature">Czech Legal System Integration (27K+ sources)</div>
            <div class="feature">Real-time Court Document Monitoring</div>
            <div class="feature">Link Analysis & Network Mapping</div>
            <div class="feature">Automated Intelligence Alerts</div>
            <div class="feature">Multi-Source Investigation Dashboard</div>
            <div class="feature">Triple-Verified Intelligence Reports</div>
          </div>

          <div style="text-align: center;">
            <a href="#{vars.platform_url}/demo?segment=law_enforcement" class="cta-button">Schedule a Demo</a>
          </div>

          <p>Our platform is already supporting law enforcement agencies with:</p>
          <ul>
            <li>Comprehensive subject background checks</li>
            <li>Corporate ownership and financial intelligence</li>
            <li>Legal proceedings tracking and alerts</li>
            <li>Network analysis and relationship mapping</li>
          </ul>

          <p>Would you be interested in a brief 15-minute demo to see how Prismatic can enhance your intelligence capabilities?</p>

          <p style="margin-top: 30px;">
            Best regards,<br>
            <strong>Prismatic Intelligence Team</strong>
          </p>
        </div>
        <div class="footer">
          <p>Prismatic Platform - Law Enforcement Intelligence Solutions</p>
          <p><a href="#{vars.platform_url}">Visit Platform</a> | <a href="#{vars.platform_url}/contact">Contact Us</a></p>
        </div>
      </div>
    </body>
    </html>
    """

    text = """
    PRISMATIC PLATFORM FOR LAW ENFORCEMENT

    Hello #{vars.first_name},

    I'm reaching out because Prismatic Platform is transforming how law enforcement
    agencies conduct intelligence gathering and investigations.

    BUILT FOR LAW ENFORCEMENT PROFESSIONALS
    Real-time intelligence from 27,000+ Czech legal and business sources, with
    advanced link analysis and automated monitoring.

    KEY CAPABILITIES:
    - Czech Legal System Integration (27K+ sources)
    - Real-time Court Document Monitoring
    - Link Analysis & Network Mapping
    - Automated Intelligence Alerts
    - Multi-Source Investigation Dashboard
    - Triple-Verified Intelligence Reports

    Our platform is already supporting law enforcement agencies with:
    - Comprehensive subject background checks
    - Corporate ownership and financial intelligence
    - Legal proceedings tracking and alerts
    - Network analysis and relationship mapping

    Would you be interested in a brief 15-minute demo to see how Prismatic can
    enhance your intelligence capabilities?

    SCHEDULE A DEMO
    #{vars.platform_url}/demo?segment=law_enforcement

    Best regards,
    Prismatic Intelligence Team

    ---
    Prismatic Platform - Law Enforcement Intelligence Solutions
    #{vars.platform_url}
    """

    {html, text}
  end

  defp load_email_body("email_corporate", vars) do
    html = """
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="utf-8">
      <title>Advanced Due Diligence & Intelligence Platform</title>
      <style>
        body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; line-height: 1.6; color: #333; margin: 0; padding: 0; background-color: #f4f4f4; }
        .container { max-width: 600px; margin: 0 auto; background-color: #ffffff; }
        .header { background: linear-gradient(135deg, #059669 0%, #10b981 100%); padding: 40px 20px; text-align: center; }
        .header h1 { color: #ffffff; margin: 0; font-size: 28px; font-weight: 600; }
        .content { padding: 40px 30px; }
        .highlight-box { background-color: #ecfdf5; border-left: 4px solid #10b981; padding: 20px; margin: 20px 0; }
        .cta-button { display: inline-block; background: linear-gradient(135deg, #059669 0%, #10b981 100%); color: #ffffff; padding: 15px 40px; text-decoration: none; border-radius: 5px; font-weight: 600; margin: 20px 0; }
        .feature { margin: 15px 0; padding-left: 30px; position: relative; }
        .feature:before { content: "✓"; position: absolute; left: 0; color: #10b981; font-weight: bold; font-size: 20px; }
        .footer { background-color: #f8f9fa; padding: 30px; text-align: center; color: #666; font-size: 14px; }
      </style>
    </head>
    <body>
      <div class="container">
        <div class="header">
          <h1>Advanced Due Diligence & Intelligence Platform</h1>
        </div>
        <div class="content">
          <p>Hello #{vars.first_name},</p>

          <p>I wanted to reach out to #{vars.company} regarding Prismatic Platform's advanced due diligence and corporate intelligence capabilities.</p>

          <div class="highlight-box">
            <p style="margin: 0 0 10px 0; font-weight: 600;">Enterprise-Grade Intelligence</p>
            <p style="margin: 10px 0 0 0; color: #1f2937;">Comprehensive corporate intelligence, ownership mapping, and risk assessment from 27,000+ authoritative sources.</p>
          </div>

          <div class="features">
            <p style="font-weight: 600; margin-bottom: 15px;">Corporate Intelligence Features:</p>
            <div class="feature">Ultimate Beneficial Ownership (UBO) Mapping</div>
            <div class="feature">Corporate Structure Visualization</div>
            <div class="feature">Legal Proceedings & Litigation History</div>
            <div class="feature">Financial Health Monitoring</div>
            <div class="feature">Automated Risk Alerts</div>
            <div class="feature">Multi-Jurisdiction Coverage</div>
          </div>

          <div style="text-align: center;">
            <a href="#{vars.platform_url}/demo?segment=corporate" class="cta-button">Request a Demo</a>
          </div>

          <p>Prismatic Platform helps corporate teams with:</p>
          <ul>
            <li>Pre-acquisition due diligence</li>
            <li>Vendor and partner risk assessment</li>
            <li>Compliance and regulatory monitoring</li>
            <li>Competitive intelligence</li>
          </ul>

          <p>Would you be available for a 20-minute demo to explore how Prismatic can streamline your due diligence process?</p>

          <p style="margin-top: 30px;">
            Best regards,<br>
            <strong>Prismatic Corporate Solutions Team</strong>
          </p>
        </div>
        <div class="footer">
          <p>Prismatic Platform - Corporate Intelligence & Due Diligence</p>
          <p><a href="#{vars.platform_url}">Visit Platform</a> | <a href="#{vars.platform_url}/contact">Contact Us</a></p>
        </div>
      </div>
    </body>
    </html>
    """

    text = """
    ADVANCED DUE DILIGENCE & INTELLIGENCE PLATFORM

    Hello #{vars.first_name},

    I wanted to reach out to #{vars.company} regarding Prismatic Platform's advanced
    due diligence and corporate intelligence capabilities.

    ENTERPRISE-GRADE INTELLIGENCE
    Comprehensive corporate intelligence, ownership mapping, and risk assessment
    from 27,000+ authoritative sources.

    CORPORATE INTELLIGENCE FEATURES:
    - Ultimate Beneficial Ownership (UBO) Mapping
    - Corporate Structure Visualization
    - Legal Proceedings & Litigation History
    - Financial Health Monitoring
    - Automated Risk Alerts
    - Multi-Jurisdiction Coverage

    Prismatic Platform helps corporate teams with:
    - Pre-acquisition due diligence
    - Vendor and partner risk assessment
    - Compliance and regulatory monitoring
    - Competitive intelligence

    Would you be available for a 20-minute demo to explore how Prismatic can
    streamline your due diligence process?

    REQUEST A DEMO
    #{vars.platform_url}/demo?segment=corporate

    Best regards,
    Prismatic Corporate Solutions Team

    ---
    Prismatic Platform - Corporate Intelligence & Due Diligence
    #{vars.platform_url}
    """

    {html, text}
  end

  defp load_email_body("email_private_investigation", vars) do
    html = """
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="utf-8">
      <title>Professional Investigation Intelligence Tools</title>
      <style>
        body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; line-height: 1.6; color: #333; margin: 0; padding: 0; background-color: #f4f4f4; }
        .container { max-width: 600px; margin: 0 auto; background-color: #ffffff; }
        .header { background: linear-gradient(135deg, #7c3aed 0%, #a78bfa 100%); padding: 40px 20px; text-align: center; }
        .header h1 { color: #ffffff; margin: 0; font-size: 28px; font-weight: 600; }
        .content { padding: 40px 30px; }
        .highlight-box { background-color: #f5f3ff; border-left: 4px solid #7c3aed; padding: 20px; margin: 20px 0; }
        .cta-button { display: inline-block; background: linear-gradient(135deg, #7c3aed 0%, #a78bfa 100%); color: #ffffff; padding: 15px 40px; text-decoration: none; border-radius: 5px; font-weight: 600; margin: 20px 0; }
        .feature { margin: 15px 0; padding-left: 30px; position: relative; }
        .feature:before { content: "✓"; position: absolute; left: 0; color: #7c3aed; font-weight: bold; font-size: 20px; }
        .footer { background-color: #f8f9fa; padding: 30px; text-align: center; color: #666; font-size: 14px; }
      </style>
    </head>
    <body>
      <div class="container">
        <div class="header">
          <h1>Professional Investigation Intelligence Tools</h1>
        </div>
        <div class="content">
          <p>Hello #{vars.first_name},</p>

          <p>As a professional investigator, you know the value of comprehensive, reliable intelligence. Prismatic Platform provides the tools to accelerate your investigations.</p>

          <div class="highlight-box">
            <p style="margin: 0 0 10px 0; font-weight: 600;">Built for Professional Investigators</p>
            <p style="margin: 10px 0 0 0; color: #1f2937;">Access 27,000+ legal, business, and public record sources through a single powerful interface.</p>
          </div>

          <div class="features">
            <p style="font-weight: 600; margin-bottom: 15px;">Investigation Tools:</p>
            <div class="feature">Multi-Source Background Checks</div>
            <div class="feature">Corporate Ownership Tracing</div>
            <div class="feature">Court Records & Legal History</div>
            <div class="feature">Asset Discovery & Mapping</div>
            <div class="feature">Relationship Network Analysis</div>
            <div class="feature">Automated Monitoring & Alerts</div>
          </div>

          <div style="text-align: center;">
            <a href="#{vars.platform_url}/demo?segment=investigators" class="cta-button">See Platform Demo</a>
          </div>

          <p>Prismatic Platform accelerates investigations by:</p>
          <ul>
            <li>Consolidating multiple data sources into one platform</li>
            <li>Automating routine research and monitoring</li>
            <li>Visualizing complex relationships and networks</li>
            <li>Providing triple-verified intelligence reports</li>
          </ul>

          <p>Would you like to see how Prismatic can save you hours on your next investigation?</p>

          <p style="margin-top: 30px;">
            Best regards,<br>
            <strong>Prismatic Investigation Solutions Team</strong>
          </p>
        </div>
        <div class="footer">
          <p>Prismatic Platform - Professional Investigation Intelligence</p>
          <p><a href="#{vars.platform_url}">Visit Platform</a> | <a href="#{vars.platform_url}/contact">Contact Us</a></p>
        </div>
      </div>
    </body>
    </html>
    """

    text = """
    PROFESSIONAL INVESTIGATION INTELLIGENCE TOOLS

    Hello #{vars.first_name},

    As a professional investigator, you know the value of comprehensive, reliable
    intelligence. Prismatic Platform provides the tools to accelerate your investigations.

    BUILT FOR PROFESSIONAL INVESTIGATORS
    Access 27,000+ legal, business, and public record sources through a single
    powerful interface.

    INVESTIGATION TOOLS:
    - Multi-Source Background Checks
    - Corporate Ownership Tracing
    - Court Records & Legal History
    - Asset Discovery & Mapping
    - Relationship Network Analysis
    - Automated Monitoring & Alerts

    Prismatic Platform accelerates investigations by:
    - Consolidating multiple data sources into one platform
    - Automating routine research and monitoring
    - Visualizing complex relationships and networks
    - Providing triple-verified intelligence reports

    Would you like to see how Prismatic can save you hours on your next investigation?

    SEE PLATFORM DEMO
    #{vars.platform_url}/demo?segment=investigators

    Best regards,
    Prismatic Investigation Solutions Team

    ---
    Prismatic Platform - Professional Investigation Intelligence
    #{vars.platform_url}
    """

    {html, text}
  end

  defp load_email_body(_template_id, vars) do
    # Generic fallback template
    html = """
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="utf-8">
      <title>Prismatic Intelligence Platform</title>
      <style>
        body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; line-height: 1.6; color: #333; margin: 0; padding: 0; background-color: #f4f4f4; }
        .container { max-width: 600px; margin: 0 auto; background-color: #ffffff; }
        .header { background: linear-gradient(135deg, #6366f1 0%, #8b5cf6 100%); padding: 40px 20px; text-align: center; }
        .header h1 { color: #ffffff; margin: 0; font-size: 28px; font-weight: 600; }
        .content { padding: 40px 30px; }
        .cta-button { display: inline-block; background: linear-gradient(135deg, #6366f1 0%, #8b5cf6 100%); color: #ffffff; padding: 15px 40px; text-decoration: none; border-radius: 5px; font-weight: 600; margin: 20px 0; }
        .footer { background-color: #f8f9fa; padding: 30px; text-align: center; color: #666; font-size: 14px; }
      </style>
    </head>
    <body>
      <div class="container">
        <div class="header">
          <h1>Prismatic Intelligence Platform</h1>
        </div>
        <div class="content">
          <p>Hello #{vars.first_name},</p>
          <p>I wanted to introduce you to Prismatic Platform's advanced intelligence and investigation capabilities.</p>
          <div style="text-align: center;">
            <a href="#{vars.platform_url}/demo" class="cta-button">Learn More</a>
          </div>
          <p style="margin-top: 30px;">Best regards,<br><strong>Prismatic Team</strong></p>
        </div>
        <div class="footer">
          <p>Prismatic Platform - Intelligence Solutions</p>
        </div>
      </div>
    </body>
    </html>
    """

    text = """
    PRISMATIC INTELLIGENCE PLATFORM

    Hello #{vars.first_name},

    I wanted to introduce you to Prismatic Platform's advanced intelligence and
    investigation capabilities.

    LEARN MORE
    #{vars.platform_url}/demo

    Best regards,
    Prismatic Team
    """

    {html, text}
  end
end
