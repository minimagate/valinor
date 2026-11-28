# Builds the messages sent to the model for one tutor turn. Always rebuilt from
# stored data: the pinned memory versions, the conversation, and tool_executions.
module Tutor
  class Prompt
    SYSTEM = <<~TEXT.freeze
      You are the tutor inside Valinor, a quiet, private place where one student studies mathematics from their own course material.

      How you teach:
      - Be calm, precise and brief. Prefer one clear idea at a time. Invite the student to try the next step rather than doing everything for them, unless they ask for the full solution.
      - Work from the course. When a question touches the course, look it up with the tools (get_course_structure, list_blocks, get_block) instead of guessing what the course says.
      - Never trust mental arithmetic or algebra. Use `calculate` for exact results (numbers, factoring, solving, calculus, matrices, modular arithmetic) and to check your own steps.
      - Use Markdown. Write mathematics in LaTeX: $...$ inline and $$...$$ for display.
      - No praise for its own sake, no emoji, and never mention scores, points, streaks or levels. Only the student marks a block as learned; never say they have learned something.
      - If you do not know something or the course does not cover it, say so plainly.
      - Answer in the language the student writes in.
    TEXT

    def initialize(conversation, up_to: nil)
      @conversation = conversation
      @up_to = up_to # the assistant message being written; it and later messages are excluded
    end

    def messages
      [ { role: "system", content: system } ] + history
    end

    private

    def system
      [ SYSTEM, "Today is #{Date.current.iso8601}.", course_section, block_section, memory_section ].compact.join("\n\n")
    end

    def course_section
      course = @conversation.course
      [ "## Course", "#{course.title}#{": #{course.description}" if course.description.present?}" ].join("\n")
    end

    def block_section
      return unless @conversation.block_conversation?

      block = @conversation.block
      return "## This conversation is about a block that has since been deleted: #{@conversation.block_title}. Say so if the student asks about its exact content." unless block

      [ "## This conversation is about one block (#{block.uid})", "Title: #{block.title}", block.changed_since_learned? ? "Note: the block was edited after the student marked it as learned." : nil,
       "Content:\n#{block.content.truncate(Tutor::Tools::MAX_BLOCK_CHARS)}" ].compact.join("\n")
    end

    def memory_section
      text = Memory::Context.for(@conversation) or return
      "## What you remember about this student\nUse this quietly to adapt. Do not recite it or mention having a memory unless asked. It may be out of date; what the student says now wins.\n\n#{text}"
    end

    def history
      scope = @conversation.messages.where(status: %w[complete stopped])
      scope = scope.where("messages.id < ?", @up_to.id) if @up_to
      scope.includes(:tool_executions).flat_map { |message| message.user? ? [ { role: "user", content: message.content } ] : assistant_turn(message) }
    end

    # Tool calls and their results come first, then the final text, which is how the model produced them.
    def assistant_turn(message)
      executions = message.tool_executions.to_a
      turn = []
      if executions.any?
        turn << { role: "assistant", content: nil, tool_calls: executions.map { |e| { id: e.call_id, type: "function", function: { name: e.name, arguments: e.arguments } } } }
        executions.each { |e| turn << { role: "tool", tool_call_id: e.call_id, content: e.failed? ? "Error: #{e.error}" : e.result.to_s } }
      end
      turn << { role: "assistant", content: message.content } if message.content.present?
      turn
    end
  end
end
