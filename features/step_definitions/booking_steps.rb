def open_menu_link(label)
  within(".side-menu") do
    find("summary").click unless find(:xpath, ".")[:open]
    click_link label
  end
end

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

def sign_in_as(name)
  visit root_path
  click_link "Sign in"
  fill_in "Email", with: "#{name.downcase}@example.test"
  fill_in "Password", with: "practice-password"
  click_button "Sign in"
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

def view_slots(boat, teammate: nil)
  click_link "Request a boat"
  select boat, from: "Boat"
  if teammate
    select teammate, from: "Cox"
    %w[Mina Lee Jo Pat].each { |name| check name }
  end
  find("button[aria-label='Next month']").click
  date = Time.find_zone!("Hong Kong").today.next_month.beginning_of_month
  find("input[name='booking[date]'][value='#{date.iso8601}']").set(true)
  click_button "Show available slots"
end

def submit_boat_request(boat, slot, teammate: nil)
  view_slots(boat, teammate: teammate)
  choose slot
  click_button "Submit request"
end

When('I request {string} for the {string} slot with {string}') do |boat, slot, teammate|
  submit_boat_request(boat, slot, teammate: teammate)
end

Then('my requests show {string} as {string}') do |boat, status|
  expect(page).to have_css("li.booking", text: boat)
  within("li.booking", text: boat) { expect(page).to have_text(status) }
end

Then('the booking belongs to {string} and includes {string} and {string}') do |owner, first, second|
  booking = Booking.sole
  expect(booking.requester.name).to eq(owner)
  expect(booking.participants.pluck(:name)).to contain_exactly(first, second, "Lee", "Jo", "Pat")
  expect(booking.cox.name).to eq(second)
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

When('I view the slots for {string}') do |boat|
  view_slots(boat)
end

Then('the {string} slot is unavailable') do |slot|
  expect(page).to have_field(slot, disabled: true)
end
