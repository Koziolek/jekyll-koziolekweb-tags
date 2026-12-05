# frozen_string_literal: true

require "liquid"
require "jekyll"
require "jekyll/converters/markdown"
require "shellwords"
require "yaml"
require "cgi"
require_relative "tags/version"

module Koziolekweb
  module Tags
    # Wspólne parsowanie opcjonalnych wymiarów obrazka: width:120 / height:180 (liczba całkowita > 0).
    module Dimensions
      private

      def parse_dimension(args, name)
        arg = args.find { |s| s.start_with?("#{name}:") }
        return nil unless arg

        value = arg.split(":", 2).last
        unless value.match?(/\A[1-9]\d*\z/)
          raise Liquid::SyntaxError, "Invalid #{name}: #{value.inspect}"
        end
        value
      end
    end

    class Listing < Liquid::Block
      def initialize(tag_name, markup, tokens)
        super
        matched = markup.strip.match(/\A(\w+)(?:\s+["'](.+?)["'])?(?:\s+number:([1-9]\d*))?\z/)
        if matched
          @lang = matched[1]
          @title = matched[2]
          @number = matched[3]&.to_i
        else
          raise Liquid::SyntaxError, <<~ERROR.strip
            Invalid parameters for listing. Usage:
              {% listing lang 'title' %}
              {% listing lang %}
              {% listing lang 'title' number:5 %}
              code goes here
              {% endlisting %}
            Got:
              #{markup}
          ERROR
        end
      end

      def render(context)
        page = context.registers[:page]
        current_file = page["path"] if page.respond_to?(:[]) && page["path"]
        current_file ||= page.path if page.respond_to?(:path)
        current_file ||= "__global__"
        context.registers[:listing_count] ||= {}
        context.registers[:listing_count][current_file] ||= 0
        # number: wymusza numer i od niego liczymy dalej; bez niego numeracja jest automatyczna.
        listing_number = @number || (context.registers[:listing_count][current_file] + 1)
        context.registers[:listing_count][current_file] = listing_number
        # Treść bloku zaczyna się od newline'a (%} stoi w osobnej linii) - usuwamy dokładnie jeden.
        content = super.sub(/\A\r?\n/, '').chomp

        markdown_converter = context.registers[:site].find_converter_instance(Jekyll::Converters::Markdown)
        title_html = @title && markdown_converter.convert(@title).strip.sub(%r{\A<p>(.*)</p>\z}, '\1')
        markdown_code = "```#{@lang}\n#{content}\n```"
        code_html = markdown_converter.convert(markdown_code).strip

        <<~HTML
          <p class='listing'> Listing #{listing_number}.#{title_html ? " #{title_html}" : ""}</p>
          #{code_html}
        HTML
      end
    end

    class Offtop < Liquid::Block
      VALID_DIRECTIONS = %w[right left].freeze
      PARAM = /(\w+)\s*:\s*("[^"]*"|\S+)/

      # Kierunek: {% offtop left %} albo {% offtop direction: left %}
      def initialize(tag_name, markup, tokens)
        super
        @params = parse_params(markup)
        positional = parse_positional(markup)

        named = @params['direction']&.strip
        if positional && named && positional != named
          raise ArgumentError, "Conflicting directions '#{positional}' and '#{named}'"
        end

        @direction = positional || named || 'right'

        unless self.class::VALID_DIRECTIONS.include?(@direction)
          raise ArgumentError, "Invalid direction '#{@direction}'. Allowed values are: #{VALID_DIRECTIONS.join(', ')}"
        end
      end

      def render(context)
        content = super
        "<aside class=\"offtopic f-#{@direction}\">#{content}</aside>"
      end

      private

      # Wolne słowa poza parami key: value; więcej niż jedno to błąd.
      def parse_positional(text)
        words = text.gsub(PARAM, ' ').split
        raise ArgumentError, "Unexpected arguments: #{words.join(' ')}" if words.size > 1

        words.first
      end

      def parse_params(text)
        params = {}
        text.scan(PARAM).each do |key, val|
          val = val.delete_prefix('"').delete_suffix('"') if val.start_with?('"')
          params[key] = val
        end
        params
      end
    end

    class YtVideo < Liquid::Tag
      DEFAULT_TITLE = "Youtube Video"
      # ID, opcjonalnie tytuł w cudzysłowie: {% yt_video ID "Tytuł" %}
      MARKUP = /\A\s*(\S*)(?:\s+(?:"(.*)"|'(.*)'))?\s*\z/m

      def initialize(tag_name, markup, tokens)
        super
        match = MARKUP.match(markup)
        raise Liquid::SyntaxError, "Invalid yt_video syntax: #{markup.inspect}" unless match

        @video_id = match[1]
        title = (match[2] || match[3]).to_s.strip
        @title = title.empty? ? DEFAULT_TITLE : title

        if @video_id.empty? || !valid_video_id?(@video_id)
          raise Liquid::SyntaxError, "Invalid video ID: #{@video_id.inspect}"
        end
      end

      def render(_context)
        <<~HTML
          <div class="video">
            <iframe title="#{CGI.escapeHTML(@title)}" src="https://www.youtube-nocookie.com/embed/#{@video_id}" loading="lazy" allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share" allowfullscreen></iframe>
          </div>
        HTML
      end

      private

      def valid_video_id?(video_id)
        video_id.match?(/\A[\w-]{11}\z/)
      end

    end

    # A tag that displays book information with cover image in a structured format.
    # 
    # Usage:
    #   {% book "Title" "Author" "2024" "1234567890" "https://example.com/cover.jpg" %}
    #
    # Optional language parameter:
    #   {% book "Title" "Author" "2024" "1234567890" "https://example.com/cover.jpg" lang:pl %}
    #
    # Optional genre (extra row after the year, label from the dictionary key `genre`, default "Gatunek"):
    #   {% book "Title" "Author" "2024" "" "/cover.jpg" genre:"Viking Metal" %}
    #
    # Optional cover size (reserves space, avoids layout shift); the cover is always lazy-loaded:
    #   {% book "Title" "Author" "2024" "1234567890" "/cover.jpg" width:120 height:180 %}
    #
    # The tag requires:
    # - Title (in quotes)
    # - Author (in quotes) 
    # - Publication year: starts with 4 digits, anything after a space is allowed
    #   and shown as is (HTML-escaped), e.g. "2019 (2018 EN)"
    # - ISBN (can be empty string)
    # - Cover image URL
    #
    # Language support:
    # - Default language is 'en'
    # - Language files should be in _data/lang/[lang_code].yml
    # - Language codes must be 2 letters (e.g. en, pl, de)
    class Book < Liquid::Tag
      include Dimensions

      # Minimum number of required arguments (title, author, year, isbn, cover_url)
      MIN_ARGS = 5
      # Rok: cztery cyfry, opcjonalnie spacja i dowolny dopisek, np. "2019 (2018 EN)"
      YEAR_FORMAT = /\A\d{4}(?:\s.*)?\z/m

      def initialize(tag_name, markup, tokens)
        super

        args = Shellwords.split(markup)
        raise Liquid::SyntaxError, "Invalid usage" if args.size < MIN_ARGS

        @title, @author, @year, @isbn, @cover_url = args[0..4].map { _1.delete('"') }

        unless @year.match?(YEAR_FORMAT)
          raise Liquid::SyntaxError, "Invalid publication year: #{@year.inspect}"
        end

        lang_arg = args.find { |s| s.start_with?("lang:") }
        @lang = lang_arg&.split(":", 2)&.last || "en"

        unless @lang.match?(/\A[a-z]{2}\z/i)
          raise Liquid::SyntaxError, "Invalid language code: #{@lang.inspect}"
        end

        @genre = args[5..].to_a.find { |a| a.start_with?("genre:") }&.split(":", 2)&.last.to_s.strip
        @genre = nil if @genre&.empty?

        @width = parse_dimension(args, "width")
        @height = parse_dimension(args, "height")

        # Inicjalizacja LanguageManager
        lang_data_path = File.join(Dir.pwd, '_data', 'lang') # Katalog z plikami językowymi
        config_path = File.join(Dir.pwd, '_config.yml') # Ścieżka do pliku `_config.yml`
        @language_manager = Koziolekweb::LanguageSupport::LanguageManager.new(config_path, lang_data_path)
      end

      def render(_context)
        title_html  = CGI.escapeHTML(@title)
        author_html = CGI.escapeHTML(@author)
        year_html   = CGI.escapeHTML(@year)
        isbn_html   = CGI.escapeHTML(@isbn.to_s)
        label_title = @language_manager.translate('title', @lang, 'Tytuł')
        label_author = @language_manager.translate('author', @lang, 'Autor')
        label_year = @language_manager.translate('year', @lang, 'Rok')
        label_isbn = @language_manager.translate(identifier_key, @lang, identifier_label)
        label_genre = @language_manager.translate('genre', @lang, 'Gatunek')
        cover_alt = @language_manager.translate(cover_alt_key, @lang, cover_alt_default)
                                     .gsub('%{title}', @title)
                                     .gsub('%{author}', @author)

        <<~HTML
          <div class="book">
            <img src="#{@cover_url}" alt="#{cover_alt}" title="#{@title}" class="cover" loading="lazy"#{dimension_attrs} />
            <div class="book_desc">
              <ul>
                <li><span>#{label_title}: </span>#{title_html}</li>
                <li><span>#{label_author}: </span>#{author_html}</li>
                <li><span>#{label_year}: </span>#{year_html}</li>
                #{@genre ? "<li><span>#{label_genre}: </span>#{CGI.escapeHTML(@genre)}</li>" : ""}
                #{@isbn.to_s.empty? ? "" : "<li><span>#{label_isbn}: </span>#{isbn_html}</li>"}
              </ul>
            </div>
          </div>
        HTML
      end

      private

      def dimension_attrs
        attrs = +""
        attrs << %( width="#{@width}") if @width
        attrs << %( height="#{@height}") if @height
        attrs
      end

      # Klucz słownika i domyślna etykieta identyfikatora (nadpisywane w Album).
      def identifier_key = 'isbn'
      def identifier_label = 'ISBN'

      # Klucz słownika i domyślny tekst alt okładki (nadpisywane w Album).
      def cover_alt_key = 'cover_alt'
      def cover_alt_default = 'Okładka książki %{title} autorstwa %{author}'
    end

    # A tag that displays album (music release) information with cover image.
    # Identical to {% book %}, but the identifier is labelled ISMN instead of ISBN.
    #
    # Usage:
    #   {% album "Title" "Artist" "2024" "9790000000000" "https://example.com/cover.jpg" %}
    #   {% album "Title" "Artist" "2024" "" "https://example.com/cover.jpg" lang:pl %}
    #
    # The ISMN may be an empty string - the ISMN row is then omitted.
    # Dictionary keys: title, author, year, genre, ismn, album_cover_alt.
    class Album < Book
      private

      def identifier_key = 'ismn'
      def identifier_label = 'ISMN'

      def cover_alt_key = 'album_cover_alt'
      def cover_alt_default = 'Okładka albumu %{title} wykonawcy %{author}'
    end

    # Osadzony film z serwisu innego niż YouTube (YouTube zostaje w yt_video).
    #
    # Usage:
    #   {% embed vimeo 9498000 "Samurai" %}
    #   {% embed dailymotion x92k47 "Trailer 2 – The Hunt For Gollum" %}
    #   {% embed vimeo 9498000 "Samurai" width:800 height:450 %}
    #
    # - serwis: vimeo albo dailymotion (nieznany rzuca Liquid::SyntaxError; nowy = wpis w PROVIDERS)
    # - id filmu: liczba dla vimeo, dla dailymotion znaki alfanumeryczne (opcjonalnie z końcówką `_slug`)
    # - tytuł: wymagany (WCAG 4.1.2), escapowany HTML
    # - width / height (opcjonalne): liczby całkowite > 0, atrybuty iframe; domyślny rozmiar 16:9
    #   wynika z kontenera div.video, tak samo jak w yt_video
    #
    # Iframe ma zawsze loading="lazy" i allowfullscreen.
    class Embed < Liquid::Tag
      include Dimensions

      PROVIDERS = {
        "vimeo" => { url: "https://player.vimeo.com/video/%{id}", id: /\A\d+\z/ },
        "dailymotion" => { url: "https://www.dailymotion.com/embed/video/%{id}", id: /\A[a-z0-9]+(?:_[\w-]+)?\z/i }
      }.freeze

      def initialize(tag_name, markup, tokens)
        super

        begin
          args = Shellwords.split(markup)
        rescue ArgumentError => e
          raise Liquid::SyntaxError, "Invalid embed syntax: #{e.message}"
        end

        positional = args.reject { |a| a.start_with?("width:", "height:") }
        unless positional.size == 3
          raise Liquid::SyntaxError, 'Invalid usage: {% embed vimeo 123456 "Title" %}'
        end

        provider, @video_id, title = positional.map(&:strip)
        @provider = PROVIDERS[provider.downcase]
        unless @provider
          raise Liquid::SyntaxError, "Unknown embed provider #{provider.inspect} (allowed: #{PROVIDERS.keys.join(', ')})"
        end

        unless @video_id.match?(@provider[:id])
          raise Liquid::SyntaxError, "Invalid #{provider.downcase} video ID: #{@video_id.inspect}"
        end

        raise Liquid::SyntaxError, "Missing title (required for accessibility)" if title.empty?

        @title = title
        @width = parse_dimension(args, "width")
        @height = parse_dimension(args, "height")
      end

      def render(_context)
        src = format(@provider[:url], id: @video_id)
        size = +""
        size << %( width="#{@width}") if @width
        size << %( height="#{@height}") if @height

        <<~HTML
          <div class="video">
            <iframe title="#{CGI.escapeHTML(@title)}" src="#{src}" loading="lazy"#{size} allowfullscreen></iframe>
          </div>
        HTML
      end
    end

    # Obraz z podpisem (zamiast span.pictit).
    #
    # Usage:
    #   {% figure "/img/x.jpg" alt:"Opis obrazka" caption:"Podpis" width:320 height:240 link:"/img/x-full.jpg" %}
    #   {% figure "/img/x.jpg" alt:"" %}
    #
    # - adres obrazka: pierwszy argument (wymagany)
    # - alt: wymagany, pusty ciąg dozwolony dla obrazków dekoracyjnych
    # - caption (opcjonalny): podpis w <figcaption>, escapowany HTML
    # - link (opcjonalny): adres, do którego prowadzi obrazek
    # - width / height (opcjonalne): liczby całkowite > 0
    #
    # Obrazek ma zawsze loading="lazy". Tag umieszczaj w osobnej linii z pustymi liniami wokół.
    class Figure < Liquid::Tag
      include Dimensions

      OPTIONS = %w[alt caption link width height].freeze

      def initialize(tag_name, markup, tokens)
        super

        begin
          args = Shellwords.split(markup)
        rescue ArgumentError => e
          raise Liquid::SyntaxError, "Invalid figure syntax: #{e.message}"
        end

        positional = args.reject { |a| OPTIONS.any? { |o| a.start_with?("#{o}:") } }
        unless positional.size == 1 && !positional.first.strip.empty?
          raise Liquid::SyntaxError, 'Invalid usage: {% figure "/img.jpg" alt:"..." caption:"..." %}'
        end

        @src = positional.first.strip
        @alt = option(args, "alt")
        raise Liquid::SyntaxError, "Missing alt (use alt:\"\" for a decorative image)" if @alt.nil?

        @caption = option(args, "caption")&.strip
        @caption = nil if @caption&.empty?
        @link = option(args, "link")&.strip
        @link = nil if @link&.empty?
        @width = parse_dimension(args, "width")
        @height = parse_dimension(args, "height")
      end

      def render(_context)
        img = %(<img src="#{CGI.escapeHTML(@src)}" alt="#{CGI.escapeHTML(@alt)}" loading="lazy"#{size_attrs} />)
        img = %(<a href="#{CGI.escapeHTML(@link)}">#{img}</a>) if @link
        caption = @caption ? "\n  <figcaption>#{CGI.escapeHTML(@caption)}</figcaption>" : ""

        "<figure>\n  #{img}#{caption}\n</figure>\n"
      end

      private

      # Wartość opcji name:... (nil, gdy jej nie ma; pusty ciąg dla name:"").
      def option(args, name)
        arg = args.find { |a| a.start_with?("#{name}:") }
        arg&.split(":", 2)&.last
      end

      def size_attrs
        attrs = +""
        attrs << %( width="#{@width}") if @width
        attrs << %( height="#{@height}") if @height
        attrs
      end
    end

    # Link do artykułu na Wikipedii z ikoną "W".
    #
    # Usage:
    #   {% wiki Fred_Brooks "Frederick Brooks" %}
    #   {% wiki "Złożoność cyklomatyczna" "złożoność" lang:pl %}
    #   {% wiki Heinrich_Ignaz_Biber lang:en %}
    #
    # - artykuł: nazwa jak w URL-u (spacje zamieniane na `_`, już zakodowane `%XX`,
    #   polskie znaki i nawiasy zostają bez zmian)
    # - tekst linku (opcjonalny): domyślnie nazwa artykułu ze spacjami; jest escapowany HTML,
    #   poza dozwolonymi znacznikami (ALLOWED_TAGS), np. <acronym title='...'>DSL</acronym>
    # - lang:xx (opcjonalny): wersja językowa Wikipedii, domyślnie język strony z _config.yml
    #
    # Klucze słownika (_data/lang/<lang>.yml): wiki_title (domyślnie angielskie
    # "From Wikipedia the definition of: %{title}", %{title} to nazwa artykułu ze spacjami zamiast `_`), wiki_icon_label (domyślnie "Artykuł w Wikipedii").
    class Wiki < Liquid::Tag
      DEFAULT_TITLE = "From Wikipedia the definition of: %{title}"
      DEFAULT_ICON_LABEL = "Artykuł w Wikipedii"
      # Znaki, które zostają w URL-u bez kodowania (w tym już zakodowane %XX).
      URL_SAFE = /[A-Za-z0-9\-._~!*'():@\/]/
      # Znaczniki dozwolone w tekście linku; title (w cudzysłowie) tylko dla acronym i abbr.
      ALLOWED_TAGS = %w[acronym abbr samp em strong].freeze
      TITLED_TAGS = %w[acronym abbr].freeze

      def initialize(tag_name, markup, tokens)
        super

        begin
          args = Shellwords.split(markup)
        rescue ArgumentError => e
          raise Liquid::SyntaxError, "Invalid wiki syntax: #{e.message}"
        end

        lang_arg = args.find { |s| s.start_with?("lang:") }
        args.delete(lang_arg) if lang_arg
        raise Liquid::SyntaxError, "Invalid usage: {% wiki Article \"text\" lang:pl %}" unless (1..2).cover?(args.size)

        @article = args[0].strip.tr(" ", "_")
        raise Liquid::SyntaxError, "Missing article name" if @article.empty?

        @text = args[1]&.strip
        @lang = lang_arg&.split(":", 2)&.last

        if @lang && !@lang.match?(/\A[a-z]{2,3}\z/i)
          raise Liquid::SyntaxError, "Invalid language code: #{@lang.inspect}"
        end

        lang_data_path = File.join(Dir.pwd, '_data', 'lang')
        config_path = File.join(Dir.pwd, '_config.yml')
        @language_manager = Koziolekweb::LanguageSupport::LanguageManager.new(config_path, lang_data_path)
      end

      def render(_context)
        lang = (@lang || @language_manager.default_language).downcase
        readable = decode(@article).tr("_", " ")
        text = @text.nil? || @text.empty? ? readable : @text
        title = @language_manager.translate('wiki_title', lang, DEFAULT_TITLE).gsub('%{title}') { readable }
        icon_label = @language_manager.translate('wiki_icon_label', lang, DEFAULT_ICON_LABEL)
        href = "https://#{lang}.wikipedia.org/wiki/#{encode(@article)}"

        %(<a href="#{CGI.escapeHTML(href)}" title="#{CGI.escapeHTML(title)}">#{safe_text(text)}</a>) +
          %(<sup class="wikiicon" role="img" aria-label="#{CGI.escapeHTML(icon_label)}"><em>W</em></sup>)
      end

      private

      # Koduje tylko to, co nie jest jeszcze bezpieczne; istniejące %XX zostają.
      def encode(article)
        article.gsub(/%\h\h|./m) do |chunk|
          if chunk.length == 3 && chunk.start_with?("%") || chunk.match?(URL_SAFE)
            chunk
          else
            chunk.bytes.map { |b| format("%%%02X", b) }.join
          end
        end
      end

      # Escapuje tekst, a potem przywraca tylko dozwolone znaczniki (bez atrybutów, a dla
      # acronym/abbr także z title). Gdy znaczniki są niezbalansowane, wszystko zostaje escapowane.
      def safe_text(text)
        escaped = CGI.escapeHTML(text)
        tags = ALLOWED_TAGS.join("|")
        titled = TITLED_TAGS.join("|")
        opening = /&lt;(#{tags})&gt;/
        opening_titled = /&lt;(#{titled})\s+title=(&quot;|&#39;)(.*?)\2&gt;/
        closing = %r{&lt;/(#{tags})&gt;}

        opens = Hash.new(0)
        closes = Hash.new(0)
        result = escaped
                 .gsub(opening_titled) { opens[$1] += 1; %(<#{$1} title="#{$3}">) }
                 .gsub(opening) { opens[$1] += 1; "<#{$1}>" }
                 .gsub(closing) { closes[$1] += 1; "</#{$1}>" }

        ALLOWED_TAGS.all? { |tag| opens[tag] == closes[tag] } ? result : escaped
      end

      # Czytelna nazwa artykułu (do tytułu i domyślnego tekstu linku).
      def decode(article)
        article.gsub(/(?:%\h\h)+/) do |m|
          [m.delete("%")].pack("H*").force_encoding("UTF-8").scrub
        end
      end
    end
  end

  module LanguageSupport
    class LanguageManager
      attr_reader :default_language
      def initialize(config_path, lang_data_path)
        @dictionary_cache = {}
        @config_path = config_path
        @lang_data_path = lang_data_path
        @default_language = load_default_language
      end

      # Pobiera tłumaczenie dla danego klucza
      def translate(key, lang = nil, default_value = nil)
        lang ||= default_language
        load_dictionary(lang)[key] || default_value
      end

      private

      # Wczytanie domyślnego języka z pliku `_config.yml`
      def load_default_language
        if File.exist?(@config_path)
          config = YAML.load_file(@config_path)
          config['lang'] || 'en'
        else
          'en'
        end
      end

      # Wczytuje słownik dla danego języka
      def load_dictionary(lang)
        @dictionary_cache[lang] ||=
          begin
            dictionary_path = File.join(@lang_data_path, "#{lang}.yml")
            if File.exist?(dictionary_path)
              YAML.safe_load(File.read(dictionary_path), aliases: true)
            else
              {}
            end
          end
      end
    end

  end
end

%w[listing offtop yt_video book album wiki figure embed].each do |tag|
  class_name = tag.split('_').map(&:capitalize).join
  begin
    klass = Koziolekweb::Tags.const_get(class_name)
    Liquid::Template.register_tag(tag, klass)
  rescue NameError
    warn "[WARN] Tag '#{tag}' not registered: Koziolekweb::Tags::#{class_name} not defined"
  end
end