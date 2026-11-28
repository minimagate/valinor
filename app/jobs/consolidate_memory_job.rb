# Folds finished conversations into learning memory. At most one runs per course.
# A run is queued after every tutor turn and waits for a quiet period, so a long
# conversation is consolidated once, after it pauses.
class ConsolidateMemoryJob < ApplicationJob
  QUIET_PERIOD = 10.minutes

  queue_as :default
  limits_concurrency to: 1, key: ->(course_id) { "memory-#{course_id}" }, duration: 15.minutes
  retry_on Valinor::Error::Upstream, wait: 5.minutes, attempts: 3
  discard_on ActiveRecord::RecordNotFound

  def perform(course_id, force: false)
    course = Course.find(course_id)
    return if !force && Memory::Consolidator.recently_active?(course, QUIET_PERIOD)

    Memory::Consolidator.new(course).call
  end
end
