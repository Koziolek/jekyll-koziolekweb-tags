## 0.5.1
## Unreleased

* `listing`: the single newline after `%}` no longer becomes an empty first line of the code block (an intentional blank first line is kept)

## 0.5.0

* `listing`: the title is optional (`{% listing java %}` renders `Listing N.`) and `number:N` forces the number, numbering continues from it; automatic numbering stays the default
* new `embed` tag for Vimeo and Dailymotion: `{% embed vimeo 9498000 "Title" %}` renders `div.video` with a lazy, titled iframe (title required, optional `width:`/`height:`, unknown provider is an error)
* new `figure` tag: `{% figure "/img.jpg" alt:"..." caption:"..." width:320 height:240 link:"..." %}` renders `<figure>` with a lazy image, optional link and `<figcaption>` (replaces `span.pictit`)
* `wiki`: the link text may contain `acronym`, `abbr` (with `title`), `samp`, `em` and `strong`; everything else stays HTML-escaped
* `wiki`: the default `title` shows the article name with spaces instead of `_` (`href` is unchanged)
* `book`/`album`: optional `genre:"Viking Metal"` adds a row after the year (label from the dictionary key `genre`, default `Gatunek`); works with an empty ISBN/ISMN
* `book`/`album`: the year may carry a note after the four digits, e.g. `"2019 (2018 EN)"` (shown HTML-escaped); anything not starting with four digits and a space or end is still rejected
* new `wiki` tag: `{% wiki Article "text" lang:pl %}` renders a Wikipedia link with the "W" icon (`<sup class="wikiicon" role="img" aria-label="...">`); already encoded, parenthesised and diacritic article names are handled, title and icon label come from the dictionary (`wiki_title`, `wiki_icon_label`) with defaults
* `book`/`album`: cover `<img>` gets `loading="lazy"` and optional `width:`/`height:` (positive integers, each optional; no size attributes when omitted)
* `offtop`: direction can be given positionally, `{% offtop left %}` (was silently ignored); unknown or conflicting values raise `ArgumentError`
* `yt_video`: iframe gets `loading="lazy"`
* `yt_video`: optional title, `{% yt_video ID "Video title" %}` (default stays `Youtube Video`, title is HTML-escaped)

## 0.4.4

* `album` tag (like `book`, but ISMN instead of ISBN, album cover alt text)
* empty ISBN/ISMN no longer renders an empty row

## 0.4.1

* Fixed listing counter

## 0.4.0

* deep refactoring
* tests

## 0.3.0

* fixed title in listing.

## 0.2.0

yt_video

## 0.1.0

New project were born…
## 2025-05-17
- 0e89167 [2025-05-17] update rake stuff (Koziolek)
- 67f3ca1 [2025-05-17] update rake stuff (Koziolek)
- 2492798 [2025-05-17] release v.0.4.1 (Koziolek)
- 732616c [2025-05-16] release v.0.4.0 (Koziolek)
- 8dfc876 [2025-05-16] Refactor and tests (Koziolek)
- 4822571 [2025-05-15] fix title (Koziolek)
- 4aa037f [2024-10-14] yt_video (Koziolek)
- cab336e [2024-10-11] init (Koziolek)

## 2025-05-17
- 0e89167 [2025-05-17] update rake stuff (Koziolek)
- 67f3ca1 [2025-05-17] update rake stuff (Koziolek)
- 2492798 [2025-05-17] release v.0.4.1 (Koziolek)
- 732616c [2025-05-16] release v.0.4.0 (Koziolek)
- 8dfc876 [2025-05-16] Refactor and tests (Koziolek)
- 4822571 [2025-05-15] fix title (Koziolek)
- 4aa037f [2024-10-14] yt_video (Koziolek)
- cab336e [2024-10-11] init (Koziolek)

## 2025-05-18
- 0e89167 [2025-05-17] update rake stuff (Koziolek)
- 67f3ca1 [2025-05-17] update rake stuff (Koziolek)
- 2492798 [2025-05-17] release v.0.4.1 (Koziolek)
- 732616c [2025-05-16] release v.0.4.0 (Koziolek)
- 8dfc876 [2025-05-16] Refactor and tests (Koziolek)
- 4822571 [2025-05-15] fix title (Koziolek)
- 4aa037f [2024-10-14] yt_video (Koziolek)
- cab336e [2024-10-11] init (Koziolek)
