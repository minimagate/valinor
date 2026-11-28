class ConversationsController < ApplicationController
  def new
    @course = current_course_from_params
    @conversation = nil
    @block = block_param
  end

  def show
    @conversation = Conversation.find_by!(uid: params[:uid])
    @course = @conversation.course
    return redirect_to block_path(@conversation.block, c: @conversation.uid) if @conversation.block

    Conversation.mark_interrupted(@conversation)
  end

  def create
    course = current_course_from_params
    block = block_param
    content = params[:content].to_s.strip
    return redirect_back_or_to(root_path) if content.empty?

    conversation = course.conversations.create!(block: block)
    Message.send_to_tutor!(conversation, content)
    redirect_to(block ? block_path(block, c: conversation.uid) : conversation_path(conversation), status: :see_other)
  end

  private

  def current_course_from_params
    block_param&.concept&.course || Course.find_by!(slug: params[:course])
  end

  def block_param
    @block_param ||= Block.find_by!(uid: params[:block]) if params[:block].present?
  end
end
