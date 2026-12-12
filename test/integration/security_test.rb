require "test_helper"

class SecurityTest < ActionDispatch::IntegrationTest
  test "a session idle for longer than Session::LIFETIME no longer signs in" do
    sign_in_as(users(:one))
    get enrollments_path
    assert_response :success

    travel Session::LIFETIME + 1.day do
      get enrollments_path
      assert_redirected_to new_session_path
    end
  end

  test "a session in regular use stays alive" do
    sign_in_as(users(:one))

    3.times do
      travel Session::LIFETIME - 1.day
      get enrollments_path
      assert_response :success
    end
  end

  test "expired sessions are the ones the nightly cleanup deletes" do
    old = users(:one).sessions.create!(updated_at: (Session::LIFETIME + 1.day).ago)
    current = users(:one).sessions.create!

    Session.expired.delete_all

    assert_not Session.exists?(old.id)
    assert Session.exists?(current.id)
  end

  test "pages send a content security policy that only trusts the PDF and Dexie CDNs" do
    get new_session_path

    policy = response.headers["Content-Security-Policy"]
    assert_match "default-src 'self'", policy
    assert_match %r{script-src 'self' https://cdn\.jsdelivr\.net https://esm\.sh 'nonce-[^']+'}, policy
    assert_match "object-src 'none'", policy
    assert_match "frame-ancestors 'none'", policy
    assert_no_match(/script-src[^;]*unsafe/, policy)
  end

  test "every inline script carries the policy's nonce" do
    get new_session_path

    nonce = response.headers["Content-Security-Policy"][/'nonce-([^']+)'/, 1]
    assert_select "script:not([src])" do |scripts|
      scripts.each { |script| assert_equal nonce, script["nonce"] }
    end
  end

  test "the demo login is offered on the sign-in page and never mailed a password reset" do
    DemoAccount.reset!

    get new_session_path
    assert_select "span", text: "#{User::DEMO_EMAIL} / #{User::DEMO_PASSWORD}"

    post passwords_path, params: { email_address: User::DEMO_EMAIL }
    assert_enqueued_emails 0
  end
end
