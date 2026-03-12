+++
title = "KML"
weight = 50
[extra]
description = "Keyhole Markup Language (KML) is an XML-based geospatial data format originally developed for Google Earth that encodes geographic annotations, placemarks, paths, and overlays for visualization in mapping applications"
category = "data"
related_terms = ["json", "geolocation", "osint", "metadata-management", "data-provenance"]
tags = ["glossary", "kml", "geospatial", "mapping", "xml", "geographic-data", "visualization", "osint"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "10 min"
difficulty = "intermediate"
quality_score = 82
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "KML provides a standardized XML format for encoding geospatial intelligence data used in OSINT investigations and geographic asset mapping within the Prismatic Platform"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["KML", "Keyhole Markup Language", "geospatial data", "Google Earth", "geographic markup", "placemarks", "spatial data", "OGC standard"]
image = "/images/sections/glossary.png"
image_alt = "KML - Prismatic Platform"
word_count = 880
see_also = ["osint", "architecture", "capabilities"]
+++

## Definition

Keyhole Markup Language (KML) is an XML-based format for expressing geographic annotations and visualizations within two-dimensional maps and three-dimensional Earth browsers. Originally developed by Keyhole, Inc. (acquired by Google in 2004), KML became an Open Geospatial Consortium (OGC) standard in 2008 (OGC KML 2.2). KML documents describe features such as placemarks, ground overlays, screen overlays, paths (LineStrings), polygons, and 3D models with associated metadata including coordinates, altitude, timestamps, styling, and camera viewpoints.

KML files use the `.kml` extension for uncompressed XML and `.kmz` for ZIP-compressed archives that bundle KML with associated resources (images, models, textures). The format supports temporal data through `TimeStamp` and `TimeSpan` elements, enabling animated visualizations of events over time -- a capability directly relevant to OSINT timeline reconstruction.

## Technical Deep Dive

KML's XML structure organizes geographic features within a `<Document>` element containing `<Placemark>` entries. Each placemark contains geometry (Point, LineString, Polygon, MultiGeometry), optional styling (`<Style>`, `<StyleMap>`), descriptive metadata (`<name>`, `<description>`, `<ExtendedData>`), and temporal information. The coordinate system is always WGS 84 (EPSG:4326), using decimal degrees for longitude and latitude with optional altitude in meters.

Parsing KML in Elixir uses libraries like SweetXml for XPath-based extraction or direct SAX parsing with xmerl for large documents. The BEAM's binary handling makes streaming large KML files memory-efficient -- critical when processing geospatial intelligence dumps that can reach hundreds of megabytes. KMZ handling requires ZIP decompression (`:zip` Erlang module) before XML parsing.

Extended Data elements allow embedding arbitrary key-value metadata in placemarks, making KML suitable for enriched OSINT exports where each geographic point carries intelligence annotations (entity names, threat levels, confidence scores, source attributions). This extensibility is what makes KML preferred over simpler formats like CSV for geospatial intelligence reporting.

## Usage in Prismatic Platform

The Prismatic Platform's OSINT toolbox generates KML exports for geospatial intelligence visualization. When OSINT tools resolve geographic coordinates -- IP geolocation, company registered addresses from Czech commercial registers, infrastructure locations from Shodan -- results can be exported as KML for analysis in Google Earth Pro or QGIS. The DD pipeline's entity records include optional geographic attributes (latitude, longitude, country codes) that feed into KML export functions.

Prismatic Perimeter's EASM asset discovery generates geographic distributions of discovered infrastructure (server locations, CDN nodes, cloud regions), exportable as KML placemarks with security rating annotations in Extended Data fields. This enables visual identification of geographic concentration risks in an organization's attack surface.

## Code Examples

```elixir
defmodule PrismaticOsintCore.Export.KML do
  @moduledoc "Generates KML documents from OSINT geospatial results."

  @spec generate(list(map())) :: {:ok, String.t()}
  def generate(placemarks) when is_list(placemarks) do
    kml_content = """
    <?xml version="1.0" encoding="UTF-8"?>
    <kml xmlns="http://www.opengis.net/kml/2.2">
      <Document>
        <name>Prismatic OSINT Export</name>
        #{Enum.map_join(placemarks, "\n", &placemark_xml/1)}
      </Document>
    </kml>
    """

    {:ok, kml_content}
  end

  defp placemark_xml(%{name: name, lat: lat, lon: lon} = data) do
    """
    <Placemark>
      <name>#{xml_escape(name)}</name>
      <description>#{xml_escape(Map.get(data, :description, ""))}</description>
      <Point><coordinates>#{lon},#{lat},0</coordinates></Point>
      <ExtendedData>
        <Data name="confidence"><value>#{Map.get(data, :confidence, 0.5)}</value></Data>
        <Data name="source"><value>#{Map.get(data, :source, "unknown")}</value></Data>
      </ExtendedData>
    </Placemark>
    """
  end

  defp xml_escape(text) when is_binary(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
  end
end
```

## Best Practices

Always validate KML output against the OGC KML 2.2 schema before distribution. Use KMZ compression for exports containing more than 100 placemarks to reduce file size. Include `<TimeStamp>` elements on intelligence placemarks to enable temporal filtering in Earth browsers. Sanitize all user-supplied text through XML escaping before embedding in KML elements to prevent XML injection. Use `<ExtendedData>` rather than overloading `<description>` with HTML for structured metadata. When exporting OSINT results, include provenance data (source tool, collection timestamp, confidence score) as Extended Data fields for auditability.

## Related Terms

- [JSON](@/glossary/json.md) -- alternative data interchange format often used alongside KML
- **Provenance** -- data lineage tracking essential for geospatial intelligence
- **Precision** -- coordinate precision considerations in geospatial data

## See Also

- [OSINT](/osint/) -- intelligence tools that produce geospatial data
- [Architecture](/architecture/) -- platform data export architecture

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
