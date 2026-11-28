module Courses
  # Builds the versioned course document described in docs/course-format.md.
  # Conversations and learning memory are never included.
  class Exporter
    def initialize(course, include_progress: false)
      @course = course
      @include_progress = include_progress
    end

    def call
      {
        "format" => Importer::FORMAT,
        "version" => Importer::VERSION,
        "course" => {
          "id" => @course.uid,
          "slug" => @course.slug,
          "title" => @course.title,
          "description" => @course.description,
          "concepts" => @course.concepts.includes(:blocks).map { |concept| concept_document(concept) }
        }.compact
      }
    end

    private

    def concept_document(concept)
      { "id" => concept.uid, "title" => concept.title, "blocks" => concept.blocks.map { |block| block_document(block) } }
    end

    def block_document(block)
      document = { "id" => block.uid, "title" => block.title, "content" => block.content, "source" => block.source }
      document["learned"] = block.learned? if @include_progress
      document.compact
    end
  end
end
