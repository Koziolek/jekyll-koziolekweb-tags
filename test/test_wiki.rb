# frozen_string_literal: true

require "minitest/autorun"
require "liquid"
require "tmpdir"
require "fileutils"
require_relative "../lib/jekyll/koziolekweb/tags"

class TestWiki < Minitest::Test
  def render(markup)
    Liquid::Template.parse("{% wiki #{markup} %}").render
  end

  ICON = '<sup class="wikiicon" role="img" aria-label="Artykuł w Wikipedii"><em>W</em></sup>'

  def test_basic_link_and_icon
    html = render('Fred_Brooks "Frederick Brooks" lang:pl')
    assert_equal '<a href="https://pl.wikipedia.org/wiki/Fred_Brooks" ' \
                 'title="From Wikipedia the definition of: Fred Brooks">Frederick Brooks</a>' + ICON, html
  end

  def test_default_language_is_en_without_config
    assert_includes render("Singleton_pattern"), 'href="https://en.wikipedia.org/wiki/Singleton_pattern"'
  end

  def test_sv_and_uppercase_lang
    assert_includes render("Stockholm lang:SV"), "https://sv.wikipedia.org/wiki/Stockholm"
  end

  def test_title_has_spaces_but_href_keeps_underscores_and_encoding
    html = render('"Scala_(język_programowania)" "Scali" lang:pl')
    assert_includes html, 'href="https://pl.wikipedia.org/wiki/Scala_(j%C4%99zyk_programowania)"'
    assert_includes html, 'title="From Wikipedia the definition of: Scala (język programowania)"'
    assert_includes html, ">Scali</a>"
    refute_match(/title="[^"]*_/, html)
  end

  def test_title_for_article_with_spaces_in_quotes
    assert_includes render('"Jakub Wędrowycz" lang:pl'), 'title="From Wikipedia the definition of: Jakub Wędrowycz"'
  end

  def test_text_defaults_to_article_with_spaces
    assert_includes render("Fred_Brooks lang:pl"), ">Fred Brooks</a>"
  end

  def test_spaces_in_quoted_article
    html = render('"Złożoność cyklomatyczna" lang:pl')
    assert_includes html, "pl.wikipedia.org/wiki/Z%C5%82o%C5%BCono%C5%9B%C4%87_cyklomatyczna"
    assert_includes html, ">Złożoność cyklomatyczna</a>"
  end

  def test_raw_diacritics_are_encoded
    assert_includes render("Próchnica_(humus) lang:pl"), "/wiki/Pr%C3%B3chnica_(humus)"
  end

  def test_parentheses_are_kept
    assert_includes render("Obserwator_(wzorzec_projektowy) lang:pl"), "/wiki/Obserwator_(wzorzec_projektowy)"
  end

  def test_already_encoded_article_is_not_double_encoded
    html = render("Organizacja_Wsp%C3%B3%C5%82pracy_Kolei lang:pl")
    assert_includes html, "/wiki/Organizacja_Wsp%C3%B3%C5%82pracy_Kolei"
    refute_includes html, "%25"
    assert_includes html, 'title="From Wikipedia the definition of: Organizacja Współpracy Kolei"'
    assert_includes html, ">Organizacja Współpracy Kolei</a>"
  end

  def test_stray_percent_is_encoded
    assert_includes render("100%_zgodnosci"), "/wiki/100%25_zgodnosci"
  end

  def test_html_is_escaped
    html = render('"A&B <x>" "t <b> & \'q\'" lang:en')
    refute_includes html, "<b>"
    refute_includes html, "<x>"
    assert_includes html, "/wiki/A%26B_%3Cx%3E"
    assert_includes html, "t &lt;b&gt; &amp; &#39;q&#39;"
  end

  def test_accessible_icon
    assert_includes render("X lang:pl"), 'role="img" aria-label="Artykuł w Wikipedii"'
  end

  def test_dictionary_overrides_title_and_icon_label
    Dir.mktmpdir do |dir|
      FileUtils.mkdir_p(File.join(dir, "_data", "lang"))
      File.write(File.join(dir, "_config.yml"), "lang: pl\n")
      File.write(File.join(dir, "_data", "lang", "pl.yml"),
                 "wiki_title: \"Hasło w Wikipedii: %{title}\"\nwiki_icon_label: \"Wikipedia PL\"\n")
      Dir.chdir(dir) do
        html = render("Fred_Brooks")
        assert_includes html, "https://pl.wikipedia.org/wiki/Fred_Brooks"
        assert_includes html, 'title="Hasło w Wikipedii: Fred Brooks"'
        assert_includes html, 'aria-label="Wikipedia PL"'
      end
    end
  end

  def test_missing_article_raises
    assert_raises(Liquid::SyntaxError) { render("") }
    assert_raises(Liquid::SyntaxError) { render("lang:pl") }
  end

  def test_too_many_arguments_raises
    assert_raises(Liquid::SyntaxError) { render('A "b" "c"') }
  end

  def test_invalid_lang_raises
    assert_raises(Liquid::SyntaxError) { render("A lang:polish") }
    assert_raises(Liquid::SyntaxError) { render("A lang:p1") }
  end

  def test_unbalanced_quote_raises_syntax_error
    assert_raises(Liquid::SyntaxError) { render('A "b') }
  end

  def test_allowed_tags_in_text
    html = render(%q("Język_dziedzinowy" "<acronym title='Domain specific language'>DSLa</acronym>" lang:pl))
    assert_includes html, '>' + '<acronym title="Domain specific language">DSLa</acronym></a>'
    refute_includes html, "&lt;acronym"
  end

  def test_other_allowed_tags
    html = render('X "a <em>b</em> <strong>c</strong> <samp>d</samp> <abbr title=\"x\">e</abbr>" lang:pl')
    assert_includes html, "a <em>b</em> <strong>c</strong> <samp>d</samp> <abbr title=\"x\">e</abbr></a>"
  end

  def test_disallowed_tags_stay_escaped
    html = render('X "<script>alert(1)</script> <b>x</b> <a href=\"u\">l</a>" lang:pl')
    refute_includes html, "<script>"
    refute_includes html, "<b>"
    assert_includes html, "&lt;script&gt;"
    assert_includes html, "&lt;b&gt;x&lt;/b&gt;"
    assert_includes html, "&lt;a href="
  end

  def test_allowed_tags_do_not_take_other_attributes
    html = render('X "<em onclick=\"x()\">a</em> <acronym class=\"c\">b</acronym>" lang:pl')
    refute_includes html, "<em onclick"
    refute_includes html, "<acronym class"
    assert_includes html, "&lt;em onclick="
  end

  def test_title_attribute_is_escaped
    html = render(%q(X "<abbr title='a \"b\" & <c>'>t</abbr>" lang:pl))
    assert_includes html, '<abbr title="a &quot;b&quot; &amp; &lt;c&gt;">t</abbr>'
  end

  def test_title_not_allowed_on_em
    html = render(%q(X "<em title='x'>a</em>" lang:pl))
    assert_includes html, ">&lt;em title=&#39;x&#39;&gt;a&lt;/em&gt;</a>"
  end

  def test_unbalanced_allowed_tags_stay_escaped
    assert_includes render('X "<em>a" lang:pl'), ">&lt;em&gt;a</a>"
    assert_includes render('X "a</strong>" lang:pl'), ">a&lt;/strong&gt;</a>"
    assert_includes render('X "<em>a</em></em>" lang:pl'), ">&lt;em&gt;a&lt;/em&gt;&lt;/em&gt;</a>"
  end

  def test_href_and_title_unaffected_by_text_markup
    html = render(%q("Język_dziedzinowy" "<em>x</em>" lang:pl))
    assert_includes html, 'href="https://pl.wikipedia.org/wiki/J%C4%99zyk_dziedzinowy"'
    assert_includes html, 'title="From Wikipedia the definition of: Język dziedzinowy"'
  end
end
