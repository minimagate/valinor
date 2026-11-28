class MessagesController < ApplicationController
  def create
    @conversation = Conversation.find_by!(uid: params[:conversation_uid])
    content = params[:content].to_s.strip
    if content.empty? || @conversation.busy?
      head :unprocessable_entity
    else
      @user_message, @assistant_message = Message.send_to_tutor!(@conversation, content)
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_back_or_to conversation_path(@conversation), status: :see_other }
      end
    end
  end

  # Ask the running tutor job to stop; it notices within a fraction of a second.
  def stop
    message = Message.find(params[:id])
    Message.where(id: message.id, status: "streaming").update_all(status: "stopped")
    head :no_content
  end
end
