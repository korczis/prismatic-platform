+++
title = "Blog post with broken ref inside code fence"
+++

The following snippet contains a broken-looking ref but is inside a fenced code block:

```
[fenced-bad](/glossary/fenced-missing/)
```

And another with tilde fences:

~~~
[tilde-bad](/glossary/tilde-missing/)
~~~

These MUST be ignored by the ratchet because they are inside code fences.
