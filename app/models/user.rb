class User < ApplicationRecord
  # The shared demo login shown on the sign-in page. DemoAccount resets it every night.
  DEMO_EMAIL = "student@example.com"
  DEMO_PASSWORD = "password123"
  SEMESTERS = %w[spring autumn].freeze

  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :enrollments, dependent: :destroy
  has_many_attached :documents

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  validates :email_address, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :name, length: { maximum: 100 }
  validates :major, inclusion: { in: Course::MAJORS }, allow_blank: true
  validates :enrolled_semester, inclusion: { in: SEMESTERS }, allow_blank: true
  validates :enrolled_year, :expected_graduation_year,
    numericality: { only_integer: true, in: 1950..2100 }, allow_nil: true
  validates :credits_goal_per_year, numericality: { only_integer: true, in: 1..50 }, allow_nil: true

  def demo?
    email_address == DEMO_EMAIL
  end
end
