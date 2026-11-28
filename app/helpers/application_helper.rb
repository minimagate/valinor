module ApplicationHelper
  ICONS = Rails.root.join("app/icons")

  # Inline Lucide icon (https://lucide.dev, ISC licence).
  def icon(name, size: 18)
    svg = File.read(ICONS.join("#{name}.svg"))
    svg.sub(/width="24"\s+height="24"/, %(width="#{size}" height="#{size}")).sub("<svg", %(<svg aria-hidden="true" focusable="false")).html_safe
  end

  def prose(text) = Prose::Renderer.call(text)

  # A title that may contain TeX, as inline HTML.
  def inline_math(text) = Prose::Renderer.inline(text)

  def conversation_date(conversation) = conversation.updated_at.strftime("%b %-d")
end
