# Idempotent: safe to run repeatedly.

# --- Country rulesets -------------------------------------------------------
# Rule values are DATA, so changing them (or adding a country) needs no code change.
# NOTE: verify these against current legislation before relying on them.
Ruleset.find_or_create_by!(country: "CZ") do |r|
  r.name = "Česká republika"
  r.currency = "CZK"
  r.default_locale = "cs"
  r.data = {
    "vat_rates" => { "standard" => 21, "reduced" => 12 },
    "max_deposit_months_of_rent" => 3,
    "verified" => false
  }
end

# --- First admin user -------------------------------------------------------
email = ENV["ADMIN_EMAIL"].presence || (Rails.env.production? ? nil : "admin@example.com")
password = ENV["ADMIN_PASSWORD"].presence || (Rails.env.production? ? nil : "change-me-please-123")

if email && password
  User.find_or_create_by!(email: email) do |u|
    u.name = "Admin"
    u.role = "admin"
    u.locale = "cs"
    u.password = password
  end
else
  puts "Set ADMIN_EMAIL and ADMIN_PASSWORD to create the first admin user."
end
