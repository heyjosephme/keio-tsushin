require "test_helper"

# Course keys aren't validated, and a course can leave config/courses.yml while
# enrollments still point at it. Every page that shows enrollments has to cope.
class UnknownCourseTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as(users(:one))
    @enrollment = users(:one).enrollments.create!(course_key: "gone999", season_key: "202610", status: "planned")
  end

  test "pages render with an enrollment whose course is not in the catalog" do
    travel_to Date.new(2026, 10, 1) do
      [ root_url, enrollments_url, dashboard_enrollments_url, enrollment_url(@enrollment) ].each do |url|
        %w[en ja].each do |locale|
          get url, params: { locale: locale }
          assert_response :success, "#{url} (#{locale})"
        end
      end
    end
  end

  test "the enrollment page names the missing course by its key and can still remove it" do
    get enrollment_url(@enrollment)

    assert_select "h1", "gone999"
    assert_select "form[action='#{enrollment_path(@enrollment)}'] input[name='_method'][value='delete']"
  end
end
