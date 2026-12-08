# CSCI3100 Rowing Team Management

Course demonstration for college rowing teams. Built with Ruby 3.3.8, Rails 7.1.5.2 and PostgreSQL.

## Booking rules

- A pending or approved booking holds its boat and participant time slots across colleges.
- A coach can approve or reject pending requests across colleges. Rejection releases the slot.
- Only a college captain can form a group and request a boat. Select yourself or another captain from your college as cox and exactly four (4+) or eight (8+) distinct rowers from the same college. The captain may take a seat or organise from shore.
- Coach-assigned training takes priority over pending and approved boat requests. Assigning a boat to training cancels any overlapping request for that boat, even if its lineup is from another college. Overlapping requests for the training attendees also cancel. A coach cannot save a training plan that overlaps another one of their own. If training from different coaches overlaps and shares a boat or athlete, the existing plan takes priority and the new assignment is rejected. A captain organizes a session through a boat booking, which appears in the participants’ training schedules once approved.
- Coach-assigned training requires a boat, exactly four rowers for a 4+ or eight for an 8+, and a separate captain as cox.
- A boat booking or on-water training can start at most one week ahead, measured in Hong Kong time. Coaches edit and cancel their own training plans.
- Bookings and coach-assigned training use the same eight 90-minute slots from 7:00 am to 7:00 pm in Hong Kong time.
- Adjacent bookings can share an end/start boundary.

Use `Booking.request` and `Booking#decide` for the booking workflow. Requests lock the boat and the participant records inside a transaction before checking conflicts.

## Local verification

Start PostgreSQL with a role that can create databases. Use `DATABASE_URL` if needed for your local setup.

```sh
bundle install
bin/rails db:prepare
RAILS_ENV=test bin/rails db:prepare
bundle exec rspec
bundle exec cucumber
```

### Test-driven development

Describe user-visible behavior in a Cucumber scenario and put boundary conditions, permissions, and rejected changes in focused RSpec examples. Run the new tests against the existing behavior to see the expected failure, implement the change, and rerun both suites. For an existing feature, a temporary fault can verify that a regression test fails for the intended reason.

Each Cucumber feature file covers one workflow:

- `features/captain/` covers boat bookings and assigned repairs.
- `features/coach/` covers booking review, maintenance, and training plans.
- `features/crew_and_captain/` covers boat status and personal training schedules, with each shared scenario run as both crew and captain.

### Application coverage

After preparing the test database, run:

```sh
COVERAGE=1 bundle exec rspec
```

The reporter starts Ruby's built-in `Coverage` before Rails boots and eager-loads the application. It measures executable lines and branch outcomes across every Ruby file under `app/`. Each percentage divides the number of items executed at least once by the total number of executable lines or branch outcomes, respectively. The report lists uncovered lines by file. ERB templates, JavaScript, CSS, migrations, and framework code are outside this Ruby measurement. Cucumber runs separately and exercises user-facing workflows without contributing to the coverage figures.

## Try the app with demo data

Start PostgreSQL, then run the app against a fresh demo database. This keeps the demo separate from any existing development data.

```sh
export DATABASE_URL=postgresql:///csci3100_rowing_demo
bin/rails db:prepare
bin/rails db:seed
bin/rails server
```

Open http://localhost:3000/sign-in. The default password for these local accounts is `RowingDemo2026`. Set `ROWING_DEMO_PASSWORD` when running the seed to choose a different password.

| Role | Email | What to try |
| --- | --- | --- |
| Captain | `captain@example.test` | View or cancel upcoming bookings, request a 4+ or 8+ boat, inspect your training schedule, and complete the assigned repair on Merlin. |
| Crew | `crew@example.test` | See the approved booking and past and upcoming training, check the time, boat, cox and crew, and report a fault on a ready boat. |
| Coach | `coach@example.test` | Review pending bookings from both colleges, edit or assign training with a cross-college lineup, assign the Cormorant fault, and approve or return the Heron repair. |

The second captain at Chung Chi College (`captain.deputy@example.test`) and the captain at Shaw College (`captain.shaw@example.test`) use the same demo password. Switch accounts to compare the booking lineup and verify who can see or cancel each booking.

Bookings and training use Hong Kong dates. The seed creates upcoming records for tomorrow and a completed session for yesterday. Rerunning it on the same Hong Kong date retains existing demo decisions and avoids duplicate fixtures. To start another clean walkthrough, give the demo database a new name in `DATABASE_URL` and repeat the commands above.

AI assistance was used to review the proposal, scaffold the Rails application and implement the booking model, web flow and tests.
