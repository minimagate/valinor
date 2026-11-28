module Valinor
  module Cli
    class CourseCommands < Base
      desc "list", "List courses"
      def list
        run do
          courses = ::Course.ordered.to_a
          text = courses.empty? ? "No courses yet. Create one with: valinor course create \"Title\"" : courses.map { |c| format("%-24s %-16s %s", c.slug, c.uid, c.title) }.join("\n")
          respond(courses.map { |course| Serializer.course(course) }, text)
        end
      end

      desc "create TITLE", "Create a course"
      option :description, desc: "Short description"
      option :slug, desc: "URL and CLI name (default: derived from the title)"
      def create(title)
        run do
          course = ::Course.create!(title: title, description: options[:description], slug: options[:slug].presence)
          respond(Serializer.course(course), "Created course #{course.slug} (#{course.uid})")
        end
      end

      desc "show COURSE", "Show a course with its concepts and blocks"
      def show(ref)
        run do
          course = ::Course.find_by_ref!(ref)
          respond(Serializer.course(course, detail: true), outline(course))
        end
      end

      desc "update COURSE", "Change a course's title, description, slug or position"
      option :title
      option :description
      option :slug
      option :position, type: :numeric
      def update(ref)
        run do
          course = ::Course.find_by_ref!(ref)
          course.update!(options.slice(:title, :description, :slug).compact_blank.symbolize_keys)
          course.move_to(position_option) if position_option
          respond(Serializer.course(course), "Updated course #{course.slug}")
        end
      end

      desc "delete COURSE", "Delete a course with its concepts, blocks, conversations and memory"
      option :yes, type: :boolean, desc: "Do not ask for confirmation"
      def delete(ref)
        run do
          course = ::Course.find_by_ref!(ref)
          confirm!("Delete course #{course.slug} and everything in it?")
          course.destroy!
          respond({ deleted: course.uid }, "Deleted course #{course.slug}")
        end
      end

      desc "import FILE", "Import a course file (see docs/course-format.md)"
      option :validate, type: :boolean, desc: "Check the file and report what would change, without changing anything"
      option :merge, type: :boolean, desc: "Update an existing course instead of refusing"
      option :include_progress, type: :boolean, desc: "Also apply the file's learned states"
      def import(file)
        run do
          document = begin
            JSON.parse(read_input(file))
          rescue JSON::ParserError => error
            raise Valinor::Error::Invalid.new("Not valid JSON: #{error.message.lines.first.strip}", details: [ { path: "", message: "JSON parse error" } ])
          end
          summary = Courses::Importer.new(document, merge: options[:merge], include_progress: options[:include_progress]).call(dry_run: options[:validate])
          respond(summary.to_h.merge(dry_run: !!options[:validate]), import_report(summary))
        end
      end

      desc "export COURSE", "Export a course as JSON"
      option :include_progress, type: :boolean, desc: "Include learned states"
      option :output, desc: "Write to FILE instead of standard output"
      def export(ref)
        run do
          document = Courses::Exporter.new(::Course.find_by_ref!(ref), include_progress: options[:include_progress]).call
          text = JSON.pretty_generate(document)
          options[:output] ? (write_output(text, options[:output]); respond({ file: options[:output] }, "Wrote #{options[:output]}")) : puts(text)
        end
      end

      no_commands do
        def outline(course)
          lines = [ "#{course.title} (#{course.slug}, #{course.uid})" ]
          course.concepts.includes(:blocks).each do |concept|
            lines << "" << "#{concept.title}  #{concept.uid}"
            concept.blocks.each { |block| lines << "  #{block.learned? ? '✓' : ' '} #{block.title}  #{block.uid}" }
          end
          lines.join("\n")
        end

        def import_report(summary)
          verb = options[:validate] ? "Valid. Would" : "Imported."
          lines = [ "#{verb} #{options[:validate] ? 'import' : ''} #{summary.course_title} (#{summary.course_slug})".squish ]
          lines << "  created: #{summary.created.map { |kind, n| "#{n} #{kind}" }.join(', ')}" if summary.created.any?
          lines << "  updated: #{summary.updated.map { |kind, n| "#{n} #{kind}" }.join(', ')}" if summary.updated.any?
          lines << "  changed since learned: #{summary.changed_since_learned.join(', ')}" if summary.changed_since_learned.any?
          lines.join("\n")
        end
      end
    end
  end
end
