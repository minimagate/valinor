# Read-only: memory is written by consolidation and by `valinor memory`.
class MemoriesController < ApplicationController
  def show
    @global = Memory.global
    @course_memories = Course.order(:position, :id).map { |course| [ course, Memory.for(course) ] }
  end
end
