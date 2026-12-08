Given('Harbour College has captains {string} and {string}') do |first, second|
  college = College.create!(name: "Harbour College")
  %w[Lee Jo Pat].each { |name| User.create!(name: name, role: :crew, college: college) }
  [first, second].each do |name|
    User.create!(name: name, college: college, role: :captain,
                 email: "#{name.downcase}@example.test", password: "practice-password")
  end
end

Given('a ready boat named {string}') do |name|
  Boat.create!(name: name, ready: true)
end

Given('a coach named {string}') do |name|
  User.create!(name: name, role: :coach, email: "#{name.downcase}@example.test", password: "practice-password")
end

Given('{string} has a(n) {string} request for {string} with {string}') do |requester, status, boat, cox|
  captain = User.captain.find_by!(name: requester)
  selected_boat = Boat.find_by!(name: boat)
  rower_count = Boat::ROWERS.fetch(selected_boat.boat_class)
  rowers = User.crew.where(college: captain.college).order(:id).limit(rower_count - 1).to_a + [captain]
  date = hong_kong_today.tomorrow
  slot = Booking.slots_on(date).find { |period| period.begin.hour == 10 && period.begin.min.zero? }
  booking = Booking.request(boat: selected_boat, requester: captain, participants: rowers,
                            cox: User.captain.find_by!(name: cox), starts_at: slot.begin, ends_at: slot.end)
  expect(booking).to be_persisted, booking.errors.full_messages.to_sentence
  booking.decide(coach: User.coach.order(:id).first!, decision: "approved") if status == "Approved"
  expect(booking.current_status).to eq(status.downcase)
end

When('I sign in as {string}') do |name|
  sign_in_as(name)
  open_menu_link "Booking requests"
  expect(page).to have_css("h1", text: "My booking requests")
end

When('I sign in to review requests as {string}') do |name|
  sign_in_as(name)
  open_menu_link "Booking requests"
  expect(page).to have_css("h1", text: "Pending booking requests")
end

When('I select {string} for {string}') do |decision, boat|
  within("li.booking", text: boat) { click_button decision }
end

When('I sign out') do
  click_button "Sign out"
end

def view_slots(boat)
  click_link "Request a boat"
  select boat, from: "Boat"
  select_tomorrows_booking_date
  click_button "Show available slots"
end

def select_tomorrows_booking_date
  today = hong_kong_today
  date = today.tomorrow
  find("button[aria-label='Next month']").click if date.month != today.month
  find("input[name='booking[date]'][value='#{date.iso8601}']").set(true)
end

When('I request {string} for the {string} slot with {string}') do |boat, slot, cox|
  requester = find(".nav-account span").text
  view_slots(boat)
  choose slot
  within_lineup { select cox, from: "Cox" }
  select_rowers([requester, "Lee", "Jo", "Pat"])
  click_button "Submit request"
end

Then('my requests show {string} as {string}') do |boat, status|
  expect(page).to have_css("li.booking", text: boat)
  within("li.booking", text: boat) { expect(page).to have_css(".booking-status", exact_text: status) }
end

When('I filter my booking requests by {string}') do |filter|
  within("form[data-booking-status-filter]") do
    select filter, from: "Booking status"
    click_button "Apply filter"
  end
end

Then('my requests show only {string} bookings') do |status|
  expect(all("li.booking .booking-status").map(&:text)).to eq([status])
end

Then('the details of {string} show:') do |boat, details|
  tomorrow = hong_kong_today.tomorrow.strftime("%d %b %Y")
  within("li.booking", text: boat) do
    find("summary", exact_text: "Status history").click
    details.rows_hash.each do |field, value|
      expected = value.sub(/\Atomorrow at /, "#{tomorrow}, ")
      expect(page).to have_css("p", exact_text: "#{field}: #{expected}")
    end
  end
end

Then('my requests show no bookings') do
  expect(page).to have_text("You have no booking requests yet.")
end

Then('I see {string}') do |message|
  expect(page).to have_text(message)
end

Then('I do not see {string}') do |message|
  expect(page).to have_no_text(message)
end

Then('the only booking is the original {string} request by {string}') do |status, name|
  booking = Booking.sole
  expect(booking.requester.name).to eq(name)
  expect(booking.current_status).to eq(status.downcase)
  expect(booking.starts_at.in_time_zone("Hong Kong").strftime("%H:%M")).to eq("10:00")
end

When('I view the slots for {string}') do |boat|
  view_slots(boat)
end

Then('the {string} slot is unavailable') do |slot|
  expect(page).to have_field(slot, disabled: true)
end

Given('{string} is a ready {word} boat') do |name, boat_class|
  Boat.find_or_initialize_by(name: name).update!(boat_class: boat_class, ready: true)
end

Given('Harbour College has {int} additional rower(s)') do |count|
  college = College.find_or_create_by!(name: "Harbour College")
  count.times { |index| User.create!(name: "Rower #{index + 1}", role: :crew, college: college) }
end

When('I submit a request for {string} with {int} rowers and {string} as cox') do |boat, count, cox|
  view_slots(boat)
  within_lineup { select cox, from: "Cox" }
  select_rowers((1..count).map { |number| "Rower #{number}" })
  choose "10:00 AM – 11:30 AM"
  click_button "Submit request"
end

Then('the booking starts at {string} and ends at {string} in Hong Kong time') do |start_time, end_time|
  booking = Booking.sole
  expect(booking.starts_at.in_time_zone(Booking::TIME_ZONE).strftime("%R")).to eq(start_time)
  expect(booking.ends_at.in_time_zone(Booking::TIME_ZONE).strftime("%R")).to eq(end_time)
end

Then('the available booking slots start at {string}') do |times|
  slots = all('input[name="booking[slot]"]:enabled').map(&:value)
  expect(slots).to eq(times.split(", "))
end

When('I select the {string} booking slot') do |slot|
  choose slot
end

When('I submit the booking form') do
  click_button "Submit request"
end

Then('I see the booking error {string}') do |message|
  expect(page).to have_css('[role="alert"]', text: message)
end

When('I open my booking requests') do
  open_menu_link "Booking requests"
end

When('I check availability for the selected booking slot') do
  click_button "Show available slots"
end

Then('rower {string} is {word} for booking') do |name, availability|
  expect(page).to have_field(name, type: "checkbox", disabled: availability == "unavailable")
end

Then('cox {string} is {word} for booking') do |name, availability|
  option = find("#booking_cox_id option", exact_text: name, visible: :all)
  expect(option.disabled?).to eq(availability == "unavailable")
end

When('I open the boat booking form') do
  click_link "Request a boat"
end

When('I select {string} as the booking boat') do |boat|
  select boat, from: "Boat"
end

When('I select tomorrow as the booking date') do
  select_tomorrows_booking_date
end

When('I show the available booking slots') do
  click_button "Show available slots"
end

Given('the current Hong Kong time is {string}') do |timestamp|
  @booking_clock = Object.new.extend(ActiveSupport::Testing::TimeHelpers)
  @booking_clock.travel_to(Time.find_zone!(Booking::TIME_ZONE).iso8601(timestamp))
end

After do
  @booking_clock&.travel_back
end

When('I open the next month on the booking calendar') do
  find("button[aria-label='Next month']").click
end

Then('the booking date {int} days from now is unavailable') do |days|
  date = hong_kong_today + days
  expect(page).to have_css(%(input[name="booking[date]"][value="#{date.iso8601}"][disabled]))
end

When('I select the booking date {int} days from now') do |days|
  date = hong_kong_today + days
  find(%(input[name="booking[date]"][value="#{date.iso8601}"]:enabled)).set(true)
end
