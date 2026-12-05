# frozen_string_literal: true

require "minitest/autorun"
require "jekyll"
require "jekyll/koziolekweb/tags"
require "fileutils"
require "tmpdir"

class TestListing < Minitest::Test
  def setup
    @tmp_dir = Dir.mktmpdir("jekyll-test")
    config = Jekyll::Configuration::DEFAULTS.merge({
                                                     "source" => @tmp_dir,
                                                     "destination" => File.join(@tmp_dir, "_site"),
                                                     "quiet" => true,
                                                     "markdown" => "kramdown",
                                                     "kramdown" => { "input" => "GFM" }
                                                   })

    @site = Jekyll::Site.new(Jekyll.configuration(config))
    @context = Liquid::Context.new({}, {}, {
        site: @site,
        page: { "path" => "dummy.md" },
        listing_count: {}
    })
  end

  def teardown
    FileUtils.remove_entry(@tmp_dir) if @tmp_dir && Dir.exist?(@tmp_dir)
  end

  def render_tag(lang: "ruby", title: "Example Title", content: "puts 'Hi'")
    template_str = "{% listing #{lang} \"#{title}\" %}#{content}{% endlisting %}"
    Liquid::Template.parse(template_str).render(@context)
  end

  def test_valid_markup
    output = render_tag
    assert_includes output, "Listing 1"
    assert_includes output, "Example Title"
    assert_includes output, "class=\"language-ruby "
    assert_includes output, "puts"
    assert_includes output, "'Hi'"
  end

  def test_listing_increments
    render_tag(title: "First listing")
    output = render_tag(title: "Second listing")
    assert_includes output, "Listing 2"
  end

  def test_invalid_markup_raises
    err = assert_raises(Liquid::SyntaxError) do
      Liquid::Template.parse("{% listing %}code{% endlisting %}").render!(@context)
    end
    assert_match(/Invalid parameters/, err.message)
  end

  def test_allows_markdown_in_title
    output = render_tag(title: "**Bold** _Title_")
    assert_includes output, "<strong>Bold</strong> <em>Title</em>"
  end

  def render_markup(markup, content: "puts 'Hi'")
    Liquid::Template.parse("{% listing #{markup} %}#{content}{% endlisting %}").render(@context)
  end

  def test_title_is_optional
    output = render_markup("ruby")
    assert_includes output, "<p class='listing'> Listing 1.</p>"
    assert_includes output, "class=\"language-ruby "
  end

  def test_title_is_optional_and_numbering_continues
    render_markup("ruby")
    assert_includes render_markup("ruby 'Second'"), "Listing 2. Second"
    assert_includes render_markup("java"), "<p class='listing'> Listing 3.</p>"
  end

  def test_number_forces_the_number
    assert_includes render_markup("ruby 'Title' number:5"), "Listing 5. Title"
  end

  def test_number_without_title
    assert_includes render_markup("ruby number:7"), "<p class='listing'> Listing 7.</p>"
  end

  def test_counting_continues_from_forced_number
    render_markup("ruby number:5")
    assert_includes render_markup("ruby 'Next'"), "Listing 6. Next"
  end

  def test_number_can_go_back
    render_markup("ruby")
    render_markup("ruby")
    assert_includes render_markup("ruby number:1"), "Listing 1."
    assert_includes render_markup("ruby"), "Listing 2."
  end

  def test_automatic_numbering_is_default
    assert_includes render_markup("ruby 'A'"), "Listing 1. A"
    assert_includes render_markup("ruby 'B'"), "Listing 2. B"
  end

  def test_numbering_is_per_page
    render_markup("ruby")
    @context.registers[:page] = { "path" => "other.md" }
    assert_includes render_markup("ruby"), "Listing 1."
  end

  def test_title_with_apostrophe_and_number
    # kramdown zamienia apostrof na typograficzny
    assert_match(/Listing 3\. It.s here/, render_markup(%q(ruby "It's here" number:3)))
  end

  def test_title_containing_number_text_is_not_a_number
    output = render_markup(%q(ruby "see number:9" ))
    assert_includes output, "Listing 1. see number:9"
  end

  def test_invalid_number_raises
    ["number:0", "number:abc", "number:-1", "number:", "'T' number:0", "number:3 'T'"].each do |markup|
      assert_raises(Liquid::SyntaxError, markup) { Liquid::Template.parse("{% listing ruby #{markup} %}x{% endlisting %}") }
    end
  end

  # Treść bloku zaczyna się od "\n", bo %} stoi w osobnej linii; ten newline nie należy do kodu.
  def test_leading_newline_is_not_rendered
    output = render_markup("text 'T'", content: "\nint a;\n")
    assert_includes output, "<code>int a;\n</code>"
    refute_includes output, "<code>\n"
  end

  def test_leading_crlf_is_not_rendered
    output = render_markup("text 'T'", content: "\r\nint a;\r\n")
    refute_match(/<code>\r?\n/, output)
    assert_includes output, "<code>int a;"
  end

  def test_content_without_leading_newline_is_unchanged
    output = render_markup("text 'T'", content: "int a;")
    assert_includes output, "<code>int a;\n</code>"
  end

  def test_intentional_blank_first_line_is_kept
    output = render_markup("text 'T'", content: "\n\nint a;\n")
    assert_includes output, "<code>\nint a;\n</code>"
  end
end
