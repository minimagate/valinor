module Valinor
  module Cli
    class ConceptCommands < Base
      desc "list COURSE", "List the concepts of a course"
      def list(ref)
        run do
          concepts = ::Course.find_by_ref!(ref).concepts.includes(:blocks).to_a
          text = concepts.map { |concept| format("%-16s %3d  %s", concept.uid, concept.position, concept.title) }.join("\n")
          respond(concepts.map { |concept| Serializer.concept(concept) }, text)
        end
      end

      desc "create COURSE TITLE", "Create a concept in a course"
      option :position, type: :numeric, desc: "1-based position among the course's concepts"
      def create(ref, title)
        run do
          concept = ::Course.find_by_ref!(ref).concepts.create!(title: title)
          concept.move_to(position_option) if position_option
          respond(Serializer.concept(concept), "Created concept #{concept.uid}")
        end
      end

      desc "show CPT", "Show a concept with its blocks"
      def show(ref)
        run do
          concept = ::Concept.find_by_uid!(ref)
          respond(Serializer.concept(concept, detail: true), outline(concept))
        end
      end

      desc "update CPT", "Change a concept's title"
      option :title, required: true
      def update(ref)
        run do
          concept = ::Concept.find_by_uid!(ref)
          concept.update!(title: options[:title])
          respond(Serializer.concept(concept), "Updated concept #{concept.uid}")
        end
      end

      desc "move CPT", "Move a concept to another position in its course"
      option :position, type: :numeric, required: true
      def move(ref)
        run do
          concept = ::Concept.find_by_uid!(ref)
          concept.move_to(position_option)
          respond(Serializer.concept(concept), "Moved concept #{concept.uid} to position #{concept.position}")
        end
      end

      desc "delete CPT", "Delete a concept, optionally with its blocks"
      option :with_blocks, type: :boolean, desc: "Also delete the concept's blocks"
      option :yes, type: :boolean, desc: "Do not ask for confirmation"
      def delete(ref)
        run do
          concept = ::Concept.find_by_uid!(ref)
          confirm!("Delete concept #{concept.title} (#{concept.uid})#{' and its blocks' if options[:with_blocks]}?")
          concept.remove!(with_blocks: options[:with_blocks])
          respond({ deleted: concept.uid }, "Deleted concept #{concept.uid}")
        end
      end

      no_commands do
        def outline(concept)
          lines = [ "#{concept.title}  #{concept.uid}" ]
          concept.blocks.each { |block| lines << "  #{block.learned? ? '✓' : ' '} #{block.title}  #{block.uid}" }
          lines.join("\n")
        end
      end
    end
  end
end
