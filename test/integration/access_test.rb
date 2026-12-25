require "test_helper"

class AccessTest < ActionDispatch::IntegrationTest
  PASSWORD = "a-long-password"

  setup do
    Ruleset.create!(country: "CZ", name: "Czechia", currency: "CZK", default_locale: "cs")
    @manager = User.create!(name: "M", email: "m@example.com", password: PASSWORD, role: "manager")
    @accountant = User.create!(name: "A", email: "a@example.com", password: PASSWORD, role: "accountant")
  end

  def sign_in(user)
    post session_path, params: { email: user.email, password: PASSWORD }
  end

  test "anonymous visitors are sent to the login page" do
    get properties_path
    assert_redirected_to new_session_path
  end

  test "manager can create a property" do
    sign_in @manager
    assert_difference "Property.count", 1 do
      post properties_path, params: { property: { name: "Main St 5", property_type: "apartment" } }
    end
  end

  test "accountant can read but not write" do
    sign_in @accountant
    get properties_path
    assert_response :success

    assert_no_difference "Property.count" do
      post properties_path, params: { property: { name: "Nope", property_type: "apartment" } }
    end
    assert_redirected_to root_path
  end

  test "accountant cannot open the user list" do
    sign_in @accountant
    get users_path
    assert_redirected_to root_path
  end

  test "accountant can switch language" do
    sign_in @accountant
    patch locale_path(locale: "cs")
    assert_equal "cs", @accountant.reload.locale
  end

  test "drive browser is closed to accountants and explains missing configuration to managers" do
    sign_in @accountant
    get drive_path
    assert_redirected_to root_path

    delete session_path
    sign_in @manager
    get drive_path
    assert_redirected_to root_path # Drive env vars are not set in tests
  end
end
