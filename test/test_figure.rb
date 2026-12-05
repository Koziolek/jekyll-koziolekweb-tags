# frozen_string_literal: true

require "minitest/autorun"
require "liquid"
require_relative "../lib/jekyll/koziolekweb/tags"

class TestFigure < Minitest::Test
  def render(markup)
    Liquid::Template.parse("{% figure #{markup} %}").render
  end

  def test_full_example
    html = render('"/img/x.jpg" alt:"Opis obrazka" caption:"Podpis" width:320 height:240 link:"/img/x-full.jpg"')
    expected = <<~HTML
      <figure>
        <a href="/img/x-full.jpg"><img src="/img/x.jpg" alt="Opis obrazka" loading="lazy" width="320" height="240" /></a>
        <figcaption>Podpis</figcaption>
      </figure>
    HTML
    assert_equal expected, html
  end

  def test_minimal_with_empty_alt
    assert_equal "<figure>\n  <img src=\"/a.jpg\" alt=\"\" loading=\"lazy\" />\n</figure>\n", render('"/a.jpg" alt:""')
  end

  def test_without_caption_has_no_figcaption
    refute_includes render('"/a.jpg" alt:"x"'), "figcaption"
  end

  def test_blank_caption_is_omitted
    refute_includes render('"/a.jpg" alt:"x" caption:"  "'), "figcaption"
  end

  def test_without_link_has_no_anchor
    refute_includes render('"/a.jpg" alt:"x" caption:"c"'), "<a "
  end

  def test_blank_link_is_omitted
    refute_includes render('"/a.jpg" alt:"x" link:""'), "<a "
  end

  def test_only_width_or_only_height
    assert_includes render('"/a.jpg" alt:"x" width:100'), ' width="100" />'
    refute_includes render('"/a.jpg" alt:"x" width:100'), "height="
    assert_includes render('"/a.jpg" alt:"x" height:50'), ' height="50" />'
    refute_includes render('"/a.jpg" alt:"x" height:50'), "width="
  end

  def test_image_is_always_lazy
    assert_includes render('"/a.jpg" alt:"x"'), 'loading="lazy"'
  end

  def test_options_in_any_order_and_src_last
    html = render('alt:"x" caption:"c" "/a.jpg"')
    assert_includes html, 'src="/a.jpg"'
    assert_includes html, "<figcaption>c</figcaption>"
  end

  def test_url_with_colon_is_a_source
    assert_includes render('"https://example.com/a.jpg" alt:"x"'), 'src="https://example.com/a.jpg"'
  end

  def test_html_is_escaped
    html = render(%q("/a.jpg?x=1&y=2" alt:"a <b> & \"c\"" caption:"<i>c</i>" link:"/f?a=1&b=2"))
    refute_includes html, "<b>"
    refute_includes html, "<i>"
    assert_includes html, 'src="/a.jpg?x=1&amp;y=2"'
    assert_includes html, 'alt="a &lt;b&gt; &amp; &quot;c&quot;"'
    assert_includes html, "<figcaption>&lt;i&gt;c&lt;/i&gt;</figcaption>"
    assert_includes html, 'href="/f?a=1&amp;b=2"'
  end

  def test_alt_is_required
    assert_raises(Liquid::SyntaxError) { render('"/a.jpg"') }
    assert_raises(Liquid::SyntaxError) { render('"/a.jpg" caption:"c"') }
  end

  def test_source_is_required_and_single
    assert_raises(Liquid::SyntaxError) { render('alt:"x"') }
    assert_raises(Liquid::SyntaxError) { render('"" alt:"x"') }
    assert_raises(Liquid::SyntaxError) { render('"/a.jpg" "/b.jpg" alt:"x"') }
    assert_raises(Liquid::SyntaxError) { render("") }
  end

  def test_invalid_dimensions_raise
    ["width:abc", "width:0", "height:-5", "height:12px", "width:"].each do |arg|
      assert_raises(Liquid::SyntaxError, arg) { render(%("/a.jpg" alt:"x" #{arg})) }
    end
  end

  def test_unbalanced_quote_raises_syntax_error
    assert_raises(Liquid::SyntaxError) { render('"/a.jpg alt:"x') }
  end
end
