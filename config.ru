# This file is used by Rack-based servers to start the application.

require_relative "config/environment"

# Render's disk is only mounted once the service starts, not during the build, so the live
# database is created and updated here. If that fails the site still runs, without saved terms.
if Rails.env.production?
  begin
    File.open(Rails.root.join("tmp", "migrate.lock").tap { |path| path.dirname.mkpath }, File::RDWR | File::CREAT) do |lock|
      lock.flock(File::LOCK_EX)
      ActiveRecord::Base.connection.migration_context.migrate
    end
  rescue StandardError => error
    Rails.logger.error("Could not prepare the database: #{error.class}: #{error.message}")
  end
end

run Rails.application
Rails.application.load_server
