module Valinor
  module Cli
    class BlockCommands < Base
      desc "list CPT", "List the blocks of a concept"
      def list(ref)
        run do
          blocks = ::Concept.find_by_uid!(ref).blocks.to_a
          text = blocks.map { |block| "#{block.learned? ? '✓' : ' '} #{block.uid}  #{block.title}" }.join("\n")
          respond(blocks.map { |block| Serializer.block(block, content: false) }, text)
        end
      end

      desc "create CPT", "Create a block in a concept"
      option :title, required: true
      option :file, desc: "Read the statement from FILE (or - for standard input)"
      option :content, desc: "The statement as text"
      option :source, desc: "Where the statement comes from"
      option :position, type: :numeric, desc: "1-based position among the concept's blocks"
      def create(ref)
        run do
          concept = ::Concept.find_by_uid!(ref)
          block = concept.blocks.create!(title: options[:title], source: options[:source], content: statement!)
          block.move_to(position_option) if position_option
          respond(Serializer.block(block), "Created block #{block.uid}")
        end
      end

      desc "show BLK", "Show a block's statement"
      def show(ref)
        run do
          block = ::Block.find_by_uid!(ref)
          respond(Serializer.block(block), statement_text(block))
        end
      end

      desc "update BLK", "Change a block's title, statement or source"
      option :title
      option :file, desc: "Read the statement from FILE (or - for standard input)"
      option :content, desc: "The statement as text"
      option :source
      def update(ref)
        run do
          block = ::Block.find_by_uid!(ref)
          attributes = options.slice(:title, :source).compact
          attributes[:content] = statement if options[:file] || options[:content]
          block.update!(attributes)
          respond(Serializer.block(block), "Updated block #{block.uid}")
        end
      end

      desc "move BLK", "Move a block to another position, or into another concept of the same course"
      option :concept, desc: "Target concept (default: the block's current concept)"
      option :position, type: :numeric, required: true
      def move(ref)
        run do
          block = ::Block.find_by_uid!(ref)
          target = options[:concept] ? ::Concept.find_by_uid!(options[:concept]) : block.concept
          unless target.course_id == block.concept.course_id
            raise Valinor::Error::Invalid, "Concept #{target.uid} belongs to another course"
          end

          block.move_to(position_option, parent_id: target.id)
          respond(Serializer.block(block), "Moved block #{block.uid} to position #{block.position}")
        end
      end

      desc "delete BLK", "Delete a block; its conversations are kept"
      option :yes, type: :boolean, desc: "Do not ask for confirmation"
      def delete(ref)
        run do
          block = ::Block.find_by_uid!(ref)
          confirm!("Delete block #{block.title} (#{block.uid})?")
          block.destroy!
          respond({ deleted: block.uid }, "Deleted block #{block.uid}")
        end
      end

      desc "learn BLK", "Mark a block as learned"
      def learn(ref)
        run do
          block = ::Block.find_by_uid!(ref)
          block.learn!
          respond(Serializer.block(block, content: false), "Marked learned: #{block.title}")
        end
      end

      desc "unlearn BLK", "Clear the learned mark on a block"
      def unlearn(ref)
        run do
          block = ::Block.find_by_uid!(ref)
          block.unlearn!
          respond(Serializer.block(block, content: false), "Cleared learned mark: #{block.title}")
        end
      end

      no_commands do
        def statement
          options[:file] ? read_input(options[:file]) : options[:content]
        end

        def statement!
          statement || raise(Valinor::Error::Invalid, "Give the statement with --file or --content")
        end

        def statement_text(block)
          lines = [ "#{block.title}  #{block.uid}" ]
          lines << "Learned" if block.learned?
          lines << "Changed since marked learned" if block.changed_since_learned?
          lines << "" << block.content
          lines.join("\n")
        end
      end
    end
  end
end
