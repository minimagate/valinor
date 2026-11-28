# Renders block content and tutor replies: Markdown with TeX math.
#
# Order matters. Code is set aside first so `$` inside it stays literal, then
# math is set aside so Markdown never sees backslashes or underscores in it,
# then Markdown runs, the HTML is sanitised, and only then are the math spans
# put back (built here from escaped text, so they need no trust).
# KaTeX turns the spans into typeset math in the browser.
module Prose
  class Renderer
    CODE = /```.*?(?:```|\z)|`[^`\n]+`/m
    # $$..$$ and \[..\] are display; \(..\) and $..$ are inline. A single $ must
    # hug its content and the closing one must not be followed by a digit, so
    # "$5 and $10" stays prose.
    MATH = Regexp.union(
      /\$\$(?<display_dollars>.+?)\$\$/m,
      /\\\[(?<display_brackets>.+?)\\\]/m,
      /\\\((?<inline_parens>.+?)\\\)/m,
      /(?<![\\$])\$(?<inline_dollar>(?!\s)[^$\n]+?(?<!\s))\$(?![\d$])/
    )
    OPEN = "".freeze
    CLOSE = "".freeze
    TOKEN = /#{OPEN}(code|math)(\d+)#{CLOSE}/

    ALLOWED_TAGS = %w[p br em strong del code pre blockquote ul ol li h1 h2 h3 h4 h5 h6 hr a table thead tbody tr th td span sup sub].freeze
    ALLOWED_ATTRIBUTES = %w[href title class data-tex].freeze

    def self.call(text) = new.call(text)

    # For titles and other single lines: no Markdown, no block elements, just escaped text with math.
    def self.inline(text) = new.inline(text)

    def call(text)
      @code = []
      @math = []
      source = stash_math(stash_code(text.to_s))
      source = source.gsub(TOKEN) { Regexp.last_match(1) == "code" ? @code[Regexp.last_match(2).to_i] : Regexp.last_match(0) }
      html = sanitize(markdown.render(source))
      html.gsub(TOKEN) { Regexp.last_match(1) == "math" ? @math[Regexp.last_match(2).to_i] : "" }.html_safe
    end

    def inline(text)
      @math = []
      ERB::Util.html_escape(stash_math(text.to_s)).gsub(TOKEN) { @math[Regexp.last_match(2).to_i] }.html_safe
    end

    private

    def stash_code(text)
      text.gsub(CODE) do |match|
        @code << match
        "#{OPEN}code#{@code.size - 1}#{CLOSE}"
      end
    end

    def stash_math(text)
      text.gsub(MATH) do
        names = Regexp.last_match.named_captures.compact
        kind, tex = names.first
        @math << math_html(tex.strip, display: kind.start_with?("display"))
        "#{OPEN}math#{@math.size - 1}#{CLOSE}"
      end
    end

    def math_html(tex, display:)
      escaped = ERB::Util.html_escape(tex)
      display ? %(<span class="math math-display" data-tex="#{escaped}">#{escaped}</span>) : %(<span class="math math-inline" data-tex="#{escaped}">#{escaped}</span>)
    end

    def markdown
      @markdown ||= Redcarpet::Markdown.new(
        Redcarpet::Render::HTML.new(filter_html: true, safe_links_only: true, hard_wrap: false, link_attributes: { rel: "noopener noreferrer", target: "_blank" }),
        fenced_code_blocks: true, tables: true, autolink: true, strikethrough: true, no_intra_emphasis: true, space_after_headers: true
      )
    end

    def sanitize(html)
      ActionController::Base.helpers.sanitize(html, tags: ALLOWED_TAGS, attributes: ALLOWED_ATTRIBUTES + %w[target rel])
    end
  end
end
