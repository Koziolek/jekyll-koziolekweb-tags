# frozen_string_literal: true

require "minitest/autorun"
require "liquid"
require_relative "../lib/jekyll/koziolekweb/tags"

# Testy na prawdziwych klasach Book/Album (test_book.rb używa atrapy i nadpisuje rejestrację tagu `book`).
class TestCover < Minitest::Test
  BOOK = '"T" "A" "2020" "978-1" "/c.jpg"'

  def render(klass, markup)
    tag = klass.parse(klass.name.split("::").last.downcase, markup, Liquid::Tokenizer.new(""), Liquid::ParseContext.new)
    tag.render(Liquid::Context.new)
  end

  def book(extra = "")
    render(Koziolekweb::Tags::Book, "#{BOOK} #{extra}")
  end

  def album(extra = "")
    render(Koziolekweb::Tags::Album, "#{BOOK} #{extra}")
  end

  def test_book_cover_is_lazy
    assert_includes book, 'class="cover" loading="lazy" />'
  end

  def test_album_cover_is_lazy
    assert_includes album, ' loading="lazy"'
  end

  def test_without_dimensions_has_no_size_attributes
    refute_match(/ (width|height)=/, book)
  end

  def test_width_and_height
    assert_includes book("width:120 height:180"), 'loading="lazy" width="120" height="180" />'
  end

  def test_album_width_and_height
    html = album("width:300 height:300 lang:pl")
    assert_includes html, 'width="300" height="300"'
  end

  def test_only_width
    html = book("width:120")
    assert_includes html, ' width="120"'
    refute_includes html, "height="
  end

  def test_only_height
    html = book("height:180")
    assert_includes html, ' height="180"'
    refute_includes html, "width="
  end

  def test_dimensions_with_lang
    html = book("lang:pl width:50 height:70")
    assert_includes html, 'width="50" height="70"'
  end

  def test_invalid_dimensions_raise
    ["width:abc", "width:0", "height:-5", "height:12px", "width:", "width:1.5"].each do |arg|
      assert_raises(Liquid::SyntaxError, arg) { book(arg) }
    end
  end
end
