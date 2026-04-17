<!-- row 1 -->
# Heading level 1

## Heading level 2

### Heading level 3

#### Heading level 4

##### Heading level 5 (clamps to H4)

###### Heading level 6 (clamps to H4)

<!-- row 2 -->
Setext heading level 1
======================

Setext heading level 2
----------------------

<!-- row 3 -->
This is a plain paragraph with a single sentence of prose. It should render as a Notion `paragraph` block.

<!-- row 4 -->
- bulleted item one
- bulleted item two
- bulleted item three

<!-- row 5 -->
1. numbered item one
2. numbered item two
3. numbered item three

<!-- row 6 -->
- outer
    - inner
        - innermost

<!-- row 7 -->
- [ ] task not done
- [x] task done
- [X] task done (uppercase)

<!-- row 8 -->
```haskell
greet :: Text -> Text
greet name = "hello, " <> name
```

<!-- row 9 -->
```
plain code block without language
```

<!-- row 10 -->
    indented 4-space code block
    with a second line

<!-- row 11 -->
> a simple blockquote

<!-- row 12 -->
> outer quote
>
> > nested quote

<!-- row 13 -->
---

<!-- row 14 -->
| Col A | Col B | Col C |
| ----- | ----- | ----- |
| one   | two   | three |
| four  | five  | six   |

<!-- row 15 -->
| Left | Center | Right |
| :--- | :----: | ----: |
| a    | b      | c     |

<!-- row 16 -->
<div>raw HTML block</div>

<!-- row 17 -->
Here is a footnote reference.[^1]

[^1]: And this is the footnote definition.

<!-- row 18 -->
term
: definition (definition-list syntax; usually unsupported)

<!-- row 19 -->
---
title: YAML front matter
author: someone
---

<!-- row 20 -->
This is a [reference-style link][ref].

[ref]: https://example.com

<!-- row 21 -->
See https://example.com for the full URL auto-detect.

<!-- row 22 -->
Angle autolink: <https://example.com/autolink>

<!-- row 23 -->
![alt text](https://example.com/img.png)

<!-- row 24 -->
> [!NOTE]
> This is a note admonition.

> [!TIP]
> Tip admonition.

> [!WARNING]
> Warning admonition.

> [!IMPORTANT]
> Important admonition.

> [!CAUTION]
> Caution admonition.

<!-- row 25 / 26 -->
- loose item with
  multiple paragraphs

  second paragraph here

- second item

<!-- row 27 -->
- intro

  ```haskell
  nested = "code"
  ```

<!-- row 28 -->
- outer

  | in | table |
  | -- | ----- |
  | a  | b     |

<!-- row 29 -->
line one with backslash hard break\
line two

<!-- row 30 -->
line one with trailing double-space hard break  
line two

<!-- row 31 -->
**bold text**

<!-- row 32 -->
*italic text*

<!-- row 33 -->
***bold and italic***

<!-- row 34 -->
Inline `code` inside a paragraph.

<!-- row 35 -->
~~struck through~~

<!-- row 36 -->
[inline link](https://example.com)

<!-- row 37 -->
[reference][ref2]

[ref2]: https://example.com/reference

<!-- row 38 -->
Bare https://example.com/bare in text.

<!-- row 39 -->
Angle autolink inline: <https://example.com/angle>

<!-- row 40 -->
Emoji shortcode: :smile:

<!-- row 41 -->
Inline math: $E = mc^2$

Display math:

$$
\int_0^\infty e^{-x^2} dx
$$

<!-- row 42 -->
Inline <span style="color:red">HTML</span> run.
