require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "downcases and strips email_address" do
    user = User.new(email_address: " DOWNCASED@EXAMPLE.COM ")
    assert_equal("downcased@example.com", user.email_address)
  end

  test "needs a well-formed, unused email address" do
    assert_not User.new(email_address: "not an email", password: "long enough").valid?
    assert_not User.new(email_address: users(:one).email_address.upcase, password: "long enough").valid?
    assert User.new(email_address: "new@example.com", password: "long enough").valid?
  end

  test "needs a password of at least 8 characters" do
    user = User.new(email_address: "new@example.com", password: "short")
    assert_not user.valid?
    assert user.errors.of_kind?(:password, :too_short)
  end

  test "an existing user can be updated without giving a password" do
    assert users(:one).update(major: "economics")
  end

  test "rejects study plan values outside the form's options" do
    user = users(:one)
    assert_not user.update(major: "astrology")
    assert_not user.update(enrolled_semester: "winter")
    assert_not user.update(credits_goal_per_year: 500)
  end

  test "demo? is true only for the demo email address" do
    assert User.new(email_address: User::DEMO_EMAIL).demo?
    assert_not users(:one).demo?
  end
end
