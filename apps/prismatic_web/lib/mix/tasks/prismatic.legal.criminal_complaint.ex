defmodule Mix.Tasks.Prismatic.Legal.CriminalComplaint do
  @shortdoc "Generate criminal complaint templates according to Czech law"

  @moduledoc """
  Generate criminal complaint templates according to Czech Criminal Procedure Code.

  This Mix task provides access to the criminal complaint template generator
  from the command line interface.

  ## Usage

      # Generate basic criminal complaint template
      mix prismatic.legal.criminal_complaint
      
      # Generate cybercrime specific template
      mix prismatic.legal.criminal_complaint --type=cybercrime
      
      # Generate economic crime template
      mix prismatic.legal.criminal_complaint --type=economic
      
      # Generate HTML format
      mix prismatic.legal.criminal_complaint --format=html
      
      # Save to file
      mix prismatic.legal.criminal_complaint --output=complaint.txt
      
      # Specify different authority
      mix prismatic.legal.criminal_complaint --authority="Krajské ředitelství policie Praha"
      
      # Specify location
      mix prismatic.legal.criminal_complaint --location="Praha"

  ## Options

  - `--type` - Template type: `basic`, `cybercrime`, `economic` (default: basic)
  - `--format` - Output format: `text`, `html` (default: text)
  - `--output` - Output file path (default: prints to stdout)
  - `--authority` - Filing authority (default: "Policie České republiky")
  - `--location` - Filing location (default: "[Místo podání]")
  - `--validate` - Validate existing complaint file

  ## Examples

      # Generate cybercrime template and save to file
      mix prismatic.legal.criminal_complaint --type=cybercrime --output=cyber_complaint.txt
      
      # Generate HTML template for economic crime
      mix prismatic.legal.criminal_complaint --type=economic --format=html --output=economic_complaint.html
      
      # Validate existing complaint
      mix prismatic.legal.criminal_complaint --validate=my_complaint.txt
  """

  use Mix.Task

  alias PrismaticWeb.Contexts.CriminalComplaintTemplate

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    # Start the application to ensure modules are loaded
    Mix.Task.run("app.start")

    {options, _remaining, _invalid} =
      OptionParser.parse(args,
        switches: [
          type: :string,
          format: :string,
          output: :string,
          authority: :string,
          location: :string,
          validate: :string,
          help: :boolean
        ],
        aliases: [
          t: :type,
          f: :format,
          o: :output,
          a: :authority,
          l: :location,
          v: :validate,
          h: :help
        ]
      )

    options_map = Map.new(options)

    if Map.get(options_map, :help) do
      show_help()
    else
      process_command(options_map)
    end
  end

  defp process_command(options) do
    if Map.get(options, :validate) do
      validate_complaint_file(Map.get(options, :validate))
    else
      generate_template(options)
    end
  end

  # ARCHER SUPREME: Safe format whitelist (memory safety)
  @valid_formats %{"text" => :text, "json" => :json, "html" => :html, "markdown" => :markdown, "pdf" => :pdf}

  defp generate_template(options) do
    template_type = Map.get(options, :type) || "basic"
    format_string = Map.get(options, :format) || "text"
    format = Map.get(@valid_formats, format_string, :text)
    authority = Map.get(options, :authority) || "Policie České republiky"
    location = Map.get(options, :location) || "[Místo podání]"

    template_options = [
      authority: authority,
      location: location,
      format: format
    ]

    template =
      case template_type do
        "basic" ->
          CriminalComplaintTemplate.generate_template(template_options)

        "cybercrime" ->
          CriminalComplaintTemplate.generate_cybercrime_template(template_options)

        "economic" ->
          CriminalComplaintTemplate.generate_economic_crime_template(template_options)

        unknown ->
          Mix.shell().error("Unknown template type: #{unknown}")
          Mix.shell().error("Available types: basic, cybercrime, economic")
          System.halt(1)
      end

    output_template(template, options)
  end

  defp output_template(template, options) do
    case Map.get(options, :output) do
      nil ->
        # Print to stdout
        Mix.shell().info(template)

      output_file ->
        # Save to file
        case File.write(output_file, template) do
          :ok ->
            Mix.shell().info("✅ Template saved to: #{output_file}")
            Mix.shell().info("📄 Template type: #{Map.get(options, :type, "basic")}")
            Mix.shell().info("📝 Format: #{Map.get(options, :format, "text")}")

          {:error, reason} ->
            Mix.shell().error("❌ Failed to save template: #{reason}")
            System.halt(1)
        end
    end
  end

  defp validate_complaint_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        case CriminalComplaintTemplate.validate_complaint(content) do
          {:ok, []} ->
            Mix.shell().info("✅ Complaint file is valid and contains all required elements")
            Mix.shell().info("📄 File: #{file_path}")

          {:error, missing_elements} ->
            Mix.shell().error("❌ Complaint file is missing required elements:")

            Enum.each(missing_elements, fn element ->
              Mix.shell().error("  - #{element}")
            end)

            Mix.shell().error("📄 File: #{file_path}")
            System.halt(1)
        end

      {:error, reason} ->
        Mix.shell().error("❌ Failed to read file: #{reason}")
        System.halt(1)
    end
  end

  defp show_help do
    Mix.shell().info("""
    Criminal Complaint Template Generator
    =====================================

    Generate structured templates for criminal complaints according to 
    Czech Criminal Procedure Code (Act No. 141/1961 Coll.).

    USAGE:
        mix prismatic.legal.criminal_complaint [OPTIONS]

    TEMPLATE TYPES:
        basic      - Standard criminal complaint template
        cybercrime - Specialized template for computer crimes
        economic   - Specialized template for economic crimes

    OPTIONS:
        --type, -t        Template type (basic|cybercrime|economic)
        --format, -f      Output format (text|html)
        --output, -o      Output file path
        --authority, -a   Filing authority name
        --location, -l    Filing location
        --validate, -v    Validate existing complaint file
        --help, -h        Show this help message

    EXAMPLES:
        # Generate basic template
        mix prismatic.legal.criminal_complaint
        
        # Generate cybercrime template in HTML format
        mix prismatic.legal.criminal_complaint -t cybercrime -f html -o cyber.html
        
        # Generate economic crime template with custom authority
        mix prismatic.legal.criminal_complaint -t economic -a "Policie ČR Praha"
        
        # Validate existing complaint
        mix prismatic.legal.criminal_complaint -v my_complaint.txt

    LEGAL FRAMEWORK:
        Based on Czech Criminal Procedure Code:
        - Section 158: Criminal proceedings initiation
        - Section 160: Filing criminal complaints  
        - Section 163: Content requirements

    IMPORTANT:
        - This is a general template requiring case-specific customization
        - Legal consultation recommended for complex cases
        - Intentionally false information may be criminally punishable
        - Template based on legal framework as of 2024
    """)
  end
end
