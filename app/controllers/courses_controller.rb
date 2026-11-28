class CoursesController < ApplicationController
  def index
    @courses = Course.order(:position, :id)
  end

  def show
    @course = current_course
    @concepts = @course.concepts.includes(:blocks)
  end

  # The Chat tab: the latest conversation, or an empty one to start.
  def chat
    latest = current_course.conversations.newest_first.first
    redirect_to latest ? conversation_path(latest) : new_conversation_path(course: current_course.slug)
  end
end
