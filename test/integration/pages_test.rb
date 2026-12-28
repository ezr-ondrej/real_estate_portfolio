require "test_helper"

class PagesTest < ActionDispatch::IntegrationTest
  test "privacy and terms are public in both languages" do
    %w[en cs].each do |locale|
      [ privacy_path, terms_path ].each do |path|
        get path, params: { locale: locale }
        assert_response :success, "#{path} #{locale}"
      end
    end
    get privacy_path, params: { locale: "en" }
    assert_match "Privacy Policy", response.body
    assert_match "Limited Use", response.body
    get terms_path, params: { locale: "cs" }
    assert_match "Podmínky používání", response.body
  end

  test "the login page links to both" do
    get new_session_path
    assert_select "a[href=?]", privacy_path
    assert_select "a[href=?]", terms_path
  end
end
