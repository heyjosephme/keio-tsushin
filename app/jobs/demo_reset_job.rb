# Nightly in production (config/recurring.yml): undo whatever visitors did to the demo account.
class DemoResetJob < ApplicationJob
  def perform
    DemoAccount.reset!
  end
end
