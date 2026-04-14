# OSINT Network Benchmarks
#
# Comprehensive benchmark suite for PrismaticOsintNetwork following 3NL approach.
# Run with: mix run bench/osint_network_bench.exs
#
# 3NL Layers:
# - L1 (Logic): Pure function benchmarks, IP/DNS calculations
# - L2 (Neural): Pattern matching, fingerprinting heuristics
# - L3 (Linguistic): Header parsing, protocol message parsing

defmodule OsintNetworkBench do
  @moduledoc """
  Benchee benchmark suite for PrismaticOsintNetwork.

  Covers:
  1. Domain analysis
  2. IP lookup and geolocation
  3. DNS query processing
  4. SSL certificate parsing
  5. Subdomain enumeration
  6. Port scanning simulation
  7. Service fingerprinting
  8. Cloud detection
  9. Security header analysis
  10. Network topology mapping
  """

  # ===========================================================================
  # Test Data Generators
  # ===========================================================================

  defp generate_domain do
    prefixes = ["www", "api", "mail", "cdn", "app", "dev", "staging", "admin"]
    tlds = [".com", ".org", ".net", ".io", ".cz", ".eu"]
    words = ["example", "acme", "test", "demo", "company", "tech", "cloud", "secure"]

    prefix = Enum.random(prefixes ++ [""])
    word = Enum.random(words)
    tld = Enum.random(tlds)

    if prefix == "" do
      "#{word}#{tld}"
    else
      "#{prefix}.#{word}#{tld}"
    end
  end

  defp generate_ip do
    "#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
  end

  defp generate_ipv6 do
    parts =
      1..8
      |> Enum.map(fn _ ->
        :rand.uniform(65_535) |> Integer.to_string(16) |> String.pad_leading(4, "0")
      end)

    Enum.join(parts, ":")
  end

  defp generate_dns_records(domain, count) do
    record_types = ["A", "AAAA", "MX", "NS", "TXT", "CNAME", "SOA", "PTR"]

    1..count
    |> Enum.map(fn i ->
      type = Enum.random(record_types)

      %{
        name: domain,
        type: type,
        ttl: Enum.random([300, 600, 1800, 3600, 86_400]),
        value:
          case type do
            "A" -> generate_ip()
            "AAAA" -> generate_ipv6()
            "MX" -> "#{:rand.uniform(50)} mail#{i}.#{domain}"
            "NS" -> "ns#{i}.#{domain}"
            "TXT" -> "v=spf1 include:_spf.google.com ~all"
            "CNAME" -> "alias#{i}.#{domain}"
            "SOA" -> "ns1.#{domain} admin.#{domain} #{:rand.uniform(1_000_000_000)} 3600 600 604800 86400"
            "PTR" -> "#{domain}"
            _ -> "value-#{i}"
          end,
        source: Enum.random(["authoritative", "cached", "recursive"])
      }
    end)
  end

  defp generate_ssl_certificate(domain) do
    %{
      subject: %{
        common_name: domain,
        organization: "ACME Corp",
        country: "US",
        state: "California",
        locality: "San Francisco"
      },
      issuer: %{
        common_name: Enum.random(["Let's Encrypt Authority X3", "DigiCert SHA2", "Comodo RSA"]),
        organization: Enum.random(["Let's Encrypt", "DigiCert Inc", "Comodo CA"])
      },
      serial_number: :crypto.strong_rand_bytes(16) |> Base.encode16(),
      not_before: Date.add(Date.utc_today(), -:rand.uniform(365)),
      not_after: Date.add(Date.utc_today(), :rand.uniform(365) + 30),
      san: ["#{domain}", "www.#{domain}", "api.#{domain}", "*.#{domain}"],
      signature_algorithm: Enum.random(["sha256WithRSAEncryption", "sha384WithRSAEncryption"]),
      key_size: Enum.random([2048, 4096]),
      fingerprints: %{
        sha1: :crypto.strong_rand_bytes(20) |> Base.encode16(),
        sha256: :crypto.strong_rand_bytes(32) |> Base.encode16()
      },
      extensions: %{
        key_usage: ["Digital Signature", "Key Encipherment"],
        extended_key_usage: ["TLS Web Server Authentication", "TLS Web Client Authentication"],
        certificate_transparency: true
      }
    }
  end

  defp generate_subdomains(base_domain, count) do
    prefixes = [
      "www",
      "mail",
      "ftp",
      "api",
      "app",
      "dev",
      "staging",
      "test",
      "admin",
      "portal",
      "vpn",
      "remote",
      "cdn",
      "static",
      "assets",
      "images",
      "files",
      "blog",
      "shop",
      "store",
      "support",
      "help",
      "docs",
      "wiki",
      "git",
      "jenkins",
      "ci",
      "deploy",
      "monitor",
      "status",
      "metrics",
      "grafana"
    ]

    1..count
    |> Enum.map(fn i ->
      prefix = Enum.at(prefixes, rem(i, length(prefixes)))
      "#{prefix}.#{base_domain}"
    end)
    |> Enum.uniq()
  end

  defp generate_port_scan_result(host) do
    common_ports = [21, 22, 25, 53, 80, 110, 143, 443, 445, 993, 995, 3306, 3389, 5432, 8080]

    open_ports =
      common_ports
      |> Enum.filter(fn _ -> :rand.uniform() > 0.7 end)
      |> Enum.map(fn port ->
        %{
          port: port,
          state: :open,
          protocol: :tcp,
          service: identify_service(port),
          version: generate_version(port),
          banner: generate_banner(port)
        }
      end)

    %{
      host: host,
      ip_address: generate_ip(),
      ports: open_ports,
      scan_time: DateTime.utc_now() |> DateTime.truncate(:second),
      scan_type: :tcp
    }
  end

  defp identify_service(port) do
    case port do
      21 -> "FTP"
      22 -> "SSH"
      25 -> "SMTP"
      53 -> "DNS"
      80 -> "HTTP"
      110 -> "POP3"
      143 -> "IMAP"
      443 -> "HTTPS"
      445 -> "SMB"
      993 -> "IMAPS"
      995 -> "POP3S"
      3306 -> "MySQL"
      3389 -> "RDP"
      5432 -> "PostgreSQL"
      8080 -> "HTTP-Proxy"
      _ -> "Unknown"
    end
  end

  defp generate_version(port) do
    case port do
      22 -> "OpenSSH_8.#{:rand.uniform(9)}"
      80 -> Enum.random(["nginx/1.24.0", "Apache/2.4.57", ""])
      443 -> Enum.random(["nginx/1.24.0", "Apache/2.4.57", ""])
      3306 -> "MySQL 8.0.#{:rand.uniform(35)}"
      5432 -> "PostgreSQL 15.#{:rand.uniform(5)}"
      _ -> nil
    end
  end

  defp generate_banner(port) do
    case port do
      22 -> "SSH-2.0-OpenSSH_8.#{:rand.uniform(9)} Ubuntu-3ubuntu0.4"
      25 -> "220 mail.example.com ESMTP Postfix"
      21 -> "220 FTP server ready"
      _ -> nil
    end
  end

  defp generate_http_headers do
    %{
      "server" => Enum.random(["nginx/1.24.0", "Apache/2.4.57", "cloudflare", "AmazonS3"]),
      "content-type" => "text/html; charset=utf-8",
      "x-powered-by" => Enum.random(["PHP/8.2", "Express", "ASP.NET", nil]),
      "strict-transport-security" => Enum.random(["max-age=31536000; includeSubDomains", nil]),
      "content-security-policy" => Enum.random(["default-src 'self'", nil]),
      "x-frame-options" => Enum.random(["DENY", "SAMEORIGIN", nil]),
      "x-content-type-options" => Enum.random(["nosniff", nil]),
      "x-xss-protection" => Enum.random(["1; mode=block", nil]),
      "referrer-policy" => Enum.random(["strict-origin-when-cross-origin", nil]),
      "cf-ray" => if(:rand.uniform() > 0.7, do: "#{:rand.uniform(1_000_000)}-IAD"),
      "x-amz-cf-id" => if(:rand.uniform() > 0.8, do: Base.encode64(:crypto.strong_rand_bytes(24)))
    }
    |> Enum.reject(fn {_, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp generate_cloud_asset(hostname) do
    providers = [:aws, :azure, :gcp, :cloudflare, :digitalocean]
    provider = Enum.random(providers)

    services =
      case provider do
        :aws -> ["S3 Storage", "CloudFront CDN", "EC2", "Lambda", "API Gateway"]
        :azure -> ["Blob Storage", "App Service", "VM", "Functions"]
        :gcp -> ["Cloud Storage", "Cloud Run", "Compute Engine", "App Engine"]
        :cloudflare -> ["CDN", "Workers", "Pages"]
        :digitalocean -> ["Droplet", "Spaces", "App Platform"]
      end

    regions =
      case provider do
        :aws -> ["us-east-1", "us-west-2", "eu-west-1", "ap-northeast-1"]
        :azure -> ["eastus", "westeurope", "southeastasia"]
        :gcp -> ["us-central1", "europe-west1", "asia-east1"]
        _ -> [nil]
      end

    %{
      hostname: hostname,
      provider: provider,
      service: Enum.random(services),
      region: Enum.random(regions),
      ip_address: generate_ip(),
      metadata: %{
        discovered_at: DateTime.utc_now() |> DateTime.truncate(:second),
        discovery_method: :dns_pattern
      }
    }
  end

  # ===========================================================================
  # Suite 1: Domain Analysis Benchmarks
  # ===========================================================================

  def run_domain_analysis_benchmarks do
    IO.puts("\n=== Suite 1: Domain Analysis Benchmarks ===\n")

    single_domain = "example.com"
    batch_domains = 1..100 |> Enum.map(fn _ -> generate_domain() end)

    Benchee.run(
      %{
        "prismatic_osint_network/Domain.parse/parts" => fn ->
          Enum.map(batch_domains, fn domain ->
            parts = String.split(domain, ".")

            %{
              subdomain: if(length(parts) > 2, do: Enum.at(parts, 0)),
              name: Enum.at(parts, -2),
              tld: Enum.at(parts, -1)
            }
          end)
        end,
        "prismatic_osint_network/Domain.extract/base_domain" => fn ->
          Enum.map(batch_domains, fn domain ->
            parts = String.split(domain, ".")
            Enum.take(parts, -2) |> Enum.join(".")
          end)
        end,
        "prismatic_osint_network/Domain.validate/format" => fn ->
          Enum.map(batch_domains, fn domain ->
            Regex.match?(~r/^(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,}$/i, domain)
          end)
        end,
        "prismatic_osint_network/Domain.normalize/domain" => fn ->
          Enum.map(batch_domains, fn domain ->
            domain
            |> String.downcase()
            |> String.trim()
            |> String.replace_prefix("www.", "")
          end)
        end,
        "prismatic_osint_network/Domain.calculate/similarity_score" => fn ->
          reference = single_domain

          Enum.map(batch_domains, fn domain ->
            # Simple Levenshtein-like comparison
            ref_chars = MapSet.new(String.graphemes(reference))
            dom_chars = MapSet.new(String.graphemes(domain))
            intersection = MapSet.intersection(ref_chars, dom_chars)
            union = MapSet.union(ref_chars, dom_chars)
            MapSet.size(intersection) / max(MapSet.size(union), 1)
          end)
        end,
        "prismatic_osint_network/Domain.detect/typosquatting" => fn ->
          target = single_domain
          target_chars = String.graphemes(target)

          Enum.map(batch_domains, fn domain ->
            domain_chars = String.graphemes(domain)
            distance = String.jaro_distance(target, domain)
            %{domain: domain, distance: distance, suspicious: distance > 0.8 and distance < 1.0}
          end)
        end,
        "prismatic_osint_network/Domain.identify/purpose" => fn ->
          Enum.map(batch_domains, fn domain ->
            cond do
              String.starts_with?(domain, "api.") -> :api
              String.starts_with?(domain, "mail.") -> :mail
              String.starts_with?(domain, "www.") -> :web
              String.starts_with?(domain, "cdn.") -> :cdn
              String.starts_with?(domain, "dev.") or String.starts_with?(domain, "staging.") -> :development
              true -> :unknown
            end
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 2: IP Lookup Benchmarks
  # ===========================================================================

  def run_ip_lookup_benchmarks do
    IO.puts("\n=== Suite 2: IP Lookup Benchmarks ===\n")

    single_ip = generate_ip()
    batch_ips = 1..100 |> Enum.map(fn _ -> generate_ip() end)
    ipv6 = generate_ipv6()

    # Simulated IP ranges for cloud providers
    cloud_ranges = %{
      aws: ["52.0.0.0/8", "54.0.0.0/8", "18.0.0.0/8"],
      azure: ["13.0.0.0/8", "20.0.0.0/8", "40.0.0.0/8"],
      gcp: ["34.0.0.0/8", "35.0.0.0/8"]
    }

    Benchee.run(
      %{
        "prismatic_osint_network/IP.parse/ipv4" => fn ->
          Enum.map(batch_ips, fn ip ->
            parts =
              String.split(ip, ".")
              |> Enum.map(&String.to_integer/1)

            List.to_tuple(parts)
          end)
        end,
        "prismatic_osint_network/IP.validate/ipv4" => fn ->
          Enum.map(batch_ips, fn ip ->
            parts = String.split(ip, ".")

            length(parts) == 4 and
              Enum.all?(parts, fn p ->
                case Integer.parse(p) do
                  {n, ""} -> n >= 0 and n <= 255
                  _ -> false
                end
              end)
          end)
        end,
        "prismatic_osint_network/IP.parse/ipv6" => fn ->
          parts = String.split(ipv6, ":")
          Enum.map(parts, fn p -> String.to_integer(p, 16) end)
        end,
        "prismatic_osint_network/IP.convert/to_integer" => fn ->
          Enum.map(batch_ips, fn ip ->
            ip
            |> String.split(".")
            |> Enum.map(&String.to_integer/1)
            |> Enum.reduce(0, fn octet, acc -> acc * 256 + octet end)
          end)
        end,
        "prismatic_osint_network/IP.check/private_ip" => fn ->
          Enum.map(batch_ips, fn ip ->
            [a, b | _] = String.split(ip, ".") |> Enum.map(&String.to_integer/1)

            cond do
              a == 10 -> true
              a == 172 and b >= 16 and b <= 31 -> true
              a == 192 and b == 168 -> true
              true -> false
            end
          end)
        end,
        "prismatic_osint_network/IP.match/cidr" => fn ->
          ip = single_ip

          ip_int =
            ip
            |> String.split(".")
            |> Enum.map(&String.to_integer/1)
            |> Enum.reduce(0, fn o, acc -> acc * 256 + o end)

          cloud_ranges
          |> Enum.flat_map(fn {provider, ranges} ->
            Enum.map(ranges, fn cidr ->
              [network, bits] = String.split(cidr, "/")

              network_int =
                network
                |> String.split(".")
                |> Enum.map(&String.to_integer/1)
                |> Enum.reduce(0, fn o, acc -> acc * 256 + o end)

              mask = (1 <<< 32) - (1 <<< (32 - String.to_integer(bits)))
              match = (ip_int &&& mask) == (network_int &&& mask)
              {provider, cidr, match}
            end)
          end)
        end,
        "prismatic_osint_network/IP.classify/batch" => fn ->
          Enum.map(batch_ips, fn ip ->
            [a | _] = String.split(ip, ".") |> Enum.map(&String.to_integer/1)

            cond do
              a >= 1 and a <= 126 -> :class_a
              a >= 128 and a <= 191 -> :class_b
              a >= 192 and a <= 223 -> :class_c
              a >= 224 and a <= 239 -> :multicast
              true -> :reserved
            end
          end)
        end,
        "prismatic_osint_network/IP.format/reverse_dns" => fn ->
          Enum.map(batch_ips, fn ip ->
            ip
            |> String.split(".")
            |> Enum.reverse()
            |> Enum.join(".")
            |> Kernel.<>(".in-addr.arpa")
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 3: DNS Query Benchmarks
  # ===========================================================================

  def run_dns_query_benchmarks do
    IO.puts("\n=== Suite 3: DNS Query Benchmarks ===\n")

    domain = "example.com"
    small_records = generate_dns_records(domain, 10)
    large_records = generate_dns_records(domain, 200)

    Benchee.run(
      %{
        "prismatic_osint_network/DNS.parse/response" => fn ->
          Enum.map(large_records, fn record ->
            %{
              name: record.name,
              type: record.type,
              value: record.value,
              ttl: record.ttl
            }
          end)
        end,
        "prismatic_osint_network/DNS.filter/by_record_type" => fn ->
          types = ["A", "AAAA", "MX", "NS"]

          Enum.map(types, fn type ->
            {type, Enum.filter(large_records, &(&1.type == type))}
          end)
          |> Map.new()
        end,
        "prismatic_osint_network/DNS.group/by_type" => fn ->
          Enum.group_by(large_records, & &1.type)
        end,
        "prismatic_osint_network/DNS.parse/mx_priority" => fn ->
          large_records
          |> Enum.filter(&(&1.type == "MX"))
          |> Enum.map(fn record ->
            case Regex.run(~r/^(\d+)\s+(.+)$/, record.value) do
              [_, priority, host] -> {String.to_integer(priority), host}
              _ -> {99, record.value}
            end
          end)
          |> Enum.sort_by(fn {priority, _} -> priority end)
        end,
        "prismatic_osint_network/DNS.extract/nameservers" => fn ->
          large_records
          |> Enum.filter(&(&1.type == "NS"))
          |> Enum.map(& &1.value)
          |> Enum.uniq()
        end,
        "prismatic_osint_network/DNS.calculate/avg_ttl" => fn ->
          ttls = Enum.map(large_records, & &1.ttl)
          Enum.sum(ttls) / length(ttls)
        end,
        "prismatic_osint_network/DNS.detect/mail_configuration" => fn ->
          mx_records = Enum.filter(large_records, &(&1.type == "MX"))
          txt_records = Enum.filter(large_records, &(&1.type == "TXT"))

          %{
            has_mx: not Enum.empty?(mx_records),
            mx_count: length(mx_records),
            has_spf: Enum.any?(txt_records, fn r -> String.contains?(r.value, "v=spf1") end),
            has_dkim: Enum.any?(txt_records, fn r -> String.contains?(r.value, "v=DKIM1") end),
            has_dmarc: Enum.any?(txt_records, fn r -> String.contains?(r.value, "v=DMARC1") end)
          }
        end,
        "prismatic_osint_network/DNS.classify/record_freshness" => fn ->
          Enum.map(large_records, fn record ->
            cond do
              record.ttl < 300 -> :very_fresh
              record.ttl < 3600 -> :fresh
              record.ttl < 86_400 -> :normal
              true -> :stale
            end
          end)
          |> Enum.frequencies()
        end,
        "prismatic_osint_network/DNS.build/zone_summary" => fn ->
          large_records
          |> Enum.group_by(& &1.type)
          |> Map.new(fn {type, records} ->
            {type,
             %{
               count: length(records),
               avg_ttl: Enum.sum(Enum.map(records, & &1.ttl)) / length(records),
               unique_values: length(Enum.uniq_by(records, & &1.value))
             }}
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 4: SSL Certificate Parsing Benchmarks
  # ===========================================================================

  def run_ssl_cert_benchmarks do
    IO.puts("\n=== Suite 4: SSL Certificate Parsing Benchmarks ===\n")

    domain = "example.com"
    single_cert = generate_ssl_certificate(domain)
    batch_certs = 1..50 |> Enum.map(fn _ -> generate_ssl_certificate(generate_domain()) end)

    Benchee.run(
      %{
        "prismatic_osint_network/SSL.parse/certificate_subject" => fn ->
          %{
            cn: single_cert.subject.common_name,
            org: single_cert.subject.organization,
            country: single_cert.subject.country
          }
        end,
        "prismatic_osint_network/SSL.extract/san_domains" => fn ->
          single_cert.san
          |> Enum.map(&String.replace(&1, "*.", ""))
          |> Enum.uniq()
        end,
        "prismatic_osint_network/SSL.check/certificate_validity" => fn ->
          today = Date.utc_today()

          Enum.map(batch_certs, fn cert ->
            %{
              valid: Date.compare(today, cert.not_before) != :lt and Date.compare(today, cert.not_after) != :gt,
              days_until_expiry: Date.diff(cert.not_after, today),
              expired: Date.after?(today, cert.not_after)
            }
          end)
        end,
        "prismatic_osint_network/SSL.identify/expiring_certs" => fn ->
          today = Date.utc_today()

          batch_certs
          |> Enum.filter(fn cert ->
            days = Date.diff(cert.not_after, today)
            days > 0 and days <= 30
          end)
        end,
        "prismatic_osint_network/SSL.group/by_issuer" => fn ->
          Enum.group_by(batch_certs, fn cert -> cert.issuer.common_name end)
        end,
        "prismatic_osint_network/SSL.detect/wildcard_certs" => fn ->
          Enum.filter(batch_certs, fn cert ->
            String.starts_with?(cert.subject.common_name, "*.") or
              Enum.any?(cert.san, &String.starts_with?(&1, "*."))
          end)
        end,
        "prismatic_osint_network/SSL.calculate/key_strength_distribution" => fn ->
          batch_certs
          |> Enum.group_by(& &1.key_size)
          |> Map.new(fn {size, certs} -> {size, length(certs)} end)
        end,
        "prismatic_osint_network/SSL.extract/certificate_chain_info" => fn ->
          Enum.map(batch_certs, fn cert ->
            %{
              subject: cert.subject.common_name,
              issuer: cert.issuer.common_name,
              self_signed: cert.subject.common_name == cert.issuer.common_name,
              has_ct: cert.extensions.certificate_transparency
            }
          end)
        end,
        "prismatic_osint_network/SSL.aggregate/cert_stats" => fn ->
          today = Date.utc_today()

          batch_certs
          |> Enum.reduce(
            %{
              total: 0,
              valid: 0,
              expired: 0,
              expiring_soon: 0,
              wildcard: 0
            },
            fn cert, acc ->
              days_left = Date.diff(cert.not_after, today)
              is_wildcard = String.starts_with?(cert.subject.common_name, "*.")

              %{
                total: acc.total + 1,
                valid: acc.valid + if(days_left > 0, do: 1, else: 0),
                expired: acc.expired + if(days_left <= 0, do: 1, else: 0),
                expiring_soon: acc.expiring_soon + if(days_left > 0 and days_left <= 30, do: 1, else: 0),
                wildcard: acc.wildcard + if(is_wildcard, do: 1, else: 0)
              }
            end
          )
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 5: Subdomain Enumeration Benchmarks
  # ===========================================================================

  def run_subdomain_enumeration_benchmarks do
    IO.puts("\n=== Suite 5: Subdomain Enumeration Benchmarks ===\n")

    base_domain = "example.com"
    small_subdomain_list = generate_subdomains(base_domain, 50)
    large_subdomain_list = generate_subdomains(base_domain, 500)

    wordlist = [
      "www",
      "mail",
      "ftp",
      "api",
      "app",
      "dev",
      "staging",
      "test",
      "admin",
      "portal",
      "vpn",
      "remote",
      "cdn",
      "static",
      "assets",
      "images",
      "files"
    ]

    Benchee.run(
      %{
        "prismatic_osint_network/Subdomain.generate/candidates" => fn ->
          Enum.map(wordlist, fn prefix -> "#{prefix}.#{base_domain}" end)
        end,
        "prismatic_osint_network/Subdomain.deduplicate/list" => fn ->
          Enum.uniq(large_subdomain_list)
        end,
        "prismatic_osint_network/Subdomain.sort/list" => fn ->
          Enum.sort(large_subdomain_list)
        end,
        "prismatic_osint_network/Subdomain.filter/by_prefix" => fn ->
          Enum.filter(large_subdomain_list, &String.starts_with?(&1, "api."))
        end,
        "prismatic_osint_network/Subdomain.group/by_first_label" => fn ->
          Enum.group_by(large_subdomain_list, fn subdomain ->
            subdomain |> String.split(".") |> List.first()
          end)
        end,
        "prismatic_osint_network/Subdomain.extract/unique_prefixes" => fn ->
          large_subdomain_list
          |> Enum.map(fn subdomain ->
            subdomain
            |> String.replace_suffix(".#{base_domain}", "")
            |> String.split(".")
            |> List.first()
          end)
          |> Enum.uniq()
        end,
        "prismatic_osint_network/Subdomain.analyze/depth" => fn ->
          Enum.map(large_subdomain_list, fn subdomain ->
            depth = length(String.split(subdomain, ".")) - 2
            {subdomain, depth}
          end)
          |> Enum.group_by(fn {_, depth} -> depth end)
        end,
        "prismatic_osint_network/Subdomain.match/wildcard_pattern" => fn ->
          pattern = ~r/^[a-z0-9-]+\.#{Regex.escape(base_domain)}$/
          Enum.filter(large_subdomain_list, &Regex.match?(pattern, &1))
        end,
        "prismatic_osint_network/Subdomain.validate/batch" => fn ->
          Enum.map(large_subdomain_list, fn subdomain ->
            %{
              subdomain: subdomain,
              valid_format: Regex.match?(~r/^[a-z0-9.-]+$/, subdomain),
              ends_with_base: String.ends_with?(subdomain, base_domain)
            }
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 6: Port Scanning Simulation Benchmarks
  # ===========================================================================

  def run_port_scanning_benchmarks do
    IO.puts("\n=== Suite 6: Port Scanning Benchmarks ===\n")

    single_result = generate_port_scan_result("example.com")
    batch_results = 1..20 |> Enum.map(fn _ -> generate_port_scan_result(generate_domain()) end)

    common_ports = [21, 22, 25, 53, 80, 110, 143, 443, 445, 993, 995, 3306, 3389, 5432, 8080, 8443]
    full_port_range = 1..65_535 |> Enum.take(1000)

    Benchee.run(
      %{
        "prismatic_osint_network/PortScan.parse/scan_result" => fn ->
          single_result.ports
          |> Enum.map(fn port ->
            %{
              port: port.port,
              service: port.service,
              open: port.state == :open
            }
          end)
        end,
        "prismatic_osint_network/PortScan.filter/open_ports" => fn ->
          Enum.flat_map(batch_results, fn result ->
            Enum.filter(result.ports, &(&1.state == :open))
          end)
        end,
        "prismatic_osint_network/PortScan.group/by_service" => fn ->
          batch_results
          |> Enum.flat_map(& &1.ports)
          |> Enum.group_by(& &1.service)
        end,
        "prismatic_osint_network/PortScan.identify/vulnerable_services" => fn ->
          vulnerable_services = ["FTP", "Telnet", "RDP", "SMB"]

          batch_results
          |> Enum.flat_map(fn result ->
            Enum.filter(result.ports, fn port ->
              port.service in vulnerable_services
            end)
            |> Enum.map(fn port -> {result.host, port} end)
          end)
        end,
        "prismatic_osint_network/PortScan.summarize/port_state" => fn ->
          batch_results
          |> Map.new(fn result ->
            {result.host,
             %{
               open: Enum.count(result.ports, &(&1.state == :open)),
               closed: Enum.count(result.ports, &(&1.state == :closed)),
               filtered: Enum.count(result.ports, &(&1.state == :filtered))
             }}
          end)
        end,
        "prismatic_osint_network/PortScan.check/common_ports" => fn ->
          Enum.map(common_ports, fn port ->
            {port,
             Enum.any?(batch_results, fn result ->
               Enum.any?(result.ports, fn p -> p.port == port and p.state == :open end)
             end)}
          end)
          |> Map.new()
        end,
        "prismatic_osint_network/PortScan.generate/port_range" => fn ->
          Enum.map(full_port_range, fn port ->
            %{port: port, protocol: :tcp}
          end)
        end,
        "prismatic_osint_network/PortScan.extract/banners" => fn ->
          batch_results
          |> Enum.flat_map(& &1.ports)
          |> Enum.filter(&(&1.banner != nil))
          |> Enum.map(fn port -> {port.port, port.banner} end)
        end,
        "prismatic_osint_network/PortScan.aggregate/scan_metrics" => fn ->
          batch_results
          |> Enum.reduce(
            %{
              hosts_scanned: 0,
              total_ports: 0,
              open_ports: 0,
              services_found: MapSet.new()
            },
            fn result, acc ->
              open = Enum.count(result.ports, &(&1.state == :open))
              services = Enum.map(result.ports, & &1.service) |> MapSet.new()

              %{
                hosts_scanned: acc.hosts_scanned + 1,
                total_ports: acc.total_ports + length(result.ports),
                open_ports: acc.open_ports + open,
                services_found: MapSet.union(acc.services_found, services)
              }
            end
          )
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 7: Service Fingerprinting Benchmarks
  # ===========================================================================

  def run_fingerprinting_benchmarks do
    IO.puts("\n=== Suite 7: Service Fingerprinting Benchmarks ===\n")

    banners = [
      "SSH-2.0-OpenSSH_8.9 Ubuntu-3ubuntu0.4",
      "220 mail.example.com ESMTP Postfix",
      "HTTP/1.1 200 OK\r\nServer: nginx/1.24.0",
      "220 FTP server ready",
      "MySQL 8.0.35-0ubuntu0.22.04.1"
    ]

    server_headers = [
      "nginx/1.24.0",
      "Apache/2.4.57 (Ubuntu)",
      "Microsoft-IIS/10.0",
      "cloudflare",
      "AmazonS3",
      "gunicorn/20.1.0",
      "Cowboy"
    ]

    Benchee.run(
      %{
        "prismatic_osint_network/Fingerprint.parse/ssh_banner" => fn ->
          banner = "SSH-2.0-OpenSSH_8.9 Ubuntu-3ubuntu0.4"

          case Regex.run(~r/SSH-(\d+\.\d+)-(.+)/, banner) do
            [_, version, software] -> %{protocol: version, software: software}
            _ -> nil
          end
        end,
        "prismatic_osint_network/Fingerprint.extract/version_from_header" => fn ->
          Enum.map(server_headers, fn header ->
            case Regex.run(~r/^([^\/]+)\/?([\d.]+)?/, header) do
              [_, software, version] -> {software, version}
              [_, software] -> {software, nil}
              _ -> {header, nil}
            end
          end)
        end,
        "prismatic_osint_network/Fingerprint.identify/web_server" => fn ->
          Enum.map(server_headers, fn header ->
            cond do
              String.contains?(header, "nginx") -> :nginx
              String.contains?(header, "Apache") -> :apache
              String.contains?(header, "IIS") -> :iis
              String.contains?(header, "cloudflare") -> :cloudflare
              String.contains?(header, "AmazonS3") -> :aws_s3
              String.contains?(header, "gunicorn") -> :gunicorn
              String.contains?(header, "Cowboy") -> :cowboy
              true -> :unknown
            end
          end)
        end,
        "prismatic_osint_network/Fingerprint.detect/technology_stack" => fn ->
          technologies = %{
            web_server: nil,
            framework: nil,
            language: nil,
            cdn: nil
          }

          headers = generate_http_headers()

          server = Map.get(headers, "server", "")
          powered_by = Map.get(headers, "x-powered-by", "")

          %{
            technologies
            | web_server:
                cond do
                  String.contains?(server, "nginx") -> :nginx
                  String.contains?(server, "Apache") -> :apache
                  true -> nil
                end,
              language:
                cond do
                  String.contains?(powered_by, "PHP") -> :php
                  String.contains?(powered_by, "Express") -> :nodejs
                  String.contains?(powered_by, "ASP.NET") -> :dotnet
                  true -> nil
                end,
              cdn:
                cond do
                  String.contains?(server, "cloudflare") -> :cloudflare
                  Map.has_key?(headers, "cf-ray") -> :cloudflare
                  Map.has_key?(headers, "x-amz-cf-id") -> :cloudfront
                  true -> nil
                end
          }
        end,
        "prismatic_osint_network/Fingerprint.parse/multiple_banners" => fn ->
          Enum.map(banners, fn banner ->
            cond do
              String.starts_with?(banner, "SSH-") ->
                {:ssh, Regex.run(~r/OpenSSH[_\s]*([\d.]+)/, banner)}

              String.starts_with?(banner, "220") ->
                {:smtp, banner}

              String.starts_with?(banner, "HTTP/") ->
                {:http, banner}

              String.contains?(banner, "MySQL") ->
                {:mysql, Regex.run(~r/MySQL\s*([\d.]+)/, banner)}

              true ->
                {:unknown, banner}
            end
          end)
        end,
        "prismatic_osint_network/Fingerprint.calculate/confidence_score" => fn ->
          Enum.map(server_headers, fn header ->
            score =
              cond do
                # Has version
                Regex.match?(~r/\/\d+\.\d+/, header) -> 0.9
                String.contains?(header, "/") -> 0.7
                true -> 0.5
              end

            {header, score}
          end)
        end,
        "prismatic_osint_network/Fingerprint.fingerprint/batch" => fn ->
          scan_results = 1..10 |> Enum.map(fn _ -> generate_port_scan_result(generate_domain()) end)

          Enum.flat_map(scan_results, fn result ->
            Enum.map(result.ports, fn port ->
              %{
                host: result.host,
                port: port.port,
                service: port.service,
                version: port.version,
                has_banner: port.banner != nil
              }
            end)
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 8: Cloud Detection Benchmarks
  # ===========================================================================

  def run_cloud_detection_benchmarks do
    IO.puts("\n=== Suite 8: Cloud Detection Benchmarks ===\n")

    cloud_domains = [
      "bucket.s3.amazonaws.com",
      "myapp.azurewebsites.net",
      "project.appspot.com",
      "example.cloudflare.com",
      "app.ondigitalocean.app",
      "lambda.eu-west-1.amazonaws.com",
      "storage.blob.core.windows.net"
    ]

    batch_assets = 1..50 |> Enum.map(fn _ -> generate_cloud_asset(generate_domain()) end)

    cloud_patterns = %{
      aws: [~r/\.amazonaws\.com$/, ~r/\.aws\.amazon\.com$/],
      azure: [~r/\.azurewebsites\.net$/, ~r/\.blob\.core\.windows\.net$/],
      gcp: [~r/\.appspot\.com$/, ~r/\.googleapis\.com$/],
      cloudflare: [~r/\.cloudflare\.com$/]
    }

    Benchee.run(
      %{
        "prismatic_osint_network/Cloud.detect/provider" => fn ->
          Enum.map(cloud_domains, fn domain ->
            provider =
              cloud_patterns
              |> Enum.find(fn {_, patterns} ->
                Enum.any?(patterns, &Regex.match?(&1, domain))
              end)

            case provider do
              {name, _} -> {domain, name}
              nil -> {domain, :unknown}
            end
          end)
        end,
        "prismatic_osint_network/Cloud.extract/aws_region" => fn ->
          domains = [
            "ec2.us-east-1.amazonaws.com",
            "s3.eu-west-2.amazonaws.com",
            "lambda.ap-northeast-1.amazonaws.com"
          ]

          Enum.map(domains, fn domain ->
            case Regex.run(~r/([a-z]{2}-[a-z]+-\d+)/, domain) do
              [_, region] -> {domain, region}
              _ -> {domain, nil}
            end
          end)
        end,
        "prismatic_osint_network/Cloud.group/assets_by_provider" => fn ->
          Enum.group_by(batch_assets, & &1.provider)
        end,
        "prismatic_osint_network/Cloud.identify/service_type" => fn ->
          Enum.map(cloud_domains, fn domain ->
            service =
              cond do
                String.contains?(domain, "s3") -> :storage
                String.contains?(domain, "blob") -> :storage
                String.contains?(domain, "lambda") -> :compute
                String.contains?(domain, "azurewebsites") -> :web_app
                String.contains?(domain, "appspot") -> :app_engine
                String.contains?(domain, "cloudfront") -> :cdn
                true -> :other
              end

            {domain, service}
          end)
        end,
        "prismatic_osint_network/Cloud.calculate/provider_distribution" => fn ->
          batch_assets
          |> Enum.frequencies_by(& &1.provider)
        end,
        "prismatic_osint_network/Cloud.detect/storage_buckets" => fn ->
          Enum.filter(cloud_domains, fn domain ->
            String.contains?(domain, "s3") or
              String.contains?(domain, "blob") or
              String.contains?(domain, "storage")
          end)
        end,
        "prismatic_osint_network/Cloud.generate/bucket_permutations" => fn ->
          base = "mycompany"
          suffixes = ["backup", "dev", "staging", "prod", "public", "private", "assets"]

          Enum.flat_map(suffixes, fn suffix ->
            [
              "#{base}-#{suffix}",
              "#{suffix}-#{base}",
              "#{base}#{suffix}"
            ]
          end)
        end,
        "prismatic_osint_network/Cloud.summarize/assets" => fn ->
          batch_assets
          |> Enum.reduce(
            %{
              total: 0,
              by_provider: %{},
              by_service: %{},
              regions: MapSet.new()
            },
            fn asset, acc ->
              %{
                total: acc.total + 1,
                by_provider: Map.update(acc.by_provider, asset.provider, 1, &(&1 + 1)),
                by_service: Map.update(acc.by_service, asset.service, 1, &(&1 + 1)),
                regions: if(asset.region, do: MapSet.put(acc.regions, asset.region), else: acc.regions)
              }
            end
          )
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 9: Security Header Analysis Benchmarks
  # ===========================================================================

  def run_security_header_benchmarks do
    IO.puts("\n=== Suite 9: Security Header Analysis Benchmarks ===\n")

    batch_headers = 1..50 |> Enum.map(fn _ -> generate_http_headers() end)

    security_headers = [
      "strict-transport-security",
      "content-security-policy",
      "x-frame-options",
      "x-content-type-options",
      "x-xss-protection",
      "referrer-policy",
      "permissions-policy"
    ]

    Benchee.run(
      %{
        "prismatic_osint_network/SecurityHeaders.check/presence" => fn ->
          Enum.map(batch_headers, fn headers ->
            Enum.map(security_headers, fn header ->
              {header, Map.has_key?(headers, header)}
            end)
            |> Map.new()
          end)
        end,
        "prismatic_osint_network/SecurityHeaders.calculate/score" => fn ->
          Enum.map(batch_headers, fn headers ->
            present = Enum.count(security_headers, &Map.has_key?(headers, &1))
            (present / length(security_headers) * 100) |> round()
          end)
        end,
        "prismatic_osint_network/SecurityHeaders.parse/hsts" => fn ->
          Enum.map(batch_headers, fn headers ->
            case Map.get(headers, "strict-transport-security") do
              nil ->
                nil

              hsts ->
                %{
                  max_age:
                    Regex.run(~r/max-age=(\d+)/, hsts)
                    |> then(fn
                      [_, age] -> String.to_integer(age)
                      _ -> nil
                    end),
                  include_subdomains: String.contains?(hsts, "includeSubDomains"),
                  preload: String.contains?(hsts, "preload")
                }
            end
          end)
        end,
        "prismatic_osint_network/SecurityHeaders.parse/csp" => fn ->
          Enum.map(batch_headers, fn headers ->
            case Map.get(headers, "content-security-policy") do
              nil ->
                nil

              csp ->
                csp
                |> String.split(";")
                |> Enum.map(&String.trim/1)
                |> Map.new(fn directive ->
                  parts = String.split(directive, " ", parts: 2)

                  case parts do
                    [key, value] -> {key, String.split(value, " ")}
                    [key] -> {key, []}
                  end
                end)
            end
          end)
        end,
        "prismatic_osint_network/SecurityHeaders.detect/cdn" => fn ->
          Enum.map(batch_headers, fn headers ->
            cond do
              Map.has_key?(headers, "cf-ray") -> :cloudflare
              Map.has_key?(headers, "x-amz-cf-id") -> :cloudfront
              String.contains?(Map.get(headers, "server", ""), "cloudflare") -> :cloudflare
              true -> nil
            end
          end)
        end,
        "prismatic_osint_network/SecurityHeaders.identify/missing" => fn ->
          Enum.map(batch_headers, fn headers ->
            Enum.filter(security_headers, fn header ->
              not Map.has_key?(headers, header)
            end)
          end)
        end,
        "prismatic_osint_network/SecurityHeaders.generate/recommendations" => fn ->
          Enum.map(batch_headers, fn headers ->
            missing = Enum.filter(security_headers, &(not Map.has_key?(headers, &1)))

            Enum.map(missing, fn header ->
              case header do
                "strict-transport-security" -> "Add HSTS header"
                "content-security-policy" -> "Implement CSP"
                "x-frame-options" -> "Prevent clickjacking"
                "x-content-type-options" -> "Add nosniff"
                _ -> "Configure #{header}"
              end
            end)
          end)
        end,
        "prismatic_osint_network/SecurityHeaders.aggregate/analysis" => fn ->
          batch_headers
          |> Enum.reduce(
            %{
              total_hosts: 0,
              header_presence: Map.new(security_headers, &{&1, 0}),
              avg_score: 0
            },
            fn headers, acc ->
              present_headers = Enum.filter(security_headers, &Map.has_key?(headers, &1))
              score = length(present_headers) / length(security_headers) * 100

              %{
                total_hosts: acc.total_hosts + 1,
                header_presence:
                  Enum.reduce(present_headers, acc.header_presence, fn h, hp ->
                    Map.update(hp, h, 1, &(&1 + 1))
                  end),
                avg_score: acc.avg_score + score
              }
            end
          )
          |> then(fn acc ->
            %{acc | avg_score: acc.avg_score / acc.total_hosts}
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 10: Network Topology Mapping Benchmarks
  # ===========================================================================

  def run_topology_benchmarks do
    IO.puts("\n=== Suite 10: Network Topology Mapping Benchmarks ===\n")

    # Generate network graph data
    nodes =
      1..100
      |> Enum.map(fn i ->
        %{
          id: "node-#{i}",
          type: Enum.random([:server, :router, :client, :service]),
          ip: generate_ip(),
          hostname: generate_domain()
        }
      end)

    edges =
      1..200
      |> Enum.map(fn _ ->
        %{
          source: "node-#{:rand.uniform(100)}",
          target: "node-#{:rand.uniform(100)}",
          type: Enum.random([:tcp, :udp, :http, :dns]),
          weight: :rand.uniform(100)
        }
      end)
      |> Enum.filter(fn e -> e.source != e.target end)

    Benchee.run(
      %{
        "prismatic_osint_network/Topology.build/adjacency_list" => fn ->
          Enum.reduce(edges, %{}, fn edge, acc ->
            acc
            |> Map.update(edge.source, [edge.target], &[edge.target | &1])
            |> Map.update(edge.target, [edge.source], &[edge.source | &1])
          end)
        end,
        "prismatic_osint_network/Topology.calculate/node_degrees" => fn ->
          edges
          |> Enum.flat_map(fn e -> [e.source, e.target] end)
          |> Enum.frequencies()
        end,
        "prismatic_osint_network/Topology.find/hub_nodes" => fn ->
          degrees =
            edges
            |> Enum.flat_map(fn e -> [e.source, e.target] end)
            |> Enum.frequencies()

          degrees
          |> Enum.filter(fn {_, degree} -> degree > 5 end)
          |> Enum.sort_by(fn {_, degree} -> -degree end)
          |> Enum.take(10)
        end,
        "prismatic_osint_network/Topology.group/nodes_by_type" => fn ->
          Enum.group_by(nodes, & &1.type)
        end,
        "prismatic_osint_network/Topology.find/connected_components" => fn ->
          # Simplified BFS-based connected components
          adj =
            Enum.reduce(edges, %{}, fn edge, acc ->
              acc
              |> Map.update(edge.source, [edge.target], &[edge.target | &1])
              |> Map.update(edge.target, [edge.source], &[edge.source | &1])
            end)

          node_ids = MapSet.new(Enum.map(nodes, & &1.id))

          {_, components} =
            Enum.reduce(node_ids, {MapSet.new(), []}, fn node_id, {visited, components} ->
              if MapSet.member?(visited, node_id) do
                {visited, components}
              else
                # BFS
                {component, new_visited} = bfs_component(node_id, adj, visited)
                {new_visited, [component | components]}
              end
            end)

          length(components)
        end,
        "prismatic_osint_network/Topology.calculate/edge_weights" => fn ->
          edges
          |> Enum.group_by(& &1.type)
          |> Map.new(fn {type, type_edges} ->
            {type, Enum.sum(Enum.map(type_edges, & &1.weight))}
          end)
        end,
        "prismatic_osint_network/Topology.find/shortest_path_estimate" => fn ->
          # Simplified hop count
          adj =
            Enum.reduce(edges, %{}, fn edge, acc ->
              Map.update(acc, edge.source, [edge.target], &[edge.target | &1])
            end)

          source = "node-1"
          target = "node-50"

          case bfs_path(source, target, adj) do
            nil -> :no_path
            path -> length(path)
          end
        end,
        "prismatic_osint_network/Topology.calculate/network_density" => fn ->
          node_count = length(nodes)
          edge_count = length(edges)
          max_edges = node_count * (node_count - 1) / 2
          edge_count / max(max_edges, 1)
        end,
        "prismatic_osint_network/Topology.aggregate/stats" => fn ->
          %{
            nodes: length(nodes),
            edges: length(edges),
            node_types: Enum.frequencies_by(nodes, & &1.type),
            edge_types: Enum.frequencies_by(edges, & &1.type),
            avg_degree: length(edges) * 2 / length(nodes)
          }
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # Helper for BFS
  defp bfs_component(start, adj, visited) do
    do_bfs_component([start], adj, visited, MapSet.new([start]))
  end

  defp do_bfs_component([], _adj, visited, component) do
    {component, visited}
  end

  defp do_bfs_component([current | rest], adj, visited, component) do
    neighbors = Map.get(adj, current, [])
    new_neighbors = Enum.filter(neighbors, &(not MapSet.member?(visited, &1)))
    new_visited = Enum.reduce(new_neighbors, visited, &MapSet.put(&2, &1))
    new_component = Enum.reduce(new_neighbors, component, &MapSet.put(&2, &1))
    do_bfs_component(rest ++ new_neighbors, adj, new_visited, new_component)
  end

  defp bfs_path(source, target, adj) do
    do_bfs_path([{source, [source]}], target, adj, MapSet.new([source]))
  end

  defp do_bfs_path([], _target, _adj, _visited), do: nil

  defp do_bfs_path([{current, path} | rest], target, adj, visited) do
    if current == target do
      path
    else
      neighbors = Map.get(adj, current, [])
      new_neighbors = Enum.filter(neighbors, &(not MapSet.member?(visited, &1)))
      new_visited = Enum.reduce(new_neighbors, visited, &MapSet.put(&2, &1))
      new_paths = Enum.map(new_neighbors, fn n -> {n, path ++ [n]} end)
      do_bfs_path(rest ++ new_paths, target, adj, new_visited)
    end
  end

  # ===========================================================================
  # Main Entry Point
  # ===========================================================================

  def run_all do
    IO.puts("""

    ============================================================
    PRISMATIC OSINT NETWORK - COMPREHENSIVE BENCHMARK SUITE
    3NL Approach: Logic | Neural | Linguistic
    ============================================================
    """)

    run_domain_analysis_benchmarks()
    run_ip_lookup_benchmarks()
    run_dns_query_benchmarks()
    run_ssl_cert_benchmarks()
    run_subdomain_enumeration_benchmarks()
    run_port_scanning_benchmarks()
    run_fingerprinting_benchmarks()
    run_cloud_detection_benchmarks()
    run_security_header_benchmarks()
    run_topology_benchmarks()

    IO.puts("""

    ============================================================
    BENCHMARK COMPLETE
    ============================================================
    """)
  end
end

# Run all benchmarks
OsintNetworkBench.run_all()
