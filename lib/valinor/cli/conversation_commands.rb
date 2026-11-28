module Valinor
  module Cli
    class ConversationCommands < Base
      desc "list COURSE", "List a course's conversations, newest first"
      def list(ref)
        run do
          conversations = ::Course.find_by_ref!(ref).conversations.newest_first.to_a
          text = conversations.map { |conversation| format("%-16s %s  %s", conversation.uid, conversation.updated_at.strftime("%Y-%m-%d %H:%M"), conversation.display_title) }.join("\n")
          respond(conversations.map { |conversation| Serializer.conversation(conversation) }, text)
        end
      end

      desc "show CNV", "Show a conversation's messages"
      def show(ref)
        run do
          conversation = ::Conversation.find_by_uid!(ref)
          respond(Serializer.conversation(conversation, messages: true), transcript(conversation))
        end
      end

      desc "export CNV", "Export a conversation with its messages and tool calls as JSON"
      option :output, desc: "Write to FILE instead of standard output"
      def export(ref)
        run do
          text = JSON.pretty_generate(Serializer.conversation_export(::Conversation.find_by_uid!(ref)))
          if options[:output]
            write_output(text, options[:output])
            respond({ file: options[:output] }, "Wrote #{options[:output]}")
          else
            puts text
          end
        end
      end

      no_commands do
        def transcript(conversation)
          lines = [ conversation.display_title ]
          lines << "Block: #{conversation.block_title}#{' (removed)' if conversation.block_removed?}" if conversation.block_conversation?
          conversation.messages.each { |message| lines << "#{message.role}: #{message.content}" }
          lines.join("\n")
        end
      end
    end
  end
end
