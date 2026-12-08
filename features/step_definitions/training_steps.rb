Given('{string} has assigned {string} to {string}') do |coach, title, athlete|
  day = hong_kong_today.tomorrow
  slot = Booking.slots_on(day).first
  assignee = User.find_by!(name: athlete)
  rowers = Array.new(3) { |index| User.create!(name: "#{title} rower #{index + 1}", college: assignee.college, role: :crew) }
  cox = User.create!(name: "#{title} cox", college: assignee.college, role: :captain)
  plan = TrainingPlan.new(title: title, coach: User.coach.find_by!(name: coach), boat: Boat.create!(name: "#{title} boat"),
                          cox: cox, starts_at: slot.begin, ends_at: slot.end)
  expect(plan.assign([assignee.id, *rowers.map(&:id)])).to be(true)
end

def submit_training(date, slot, boat, athletes, cox:)
  open_menu_link "Training plans"
  click_link "Assign new training"
  select boat, from: "Boat"
  fill_in "Date", with: date.iso8601
  find(%(input[name="training_plan[slot]"][value="#{slot}"]), visible: :all).set(true)
  within_lineup { select cox, from: "Cox" }
  select_rowers(athletes)
  click_button "Assign training"
end

When('I assign training during the booking to a lineup of {string} using {string} with cox {string}') do |lineup, boat, cox|
  booking = Booking.sole
  start = booking.starts_at.in_time_zone(Booking::TIME_ZONE)
  submit_training(start.to_date, start.strftime("%R"), boat, lineup.split(", "), cox: cox)
end

When('I assign training at {string} to a lineup of {string} using {string} with cox {string}') do |time, lineup, boat, cox|
  day = hong_kong_today.tomorrow
  submit_training(day, time, boat, lineup.split(", "), cox: cox)
end

Then('the training form has no title or instructions fields') do
  expect(page).to have_no_css('[name="training_plan[title]"], [name="training_plan[instructions]"]', visible: :all)
end

When('I select {string} as the training boat') do |boat|
  select boat, from: "Boat"
end

When('I select tomorrow as the training date') do
  fill_in "Date", with: hong_kong_today.tomorrow.iso8601
end

When('I select the {string} training slot') do |label|
  choose label
end

When('I submit the training form') do
  click_button "Assign training"
end

Given('training coxes {string} and {string} are available') do |first, second|
  college = College.create!(name: "Cox College")
  [first, second].each { |name| User.create!(name: name, role: :captain, college: college) }
end

When('I filter my training schedule to the {word} date') do |day|
  date = hong_kong_today.tomorrow
  date = date.tomorrow if day == "following"
  open_menu_link "Training schedule"
  fill_in "Schedule date (Hong Kong)", with: date.iso8601
  click_button "Show schedule"
end

When('I open training plans') do
  open_menu_link "Training plans"
end

Then('my schedule lists boat {string}') do |boat|
  expect(page).to have_css(".training-day .booking p", exact_text: "Boat: #{boat}")
end

Then('my schedule does not list boat {string}') do |boat|
  expect(page).to have_no_css(".training-day .booking p", exact_text: "Boat: #{boat}")
end

Then('no training plans are listed') do
  expect(page).to have_no_css('li[id^="training_plan_"]')
end

Then('the training form offers only the eight 90-minute slots') do
  slots = all('input[name="training_plan[slot]"]', visible: :all).map(&:value)
  expect(slots).to eq(%w[07:00 08:30 10:00 11:30 13:00 14:30 16:00 17:30])
  labels = all(".training-form .slot-grid span").map(&:text)
  expect(labels).to eq([
    "7:00 AM – 8:30 AM", "8:30 AM – 10:00 AM", "10:00 AM – 11:30 AM", "11:30 AM – 1:00 PM",
    "1:00 PM – 2:30 PM", "2:30 PM – 4:00 PM", "4:00 PM – 5:30 PM", "5:30 PM – 7:00 PM"
  ])
  expect(page).to have_no_css('.training-form input[type="time"]')
end

When('I open the new training form') do
  open_menu_link "Training plans"
  click_link "Assign new training"
end

def check_training_availability(boat, slot, date)
  visit new_training_plan_path
  url = find(".training-form")["data-availability-url"]
  params = { date: date.iso8601, boat_id: Boat.find_by!(name: boat).id, slot: slot }
  visit "#{url}?#{params.to_query}"
  expect(page.status_code).to eq(200)
  @training_availability = JSON.parse(page.body)
  visit new_training_plan_path
end

When('I check training availability for {string} at {string}') do |boat, slot|
  check_training_availability(boat, slot, hong_kong_today.tomorrow)
end

When('I check training availability for {string} at {string} {int} days from now') do |boat, slot, days|
  check_training_availability(boat, slot, hong_kong_today + days)
end

Then('the training slot {string} is {word}') do |start, availability|
  slot = @training_availability.fetch("slots").find { |period| period.fetch("start") == start }
  expect(slot.fetch("unavailable")).to eq(availability == "unavailable")
end

Then('{string} is {word} for the selected training slot') do |name, availability|
  user_id = User.find_by!(name: name).id
  expect(@training_availability.fetch("unavailable_athlete_ids").include?(user_id)).to eq(availability == "unavailable")
end

When('I submit boat training for {int} days from now') do |days|
  date = hong_kong_today + days
  submit_training(date, "10:00", "Kingfisher",
                  %w[1 2 3 4].map { |number| "Rower #{number}" }, cox: "Harper")
end

def listed_training_plan
  "##{ActionView::RecordIdentifier.dom_id(TrainingPlan.active.sole)}"
end

Then('the saved training shows:') do |details|
  within(listed_training_plan) do
    expect(all(:xpath, "./p/strong").map(&:text)).to eq(%w[Time: Boat: Cox: Crew:])
    expect(page).to have_css("h3 time", exact_text: hong_kong_today.tomorrow.strftime("%d-%b"))
    expect(page).to have_no_css("details")
    details.rows_hash.each do |field, value|
      expect(page).to have_css("p", exact_text: "#{field}: #{value}")
    end
  end
end

When('I cancel the listed training plan') do
  within(listed_training_plan) { click_button "Cancel training plan" }
end

Then('the saved training is listed') do
  expect(page).to have_css(listed_training_plan)
end

Then('I see the training error {string}') do |message|
  expect(page).to have_css(".training-form [role='alert']", exact_text: message)
end
