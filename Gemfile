source "https://rubygems.org"

gem "rails", "~> 8.0"
gem "propshaft"
gem "pg", "~> 1.1"
gem "puma", ">= 5.0"
gem "importmap-rails"
gem "turbo-rails"
gem "stimulus-rails"
gem "tzinfo-data", platforms: %i[ windows jruby ]

gem "solid_cache"
gem "solid_queue"
gem "solid_cable"

gem "bootsnap", require: false
gem "kamal", require: false
gem "thruster", require: false

# Login (has_secure_password)
gem "bcrypt", "~> 3.1.7"
# CSV bank statement import (csv left the default gems in Ruby 3.4)
gem "csv"
# Czech + English locale data (dates, numbers, validation messages, plural rules)
gem "rails-i18n", "~> 8.0"
# Google Drive document storage
gem "google-apis-drive_v3"
gem "googleauth"

group :development, :test do
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"
  gem "brakeman", require: false
  gem "bundler-audit", require: false
  gem "rubocop-rails-omakase", require: false
end

group :development do
  gem "web-console"
end

group :test do
  gem "capybara"
  gem "selenium-webdriver"
end
