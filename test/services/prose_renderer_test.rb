require "test_helper"

class ProseRendererTest < ActiveSupport::TestCase
  def render(text) = Prose::Renderer.call(text)

  test "inline and display math become spans for KaTeX and keep their TeX intact" do
    html = render("Let $a_1 * b_2$ and \\(x^2\\).\n\n$$\\sum_{i=1}^n i$$")
    assert_includes html, '<span class="math math-inline" data-tex="a_1 * b_2">a_1 * b_2</span>'
    assert_includes html, 'data-tex="x^2"'
    assert_includes html, '<span class="math math-display" data-tex="\sum_{i=1}^n i">'
    assert_not_includes html, "<em>"
  end

  test "currency is not math" do
    assert_not_includes render("It costs $5 and then $10 more."), "math"
  end

  test "dollar signs in code stay literal" do
    html = render("Use `$x$` or\n\n```\n$$y$$\n```")
    assert_not_includes html, "data-tex"
    assert_includes html, "$x$"
  end

  test "markdown basics" do
    html = render("# Title\n\n- one\n- two\n\n**bold** and *em*")
    assert_includes html, "<h1>Title</h1>"
    assert_includes html, "<li>one</li>"
    assert_includes html, "<strong>bold</strong>"
  end

  test "raw html and scripts are removed" do
    html = render("<script>alert(1)</script><img src=x onerror=alert(1)> [x](javascript:alert(1)) <a href=\"javascript:alert(2)\">y</a>")
    assert_not_includes html, "<script"
    assert_not_includes html, "onerror"
    assert_no_match(/href="javascript/i, html)
  end

  test "math content cannot inject markup" do
    html = render("$<img src=x onerror=alert(1)>$")
    assert_not_includes html, "<img"
    assert_includes html, "&lt;img"
  end

  test "text that merely looks like a placeholder cannot pull in math or code" do
    html = render("math0 and code0")
    assert_not_includes html, "data-tex"
  end

  test "an unfinished formula while streaming stays plain text" do
    assert_not_includes render("The value $x_1 + "), "data-tex"
  end

  test "external links open safely" do
    assert_includes render("[a](https://example.com)"), 'rel="noopener noreferrer"'
  end

  test "inline titles keep their math, escape everything else and never create block markup" do
    html = Prose::Renderer.inline("Homomorphisms \\(\\mathbb{Z}/n\\mathbb{Z}\\) & <b>x</b>")
    assert_includes html, 'data-tex="\\mathbb{Z}/n\\mathbb{Z}"'
    assert_includes html, "&amp; &lt;b&gt;x&lt;/b&gt;"
    assert_not_includes html, "<p>"
    assert_not_includes Prose::Renderer.inline("1. First"), "<ol>"
  end
end
