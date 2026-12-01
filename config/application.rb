require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module KeioTsushin
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"

    # The app is available in English and Japanese (see ApplicationController#switch_locale)
    config.i18n.available_locales = %i[en ja]
    config.i18n.default_locale = :en
    # config.eager_load_paths << Rails.root.join("extras")

    # Where the distilled, git-ignored study notes live (see CourseGuide). Production
    # points this at the storage volume, since the notes are not in the image.
    config.x.knowledge_dir = ENV["KNOWLEDGE_DIR"].presence || Rails.root.join("knowledge")
  end
end
