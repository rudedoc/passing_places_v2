# The admin pages: every step's output, with the workings, for checking the steps.
class Admin::BaseController < ApplicationController
  layout "admin"

  # On the server they ask for a password (ADMIN_PASSWORD, name "admin"), and with none set
  # nobody gets in. On this machine they are open, unless one is set.
  before_action :ask_for_password, unless: -> { Rails.env.local? && ENV["ADMIN_PASSWORD"].blank? }

  private

  def ask_for_password
    authenticate_or_request_with_http_basic("Passing Places admin") do |name, given|
      password = ENV["ADMIN_PASSWORD"].presence
      password && secure_compare(name, "admin") & secure_compare(given, password)
    end
  end

  def secure_compare(given, expected) = ActiveSupport::SecurityUtils.secure_compare(given, expected)
end
