require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Nik0tin
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 7.1

    # Where the live site keeps its data. Render mounts a persistent disk here at runtime;
    # without one, production falls back to the app folder.
    data_dir = Pathname(ENV.fetch("DATA_DIR", "/var/data"))
    config.x.data_dir = data_dir.directory? && data_dir.writable? ? data_dir : nil

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")
    config.autoload_paths << File.expand_path("app/services", __dir__)
  end
end
