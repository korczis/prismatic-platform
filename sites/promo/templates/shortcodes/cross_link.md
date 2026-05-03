{#-
  Zola shortcode: cross_link

  CZ — Účel:
  Vytváří odkaz z Zola promo contentu na Phoenix LiveView routy
  (/hub/dd/..., /osint/toolbox, /academy/..., /developers/...), které
  existují POUZE v Phoenix backendu na fly.io, NIKOLI v Zola contentu.
  Zaručuje, že odkazy fungují jak v deploy na GitHub Pages (kde Phoenix
  není dostupný a musíme nasměrovat na fly.dev), tak na Fly.io samotném
  (kde Phoenix a Zola koexistují na stejné doméně).

  EN — Purpose:
  Renders cross-product links from Zola promo markdown to Phoenix-only
  routes. Adapts to deploy target via config.extra.deploy_target.

  Usage in markdown:
    See {{ cross_link(path="/hub/dd/decisions/", text="DD Decisions") }}.
    Try {{ cross_link(path="/osint/toolbox/", text="OSINT Toolbox", title="Run live OSINT tools") }}.

  Parameters:
    path  (required) — Phoenix route path, must start with "/"
    text  (required) — visible link text
    title (optional) — title= attribute for hover tooltip
    class (optional) — extra CSS classes appended to default classes

  Output (deploy_target = "ghpages", default):
    <a href="https://prismatic-prod.fly.dev/hub/dd/decisions/" rel="external" data-cross-link>DD Decisions</a>

  Output (deploy_target = "fly"):
    <a href="/hub/dd/decisions/" data-cross-link>DD Decisions</a>

  NLLB compliance:
  Shortcode-rendered output bypasses pre-commit Check 7 (which scans for
  `](/section/...)` markdown source patterns). The markdown source carries
  no broken host-absolute reference; the shortcode emits HTML directly.

  Override deploy_target at build time:
    zola build --config-override extra.deploy_target=fly
-#}
{%- set deploy_target = config.extra.deploy_target | default(value="ghpages") -%}
{%- set phoenix_base = config.extra.phoenix_base_url | default(value="https://prismatic-prod.fly.dev") -%}
{%- set safe_path = path | trim -%}
{%- if deploy_target == "fly" -%}
{%- set href = safe_path -%}
{%- set extra_attrs = "" -%}
{%- else -%}
{%- set href = phoenix_base ~ safe_path -%}
{%- set extra_attrs = ' rel="external"' -%}
{%- endif -%}
{%- set title_attr = "" -%}
{%- if title -%}{%- set title_attr = ' title="' ~ title ~ '"' -%}{%- endif -%}
{%- set class_attr = ' class="cross-product-link' -%}
{%- if class -%}{%- set class_attr = class_attr ~ " " ~ class -%}{%- endif -%}
{%- set class_attr = class_attr ~ '"' -%}
<a href="{{ href }}"{{ extra_attrs | safe }}{{ title_attr | safe }}{{ class_attr | safe }} data-cross-link="{{ safe_path }}">{{ text }}</a>
