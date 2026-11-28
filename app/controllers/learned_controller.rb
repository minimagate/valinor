class LearnedController < ApplicationController
  before_action { @block = Block.find_by!(uid: params[:block_uid]) }

  def create
    @block.learn!
    redirect_back_or_to block_path(@block), status: :see_other
  end

  def destroy
    @block.unlearn!
    redirect_back_or_to block_path(@block), status: :see_other
  end
end
