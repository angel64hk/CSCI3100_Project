# CSCI3100 Project —— CUHK Rowing Team Management System

## Final team membership

Po Hiu Tung (1155212145)
FU Wen Fei (1155233287) 

## Topic
A web application for booking and maintaining a shared rowing fleet and scheduling on-water training across colleges.

## Implemented features

| Feature | What users can do |
| --- | --- |
| Sign-in and role permissions | Captain, Crew, and Coach sign in to role-specific workspaces. Server-side checks enforce who can submit requests, make decisions, and change existing records. |
| Boat booking | A college captain can submit a boat booking request for training by selecting a boat, date, time slot, cox, and crew. Bookings can be made up to one week in advance. The selected cox and crew must belong to the captain’s college, and the cox must be a captain. After submission, the request is marked as Pending. The coach can approve or decline it, and the booking status is updated accordingly. Captains can filter their own bookings by Approved, Declined, or Pending and cancel their own upcoming pending or approved requests. |
| Training plan assignmnet| A coach can assign a training plan by selecting a boat, date, time slot, cox, and crew. Assignment can be made up to one week in advance. The cox must be a captain from one of the colleges; crew members may come from either college. Coaches can search plans by Hong Kong date, and edit or cancel their own upcoming sessions. A new session cannot conflict with another coach’s training block. If a plan overlaps with a pending or approved captain booking that shares its boat or lineup, the plan takes priority and the booking is cancelled. |
| Training schedule checking| Crew members and captains can view coach-assigned training sessions and approved captain bookings that they are involved in. Coaches can view all training schedules. Users can filter entries by Hong Kong date and see the date, time, boat, cox, and crew for each entry.|
| Boat maintenance | All coaches, captains, and crew members can view and filter the status of all boats. Each boat is marked as Ready to Use or Maintenance Required. Crew members and captains can report a fault on any boat. A coach can assign a repair to a captain, then approve the completed repair or return it with a note. The assigned captain can submit a completion record once the repair is finished.|
| Notification | The workspace displays indicators for unread information and items requiring action such as unread booking decisions, new training assignments, and maintenance actions that need attention |

Boat bookings and training assignments can choose one of the eight consecutive 90-minute slots, from 07:00 to 19:00 Hong Kong time. Both can be scheduled up to one week in advance. Pending and approved bookings reserve the boat and lineup for their booked slot across colleges. A decline or cancellation releases the slot. An undecided request expires when its slot ends. Boats with open faults are unavailable for new bookings and training assignments. Any existing bookings or training assignments for those boats are also cancelled..

## Known limitations
**No self-service registration or password reset:**  Users cannot create an account or reset their password on the website. Accounts are created by an administrator or a seed script.

**Training schedule is view-only:**  Captains and crew can view their training schedules. But there is currently no way to enter training results or feedback.

## Local commands

### Setup

```bash
bundle install
export DATABASE_URL=postgresql:///csci3100_rowing_demo
bin/rails db:prepare
```

### Database seeding

```bash
bin/rails db:seed
```

### Run


```bash
bin/rails server
```

### Test

```bash
(
  set -e
  export RAILS_ENV=test
  export DATABASE_URL=postgresql:///csci3100_project_test
  bin/rails db:prepare
  bundle exec rspec
  bundle exec cucumber
)
```

## Runtime versions

| Component | Version |
| --- | --- |
| Ruby | 3.3.8 |
| Bundler | 2.6.9 |
| Rails | 7.1.5.2 |
| PostgreSQL | 16 in CI and local verification (16.15 locally) |
| Puma | 7.0.4 |
| RSpec Rails | 7.1.1 |
| Cucumber | 9.2.1 |

## Deployed URL
https://csci3100-project-vnm9.onrender.com/

## Demo accounts

### Local demo accounts

| Name | Role | College | Login email | Default password |
| --- | --- | --- | --- | --- |
| Alex Chan | Captain | Chung Chi College | `captain.cc@example.test` | `RowingDemo2026` |
| Mina Lee | Crew | Chung Chi College | `crew.cc@example.test` | `RowingDemo2026` |
| Taylor Wong | Captain | Shaw College | `captain.shaw@example.test` | `RowingDemo2026` |
| Rae Wong | Crew | Shaw College | `crew.shaw@example.test` | `RowingDemo2026` |
| Sam Lau | Coach | Cross-college | `coach@example.test` | `RowingDemo2026` |

### Cloud deployment demo accounts

| Name | Role | College | Login email | Default password |
| --- | --- | --- | --- | --- |
| Alex Chan | Captain | Chung Chi College | `captain.cc@example.test` | `RowingDemo2026` |
| Mina Lee | Crew | Chung Chi College | `crew.cc@example.test` | `RowingDemo2026` |
| Taylor Wong | Captain | Shaw College | `captain.shaw@example.test` | `RowingDemo2026` |
| Rae Wong | Crew | Shaw College | `crew.shaw@example.test` | `RowingDemo2026` |
| Sam Lau | Coach | Cross-college | `coach@example.test` | `RowingDemo2026` |

## CI run

### CI run link for submitted version
[Passing GitHub Actions run for commit `4d6d001bd8c9a38a3e41e3190b0439808949f812`](https://github.com/angel64hk/CSCI3100_Project/actions/runs/48020405168) 

### Coverage report

| Metric | Local RSpec result |
| --- | --- |
| Application Ruby line coverage | 97.35% (515 of 529 executable lines) |
| Application Ruby branch coverage | 88.58% (225 of 254 branch outcomes) |

### Reproduce coverage
After run the command, a coverage report is generated and saved
```bash
(
  set -e -o pipefail
  export RAILS_ENV=test
  export DATABASE_URL=postgresql:///csci3100_project_test
  bin/rails db:prepare
  COVERAGE=1 bundle exec rspec 2>&1 | tee /tmp/rowing-coverage.txt
)
```


## One TDD/BDD iteration

### Story
As a crew member or captain, I want to filter my personal training schedule by Hong Kong date so I can see the sessions assigned to me that day.

### BDD test

The [Cucumber scenario](features/crew_and_captain/training_schedule.feature#L3) runs once as Crew and once as Captain.

```gherkin
Scenario Outline: A <role> filters their personal training by date
  Given a crew member named "Rae" and a captain named "Mina" from Shaw College
  And a coach named "Sam"
  And "Sam" has assigned "Shaw training" to "Rae"
  And a coach named "Morgan"
  And "Morgan" has assigned "Captain practice" to "Mina"
  When I sign in to the workspace as "<role>" named "<name>"
  And I filter my training schedule to the assigned date
  Then my schedule lists boat "<own boat>"
  And my schedule does not list boat "<other boat>"
  When I filter my training schedule to the following date
  Then I see "No training sessions"

  Examples:
    | role    | name | own boat                   | other boat                 |
    | crew    | Rae  | Shaw training boat (4+)    | Captain practice boat (4+) |
    | captain | Mina | Captain practice boat (4+) | Shaw training boat (4+)    |
```

### TDD tests

The [matching RSpec example](spec/requests/training_plans_spec.rb#L375) mirrors the Cucumber scenario. Sam assigns Rae to **Shaw training boat**, and Morgan assigns Mina to **Captain practice boat**, both on the same Hong Kong date. Both users are from Shaw, and neither has training the following day.

For each role, RSpec checks the same three outcomes as Cucumber. On the assigned date the athlete sees their own boat and does not see the other boat. On the following date the page shows “No training sessions.”

```ruby
[[rae, shaw_boat, captain_boat], [mina, captain_boat, shaw_boat]].each do |athlete, own_boat, other_boat|
  login(athlete)
  get training_plans_path, params: { date: date.iso8601 }
  schedule_fields = response.parsed_body.css(".training-day .booking p").map { |field| field.text.squish }
  expect(schedule_fields).to include("Boat: #{own_boat.display_name}")
  expect(schedule_fields).not_to include("Boat: #{other_boat.display_name}")

  get training_plans_path, params: { date: date.tomorrow.iso8601 }
  expect(response.parsed_body.at_css("main").text).to include("No training sessions")
end
```

With the test database prepared, run the matching RSpec and Cucumber examples:

```bash
bundle exec rspec spec/requests/training_plans_spec.rb:375
bundle exec cucumber features/crew_and_captain/training_schedule.feature:3
```

### Implementation
Update the training plans controller to filter training plans by the signed-in user and the selected date. 

**The [training plans controller:](app/controllers/training_plans_controller.rb)**

Filter training plans and approved bookings by the selected date in Hong Kong time:

```ruby
around_action { |_, action| Time.use_zone(Booking::TIME_ZONE, &action) }

bookings = Booking.not_cancelled.approved.includes(:boat, :cox, :participants)
plans = TrainingPlan.active
@schedule_date = training_date(params[:date])
if @schedule_date
  day = @schedule_date.in_time_zone...@schedule_date.tomorrow.in_time_zone
  plans = plans.where(starts_at: day)
  bookings = bookings.where(starts_at: day)
end
```
Further filter by the current user:
```ruby
assignments = TrainingAssignment.where(user: current_user, training_plan: plans)
                                .preload(training_plan: [:boat, :cox, :athletes]).to_a
plans = assignments.map(&:training_plan)
```

## AI acknowledgements

ChatGPT 6.2 Sol was used during this project to help polish interface，suggest improvements to selected code, and assist with debugging.
