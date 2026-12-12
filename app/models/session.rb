class Session < ApplicationRecord
  # A session ends after this long without a request. Authentication#find_session_by_cookie
  # refreshes updated_at at most once a day, and config/recurring.yml deletes the expired rows.
  LIFETIME = 30.days

  belongs_to :user

  scope :active, -> { where(updated_at: LIFETIME.ago..) }
  scope :expired, -> { where(updated_at: ...LIFETIME.ago) }

  def refresh
    touch if updated_at < 1.day.ago
  end
end
