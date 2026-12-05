Given('Harbour College has crew members {string} and {string}') do |first, second|
  college = College.create!(name: "Harbour College")
  [first, second].each do |name|
    User.create!(name: name, college: college, role: :crew,
                 email: "#{name.downcase}@example.test", password: "practice-password")
  end
end

Given('a ready boat named {string}') do |name|
  Boat.create!(name: name, ready: true)
end

When('I sign in as {string}') do |name|
  visit root_path
  fill_in "Email", with: "#{name.downcase}@example.test"
  fill_in "Password", with: "practice-password"
  click_button "Sign in"
  expect(page).to have_css("h1", text: "My booking requests")
end

When('I sign out') do
  click_button "Sign out"
end

def submit_boat_request(boat, start_time, end_time, teammate: nil)
  click_link "Request a boat"
  select boat, from: "Boat"
  fill_in "Start time", with: "2026-12-10T#{start_time}"
  fill_in "End time", with: "2026-12-10T#{end_time}"
  check teammate if teammate
  click_button "Submit request"
end

When('I request {string} from {string} to {string} with {string}') do |boat, start_time, end_time, teammate|
  submit_boat_request(boat, start_time, end_time, teammate: teammate)
end

When('I request {string} from {string} to {string} on my own') do |boat, start_time, end_time|
  submit_boat_request(boat, start_time, end_time)
end

Then('my requests show {string} as {string}') do |boat, status|
  expect(page).to have_css("li.booking", text: boat)
  within("li.booking", text: boat) { expect(page).to have_text(status) }
end

Then('the booking belongs to {string} and includes {string} and {string}') do |owner, first, second|
  booking = Booking.sole
  expect(booking.requester.name).to eq(owner)
  expect(booking.participants.pluck(:name)).to contain_exactly(first, second)
end

Then('my requests show no bookings') do
  expect(page).to have_text("You have no booking requests yet.")
end

Then('I see {string}') do |message|
  expect(page).to have_text(message)
end

Then('the only booking is the original request by {string}') do |name|
  booking = Booking.sole
  expect(booking.requester.name).to eq(name)
  expect(booking).to be_pending
  expect(booking.starts_at.in_time_zone("Hong Kong").strftime("%H:%M")).to eq("10:00")
end
