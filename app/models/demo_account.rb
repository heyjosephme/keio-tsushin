# The public demo login (User::DEMO_EMAIL / User::DEMO_PASSWORD), printed on the
# sign-in page so visitors can try the app without an account.
#
# Anyone can sign in to it, so everything on it is disposable: reset! puts it back
# to a fresh sample plan. db/seeds.rb calls it, and in production DemoResetJob runs
# it every night (config/recurring.yml). It never touches any other user.
module DemoAccount
  SAMPLE_PLAN = [
    %w[phil101 planned],
    %w[logic101 report_submitted],
    %w[eng101 planned],
    %w[econ101 exam_applied],
    %w[law101 completed]
  ].freeze

  PROFILE = {
    name: nil, major: nil, enrolled_year: nil, enrolled_semester: nil,
    expected_graduation_year: nil, credits_goal_per_year: nil, thesis_completed: false
  }.freeze

  def self.user
    User.find_by(email_address: User::DEMO_EMAIL)
  end

  def self.reset!
    User.transaction do
      user = User.find_or_initialize_by(email_address: User::DEMO_EMAIL)
      user.update!(password: User::DEMO_PASSWORD, **PROFILE)
      user.sessions.delete_all
      user.enrollments.delete_all
      user.documents.each(&:purge_later)
      user.enrollments.create!(sample_enrollments)
      user
    end
  end

  # The first two courses go in the next season, two in the one after, one in the third.
  # Fewer than three upcoming seasons may be left in config/seasons.yml, so wrap around.
  def self.sample_enrollments
    seasons = Season.upcoming(4).map(&:key)
    return [] if seasons.empty?

    season_keys = seasons.cycle.first(3).values_at(0, 0, 1, 1, 2)
    SAMPLE_PLAN.zip(season_keys).filter_map do |(course_key, status), season_key|
      { course_key:, season_key:, status: } if Course.find(course_key)
    end
  end
end
