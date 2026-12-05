require 'minitest/autorun'
require "jekyll/koziolekweb/tags"


class TestYtVideo < Minitest::Test
  def render_tag(video_id)
    template = Liquid::Template.parse("{% yt_video #{video_id} %}")
    template.render
  end

  def test_valid_video_id
    video_id = "dQw4w9WgXcQ"
    result = render_tag(video_id)

    expected = <<~HTML
      <div class="video">
        <iframe title="Youtube Video" src="https://www.youtube-nocookie.com/embed/#{video_id}" loading="lazy" allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share" allowfullscreen></iframe>
      </div>
    HTML

    assert_equal expected.strip, result.strip
  end

  def test_video_id_with_spaces
    video_id = " dQw4w9WgXcQ " # ID z białymi znakami
    result = render_tag(video_id)

    expected = <<~HTML
      <div class="video">
        <iframe title="Youtube Video" src="https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ" loading="lazy" allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share" allowfullscreen></iframe>
      </div>
    HTML

    assert_equal expected.strip, result.strip
  end

  def test_custom_title
    result = render_tag('dQw4w9WgXcQ "Never Gonna Give You Up"')
    assert_includes result, 'title="Never Gonna Give You Up"'
    assert_includes result, 'embed/dQw4w9WgXcQ"'
  end

  def test_custom_title_single_quotes_and_apostrophe
    result = render_tag(%q(dQw4w9WgXcQ 'Rock n' Roll'))
    assert_includes result, 'title="Rock n&#39; Roll"'
  end

  def test_custom_title_is_html_escaped
    result = render_tag('dQw4w9WgXcQ "A <b>&\' \\"x"')
    refute_includes result, "<b>"
    assert_includes result, "&lt;b&gt;&amp;"
  end

  def test_blank_title_falls_back_to_default
    result = render_tag('dQw4w9WgXcQ "  "')
    assert_includes result, 'title="Youtube Video"'
  end

  def test_default_title_without_argument
    assert_includes render_tag("dQw4w9WgXcQ"), 'title="Youtube Video"'
  end

  def test_lazy_loading_attribute
    assert_includes render_tag("dQw4w9WgXcQ"), ' loading="lazy"'
  end

  def test_unquoted_extra_argument_raises
    assert_raises(Liquid::SyntaxError) { render_tag("dQw4w9WgXcQ Tytul") }
  end

  def test_empty_video_id
    video_id = "" # Pusty ID
    assert_raises(Liquid::SyntaxError) do
      render_tag(video_id)
    end
  end

  def test_blank_video_id
    video_id = "   " # Tylko białe znaki
    assert_raises(Liquid::SyntaxError) do
      render_tag(video_id)
    end
  end

  def test_invalid_characters_in_video_id
    video_id = "dQw4w9WgXcQ<script>" # Niedozwolone znaki
    assert_raises(Liquid::SyntaxError) do
      render_tag(video_id)
    end
  end

  def test_too_long_video_id
    video_id = "dQw4w9WgXcQX" # 12 znaków
    assert_raises(Liquid::SyntaxError) do
      render_tag(video_id)
    end
  end

  def test_too_short_video_id
    video_id = "abc123" # za krótki
    assert_raises(Liquid::SyntaxError) do
      render_tag(video_id)
    end
  end

  def test_valid_characters_with_dashes_and_underscores
    video_id = "abc_def-123"
    result = render_tag(video_id)

    expected = <<~HTML
    <div class="video">
      <iframe title="Youtube Video" src="https://www.youtube-nocookie.com/embed/#{video_id}" loading="lazy" allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share" allowfullscreen></iframe>
    </div>
  HTML

    assert_equal expected.strip, result.strip
  end
end
