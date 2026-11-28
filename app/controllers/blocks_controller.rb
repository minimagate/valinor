class BlocksController < ApplicationController
  def show
    @block = Block.includes(concept: :course).find_by!(uid: params[:uid])
    @course = @block.concept.course
    @conversations = @block.conversations.newest_first
    # Old links opened a conversation on the block page; conversations now live in the Chat tab.
    conversation = @conversations.find_by(uid: params[:c]) if params[:c].present?
    redirect_to conversation_path(conversation) if conversation
  end
end
