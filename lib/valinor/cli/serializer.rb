module Valinor
  module Cli
    # JSON-ready hashes for the CLI. Ids are always the stable uids.
    module Serializer
      module_function

      def course(course, detail: false)
        data = { id: course.uid, slug: course.slug, title: course.title, description: course.description, position: course.position,
                 concepts: course.concepts.size, blocks: course.blocks.count, learned: course.learned_blocks_count }
        data[:concept_list] = course.concepts.includes(:blocks).map { |concept| concept(concept, detail: true) } if detail
        data
      end

      def concept(concept, detail: false)
        data = { id: concept.uid, course: concept.course.slug, title: concept.title, position: concept.position, blocks: concept.blocks.size }
        data[:block_list] = concept.blocks.map { |block| block(block, content: false) } if detail
        data
      end

      def block(block, content: true)
        data = { id: block.uid, concept: block.concept.uid, title: block.title, position: block.position, source: block.source,
                 learned: block.learned?, changed_since_learned: block.changed_since_learned? }
        data[:content] = block.content if content
        data
      end

      def conversation(conversation, messages: false)
        data = { id: conversation.uid, course: conversation.course.slug, block: conversation.block&.uid,
                 block_removed: conversation.block_removed?, title: conversation.display_title,
                 messages: conversation.messages.size, updated_at: conversation.updated_at.iso8601 }
        data[:message_list] = conversation.messages.map { |message| { role: message.role, status: message.status, content: message.content } } if messages
        data
      end

      def conversation_export(conversation)
        { id: conversation.uid, course: conversation.course.slug, title: conversation.display_title,
          block: conversation.block_title && { id: conversation.block&.uid, title: conversation.block_title },
          messages: conversation.messages.includes(:tool_executions).map do |message|
            { role: message.role, status: message.status, content: message.content,
              tool_executions: message.tool_executions.map do |execution|
                { name: execution.name, arguments: execution.arguments, result: execution.result, error: execution.error }
              end }
          end }
      end

      def progress(course)
        concepts = course.concepts.includes(:blocks).map do |concept|
          blocks = concept.blocks.map do |block|
            { id: block.uid, title: block.title, learned: block.learned?, changed_since_learned: block.changed_since_learned? }
          end
          { id: concept.uid, title: concept.title, learned: blocks.count { |block| block[:learned] }, total: blocks.size, blocks: blocks }
        end
        { course: course.slug, learned: concepts.sum { |concept| concept[:learned] }, total: concepts.sum { |concept| concept[:total] },
          concepts: concepts }
      end
    end
  end
end
