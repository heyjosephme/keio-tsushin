# Keio Tsushin - Distance Learning Credit Management System

A Rails 8.1 application for managing Keio University distance learning course enrollments, exam schedules, and deadlines.

## Features

- **Course Planner**: Kanban-style board to organize courses by exam season
- **Deadline Calendar**: Monthly calendar of report deadlines, exam application deadlines, and exam days, plus a widget showing the next report and application deadlines
- **Status Tracking**: Monitor progress from planning through completion (planned → report submitted → exam applied → completed)
- **Exam Season Management**: Track application and report deadlines across multiple exam periods
- **Course Catalog**: Browse courses by field, filtered to your major, and add them to your plan
- **Exam Timetable**: Preview each season's exam schedule for your courses, with a warning when two of them share an exam slot
- **Credit Dashboard**: Completed, in-progress, and planned credits, broken down by field
- **English and Japanese**: The whole interface is available in both languages; switch from the nav bar (defaults to your browser's language)
- **Study Documents**: Upload the syllabus, study handbook, and report-topic PDFs and read them in the app; courses with page references link straight to the right page

## Tech Stack

- **Ruby**: 4.0.9
- **Rails**: 8.1
- **View Layer**: Phlex-Rails 2.4 (Ruby-based views and components; ERB only for the HTML layout and mailers)
- **Frontend**: Hotwire (Turbo + Stimulus), Tailwind CSS 4
- **Database**: SQLite3 with Solid adapters (Cache, Queue, Cable)
- **JavaScript**: Import maps (no Node.js/npm required)
- **Deployment**: Kamal with Docker containers

## Getting Started

### Prerequisites

- Ruby 4.0.9
- SQLite3
- Bundler 4.0.24
- [mkcert](https://github.com/FiloSottile/mkcert) for local HTTPS (optional): `brew install mkcert && mkcert -install`

### Initial Setup

```bash
bin/setup              # Install dependencies and prepare database
bin/dev                # Start development server with Tailwind watch
```

Visit https://keio-tsushin.localhost:3000 (plain `http://` if mkcert isn't installed). You're signed in automatically as the seeded demo user, `student@example.com`; run `AUTO_LOGIN_EMAIL= bin/dev` to see the sign-in form instead.

### Database Setup

```bash
bin/rails db:migrate              # Run migrations
bin/rails db:seed                 # Create the demo account (student@example.com / password123) or reset it to its sample plan
bin/rails db:seed:replant         # Wipe every table, then seed
bin/rails user:create EMAIL=you@example.com   # Create your own account (there is no sign-up page)
```

## Development

### Running the Application

```bash
bin/dev                # HTTPS server + Tailwind CSS watch, signed in as the demo user (recommended)
bin/rails server       # Start Rails server only
bin/rails console      # Open Rails console
```

### Testing

```bash
bin/rails test                              # Run all tests
bin/rails test:system                       # Run system tests only
bin/rails test test/models/enrollment_test.rb  # Run specific test file
bin/ci                                      # Run full CI suite locally
```

### Code Quality

```bash
bin/rubocop          # Ruby style linter
bin/brakeman         # Security vulnerability scanner
bin/bundler-audit    # Check gems for vulnerabilities
bin/importmap audit  # Check JS dependencies for vulnerabilities
```

## Architecture

### View Layer - Phlex Components

This application uses **Phlex-Rails** for all page views and components (ERB remains only for the outer HTML layout and mailer templates):

- **Views**: `app/views/` - Page-level Phlex components
- **Components**: `app/components/` - Reusable Phlex components
- **Base Classes**: `Views::Base` and `Components::Base`

Example view rendering:
```ruby
# Controller
def show
  render Views::Profiles::Show.new(user: Current.user)
end
```

### Data Model

The application uses a hybrid data model:

#### YAML-Based Catalog Data (Static)
- **Courses** (`config/courses.yml`): Course catalog, grouped by field
  - Fields: humanities, social, natural, foreign_language, economics
  - Types: distance, on_campus, both
  - Optional: exam group (A–F), eligible majors, syllabus/report page references
- **Seasons** (`config/seasons.yml`): Exam seasons 2026-2027
  - Tracks: report_deadline, application_deadline, exam_start, exam_end
  - The only source of deadlines and exam dates; they are the same for all students and can't be edited in the app
- **Exam Timetable** (`config/exam_timetable.yml`): Maps exam groups to Saturday/Sunday time slots

#### Database Models (User Data)
- **User** / **Session**: Accounts and sign-in sessions (Rails 8 built-in authentication)
- **Enrollment**: Student course enrollments with status tracking

### Frontend Stack

- **Hotwire Turbo**: SPA-like navigation without page reloads
- **Stimulus**: Minimal JavaScript controllers (in `app/javascript/controllers/`)
- **Tailwind CSS 4**: Utility-first CSS with live reloading
- **Propshaft**: Asset pipeline (not Sprockets)
- **Import Maps**: JavaScript dependencies without build step

## Deployment

### Production Environment

- **Domain**: keiotsushin.heyjoseph.me
- **Server**: bumplink
- **Registry**: j0s3phj/keio_tsushin
- **SSL**: Enabled via proxy

### Deployment Commands

```bash
bin/kamal setup        # Initial deployment setup
bin/kamal deploy       # Deploy to production
bin/kamal console      # Open Rails console on production
bin/kamal shell        # Open shell on production container
bin/kamal logs         # Tail production logs
bin/kamal dbc          # Open database console on production
```

### Production Architecture

- **Web Server**: Thruster (wraps Puma, handles HTTP/2, caching, compression)
- **Background Jobs**: Solid Queue (runs in Puma process via `SOLID_QUEUE_IN_PUMA=true`)
- **Caching**: Solid Cache (database-backed)
- **WebSockets**: Solid Cable (database-backed)
- **Storage**: All databases stored in `storage/` (Docker volume)

## Configuration Files

- `config/deploy.yml` - Kamal deployment configuration
- `config/courses.yml` - Course catalog
- `config/seasons.yml` - Exam season schedules
- `config/exam_timetable.yml` - Exam group time slots
- `config/locales/en.yml`, `config/locales/ja.yml` - All interface text (English and Japanese)
- `config/importmap.rb` - JavaScript dependencies
- `config/initializers/phlex.rb` - Phlex configuration with eager loading workaround
- `config/ci.rb` - Local CI pipeline steps

The `DOCUMENT_STORAGE` environment variable sets where uploaded PDFs are kept: `browser` (IndexedDB, the default) or `server` (Active Storage).

## CI/CD Pipeline

GitHub Actions runs 5 parallel jobs on PRs and main branch:
1. `scan_ruby` - Brakeman + bundler-audit
2. `scan_js` - importmap audit
3. `lint` - RuboCop
4. `test` - Rails tests
5. `system-test` - System tests with screenshot capture on failure

Run locally: `bin/ci`

## Contributing

This is a personal project for managing Keio University distance learning credits. See `CLAUDE.md` for detailed guidance on working with this codebase.

## License

This project is for educational purposes.
