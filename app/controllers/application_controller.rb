class ApplicationController < ActionController::Base
  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  rescue_from Valinor::Error::NotFound, with: -> { render file: Rails.public_path.join("404.html"), status: :not_found, layout: false }

  private

  def current_course = @course ||= Course.find_by!(slug: params[:course_slug] || params[:slug])
end
