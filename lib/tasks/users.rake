# Accounts are made from the command line: the app has no sign-up page.
#
#   bin/rails user:create EMAIL=you@example.com     # asks for a password
#   bin/rails user:password EMAIL=you@example.com   # change it (signs that user out everywhere)
#   bin/rails user:rename EMAIL=old@example.com TO=new@example.com
#   bin/rails user:list
#
# PASSWORD=... skips the prompt. In production, run them through Kamal:
#   bin/kamal app exec -i --reuse "bin/rails user:create EMAIL=you@example.com"
#
# user:rename is how to keep a plan built on the demo login (what bin/dev signs in as):
# rename it to your own address, set a password, then `bin/rails db:seed` makes a new demo account.
namespace :user do
  desc "Create an account (EMAIL=, optional PASSWORD=)"
  task create: :environment do
    user = User.new(email_address: user_task_env("EMAIL"), password: user_task_password)
    user_task_save(user)
    puts "Created #{user.email_address}"
  end

  desc "Change an account's password and end its sessions (EMAIL=, optional PASSWORD=)"
  task password: :environment do
    user = user_task_find(user_task_env("EMAIL"))
    user.password = user_task_password
    user_task_save(user)
    user.sessions.delete_all
    puts "Password changed for #{user.email_address}"
    puts "Note: DemoAccount.reset! sets the demo password back to the public one." if user.demo?
  end

  desc "Change an account's email address, keeping its data (EMAIL=, TO=)"
  task rename: :environment do
    user = user_task_find(user_task_env("EMAIL"))
    was_demo = user.demo?
    user.email_address = user_task_env("TO")
    user_task_save(user)
    puts "#{ENV["EMAIL"]} is now #{user.email_address}"
    puts "It still has the public demo password: run bin/rails user:password EMAIL=#{user.email_address}" if was_demo
  end

  desc "List accounts"
  task list: :environment do
    User.order(:id).each do |user|
      puts "#{user.email_address}#{" (demo)" if user.demo?}: #{user.enrollments.count} enrollments, #{user.sessions.count} sessions"
    end
  end

  def user_task_env(name)
    ENV[name].presence || abort("Set #{name}=")
  end

  def user_task_find(email)
    User.find_by(email_address: email.strip.downcase) || abort("No user with email #{email}")
  end

  def user_task_password
    return ENV["PASSWORD"] if ENV["PASSWORD"].present?

    require "io/console"
    abort "Set PASSWORD= (no terminal to ask on)" unless $stdin.tty?
    password = $stdin.getpass("Password (8 characters or more): ")
    abort "Passwords did not match" unless password == $stdin.getpass("Again: ")
    password
  end

  def user_task_save(user)
    abort user.errors.full_messages.to_sentence unless user.save
  end
end
