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
bundle exec cucumber
```

## Try a booking locally

With PostgreSQL running, install the bundle and prepare the development database as above. Choose a local password of at least eight characters, then run:

```sh
ROWING_DEMO_PASSWORD='your-local-demo-password' bin/rails db:seed
bin/rails server
```

Open http://localhost:3000 and sign in as `crew@example.test` with your chosen password. Select **Request a boat**, choose Kingfisher, enter the start and end in Hong Kong time, and optionally add Kai. After submission, the request appears as **Pending** under **My booking requests**. Submitting an overlapping request for Kingfisher shows the conflict on the form.

The development seed updates the demo password when rerun. Existing roster members can still be booked as participants before they receive login credentials. Coach review is currently available through the model. The coach review screen, training, maintenance screens and deployment are pending.

AI assistance was used to review the proposal, scaffold the Rails application and implement the booking model, web flow and tests.
