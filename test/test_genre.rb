# frozen_string_literal: true

require "minitest/autorun"
require "liquid"
require "tmpdir"
require "fileutils"
require_relative "../lib/jekyll/koziolekweb/tags"

# Testy na prawdziwych klasach Book/Album (test_book.rb używa atrapy).
class TestGenre < Minitest::Test
  BASE = '"T" "A" "2013"'

  def render(klass, rest)
    tag = klass.parse(klass.name.split("::").last.downcase, "#{BASE} #{rest}", Liquid::Tokenizer.new(""), Liquid::ParseContext.new)
    tag.render(Liquid::Context.new)
  end

  def album(rest) = render(Koziolekweb::Tags::Album, rest)
  def book(rest) = render(Koziolekweb::Tags::Book, rest)

  def test_album_with_genre_and_empty_ismn
    html = album('"" "/c.jpg" genre:"Viking Metal"')
    assert_includes html, "<li><span>Gatunek: </span>Viking Metal</li>"
    refute_includes html, "ISMN"
  end

  def test_genre_goes_after_year
    html = album('"979-0-1" "/c.jpg" genre:"Viking Metal" lang:pl')
    assert_operator html.index("Rok: "), :<, html.index("Gatunek: ")
    assert_operator html.index("Gatunek: "), :<, html.index("ISMN: ")
  end

  def test_book_supports_genre_too
    assert_includes book('"978-1" "/c.jpg" genre:Fantasy'), "<li><span>Gatunek: </span>Fantasy</li>"
  end

  def test_without_genre_no_row
    refute_includes album('"" "/c.jpg"'), "Gatunek"
  end

  def test_blank_genre_is_omitted
    refute_includes album('"" "/c.jpg" genre:""'), "Gatunek"
    refute_includes album('"" "/c.jpg" genre:"  "'), "Gatunek"
  end

  def test_genre_is_html_escaped
    html = album('"" "/c.jpg" genre:"<b>Rock</b> & Roll"')
    refute_includes html, "<b>Rock</b>"
    assert_includes html, "&lt;b&gt;Rock&lt;/b&gt; &amp; Roll"
  end

  def test_genre_with_other_options
    html = album('"" "/c.jpg" lang:pl width:100 genre:"Viking Metal" height:100')
    assert_includes html, "Viking Metal"
    assert_includes html, 'width="100" height="100"'
  end

  def test_genre_label_from_dictionary
    Dir.mktmpdir do |dir|
      FileUtils.mkdir_p(File.join(dir, "_data", "lang"))
      File.write(File.join(dir, "_data", "lang", "en.yml"), "genre: Genre\n")
      Dir.chdir(dir) do
        assert_includes album('"" "/c.jpg" genre:Metal lang:en'), "<li><span>Genre: </span>Metal</li>"
      end
    end
  end
end
