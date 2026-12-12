# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Keio Tsushin helps Keio University distance-learning (通信教育) students do four things: plan courses across exam seasons, track report and exam deadlines, spot exam-time conflicts, and keep study PDFs at hand.

Stack: Ruby 4.0, Rails 8.1, Phlex-Rails 2.4 (all page views and components), Hotwire (Turbo + Stimulus), Tailwind CSS v4 via `tailwindcss-rails`, and importmap (no Node/npm). Data lives in SQLite with Solid Cache/Queue/Cable. Deployment uses Kamal and Thruster.

## Commands

```bash
bin/setup                  # bundle, db:prepare, then exec bin/dev (--skip-server to stop before; --reset adds db:reset)
bin/dev                    # https://keio-tsushin.localhost:3000 + Tailwind watcher, signed in as the demo user
bin/rails test             # all tests except system tests
bin/rails test test/controllers/enrollments_controller_test.rb      # one file
bin/rails test test/controllers/enrollments_controller_test.rb:19   # one test, by line
bin/rails test:system      # system tests (test/system/ is currently empty)
bin/rubocop                # lint; add -a to autocorrect
bin/brakeman               # security scan
bin/ci                     # full local pipeline, defined in config/ci.rb
bin/rails db:seed:replant  # reset DB and reseed (wipes all user data, see Seeds)
bin/rails db:seed          # reset only the demo account to its sample plan (see Seeds)
bin/rails user:create EMAIL=you@example.com   # accounts are made here (no sign-up page); also user:password, user:rename, user:list
bin/rails db:pull          # production DB -> development; db:push CONFIRM=yes goes the other way (lib/tasks/db_sync.rake)
bin/rails db:backup        # snapshot the SQLite DB into storage/backups/ (BACKUP_DIR=, KEEP=); db:backups lists them
bin/kamal deploy           # deploy; aliases: bin/kamal console | shell | logs | dbc
```

`bin/ci` runs these steps in order:

1. `bin/setup --skip-server`
2. rubocop
3. bundler-audit
4. importmap audit
5. brakeman (`--exit-on-warn`)
6. `test`
7. `test:system`
8. `RAILS_ENV=test bin/rails db:seed:replant`

GitHub Actions (`.github/workflows/ci.yml`) runs the same checks as five parallel jobs, minus the seed step.

`bin/dev` gets its certificate from mkcert (issued into `tmp/certs/` on first run) and hands it to Puma through the `BINDING` env var, which `bin/rails server` reads. Without mkcert it serves plain HTTP on the same host. It stays on port 3000 because macOS lets non-root processes bind 443 only on all interfaces, which would expose the dev server to the LAN.

## Architecture

### URLs vs. controller names

Controller names don't match the URLs. Check this table before editing a page:

| URL | Controller → views | Purpose |
|---|---|---|
| `/courses`, `/courses/:id`, `/courses/new`, `/courses/dashboard` | `EnrollmentsController` → `Views::Enrollments::*` (`resources :enrollments, path: "courses"`) | The user's plan: kanban board by season, enrollment detail (`:id` is an Enrollment id), credit dashboard |
| `/catalog`, `/catalog/:key` | `CoursesController` → `Views::Catalog::*` | Browse the YAML course catalog; `:key` is a course key like `phil101`. The detail page is the course's page: details, exam slot, study materials, add-to-plan |
| `/` | `PagesController#home` | Landing page (`Views::Pages::Home`) for visitors; for signed-in users, `Views::Pages::Overview`: each course's next step (`Enrollment#next_step`), next deadlines, credit progress |
| `/deadlines` | `DeadlinesController` (index only) | Read-only monthly calendar (`Components::Calendar`) of season dates |
| `/documents` | `PagesController#documents` | PDF upload/viewer page |
| `/documents/check/:key`, `/documents/file/:key` | `DocumentsController` | JSON/file API the PDF viewer uses in server mode |

Route helpers follow the resource names, not the URLs. For example, `enrollments_path` is `/courses` and `catalog_course_path(key)` is `/catalog/:key`.

### Hybrid data model: YAML catalogs + ActiveRecord user data

- `Course` (`config/courses.yml`), `Season` (`config/seasons.yml`), and `ExamTimetable` (`config/exam_timetable.yml`) are plain Ruby classes loaded from YAML. Each file's header comment documents its schema. ActiveRecord holds only per-user data: `User`, `Session`, `Enrollment`, and Active Storage attachments.
- `Enrollment` stores `course_key`, `season_key`, and `status` (`planned → report_submitted → exam_applied → completed`). It finds its course and season (`#course`, `#season`) by YAML lookup and delegates `name`, `credits`, and `field` to the course.
  - The keys aren't validated against the catalogs. An unknown key saves fine, and then `enrollment.course` and the delegated methods return `nil`, so use `&.`.
  - Credit totals (`Enrollment.credit_stats`, `.credits_by_field`) are computed in Ruby because credits and field live in YAML. They can't be done in SQL, and the `by_field` scope does nothing.
- **A season key is the month the season starts, and its exams come three months later**: `2026_10` is October–December 2026 with exams in January 2027. `Season#name` / `#short_name` give the start month, `#exam_name` the exam month, and `#label` both (for pickers).
- **Season keys are `"YYYYMM"` strings (`"202604"`), not `"2026_04"`.** YAML reads the unquoted key `2026_04` as the integer `202604`, and `Season` converts it to a string. So `Season.find("2026_04")` returns `nil`. Fixtures that say `season_key: 2026_04` are parsed the same way and end up as `"202604"`.
- `Course.all`, `Season.all`, and `ExamTimetable.config` are cached on the class, and the dev reloader doesn't watch `config/*.yml`. Restart the server after editing those files. In a console, `Course.reload!` also works.
- `Season.upcoming(n)` returns seasons whose exams aren't over yet (`Season.past` is the rest, shown collapsed under the planner board). It drives the planner columns and every season picker. `seasons.yml` has to be extended as time passes, or the board goes empty.
- The catalog and planner show only courses for the user's major (`Course.for_major(Current.user.major)`). `majors: [all]` marks a course common to all majors, and a blank major shows everything.
- The subject-area term is **field** (分野, `Course::FIELDS`). `#field_label` gives the Japanese name. It was renamed from "category"; use "field" in new code.

### Graduation check

`GraduationCheck` (`app/models/graduation_check.rb`) holds every graduation rule as a tree of `Requirement`s (general education, specialized education, thesis, schooling) and drives the checklist on the credit dashboard. Only the economics major's rules exist; they apply whatever major the user has. Each requirement has `completed` (completed courses only) and `planned` (every course in the plan). The rules depend on catalog data: `type` (`on_campus` and `media` count as schooling, anything else as distance), `language` on foreign-language courses, and `required_for`. The thesis is not a course: it is `User#thesis_completed`, set on the profile. The class comment lists what is not checked.

### Exam timetable and conflicts

A course can have an `exam_group` (A–F), and `ExamTimetable` maps each group to a Saturday/Sunday time slot. The order depends on the season type, which comes from the `exam_start` month:

- April/July seasons (`apr_jul`) run A→F.
- October/January seasons (`oct_jan`) run F→A.

Two or more enrolled courses in the same group in one season are a conflict (`ExamTimetable.conflicts_for`). The planner board (`Views::Enrollments::Index`) and the catalog detail page (`Views::Catalog::Show`) both use this.

### Deadlines calendar

Deadlines are static and the same for every student: there is no `Deadline` model and no way for users to add or delete them. Everything comes from `config/seasons.yml` through `Season::Event` (`type` is `report`, `application`, or `exam`, with one `exam` event per day from `exam_start` to `exam_end`). `Season.events_in(range)` feeds the calendar, and `Season.next_event(type)` feeds `Components::NextDeadlines`, the widget on `/deadlines` and the planner board that shows the next report and exam application deadlines. To change or add a date, edit `seasons.yml`.

### Authentication and data scoping

The app uses Rails 8's generated authentication (`app/controllers/concerns/authentication.rb`, `Current.session` / `Current.user`). Every controller requires login unless it calls `allow_unauthenticated_access`, and `PagesController` is fully public. Always reach user data through `Current.user.enrollments` or `.documents`. That scoping is the only authorization layer.

There is no sign-up page and no change-password form: accounts and passwords are managed with the `user:*` rake tasks (`lib/tasks/users.rake`; in production through `bin/kamal app exec -i --reuse "bin/rails user:create EMAIL=…"`). The email reset flow (`PasswordsController`) exists, but production has no SMTP settings, so it sends nothing there. `User` validates the email format, a password of at least 8 characters, and the profile fields against the options the profile form offers.

Sessions end after `Session::LIFETIME` (30 days) without a request: `find_session_by_cookie` only accepts `Session.active` and refreshes `updated_at` at most once a day.

**Demo account.** `User::DEMO_EMAIL` / `User::DEMO_PASSWORD` is a public login printed on the sign-in page (`User#demo?`). Visitors share it, so treat everything on it as disposable and untrusted: `DemoAccount.reset!` puts it back to a sample plan (nightly in production through `DemoResetJob`, scheduled in `config/recurring.yml`, and on every `db:seed`). It can edit its study plan but not its name (`ProfilesController#profile_params`), and gets no reset mail. Give it no ability a stranger shouldn't have, and never keep real data on it in production.

In development, `start_auto_login_session` signs local requests in as `ENV["AUTO_LOGIN_EMAIL"]`, which `bin/dev` sets to `student@example.com` by default. Signing out therefore doesn't stick; run `AUTO_LOGIN_EMAIL= bin/dev` when working on the sign-in flow. It never activates outside development (`test/integration/auto_login_test.rb`).

### Document storage (two modes)

`Components::PdfViewer` and `pdf_viewer_controller.js` pick a backend from `ENV["DOCUMENT_STORAGE"]`:

- `browser` (the default, and production since `config/deploy.yml` doesn't set it): PDFs are stored in IndexedDB (`KeioTsushinPDFs`, via Dexie) and never reach the server.
- `server`: PDFs are Active Storage attachments on `User#documents`. Each blob has `metadata["key"]`, and `DocumentsController` finds it with a `LIKE` query on the metadata JSON. In any other mode every `DocumentsController` action returns 404, so production accepts no uploads.

The document keys are `syllabus`, `handbook`, and one `reports_*` key per field (foreign language is `reports_foreign_lang`, not `reports_foreign_language`). They are defined in `Views::Pages::Documents` and repeated in `db/seeds.rb` and `Course::REPORT_PDF_KEYS`, so keep all three in sync; `test/models/course_test.rb` checks the `Course` copy. Renaming a key orphans PDFs users have already uploaded under it. Course pages link to `/documents?pdf=<key>&page=<n>`, which opens the viewer at that page.

A Content Security Policy (`config/initializers/content_security_policy.rb`) is enforced in every environment. Scripts load only from the app, `cdn.jsdelivr.net` (pdf.js), and `esm.sh` (Dexie), and inline scripts need a nonce (`javascript_tag nonce: true`). Inline event handler attributes (`onchange: "…"`) are blocked: use a Stimulus action instead (e.g. `auto_submit_controller.js`). A new CDN or third-party script has to be added to the policy, and a blocked resource shows up only as a browser console error.

pdf.js is **not** in the importmap. `app/views/layouts/application.html.erb` loads it from jsdelivr and exposes it as `window.pdfjsLib`. Its version (`4.0.379`) also appears in `pdf_viewer_controller.js`, in the cMap/font URLs used for Japanese text, so update both together. Dexie is pinned to an esm.sh URL in `config/importmap.rb`.

### Course study materials

`Components::CourseMaterials` is shared by the catalog detail page and the enrollment page. It shows two things:

- Links from `references` in `courses.yml`: `syllabus_url` (the course's page on Keio's public syllabus site, `slbs.tsushin.keio.ac.jp/detail.php?id=…`; ids change every academic year) and `syllabus_page` / `report_page` (pages in the user's own PDFs).
- The course's `CourseGuide`: `knowledge/courses/<course_key>.md`, one card per `## ` section (report question, learning-guide passage, …). The model's class comment documents the format. Only `status: confirmed` files are shown, files are read on every request, and the markdown is rendered with kramdown through a tag safe list.

The directory is `config.x.knowledge_dir`: `knowledge/` by default, `ENV["KNOWLEDGE_DIR"]` if set (production: `/rails/storage/knowledge`, which has to be filled by hand because the files are git-ignored), and `test/fixtures/files/knowledge` in tests (made-up content only).

## Phlex Views

- Pages live at `app/views/<resource>/<action>.rb` as `Views::<Resource>::<Action> < Views::Base`. Reusable pieces are `Components::<Name>` in `app/components/`. `config/initializers/phlex.rb` maps both directories to those namespaces. It also contains an eager-load workaround for phlex-rails#323 that production needs, so don't remove it.
- Controllers pass everything a view needs as keyword args (`render Views::Enrollments::Index.new(seasons:, ...)`). Views don't read controller instance variables.
- Page views wrap their content in `render Components::Layout.new do … end` (nav + footer). The ERB layout `app/views/layouts/application.html.erb` still wraps every Phlex page and supplies `<head>`, the CSRF/CSP meta tags, importmap, and pdf.js. Mailer templates are also ERB.
- `Components::Layout` doesn't render flash messages. A view that is the target of a redirect with `notice:`/`alert:` has to `include Phlex::Rails::Helpers::Flash` and render the message itself.
- Route helpers can be called directly because `Components::Base` includes `Phlex::Rails::Helpers::Routes`. Other Rails helpers are added per class, e.g. `include Phlex::Rails::Helpers::LinkTo` (or `FormWith`, `ButtonTo`).
- **Don't use `helpers.`** It's deprecated in phlex-rails 2.4 and will be removed in the next minor release. Call route helpers directly, and expose other Rails helpers with `register_value_helper` or `register_output_helper` (`Components::NavBar` does this for `authenticated?`).
- In development, `Components::Base` adds a `<!-- Before ClassName -->` HTML comment that shows which class rendered each fragment.
- Tailwind v4 is configured in CSS (`app/assets/tailwind/application.css`; there's no `tailwind.config.js`) and finds class names in the `.rb` view files automatically.

## Knowledge base (distilled PDFs)

`knowledge/` holds markdown distilled from Keio's PDFs, one topic per file with page references, for a planned question-answering feature. `knowledge/courses/<course_key>.md` files are the exception that the app already reads (see Course study materials). Files are created only through the user-invoked `/distill-knowledge` skill (`.claude/skills/distill-knowledge/`): the user picks the pages and confirms each file (`status: confirmed` in the front matter). Never commit `knowledge/` content or the PDFs in `db/seed_documents/`; the repository is public and both are git-ignored.

## Internationalization (English and Japanese)

- All UI text lives in `config/locales/en.yml` and `ja.yml`; never hardcode user-facing strings. `test/i18n_test.rb` fails if the two files' keys differ, and missing keys raise in development and test.
- In Phlex classes, `t(".key")` resolves from the class name: `Views::Enrollments::Index` → `views.enrollments.index.key`, `Components::NavBar` → `components.nav_bar.key`. Controller flash messages use Rails' lazy lookup (`t(".success")` → `enrollments.create.success`). Text used in several places is under `shared.*`.
- Format dates with `l(date, format: :month_day | :full | :full_weekday | :month_year)`, not `strftime`.
- Locale choice is in `ApplicationController#switch_locale`: `?locale=` param (saved to a cookie), then the cookie, then `Accept-Language`, then English. `Components::LocaleSwitcher` renders the link.
- Catalog data is localized in the models: `Course#localized_name` / `#secondary_name` (from `name` and `name_ja`), `#field_label`, `#type_label`, `Season#name` / `#short_name` (the start month, from the key) and `#exam_name` / `#label`, `ExamTimetable::Slot#day_label`, and `Season::Event#title`. Use these in views instead of `name`.
- Text shown by JavaScript is passed from the component as a Stimulus value (see `Components::PdfViewer#messages`).
- `rails-i18n` supplies Rails' own Japanese messages. Show validation errors with `errors.full_messages_for(field)`, because Japanese messages only read correctly after the attribute name.

## Tests

- Integration tests sign in with `sign_in_as(users(:one))` from `test/test_helpers/session_test_helper.rb`. The fixture users' password is `password`.
- Tests run in parallel (the suite is past Rails' 50-test threshold), each worker with its own copy of the test DB. `RAILS_ENV=test` scripts and the CI seed step write to `storage/test.sqlite3`; if tests error after running one, reset with `bin/rails db:test:prepare`.
- Anything that depends on today's date (deadlines, next steps) should use `travel_to` with dates from `config/seasons.yml`.
- In tests and params, use real catalog keys from `config/courses.yml` (e.g. `phil101`, `eng101`) and `"YYYYMM"` season keys. Invalid keys still pass validation, so a test with bad keys can pass without testing real behavior.

## Seeds

`db/seeds.rb` calls `DemoAccount.reset!`: it creates the demo account (`student@example.com` / `password123`) or **replaces that account's enrollments, profile, sessions, and documents** with the sample plan, and touches no other user. It is safe in production, where the first boot runs it through `db:prepare`. `bin/dev` signs in as the demo account by default, so a plan built there is lost on the next `db:seed`: move it to a real account first with `bin/rails user:rename EMAIL=student@example.com TO=you@example.com`. `db:seed:replant` still truncates every table first. With `DOCUMENT_STORAGE=server`, seeding also attaches any `db/seed_documents/<key>.pdf` files.

## Style

The project uses RuboCop Omakase with no local overrides in `.rubocop.yml`. The rule most often broken is `Layout/SpaceInsideArrayLiteralBrackets`: write `[ a, b ]`, not `[a, b]`.

## Deployment

Kamal (`config/deploy.yml`) deploys the image `j0s3phj/keio_tsushin` to one server, `bumplink` (SSH user `thisisjosephju`), with SSL at `keiotsushin.heyjoseph.me`. Thruster sits in front of Puma, and Solid Queue runs inside Puma (`SOLID_QUEUE_IN_PUMA=true`). The four SQLite databases (primary, cache, queue, cable) and the Active Storage files all live in `storage/`, which is mounted as the `keio_tsushin_storage` volume. `bin/docker-entrypoint` runs `db:prepare` at boot, so pending migrations apply automatically on deploy. `config.hosts` in `production.rb` allows only the deploy host, so change it together with `proxy.host`.
