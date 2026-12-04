# frozen_string_literal: true

require "minitest/autorun"
require "liquid"
require_relative "../lib/jekyll/koziolekweb/tags"

class TestAlbumTag < Minitest::Test
  def render(markup)
    Liquid::Template.parse("{% #{markup} %}").render
  end

  def test_uses_ismn_label
    html = render('album "Leviathan" "Alestorm" "2008" "979-0-1234-5678-9" "/c.jpg" lang:pl')
    assert_includes html, "ISMN: "
    refute_includes html, "ISBN"
    assert_includes html, "979-0-1234-5678-9"
  end

  def test_book_still_uses_isbn
    html = render('book "T" "A" "2020" "978-1" "/c.jpg"')
    assert_includes html, "ISBN: "
    refute_includes html, "ISMN"
  end

  def test_empty_ismn_omits_row
    html = render('album "T" "A" "2020" "" "/c.jpg"')
    refute_includes html, "ISMN"
  end

  def test_album_cover_alt_and_css_class
    html = render('album "Leviathan" "Alestorm" "2008" "" "/c.jpg"')
    assert_includes html, 'class="book"'
    assert_includes html, 'alt="Okładka albumu Leviathan wykonawcy Alestorm"'
  end

  def test_requires_year
    assert_raises(Liquid::SyntaxError) { render('album "T" "A" "abcd" "" "/c.jpg"') }
  end
end
