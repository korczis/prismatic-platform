defmodule IRPipeline.Examples.ExtendedInstructionsExample do
  @moduledoc """
  Comprehensive examples demonstrating the extended PVM instruction set.

  This module showcases all 22 new instructions added in Phase 7:
  - Category A: IO/Crawling (12 instructions)
  - Category B: Extraction/Parsing (10 instructions)

  ## Examples Included

  1. **Web Scraping Pipeline** - HTTP fetch + HTML parsing + entity extraction
  2. **Browser Automation** - Browser scripting + pagination + session management
  3. **API Integration** - Authentication + rate limiting + retry logic
  4. **Data Extraction** - PDF/CSV/XML parsing + OCR + validation
  5. **Real-time Communication** - WebSocket connections + message handling
  6. **File Processing** - Download + extraction + transformation + upload

  ## Usage

  ```elixir
  # Run all examples
  IRPipeline.Examples.ExtendedInstructionsExample.run_all()

  # Run specific example
  IRPipeline.Examples.ExtendedInstructionsExample.web_scraping_pipeline()
  ```
  """

  require Logger

  alias PVM.Instruction
  alias PVM.Program
  alias PVM.Runtime

  @doc """
  Runs all extended instruction examples in sequence.
  """
  def run_all do
    Logger.info("=== Running Extended Instructions Examples ===\n")

    examples = [
      {"Web Scraping Pipeline", &web_scraping_pipeline/0},
      {"Browser Automation", &browser_automation_example/0},
      {"API Integration with Rate Limiting", &api_integration_example/0},
      {"Multi-format Data Extraction", &data_extraction_example/0},
      {"WebSocket Real-time Communication", &websocket_example/0},
      {"File Download and Processing", &file_processing_example/0},
      {"Advanced Pagination", &pagination_example/0},
      {"Proxy Rotation Strategy", &proxy_rotation_example/0}
    ]

    Enum.each(examples, fn {name, fun} ->
      Logger.info("\n--- Example: #{name} ---")

      case fun.() do
        {:ok, result} ->
          Logger.info("✅ Success: #{inspect(result, limit: 3)}")

        {:error, reason} ->
          Logger.error("❌ Failed: #{inspect(reason)}")
      end

      Process.sleep(500)
    end)

    Logger.info("\n=== All Extended Instruction Examples Complete ===")
  end

  # ============================================================================
  # Example 1: Web Scraping Pipeline
  # ============================================================================

  @doc """
  Demonstrates complete web scraping workflow:
  - HTTP fetch with headers
  - HTML parsing and extraction
  - Entity normalization
  - Data validation

  **Instructions Used**: :http_fetch, :parse_html, :extract_pattern, :normalize_entity, :validate_format
  """
  def web_scraping_pipeline do
    Logger.info("Building web scraping pipeline...")

    instructions = [
      # Step 1: Fetch HTML page
      %Instruction{
        op: :http_fetch,
        args: [url: "https://example.com/news", method: "GET"],
        registers: %{output: :r0},
        metadata: %{timeout: 30_000, retries: 3}
      },

      # Step 2: Parse HTML and extract article titles
      %Instruction{
        op: :parse_html,
        args: [html: :r0, selector: "article h2.title"],
        registers: %{input: :r0, output: :r1},
        metadata: %{parser: "floki"}
      },

      # Step 3: Extract patterns (URLs, dates, authors)
      %Instruction{
        op: :extract_pattern,
        args: [
          text: :r1,
          patterns: [
            url: ~r/https?:\/\/[^\s]+/,
            date: ~r/\d{4}-\d{2}-\d{2}/,
            author: ~r/by\s+([A-Z][a-z]+\s+[A-Z][a-z]+)/
          ]
        ],
        registers: %{input: :r1, output: :r2},
        metadata: %{capture_groups: true}
      },

      # Step 4: Normalize entities (clean text, standardize formats)
      %Instruction{
        op: :normalize_entity,
        args: [data: :r2, entity_type: "article"],
        registers: %{input: :r2, output: :r3},
        metadata: %{
          rules: [
            trim_whitespace: true,
            lowercase_urls: false,
            standardize_dates: "ISO8601"
          ]
        }
      },

      # Step 5: Validate extracted data
      %Instruction{
        op: :validate_format,
        args: [data: :r3, format: "article_schema"],
        registers: %{input: :r3, output: :r4},
        metadata: %{strict: true, on_error: :reject}
      },

      # Step 6: Write output
      %Instruction{
        op: :write_output,
        args: [data: :r4, format: "json"],
        registers: %{input: :r4},
        metadata: %{output_key: "scraped_articles"}
      }
    ]

    program = %Program{
      id: "web-scraping-pipeline",
      instructions: instructions,
      metadata: %{
        description: "Extract and validate news articles from website",
        category: "web_scraping"
      }
    }

    Logger.info("Executing web scraping pipeline (#{length(instructions)} instructions)...")
    execute_example_program(program)
  end

  # ============================================================================
  # Example 2: Browser Automation
  # ============================================================================

  @doc """
  Demonstrates browser automation workflow:
  - Launch browser with configuration
  - Navigate and execute scripts
  - Handle pagination
  - Manage sessions

  **Instructions Used**: :browser_script, :pagination, :session_manage
  """
  def browser_automation_example do
    Logger.info("Building browser automation example...")

    instructions = [
      # Step 1: Initialize browser session
      %Instruction{
        op: :session_manage,
        args: [action: "create", session_type: "browser"],
        registers: %{output: :r0},
        metadata: %{
          browser: "chromium",
          headless: true,
          viewport: %{width: 1920, height: 1080}
        }
      },

      # Step 2: Execute browser script (navigate + extract)
      %Instruction{
        op: :browser_script,
        args: [
          session: :r0,
          script: """
          await page.goto('https://example.com/products');
          await page.waitForSelector('.product-card');
          return await page.$$eval('.product-card', cards =>
            cards.map(card => ({
              title: card.querySelector('h3').innerText,
              price: card.querySelector('.price').innerText,
              url: card.querySelector('a').href
            }))
          );
          """
        ],
        registers: %{input: :r0, output: :r1},
        metadata: %{language: "javascript", timeout: 60_000}
      },

      # Step 3: Handle pagination (click next, repeat)
      %Instruction{
        op: :pagination,
        args: [
          session: :r0,
          strategy: "next_button",
          selector: "button.next-page",
          max_pages: 5
        ],
        registers: %{input: :r0, accumulated: :r1, output: :r2},
        metadata: %{
          wait_between_pages: 2_000,
          detect_end: true,
          merge_results: true
        }
      },

      # Step 4: Close session
      %Instruction{
        op: :session_manage,
        args: [action: "destroy", session: :r0],
        registers: %{input: :r0},
        metadata: %{cleanup: true}
      },

      # Step 5: Write results
      %Instruction{
        op: :write_output,
        args: [data: :r2, format: "json"],
        registers: %{input: :r2},
        metadata: %{output_key: "products_scraped"}
      }
    ]

    program = %Program{
      id: "browser-automation",
      instructions: instructions,
      metadata: %{
        description: "Scrape products using browser automation with pagination",
        category: "browser_automation"
      }
    }

    Logger.info("Executing browser automation (#{length(instructions)} instructions)...")
    execute_example_program(program)
  end

  # ============================================================================
  # Example 3: API Integration with Rate Limiting
  # ============================================================================

  @doc """
  Demonstrates API integration with advanced features:
  - API authentication (OAuth2, API keys)
  - Rate limiting and quota management
  - Retry logic with exponential backoff
  - Timeout handling

  **Instructions Used**: :api_auth, :rate_limit, :http_fetch, :retry_logic, :timeout_handle
  """
  def api_integration_example do
    Logger.info("Building API integration with rate limiting...")

    instructions = [
      # Step 1: Authenticate with API
      %Instruction{
        op: :api_auth,
        args: [
          provider: "github",
          auth_type: "oauth2",
          credentials: %{
            client_id: "${GITHUB_CLIENT_ID}",
            client_secret: "${GITHUB_CLIENT_SECRET}"
          }
        ],
        registers: %{output: :r0},
        metadata: %{scope: ["repo", "user"], cache_token: true}
      },

      # Step 2: Configure rate limiter
      %Instruction{
        op: :rate_limit,
        args: [strategy: "token_bucket", rate: 100, per: 60_000],
        registers: %{output: :r1},
        metadata: %{
          burst: 10,
          wait_on_limit: true,
          provider_limits: %{github: %{core: 5000, search: 30}}
        }
      },

      # Step 3: Configure timeout handler
      %Instruction{
        op: :timeout_handle,
        args: [timeout_ms: 30_000, strategy: "exponential_backoff"],
        registers: %{output: :r2},
        metadata: %{
          initial_timeout: 5_000,
          max_timeout: 60_000,
          multiplier: 2.0
        }
      },

      # Step 4: Configure retry logic
      %Instruction{
        op: :retry_logic,
        args: [max_attempts: 3, backoff: "exponential"],
        registers: %{output: :r3},
        metadata: %{
          initial_delay: 1_000,
          max_delay: 30_000,
          jitter: true,
          retry_on: [500, 502, 503, 504, :timeout, :network_error]
        }
      },

      # Step 5: Fetch data with all protections
      %Instruction{
        op: :http_fetch,
        args: [
          url: "https://api.github.com/user/repos",
          method: "GET",
          headers: [{"Authorization", "Bearer ${r0.access_token}"}]
        ],
        registers: %{
          auth: :r0,
          rate_limiter: :r1,
          timeout: :r2,
          retry: :r3,
          output: :r4
        },
        metadata: %{
          use_rate_limiter: true,
          use_timeout: true,
          use_retry: true,
          cache_response: 300
        }
      },

      # Step 6: Transform JSON response
      %Instruction{
        op: :json_transform,
        args: [
          data: :r4,
          transform: %{
            "repositories" => "$.body[*].{name: name, stars: stargazers_count, url: html_url}"
          }
        ],
        registers: %{input: :r4, output: :r5},
        metadata: %{jmespath: true}
      },

      # Step 7: Write output
      %Instruction{
        op: :write_output,
        args: [data: :r5, format: "json"],
        registers: %{input: :r5},
        metadata: %{output_key: "github_repos"}
      }
    ]

    program = %Program{
      id: "api-integration-protected",
      instructions: instructions,
      metadata: %{
        description: "GitHub API integration with rate limiting, retries, and timeouts",
        category: "api_integration"
      }
    }

    Logger.info("Executing API integration (#{length(instructions)} instructions)...")
    execute_example_program(program)
  end

  # ============================================================================
  # Example 4: Multi-format Data Extraction
  # ============================================================================

  @doc """
  Demonstrates extraction from multiple file formats:
  - PDF text extraction
  - CSV parsing with schema
  - XML extraction with XPath
  - Image OCR
  - Schema validation

  **Instructions Used**: :pdf_extract, :csv_parse, :xml_extract, :image_ocr, :schema_validate
  """
  def data_extraction_example do
    Logger.info("Building multi-format data extraction...")

    instructions = [
      # Step 1: Extract text from PDF
      %Instruction{
        op: :pdf_extract,
        args: [file: "invoice.pdf", extract: ["text", "tables"]],
        registers: %{output: :r0},
        metadata: %{
          ocr_fallback: true,
          preserve_layout: true,
          extract_images: false
        }
      },

      # Step 2: Parse CSV data
      %Instruction{
        op: :csv_parse,
        args: [file: "transactions.csv", delimiter: ",", headers: true],
        registers: %{output: :r1},
        metadata: %{
          skip_empty: true,
          trim_whitespace: true,
          type_inference: true
        }
      },

      # Step 3: Extract from XML
      %Instruction{
        op: :xml_extract,
        args: [
          file: "data.xml",
          xpath: "//record[status='active']",
          namespaces: %{"ns" => "http://example.com/schema"}
        ],
        registers: %{output: :r2},
        metadata: %{parse_attributes: true, flatten: false}
      },

      # Step 4: OCR from image
      %Instruction{
        op: :image_ocr,
        args: [file: "receipt.jpg", engine: "tesseract"],
        registers: %{output: :r3},
        metadata: %{
          language: "eng",
          preprocessing: ["denoise", "deskew"],
          confidence_threshold: 0.8
        }
      },

      # Step 5: Combine all extracted data
      %Instruction{
        op: :transform,
        args: [
          inputs: [:r0, :r1, :r2, :r3],
          operation: "merge"
        ],
        registers: %{inputs: [:r0, :r1, :r2, :r3], output: :r4},
        metadata: %{merge_strategy: "deep"}
      },

      # Step 6: Validate against schema
      %Instruction{
        op: :schema_validate,
        args: [
          data: :r4,
          schema: "combined_extraction_schema",
          format: "json_schema"
        ],
        registers: %{input: :r4, output: :r5},
        metadata: %{
          strict: true,
          on_error: "report",
          validate_types: true,
          validate_constraints: true
        }
      },

      # Step 7: Write validated output
      %Instruction{
        op: :write_output,
        args: [data: :r5, format: "json"],
        registers: %{input: :r5},
        metadata: %{output_key: "extracted_data"}
      }
    ]

    program = %Program{
      id: "multi-format-extraction",
      instructions: instructions,
      metadata: %{
        description: "Extract and validate data from PDF, CSV, XML, and images",
        category: "data_extraction"
      }
    }

    Logger.info("Executing multi-format extraction (#{length(instructions)} instructions)...")
    execute_example_program(program)
  end

  # ============================================================================
  # Example 5: WebSocket Real-time Communication
  # ============================================================================

  @doc """
  Demonstrates WebSocket-based real-time communication:
  - WebSocket connection establishment
  - Message handling and transformation
  - Session management

  **Instructions Used**: :websocket_connect, :session_manage, :json_transform
  """
  def websocket_example do
    Logger.info("Building WebSocket communication example...")

    instructions = [
      # Step 1: Establish WebSocket connection
      %Instruction{
        op: :websocket_connect,
        args: [
          url: "wss://stream.example.com/updates",
          protocols: ["v1.api.example.com"]
        ],
        registers: %{output: :r0},
        metadata: %{
          headers: [{"Authorization", "Bearer ${API_TOKEN}"}],
          reconnect: true,
          reconnect_interval: 5_000,
          max_reconnects: 10,
          ping_interval: 30_000
        }
      },

      # Step 2: Create message handling session
      %Instruction{
        op: :session_manage,
        args: [action: "create", session_type: "message_processor"],
        registers: %{output: :r1},
        metadata: %{
          buffer_size: 1000,
          processing_mode: "async"
        }
      },

      # Step 3: Transform incoming messages (runs continuously)
      %Instruction{
        op: :json_transform,
        args: [
          data: "${r0.messages}",
          transform: %{
            "event_type" => "$.type",
            "timestamp" => "$.timestamp",
            "data" => "$.payload"
          }
        ],
        registers: %{input: :r0, session: :r1, output: :r2},
        metadata: %{
          continuous: true,
          batch_size: 100,
          flush_interval: 1_000
        }
      },

      # Step 4: Write transformed messages
      %Instruction{
        op: :write_output,
        args: [data: :r2, format: "stream"],
        registers: %{input: :r2},
        metadata: %{
          output_key: "websocket_events",
          mode: "append",
          flush_on_batch: true
        }
      }
    ]

    program = %Program{
      id: "websocket-communication",
      instructions: instructions,
      metadata: %{
        description: "Real-time WebSocket message processing and transformation",
        category: "real_time_communication",
        execution_mode: "continuous"
      }
    }

    Logger.info("Executing WebSocket communication (#{length(instructions)} instructions)...")
    execute_example_program(program)
  end

  # ============================================================================
  # Example 6: File Download and Processing
  # ============================================================================

  @doc """
  Demonstrates file download and upload workflow:
  - Download files with resume support
  - Process and transform data
  - Upload results to destination

  **Instructions Used**: :download_file, :upload_data, :transform
  """
  def file_processing_example do
    Logger.info("Building file download and processing example...")

    instructions = [
      # Step 1: Download large file with resume support
      %Instruction{
        op: :download_file,
        args: [
          url: "https://example.com/data/large_dataset.csv.gz",
          destination: "/tmp/dataset.csv.gz"
        ],
        registers: %{output: :r0},
        metadata: %{
          resume: true,
          verify_checksum: "sha256",
          expected_checksum: "abc123...",
          progress_callback: true,
          chunk_size: 1_048_576
        }
      },

      # Step 2: Decompress and parse
      %Instruction{
        op: :transform,
        args: [
          input: :r0,
          operations: [
            %{type: "decompress", format: "gzip"},
            %{type: "parse", format: "csv", headers: true}
          ]
        ],
        registers: %{input: :r0, output: :r1},
        metadata: %{streaming: true}
      },

      # Step 3: Filter and transform data
      %Instruction{
        op: :transform,
        args: [
          input: :r1,
          operation: "filter_map",
          filter: "$.status == 'active'",
          map: "$.{id: id, name: name, value: amount}"
        ],
        registers: %{input: :r1, output: :r2},
        metadata: %{parallel: true, batch_size: 10_000}
      },

      # Step 4: Upload processed data
      %Instruction{
        op: :upload_data,
        args: [
          data: :r2,
          destination: "s3://bucket/processed/dataset.json",
          format: "json"
        ],
        registers: %{input: :r2, output: :r3},
        metadata: %{
          compress: true,
          encryption: "AES256",
          metadata: %{source: "processing_pipeline", timestamp: "${NOW}"},
          multipart: true,
          part_size: 5_242_880
        }
      },

      # Step 5: Write completion status
      %Instruction{
        op: :write_output,
        args: [data: :r3, format: "json"],
        registers: %{input: :r3},
        metadata: %{output_key: "upload_status"}
      }
    ]

    program = %Program{
      id: "file-download-process-upload",
      instructions: instructions,
      metadata: %{
        description: "Download, process, and upload large dataset with verification",
        category: "file_processing"
      }
    }

    Logger.info("Executing file processing (#{length(instructions)} instructions)...")
    execute_example_program(program)
  end

  # ============================================================================
  # Example 7: Advanced Pagination
  # ============================================================================

  @doc """
  Demonstrates different pagination strategies:
  - Next button pagination
  - Infinite scroll
  - Page number-based
  - Cursor-based pagination

  **Instructions Used**: :pagination, :browser_script, :http_fetch
  """
  def pagination_example do
    Logger.info("Building advanced pagination example...")

    instructions = [
      # Strategy 1: Next button pagination
      %Instruction{
        op: :pagination,
        args: [
          strategy: "next_button",
          selector: "a.next-page",
          max_pages: 10
        ],
        registers: %{output: :r0},
        metadata: %{
          wait_between: 1_000,
          detect_end: true,
          stop_on_duplicate: true
        }
      },

      # Strategy 2: Infinite scroll (browser automation required)
      %Instruction{
        op: :browser_script,
        args: [
          script: """
          let items = [];
          while (items.length < 1000) {
            window.scrollTo(0, document.body.scrollHeight);
            await new Promise(r => setTimeout(r, 2000));
            const newItems = Array.from(document.querySelectorAll('.item'))
              .map(el => el.dataset.id);
            if (newItems.length === items.length) break;
            items = newItems;
          }
          return items;
          """
        ],
        registers: %{output: :r1},
        metadata: %{timeout: 300_000}
      },

      # Strategy 3: API pagination with cursor
      %Instruction{
        op: :http_fetch,
        args: [
          url: "https://api.example.com/items",
          method: "GET",
          pagination: %{
            type: "cursor",
            cursor_param: "next_cursor",
            extract_cursor: "$.meta.next_cursor",
            max_pages: 50
          }
        ],
        registers: %{output: :r2},
        metadata: %{
          rate_limit: %{requests: 100, per: 60_000},
          merge_results: true,
          result_path: "$.data"
        }
      },

      # Merge all paginated results
      %Instruction{
        op: :transform,
        args: [inputs: [:r0, :r1, :r2], operation: "concat"],
        registers: %{inputs: [:r0, :r1, :r2], output: :r3},
        metadata: %{deduplicate: true, dedupe_key: "id"}
      },

      # Write output
      %Instruction{
        op: :write_output,
        args: [data: :r3, format: "json"],
        registers: %{input: :r3},
        metadata: %{output_key: "paginated_results"}
      }
    ]

    program = %Program{
      id: "advanced-pagination",
      instructions: instructions,
      metadata: %{
        description: "Multiple pagination strategies (button, scroll, cursor)",
        category: "pagination"
      }
    }

    Logger.info("Executing pagination example (#{length(instructions)} instructions)...")
    execute_example_program(program)
  end

  # ============================================================================
  # Example 8: Proxy Rotation Strategy
  # ============================================================================

  @doc """
  Demonstrates proxy rotation for resilient scraping:
  - Automatic proxy rotation
  - Health checking
  - Failover strategy

  **Instructions Used**: :proxy_rotate, :http_fetch, :retry_logic
  """
  def proxy_rotation_example do
    Logger.info("Building proxy rotation example...")

    instructions = [
      # Step 1: Configure proxy rotation
      %Instruction{
        op: :proxy_rotate,
        args: [
          proxies: [
            "http://proxy1.example.com:8080",
            "http://proxy2.example.com:8080",
            "http://proxy3.example.com:8080",
            "socks5://proxy4.example.com:1080"
          ],
          strategy: "round_robin"
        ],
        registers: %{output: :r0},
        metadata: %{
          health_check: true,
          health_check_url: "https://httpbin.org/ip",
          health_check_interval: 60_000,
          remove_failing: true,
          failover_threshold: 3,
          authentication: %{
            username: "${PROXY_USER}",
            password: "${PROXY_PASS}"
          }
        }
      },

      # Step 2: Configure aggressive retry with proxy failover
      %Instruction{
        op: :retry_logic,
        args: [max_attempts: 5, backoff: "exponential"],
        registers: %{output: :r1},
        metadata: %{
          rotate_proxy_on_fail: true,
          retry_on: [403, 429, 503, :proxy_error, :timeout],
          jitter: true
        }
      },

      # Step 3: Fetch data with proxy rotation
      %Instruction{
        op: :http_fetch,
        args: [
          url: "https://example.com/protected-content",
          method: "GET"
        ],
        registers: %{proxy: :r0, retry: :r1, output: :r2},
        metadata: %{
          use_proxy: true,
          use_retry: true,
          verify_ssl: true,
          user_agent_rotation: true
        }
      },

      # Step 4: Write results with proxy metadata
      %Instruction{
        op: :write_output,
        args: [data: :r2, format: "json"],
        registers: %{input: :r2},
        metadata: %{
          output_key: "proxy_fetch_result",
          include_metadata: true
        }
      }
    ]

    program = %Program{
      id: "proxy-rotation-strategy",
      instructions: instructions,
      metadata: %{
        description: "Resilient scraping with proxy rotation and health checking",
        category: "proxy_management"
      }
    }

    Logger.info("Executing proxy rotation (#{length(instructions)} instructions)...")
    execute_example_program(program)
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp execute_example_program(program) do
    # Note: In real implementation, this would execute via PVM.Runtime
    # For examples, we simulate execution and return mock results

    Logger.info("Program: #{program.id}")
    Logger.info("Instructions: #{length(program.instructions)}")

    # Simulate validation
    validation_results =
      Enum.map(program.instructions, fn instr ->
        case Instruction.validate(instr) do
          :ok -> {:ok, instr.op}
          {:error, reason} -> {:error, {instr.op, reason}}
        end
      end)

    failed = Enum.filter(validation_results, &match?({:error, _}, &1))

    if Enum.empty?(failed) do
      Logger.info("✅ All #{length(program.instructions)} instructions validated successfully")

      # In real implementation:
      # PVM.Runtime.execute(program)

      {:ok,
       %{
         program_id: program.id,
         instructions_executed: length(program.instructions),
         status: "validated",
         note: "Example program - not executed in demo mode"
       }}
    else
      Logger.error("❌ Validation failed for #{length(failed)} instructions")
      Enum.each(failed, fn {:error, {op, reason}} ->
        Logger.error("  - #{op}: #{inspect(reason)}")
      end)

      {:error, {:validation_failed, failed}}
    end
  end
end
