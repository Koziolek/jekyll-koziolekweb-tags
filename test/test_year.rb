# frozen_string_literal: true

require "minitest/autorun"
require "liquid"
require_relative "../lib/jekyll/koziolekweb/tags"

# Testy na prawdziwych klasach Book/Album (test_book.rb używa atrapy).
class TestYear < Minitest::Test
  def render(klass, year)
    markup = %("T" "A" #{year} "978-1" "/c.jpg")
    tag = klass.parse(klass.name.split("::").last.downcase, markup, Liquid::Tokenizer.new(""), Liquid::ParseContext.new)
    tag.render(Liquid::Context.new)
  end

  def book(year) = render(Koziolekweb::Tags::Book, year)
  def album(year) = render(Koziolekweb::Tags::Album, year)

  def test_plain_year
    assert_includes book("2020"), "</span>2020</li>"
  end

  def test_year_with_original_edition
    assert_includes book('"2019 (2018 EN)"'), "</span>2019 (2018 EN)</li>"
  end

  def test_album_year_with_note
    assert_includes album('"2019 (1995 EN)"'), "</span>2019 (1995 EN)</li>"
  end

  def test_year_note_is_html_escaped
    html = book('"2019 <b>x</b> & y"')
    refute_includes html, "<b>x</b>"
    assert_includes html, "2019 &lt;b&gt;x&lt;/b&gt; &amp; y"
  end

  def test_invalid_years_raise
    ["abcd", "202", "20200", "2019(2018)", '"x 2019"', '"20 19"', '" 2019"', '"2019x"'].each do |year|
      assert_raises(Liquid::SyntaxError, year) { book(year) }
    end
  end

  def test_album_invalid_year_raises
    assert_raises(Liquid::SyntaxError) { album("abcd") }
  end
end
