# MaxMind GeoIP2 Database Directory

This directory contains MaxMind GeoLite2 / GeoIP2 MMDB database files for HAWKEYE visitor intelligence enrichment.

## Required Databases

Place the following `.mmdb` files in this directory:

### GeoLite2-City.mmdb (Required)
**File size**: ~60-80MB
**Purpose**: City-level geolocation, ISP/organization data, connection type

**Provides**:
- City, region, country geolocation
- Latitude/longitude coordinates
- Time zone
- ISP/Organization name
- Connection type (cable, DSL, corporate)
- Anonymous proxy detection

### GeoLite2-ASN.mmdb (Recommended)
**File size**: ~5-10MB
**Purpose**: Autonomous System Number (ASN) data

**Provides**:
- ASN number
- AS Organization name
- Network operator information

### GeoLite2-Country.mmdb (Optional)
**File size**: ~2-5MB
**Purpose**: Country-level geolocation only

**Provides**:
- Country ISO code
- Country name
- Continent

## How to Download

### Option 1: Automatic Download (RECOMMENDED) ✅

**Geolix stáhne databáze automaticky při startu aplikace!**

1. **Create free MaxMind account**: https://www.maxmind.com/en/geolite2/signup
2. **Generate license key**: https://www.maxmind.com/en/accounts/current/license-key
3. **Set environment variable**:

```bash
# Development (.envrc or shell)
export MAXMIND_LICENSE_KEY="your_license_key_here"

# Production (Fly.io)
fly secrets set MAXMIND_LICENSE_KEY="your_license_key_here" --app hawkeye-app
```

4. **Start application** - Databases download automatically on first startup!

```bash
mix phx.server
# Geolix automatically downloads GeoLite2-City and GeoLite2-ASN
```

**Výhody**:
- ✅ Žádné manuální stahování
- ✅ Automatické updates
- ✅ Funguje v development i production
- ✅ FREE s GeoLite2

### Option 2: Manual Download (Fallback)

If you prefer manual control or don't want to use API:

1. Create free MaxMind account: https://www.maxmind.com/en/geolite2/signup
2. Generate license key: https://www.maxmind.com/en/accounts/current/license-key
3. Download databases: https://www.maxmind.com/en/accounts/current/geoip/downloads

**Direct download links** (requires authentication):
- GeoLite2-City: `https://download.maxmind.com/app/geoip_download?edition_id=GeoLite2-City&license_key=YOUR_LICENSE_KEY&suffix=tar.gz`
- GeoLite2-ASN: `https://download.maxmind.com/app/geoip_download?edition_id=GeoLite2-ASN&license_key=YOUR_LICENSE_KEY&suffix=tar.gz`

### Option 3: GeoIP2 Paid (Higher Accuracy)

If you have a GeoIP2 subscription ($122-$500/month), download from:
- https://www.maxmind.com/en/accounts/current/geoip/downloads

**Paid databases provide**:
- Higher accuracy (99% vs 95%)
- More frequent updates (weekly vs monthly)
- Additional fields (e.g., company name, domain, user type)

## Installation

### Extract MMDB files

```bash
# Extract from tar.gz
tar -xzf GeoLite2-City_YYYYMMDD.tar.gz
cd GeoLite2-City_YYYYMMDD
cp GeoLite2-City.mmdb /path/to/prismatic-platform/apps/prismatic/priv/maxmind/

# Repeat for other databases
tar -xzf GeoLite2-ASN_YYYYMMDD.tar.gz
cd GeoLite2-ASN_YYYYMMDD
cp GeoLite2-ASN.mmdb /path/to/prismatic-platform/apps/prismatic/priv/maxmind/
```

### Verify files

```bash
ls -lh apps/prismatic/priv/maxmind/
# Should show:
# GeoLite2-City.mmdb (~60-80MB)
# GeoLite2-ASN.mmdb (~5-10MB)
```

## Configuration

The MaxMind provider is configured in `config/config.exs` or `config/runtime.exs`:

```elixir
config :geolix,
  databases: [
    %{
      id: :city,
      adapter: Geolix.Adapter.MMDB2,
      source: Path.join(:code.priv_dir(:prismatic), "maxmind/GeoLite2-City.mmdb")
    },
    %{
      id: :asn,
      adapter: Geolix.Adapter.MMDB2,
      source: Path.join(:code.priv_dir(:prismatic), "maxmind/GeoLite2-ASN.mmdb")
    }
  ]
```

## Usage

Once configured, the MaxMind provider is available via HAWKEYE enrichment:

```elixir
# Enrich visitor IP address
{:ok, result} = Prismatic.VisitorIntelligence.Enrichment.Providers.MaxMind.enrich("8.8.8.8")

# Returns:
%{
  city: "Mountain View",
  country: "US",
  country_name: "United States",
  region: "CA",
  postal_code: "94043",
  latitude: 37.386,
  longitude: -122.0838,
  timezone: "America/Los_Angeles",
  isp: "Google LLC",
  organization: "Google LLC",
  asn: 15169,
  asn_organization: "GOOGLE",
  connection_type: "corporate",
  is_proxy: false,
  confidence: 0.95
}
```

## Updates

MaxMind updates their databases regularly:

- **GeoLite2**: Updated **first Tuesday of each month**
- **GeoIP2 (paid)**: Updated **weekly**

Set up automatic updates using `geolix` update functionality or download manually.

### Automatic Updates (Recommended)

Add to `config/runtime.exs`:

```elixir
config :geolix,
  databases: [
    %{
      id: :city,
      adapter: Geolix.Adapter.MMDB2,
      source: "https://download.maxmind.com/app/geoip_download?edition_id=GeoLite2-City&license_key=#{System.get_env("MAXMIND_LICENSE_KEY")}&suffix=tar.gz"
    }
  ]
```

## Licensing

**GeoLite2**: Free, requires attribution in UI
**GeoIP2**: Commercial license, $122-$500/month

**License**: This product includes GeoLite2 data created by MaxMind, available from https://www.maxmind.com

## File Formats

**MMDB (MaxMind DB)**: Binary format optimized for fast lookups (✅ Used by HAWKEYE)
**CSV**: Human-readable format for database imports (❌ Not used for runtime lookups)

The CSV files you downloaded are for importing into databases, not for runtime IP lookups. **Always use `.mmdb` files for HAWKEYE.**

## Troubleshooting

### File not found error

```
** (MatchError) no match of right hand side value: {:error, :enoent}
```

**Solution**: Ensure `.mmdb` files are in this directory and filenames match exactly.

### Database too old warning

**Solution**: Download latest databases from MaxMind (updated monthly for free tier).

### Low accuracy

**Solution**: Consider upgrading to paid GeoIP2 databases for higher accuracy.

## Cost Summary

| Database | Monthly Cost | Accuracy | Update Frequency |
|----------|--------------|----------|------------------|
| GeoLite2 | **FREE** | 95% | Monthly |
| GeoIP2 Precision City | $122/month | 99% | Weekly |
| GeoIP2 Precision Plus | $500/month | 99.9% | Weekly |

**HAWKEYE Recommendation**: Start with **GeoLite2 (FREE)**, upgrade to GeoIP2 if accuracy needs increase.

---

**Last Updated**: 2025-12-23
**Documentation**: https://dev.maxmind.com/geoip/docs/databases
**Support**: Prismatic Platform Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
