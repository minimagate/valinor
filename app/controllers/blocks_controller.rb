class BlocksController < ApplicationController
  def show
    @block = Block.includes(concept: :course).find_by!(uid: params[:uid])
    @course = @block.concept.course
    @conversations = @block.conversations.newest_first
    @conversation = params[:c] == "new" ? nil : (@conversations.find_by(uid: params[:c]) || @conversations.first)
    Conversation.mark_interrupted(@conversation) if @conversation
  end
end
