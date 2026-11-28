module Courses
  # Applies a course document (docs/course-format.md) in one transaction.
  #
  # Create mode refuses to touch an existing course. Merge mode matches records
  # by id, then by title, updates them, creates the rest and never deletes.
  class Importer
    FORMAT = "valinor.course".freeze
    VERSION = 1

    Summary = Data.define(:course_slug, :course_title, :created, :updated, :changed_since_learned)

    def initialize(document, merge: false, include_progress: false)
      @document = document
      @merge = merge
      @include_progress = include_progress
    end

    # With dry_run the import is fully executed and then rolled back, so the
    # summary reflects exactly what a real import would do.
    def call(dry_run: false)
      errors = DocumentValidator.new(@document).errors
      raise Valinor::Error::Invalid.new("The course file is invalid", details: errors) if errors.any?

      @created = Hash.new(0)
      @updated = Hash.new(0)
      @flagged = []
      summary = nil

      ActiveRecord::Base.transaction do
        course = import_course
        summary = Summary.new(course_slug: course.slug, course_title: course.title, created: @created.to_h,
                              updated: @updated.to_h, changed_since_learned: @flagged)
        raise ActiveRecord::Rollback if dry_run
      end
      summary
    rescue ActiveRecord::RecordInvalid => error
      raise Valinor::Error::Invalid.new(error.message, details: [ { path: "course", message: error.message } ])
    end

    private

    def import_course
      data = @document.fetch("course")
      course = existing_course(data)

      if course
        raise Valinor::Error::Conflict, "Course #{course.slug} already exists; use --merge to update it" unless @merge

        update_record(course, :course, title: data["title"], description: data["description"])
      else
        course = create_record(Course, :course, data, title: data["title"], description: data["description"],
                                                     slug: data["slug"].presence)
      end

      concepts = data.fetch("concepts", []).map { |concept_data| import_concept(course, concept_data) }
      reorder(concepts, course.concepts.reload)
      course
    end

    def existing_course(data)
      Course.find_by(uid: data["id"]) || Course.find_by(slug: data["slug"].presence || data["title"].parameterize)
    end

    def import_concept(course, data)
      concept = course.concepts.find_by(uid: data["id"]) if data["id"]
      concept ||= course.concepts.find_by(title: data["title"]) if @merge && data["id"].nil?
      if concept
        update_record(concept, :concept, title: data["title"])
      else
        concept = create_record(course.concepts, :concept, data, title: data["title"])
      end

      blocks = data.fetch("blocks", []).map { |block_data| import_block(course, concept, block_data) }
      reorder(blocks, concept.blocks.reload)
      concept
    end

    def import_block(course, concept, data)
      block = course.blocks.find_by(uid: data["id"]) if data["id"]
      block ||= concept.blocks.find_by(title: data["title"]) if @merge && data["id"].nil?
      attributes = { title: data["title"], content: data["content"], source: data["source"] }

      if block
        was_learned = block.learned?
        block.concept = concept
        update_record(block, :block, **attributes)
        @flagged << block.uid if was_learned && block.changed_since_learned?
      else
        block = create_record(concept.blocks, :block, data, **attributes)
      end
      apply_progress(block, data["learned"])
      block
    end

    def apply_progress(block, learned)
      return unless @include_progress && [ true, false ].include?(learned)

      learned ? (block.learn! unless block.learned?) : (block.unlearn! if block.learned?)
    end

    # Creates through a model or association, preserving the file's id when it has one.
    def create_record(target, kind, data, **attributes)
      attributes[:uid] = data["id"] if data["id"]
      @created[kind] += 1
      target.create!(**attributes)
    end

    def update_record(record, kind, **attributes)
      record.assign_attributes(attributes)
      if record.changed?
        record.save!
        @updated[kind] += 1
      end
    end

    # File order first; records that the file does not mention keep their
    # relative order after it.
    def reorder(listed, all)
      ordered = listed + (all.to_a - listed)
      ordered.each.with_index(1) { |record, index| record.update_columns(position: index) unless record.position == index }
    end
  end
end
