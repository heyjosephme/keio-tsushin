require "test_helper"

class DemoAccountTest < ActiveSupport::TestCase
  test "reset! creates the demo user with the sample plan" do
    assert_nil DemoAccount.user

    user = DemoAccount.reset!

    assert user.demo?
    assert User.authenticate_by(email_address: User::DEMO_EMAIL, password: User::DEMO_PASSWORD)
    assert_equal DemoAccount.sample_enrollments.size, user.enrollments.count
  end

  test "the sample plan uses real catalog and season keys" do
    travel_to Date.new(2026, 5, 1) do
      plan = DemoAccount.sample_enrollments

      assert_equal DemoAccount::SAMPLE_PLAN.size, plan.size
      plan.each do |attributes|
        assert Course.find(attributes[:course_key]), attributes[:course_key]
        assert Season.find(attributes[:season_key]), attributes[:season_key]
      end
    end
  end

  test "reset! undoes a visitor's changes" do
    user = DemoAccount.reset!
    user.update!(major: "law", name: "Visitor", password: "something else")
    user.enrollments.destroy_all
    user.enrollments.create!(course_key: "hist101", season_key: "202704", status: "completed")
    user.sessions.create!

    DemoAccount.reset!
    user.reload

    assert_nil user.major
    assert_nil user.name
    assert user.authenticate(User::DEMO_PASSWORD)
    assert_empty user.sessions
    assert_equal DemoAccount.sample_enrollments.pluck(:course_key).sort, user.enrollments.pluck(:course_key).sort
  end

  test "reset! leaves every other user alone" do
    other = users(:one)
    other.update!(major: "law")
    session = other.sessions.create!

    assert_no_changes -> { other.enrollments.order(:id).pluck(:id, :course_key, :season_key, :status) } do
      DemoAccount.reset!
      DemoResetJob.perform_now
    end

    assert_equal "law", other.reload.major
    assert Session.exists?(session.id)
  end
end
