require "test_helper"

class ProfilesControllerTest < ActionDispatch::IntegrationTest
  test "a user can change their name and study plan" do
    sign_in_as(users(:one))

    patch profile_path, params: { user: { name: "Taro", major: "economics", enrolled_year: 2024, expected_graduation_year: 2030 } }

    assert_redirected_to profile_path
    assert_equal [ "Taro", "economics", 2024, 2030 ],
      users(:one).reload.values_at(:name, :major, :enrolled_year, :expected_graduation_year)
  end

  test "an invalid study plan is not saved" do
    sign_in_as(users(:one))

    patch profile_path, params: { user: { major: "astrology" } }

    assert_response :unprocessable_entity
    assert_nil users(:one).reload.major
  end

  test "the demo account can change its study plan but not its name" do
    demo = DemoAccount.reset!
    sign_in_as(demo)

    get edit_profile_path
    assert_select "select[name='user[major]']"
    assert_select "input[name='user[name]']", count: 0

    patch profile_path, params: { user: { name: "Vandal", major: "law", enrolled_year: 2025, expected_graduation_year: 2031 } }

    assert_redirected_to profile_path
    assert_equal [ nil, "law", 2025, 2031 ],
      demo.reload.values_at(:name, :major, :enrolled_year, :expected_graduation_year)
  end

  test "email address and password can't be changed through the profile" do
    user = users(:one)
    sign_in_as(user)

    patch profile_path, params: { user: { email_address: "taken@example.com", password: "new password" } }

    assert_equal "one@example.com", user.reload.email_address
    assert user.authenticate("password")
  end
end
