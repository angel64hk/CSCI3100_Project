# CSCI3100 Rowing Team Management

Course demonstration for college rowing teams. Built with Ruby 3.3.8, Rails 7.1.5.2 and PostgreSQL.

## Booking rules

- A pending or approved booking holds its boat and participant time slots across colleges.
- A coach can approve or reject pending requests across colleges. Rejection releases the slot.
- Only a college captain can form a group and request a boat. Select yourself or another captain from your college as cox and exactly four (4+) or eight (8+) distinct rowers from the same college. The captain may take a seat or organise from shore.
- Each day has eight 90-minute booking slots from 7:00 am to 7:00 pm in Hong Kong time.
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
ROWING_CAPTAIN_PASSWORD='your-local-captain-password' bin/rails db:seed
bin/rails server
```

Open http://localhost:3000 and sign in as `captain@example.test` (Chung Chi College) with your chosen password. Select **Request a boat**, choose Kingfisher, pick a date on the calendar and one of the listed slots, and choose a full lineup. After submission, the request appears as **Pending** under **My booking requests**. The calendar disables conflicting slots for the selected boat and crew. Earlier dates are disabled and slots that have started are hidden.

The development seed updates the demo password when rerun. Existing roster members can still be booked as participants before they receive login credentials. To review requests, create the local coach login with a password of your choice:

```sh
ROWING_COACH_PASSWORD='your-local-coach-password' bin/rails db:seed
```

Sign out of the captain account and sign in as `coach@example.test`. The **Pending booking requests** page lists requests from every college. Select **Approve** to reserve the slot or **Decline** to release it. The requester can see the decision in **My booking requests**. Running the coach seed again sets a new password for the demo coach.

Approved bookings keep their **Approved** status after the slot ends. Other requests then show **Expired** and the coach can no longer approve or decline it. Earlier decisions remain in the booking history.

Open **Status history** on a request to see when it was submitted and who reviewed it. Coaches can access completed decisions under **Reviewed requests**.

## Boat condition

Every signed-in user can open **Boat status**. A crew member or college captain can report a problem with a ready boat by entering a maintenance note. Submitting the report marks the boat as requiring maintenance and removes it from the booking form. To provision the local crew login, run `ROWING_DEMO_PASSWORD='your-local-crew-password' bin/rails db:seed` and sign in as `crew@example.test`.

On **Boat status**, the coach assigns a reported boat to a college captain. Only that captain can submit a completion note and mark the duty complete. The coach can then return the boat to service, making it available for booking again.

Under **Training plans**, coaches can assign a session to crew members and captains. Training times use Hong Kong time. Overlapping pending or approved bookings involving an assigned lineup member are cancelled with a history entry. Crew members and captains see a notification dot until they open their personal training schedule. Training sessions and approved boat requests appear together, earliest first. Once a session ends, each assignee can save their split time per 500 m and optional feedback on their schedule. Training record review, comments and deployment are pending.

AI assistance was used to review the proposal, scaffold the Rails application and implement the booking model, web flow and tests.
