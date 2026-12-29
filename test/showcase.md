---
title: vim-rendown showcase
tags: [demo, test]
---
# Heading level 1

Move the cursor onto any line: that line shows raw markdown.
Select a few lines with `V`: the whole selection shows raw markdown.
Inline *emphasis* and **bold** are concealed by Vim's own markdown syntax.

## Heading level 2

### Heading level 3

#### Heading level 4

##### Heading level 5

###### Heading level 6

Setext heading level 1
======================

Setext heading level 2
----------------------

## Lists

- First level bullet
- Another first level
  - Second level (2-space indent)
    - Third level
      - Fourth level
        - Fifth level cycles back to the first icon
* Star bullet
+ Plus bullet

1. Ordered items stay as they are
2. But bullets nested under them get a level
   - Nested under an ordered item

## Checkboxes

- [ ] Unchecked task
- [x] Checked task (text is dimmed)
- [X] Checked with capital X
- [-] In progress
  - [ ] Nested unchecked
  - [x] Nested checked
- [y] Not a checkbox: unknown state stays raw

## Code blocks

```python
def greet(name):
    return f"Hello, {name}!"
```

```javascript
const sum = (a, b) => a + b;
console.log(sum(1, 2));
```

~~~sh
echo "tilde fence"
~~~

```
no language label
```

- A fence inside a list:
  ```lua
  print("indented fence")
  ```

````markdown
```
inner fence is just text inside a 4-backtick block
```
````

```text
# not a heading inside code
- not a bullet inside code
```

## Thematic breaks

---

***

___

- - -

## Quotes

> A single quote line
> continues here.

> Outer quote
> > Nested quote
> > > Third level

> ## Heading inside a quote
> - bullet inside a quote

## Edge cases

#No space after hash: not a heading

    # Four spaces: indented code, not a heading

Text with ```inline triple backticks``` is not a fence.

## Inline

Inline `code span`, **bold**, *italic*, ***both***, ~~strike~~, ==mark==,
[a link](https://example.com), ![an image](a.png) and <https://example.com>.

## Tables

| Fruit  | Qty | Note            |
|:-------|----:|:---------------:|
| apple  |   3 | `a | b` in code |
| pear   |  12 | **ripe**        |

## Callouts

> [!NOTE]
> Useful information.

> [!TIP] A custom title
> Helpful advice.

> [!WARNING]
> Urgent info.

> [!CAUTION]
> Risky stuff.

## Math

Inline math: $\alpha \le \beta$, $\sum x_i \to \infty$ and $x^2$, but $5 and $10 stay text.

# Last heading

The end.
