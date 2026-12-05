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
    class Listing < Liquid::Block
      def initialize(tag_name, markup, tokens)
        super
        matched = markup.strip.match(/\A(\w+)\s+["'](.+?)["']\z/)
        if matched
          @lang = matched[1]
          @title = matched[2]
        else
          raise Liquid::SyntaxError, <<~ERROR.strip
            Invalid parameters for listing. Usage:
              {% listing lang 'title' %}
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
        listing_number = (context.registers[:listing_count][current_file] += 1)
        content = super.chomp

        markdown_converter = context.registers[:site].find_converter_instance(Jekyll::Converters::Markdown)
        title_html = markdown_converter.convert(@title).strip.sub(%r{\A<p>(.*)</p>\z}, '\1')
        markdown_code = "```#{@lang}\n#{content}\n```"
        code_html = markdown_converter.convert(markdown_code).strip

        <<~HTML
          <p class='listing'> Listing #{listing_number}. #{title_html}</p>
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
    # Optional cover size (reserves space, avoids layout shift); the cover is always lazy-loaded:
    #   {% book "Title" "Author" "2024" "1234567890" "/cover.jpg" width:120 height:180 %}
    #
    # The tag requires:
    # - Title (in quotes)
    # - Author (in quotes) 
    # - Publication year (4 digits)
    # - ISBN (can be empty string)
    # - Cover image URL
    #
    # Language support:
    # - Default language is 'en'
    # - Language files should be in _data/lang/[lang_code].yml
    # - Language codes must be 2 letters (e.g. en, pl, de)
    class Book < Liquid::Tag
      # Minimum number of required arguments (title, author, year, isbn, cover_url)
      MIN_ARGS = 5

      def initialize(tag_name, markup, tokens)
        super

        args = Shellwords.split(markup)
        raise Liquid::SyntaxError, "Invalid usage" if args.size < MIN_ARGS

        @title, @author, @year, @isbn, @cover_url = args[0..4].map { _1.delete('"') }

        unless @year.match?(/\A\d{4}\z/)
          raise Liquid::SyntaxError, "Invalid publication year: #{@year.inspect}"
        end

        lang_arg = args.find { |s| s.start_with?("lang:") }
        @lang = lang_arg&.split(":", 2)&.last || "en"

        unless @lang.match?(/\A[a-z]{2}\z/i)
          raise Liquid::SyntaxError, "Invalid language code: #{@lang.inspect}"
        end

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
                #{@isbn.to_s.empty? ? "" : "<li><span>#{label_isbn}: </span>#{isbn_html}</li>"}
              </ul>
            </div>
          </div>
        HTML
      end

      private

      # Opcjonalny wymiar okładki: width:120 / height:180 (liczba całkowita > 0).
      def parse_dimension(args, name)
        arg = args.find { |s| s.start_with?("#{name}:") }
        return nil unless arg

        value = arg.split(":", 2).last
        unless value.match?(/\A[1-9]\d*\z/)
          raise Liquid::SyntaxError, "Invalid #{name}: #{value.inspect}"
        end
        value
      end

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
    # Dictionary keys: title, author, year, ismn, album_cover_alt.
    class Album < Book
      private

      def identifier_key = 'ismn'
      def identifier_label = 'ISMN'

      def cover_alt_key = 'album_cover_alt'
      def cover_alt_default = 'Okładka albumu %{title} wykonawcy %{author}'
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

%w[listing offtop yt_video book album].each do |tag|
  class_name = tag.split('_').map(&:capitalize).join
  begin
    klass = Koziolekweb::Tags.const_get(class_name)
    Liquid::Template.register_tag(tag, klass)
  rescue NameError
    warn "[WARN] Tag '#{tag}' not registered: Koziolekweb::Tags::#{class_name} not defined"
  end
end