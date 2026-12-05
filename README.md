# Jekyll::Koziolekweb::Tags

This is set of jekyll tags that I use on my blog. It helps generate some specific content like listings of code or aside notes.

## Installation

Install the gem and add to the application's Gemfile by executing:

    $ bundle add jekyll-koziolekweb-tags

If bundler is not being used to manage dependencies, install the gem by executing:

    $ gem install jekyll-koziolekweb-tags

## Usage

There are few block tags that you can use.

### offtopic

If you put

```
{% offtopic DIRECTION %}
Your text goes here
{% endofftopic %}
```

in md file, then it will generate:

```html

<aside class="offtopic f-DIRECTION">
    Your text goes here
</aside>
```

`DIRECTION` is `left` or `right` (default `right`). Both `{% offtop left %}` and `{% offtop direction: left %}` work;
an unknown value raises `ArgumentError`.

I don't want to suggest anything abut css, but:

* `offtopic` class should define most of layout
* `f-DIRECTION` class should define `float` behaviour

### listing

If you put

```
{% listing LANG 'TITLE' %}
Your code goes here
{% endlisting %}
```

in md file, then it will generate:

```html
<p class="listing">Listing X. TITLE</p>
\```LANG
Your code goes here
\```
```

and finally it will be processed by markdown engine to final form. `X` is an number of listing, starts from 1 and work in post context.

The title is optional: `{% listing LANG %}` renders just `Listing X.`. Numbering is automatic; the optional `number:N` argument
forces the number of that listing (`{% listing LANG 'TITLE' number:5 %}`, `N` is a positive integer) and the following listings are numbered from it
(5, 6, ...). Without `number:` nothing changes.

### yt_video

This tag helps to embed youtube video:

```
{% yt_video VIDEO_ID %}
```

will generate

```html
<div class="video">
    <iframe title="Youtube Video" src="https://www.youtube-nocookie.com/embed/VIDEO_ID" loading="lazy" allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share" allowfullscreen></iframe>
</div>
```

The iframe is lazy-loaded (`loading="lazy"`). An optional second argument sets the iframe `title`
(for screen readers), in single or double quotes. It is HTML-escaped; when omitted (or blank) the title is `Youtube Video`:

```
{% yt_video VIDEO_ID "Video title" %}
```

### book / album

```
{% book "Title" "Author" "2024" "ISBN" "/cover.jpg" lang:pl width:120 height:180 %}
{% album "Title" "Artist" "2024" "ISMN" "/cover.jpg" %}
```

The year starts with four digits; a note may follow after a space, e.g. `"2019 (2018 EN)"` for a translated edition (quote it, it is HTML-escaped).

An optional `genre:"Viking Metal"` adds a row after the year (HTML-escaped, label from the dictionary key `genre`, default `Gatunek`; omitted or blank means no row).

The cover `<img>` is lazy-loaded (`loading="lazy"`). Optional `width:` and `height:` (positive integers, either one or both)
are rendered as attributes so the browser can reserve space and avoid layout shift. Without them no size attributes are added.

### wiki

```
{% wiki Fred_Brooks "Frederick Brooks" lang:pl %}
{% wiki "Złożoność cyklomatyczna" lang:pl %}
{% wiki Singleton_pattern lang:en %}
```

generates a link to the Wikipedia article followed by the "W" icon:

```html
<a href="https://pl.wikipedia.org/wiki/Fred_Brooks" title="From Wikipedia the definition of: Fred Brooks">Frederick Brooks</a><sup class="wikiicon" role="img" aria-label="Artykuł w Wikipedii"><em>W</em></sup>
```

* the article name is as in the URL; spaces become `_`, parentheses and already percent-encoded names are kept, other characters (e.g. Polish letters) are encoded
* the link text is optional (default: the article name with spaces); it is HTML-escaped, except a few allowed tags: `<acronym>`, `<abbr>` (optionally with `title="..."` or `title='...'`), `<samp>`, `<em>` and `<strong>`, e.g. `{% wiki "Język_dziedzinowy" "<acronym title='Domain specific language'>DSLa</acronym>" %}`; other tags and attributes, and unbalanced allowed tags, stay escaped
* `lang:xx` selects the Wikipedia language edition; default is the site language from `_config.yml` (`en` when missing)
* `title` and the accessible icon label can be translated in `_data/lang/<lang>.yml` with the keys `wiki_title` (`%{title}` is the article name with spaces instead of `_`) and `wiki_icon_label`; defaults are `From Wikipedia the definition of: %{title}` and `Artykuł w Wikipedii`
* style the icon with `sup.wikiicon`

### figure

```
{% figure "/img/x.jpg" alt:"Opis obrazka" caption:"Podpis" width:320 height:240 link:"/img/x-full.jpg" %}
```

generates

```html
<figure>
  <a href="/img/x-full.jpg"><img src="/img/x.jpg" alt="Opis obrazka" loading="lazy" width="320" height="240" /></a>
  <figcaption>Podpis</figcaption>
</figure>
```

* the image address is the only positional argument
* `alt` is required; use `alt:""` for a decorative image
* `caption` (the `<figcaption>`), `link` (wraps the image in a link) and `width` / `height` (positive integers) are optional; without them the corresponding element or attribute is not rendered
* all values are HTML-escaped and the image is always lazy-loaded
* put the tag in its own paragraph (blank lines around it)

### embed

Videos from services other than YouTube (YouTube stays in `yt_video`):

```
{% embed vimeo 9498000 "Samurai" %}
{% embed dailymotion x92k47 "Trailer 2 – The Hunt For Gollum" width:800 height:450 %}
```

will generate

```html
<div class="video">
    <iframe title="Samurai" src="https://player.vimeo.com/video/9498000" loading="lazy" allowfullscreen></iframe>
</div>
```

* providers: `vimeo` (numeric ID) and `dailymotion` (alphanumeric ID, optionally with a `_slug` suffix); an unknown provider or a malformed ID raises `Liquid::SyntaxError`
* the title is required (accessible name of the iframe) and is HTML-escaped
* `width` / `height` (positive integers) are optional iframe attributes; the default 16:9 size comes from the `div.video` wrapper, as in `yt_video`

## Development

After checking out the repo, run `bin/setup` to install dependencies. You can also run `bin/console` for an interactive prompt that will allow you to
experiment.

To install this gem onto your local machine, run `bundle exec rake install`. To release a new version, update the version number in `version.rb`, and
then run `bundle exec rake release`, which will create a git tag for the version, push git commits and the created tag, and push the `.gem` file
to [rubygems.org](https://rubygems.org).

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/Koziolek/jekyll-koziolekweb-tags.
