# frozen_string_literal: true

require "minitest/autorun"
require "liquid"
require_relative "../lib/jekyll/koziolekweb/tags"

class TestEmbed < Minitest::Test
  def render(markup)
    Liquid::Template.parse("{% embed #{markup} %}").render
  end

  def test_vimeo
    expected = <<~HTML
      <div class="video">
        <iframe title="Samurai" src="https://player.vimeo.com/video/9498000" loading="lazy" allowfullscreen></iframe>
      </div>
    HTML
    assert_equal expected, render('vimeo 9498000 "Samurai"')
  end

  def test_dailymotion
    html = render('dailymotion x92k47 "Trailer 2 – The Hunt For Gollum"')
    assert_includes html, 'title="Trailer 2 – The Hunt For Gollum"'
    assert_includes html, 'src="https://www.dailymotion.com/embed/video/x92k47"'
    assert_includes html, ' loading="lazy" allowfullscreen>'
  end

  def test_dailymotion_id_with_slug
    id = "xptu2k_steel-panther-paris-topless-boobs-party-all-day-bataclan-2012_music"
    assert_includes render(%(dailymotion #{id} "Film")), "embed/video/#{id}\""
  end

  def test_width_and_height
    html = render('vimeo 1 "T" width:800 height:450')
    assert_includes html, ' loading="lazy" width="800" height="450" allowfullscreen>'
  end

  def test_only_one_dimension
    assert_includes render('vimeo 1 "T" width:400'), ' width="400" allowfullscreen>'
    refute_includes render('vimeo 1 "T" width:400'), "height="
  end

  def test_provider_is_case_insensitive
    assert_includes render('Vimeo 1 "T"'), "player.vimeo.com/video/1"
  end

  def test_title_is_html_escaped
    html = render(%q(vimeo 1 "A <b> & \"c\""))
    refute_includes html, "<b>"
    assert_includes html, 'title="A &lt;b&gt; &amp; &quot;c&quot;"'
  end

  def test_unknown_provider_raises
    assert_raises(Liquid::SyntaxError) { render('youtube dQw4w9WgXcQ "T"') }
    assert_raises(Liquid::SyntaxError) { render('"" 1 "T"') }
  end

  def test_invalid_ids_raise
    ['vimeo abc "T"', 'vimeo 12a "T"', 'vimeo "1 2" "T"', 'dailymotion "x y" "T"',
     'dailymotion x92k47<script> "T"', 'dailymotion _abc "T"'].each do |markup|
      assert_raises(Liquid::SyntaxError, markup) { render(markup) }
    end
  end

  def test_title_is_required
    assert_raises(Liquid::SyntaxError) { render("vimeo 1") }
    assert_raises(Liquid::SyntaxError) { render('vimeo 1 ""') }
    assert_raises(Liquid::SyntaxError) { render('vimeo 1 "  "') }
  end

  def test_too_many_arguments_raise
    assert_raises(Liquid::SyntaxError) { render('vimeo 1 "T" "extra"') }
    assert_raises(Liquid::SyntaxError) { render("") }
  end

  def test_invalid_dimensions_raise
    ["width:abc", "width:0", "height:-5", "height:12px", "width:"].each do |arg|
      assert_raises(Liquid::SyntaxError, arg) { render(%(vimeo 1 "T" #{arg})) }
    end
  end

  def test_unbalanced_quote_raises_syntax_error
    assert_raises(Liquid::SyntaxError) { render('vimeo 1 "T') }
  end
end
