# CSCI3100 Rowing Team Management

Course demonstration for college rowing teams. Built with Ruby 3.3.8, Rails 7.1.5.2 and PostgreSQL.

## Booking rules

- A pending or approved booking holds its boat and participant time slots across colleges.
- A coach can approve or reject pending requests across colleges. Rejection releases the slot.
- Crew and captains can request a ready boat with participants from their college.
- Adjacent bookings can share an end/start boundary.

Use `Booking.request` and `Booking#decide` for the booking workflow. Requests lock the boat and the participant records inside a transaction before checking conflicts.

## Local verification

Start PostgreSQL with a role that can create databases. Use `DATABASE_URL` if needed for your local setup.

```sh
bundle install
bin/rails db:prepare
RAILS_ENV=test bin/rails db:prepare
bundle exec rspec
```

The booking model is in place. Login, web screens, training, maintenance, acceptance scenarios, CI and deployment are pending. Authenticated requests will need to pass the signed-in user to the model and scope reads by role and college.

AI assistance was used to review the proposal, scaffold the Rails application and draft the booking models and tests.
