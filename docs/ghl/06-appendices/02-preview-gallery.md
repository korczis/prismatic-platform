+++ title = "Preview Gallery for GHL" description = "Visual previews linked to each section of the
General Honest License (GHL)." template = "ghl.html" draft = false +++

# Preview Gallery

{% for page in section.pages %}

- [{{ page.title }}]({{ page.permalink }}) {% if page.extra.preview_image %} ![Preview]({{
  page.extra.preview_image }}) {% endif %} {% endfor %}

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
