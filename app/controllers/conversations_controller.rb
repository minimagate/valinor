class ConversationsController < ApplicationController
  PROMPT_LIMIT = 300

  # Every conversation lives in the course Chat tab. A block page links here with
  # `block` (the conversation will be about it) and a starter `prompt` for the composer.
  def new
    @course = current_course_from_params
    @conversation = nil
    @block = block_param
    @prompt = params[:prompt].to_s.strip.first(PROMPT_LIMIT).presence
  end

  def show
    @conversation = Conversation.find_by!(uid: params[:uid])
    @course = @conversation.course
    Conversation.mark_interrupted(@conversation)
  end

  # The page asks for this when live updates stop arriving, so a dropped connection never leaves it stuck.
  def sync
    @conversation = Conversation.find_by!(uid: params[:uid])
    Conversation.mark_interrupted(@conversation)
    render formats: :turbo_stream
  end

  def create
    course = current_course_from_params
    block = block_param
    content = params[:content].to_s.strip
    return redirect_back_or_to(root_path) if content.empty?

    conversation = course.conversations.create!(block: block)
    Message.send_to_tutor!(conversation, content)
    redirect_to conversation_path(conversation), status: :see_other
  end

  private

  def current_course_from_params
    block_param&.concept&.course || Course.find_by!(slug: params[:course])
  end

  def block_param
    @block_param ||= Block.find_by!(uid: params[:block]) if params[:block].present?
  end
end
