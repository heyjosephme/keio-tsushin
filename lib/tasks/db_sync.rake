# Copy the main database (users, enrollments) between this machine and production.
# Production is the source of truth; these are for the first upload and for getting
# real data into development.
#
#   bin/rails db:pull               # production -> storage/development.sqlite3
#   bin/rails db:push               # shows what would be replaced, changes nothing
#   bin/rails db:push CONFIRM=yes   # development -> production (replaces it)
#   DRY_RUN=1 bin/rails db:pull     # print the remote commands instead of running them
#
# Both snapshot the side they overwrite first (db:backup, into storage/backups/ there),
# so a wrong copy can be undone. Neither copies PDFs: in browser mode those live in the
# browser, per site. The server, SSH user and volume come from config/deploy.yml; the
# app must already be deployed and running.
#
# db:push stops the app for a few seconds. The demo account is reset every night in
# production, so keep your own plan on your own account (see lib/tasks/users.rake).
namespace :db do
  desc "Replace the development database with a snapshot of production"
  task pull: :environment do
    abort "db:pull only runs in development" unless Rails.env.development?
    abort "Stop the dev server first (tmp/pids/server.pid exists)" if Rails.root.join("tmp/pids/server.pid").exist?

    local = DbSync.local_database
    download = Rails.root.join("tmp/db_pull.sqlite3")

    puts "Snapshotting production on #{DbSync.destination}..."
    DbSync.remote(<<~SH, out: download.to_s)
      #{DbSync.find_container}
      docker exec "$c" bin/rails db:backup >&2
      docker exec "$c" sh -c 'cat "$(ls -t storage/backups/production-*.sqlite3 | head -1)"'
    SH
    next if DbSync.dry_run?

    puts "Downloaded: #{DbSync.describe(download)}"
    Rake::Task["db:backup"].invoke if local.exist?

    ActiveRecord::Base.connection_pool.disconnect!
    FileUtils.rm_f([ "#{local}-wal", "#{local}-shm" ])
    FileUtils.mv(download, local)
    puts "Replaced #{local.relative_path_from(Rails.root)}. Run bin/rails db:migrate if this checkout is ahead of production."
    puts "bin/dev signs in as #{User::DEMO_EMAIL}; use AUTO_LOGIN_EMAIL=you@example.com bin/dev for your own account."
  end

  desc "Replace the production database with the development one (CONFIRM=yes)"
  task push: :environment do
    abort "db:push only runs in development" unless Rails.env.development?

    snapshot = Rails.root.join("tmp/db_push.sqlite3")
    snapshot.delete if snapshot.exist?
    connection = ActiveRecord::Base.connection
    connection.execute("VACUUM INTO #{connection.quote(snapshot.to_s)}")

    puts "Local snapshot: #{DbSync.describe(snapshot)}"
    User.order(:id).each do |user|
      puts "  #{user.email_address}#{" (demo: reset nightly in production)" if user.demo?}: #{user.enrollments.count} enrollments"
    end
    puts "Pending migrations are applied when the app boots, so deploy this checkout's code first."

    unless ENV["CONFIRM"] == "yes" || DbSync.dry_run?
      snapshot.delete
      abort "\nThis REPLACES every account on #{DbSync.destination}. Run again with CONFIRM=yes to do it."
    end

    puts "Uploading to #{DbSync.destination}..."
    DbSync.remote(<<~SH, in: snapshot.to_s)
      #{DbSync.find_container}
      image=$(docker inspect -f '{{.Image}}' "$c")
      docker exec "$c" bin/rails db:backup >&2
      docker stop "$c" >/dev/null
      trap 'docker start "$c" >/dev/null' EXIT
      docker run --rm -i --entrypoint sh -v #{DbSync.volume}:/rails/storage "$image" -c '
        set -e
        cd /rails/storage
        cat > production.sqlite3.incoming
        rm -f production.sqlite3-wal production.sqlite3-shm
        mv production.sqlite3.incoming production.sqlite3
      '
    SH
    snapshot.delete
    puts "Done. The app is starting again; the previous database is in storage/backups/ on the server." unless DbSync.dry_run?
  end
end

module DbSync
  module_function

  def deploy
    @deploy ||= YAML.load_file(Rails.root.join("config/deploy.yml"))
  end

  def service
    deploy.fetch("service")
  end

  def destination
    host = Array(deploy.dig("servers", "web")).first
    host = host.keys.first if host.is_a?(Hash)
    user = deploy.dig("ssh", "user")
    user ? "#{user}@#{host}" : host
  end

  # The named volume mounted at /rails/storage
  def volume
    deploy.fetch("volumes").map { |entry| entry.split(":") }.find { |_, path| path == "/rails/storage" }&.first ||
      abort("config/deploy.yml has no volume mounted at /rails/storage")
  end

  def find_container
    <<~SH.chomp
      c=$(docker ps -q --filter label=service=#{service} --filter label=role=web | head -1)
      [ -n "$c" ] || { echo "No running #{service} container on this server" >&2; exit 1; }
    SH
  end

  def dry_run?
    ENV["DRY_RUN"].present?
  end

  # Runs a script on the server; out:/in: connect a local file to its stdout/stdin.
  def remote(script, **redirects)
    script = "set -e\n#{script}"
    return puts("ssh #{destination} sh <<'REMOTE'\n#{script}REMOTE") if dry_run?

    # sh -c, because the SSH user's login shell may not be a POSIX one
    system("ssh", destination, "sh -c #{Shellwords.escape(script)}", **redirects) || abort("Remote command failed on #{destination}")
  end

  def local_database
    Pathname(ActiveRecord::Base.connection_db_config.database).expand_path(Rails.root)
  end

  def describe(path)
    database = SQLite3::Database.new(path.to_s, readonly: true)
    check = database.get_first_value("PRAGMA integrity_check")
    abort "#{path} failed its integrity check (#{check})" unless check == "ok"
    users, enrollments = %w[users enrollments].map { |table| database.get_first_value("SELECT COUNT(*) FROM #{table}") }
    "#{users} users, #{enrollments} enrollments, #{File.size(path) / 1024} KB"
  ensure
    database&.close
  end
end
