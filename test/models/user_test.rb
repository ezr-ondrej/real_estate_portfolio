require "test_helper"

class UserTest < ActiveSupport::TestCase
  def build(role) = User.new(name: "T", email: "#{role}@example.com", password: "a-long-password", role: role)

  test "admin and manager can write, accountant cannot" do
    assert build("admin").can_write?
    assert build("manager").can_write?
    assert_not build("accountant").can_write?
  end

  test "email is normalized and password length enforced" do
    user = build("admin")
    user.email = "  Admin@Example.COM "
    user.save!
    assert_equal "admin@example.com", user.email

    short = build("manager")
    short.email = "short@example.com"
    short.password = "short"
    assert_not short.valid?
  end
end
