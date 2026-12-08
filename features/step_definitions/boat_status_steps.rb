Given('a crew member named {string} and a captain named {string} from Shaw College') do |crew, captain|
  college = College.create!(name: "Shaw College")
  { crew => :crew, captain => :captain }.each do |name, role|
    User.create!(name: name, college: college, role: role, email: "#{name.downcase}@example.test",
                 password: "practice-password")
  end
end

Given('crew member {string} can sign in') do |name|
  User.crew.find_by!(name: name).update!(email: "#{name.downcase}@example.test", password: "practice-password")
end

When('I sign in as crew member {string}') do |name|
  sign_in_as(name)
  expect(page).to have_css(".rowing-actions", text: "Training schedule")
end

When('I sign in to the workspace as {string} named {string}') do |role, name|
  expect(User.find_by!(email: "#{name.downcase}@example.test").role).to eq(role)
  sign_in_as(name)
  expect(page).to have_css(".rowing-actions", text: "Training schedule")
end

Then('my home page shows {string} as my college') do |college|
  expect(page).to have_css("main h1", exact_text: college)
end

When('I open the boat status page') do
  open_menu_link "Boat status"
end

When('I report {string} on the boat status page') do |note|
  open_menu_link "Boat status"
  find("summary", text: "Report a problem").click
  fill_in "What needs attention?", with: note
  click_button "Report maintenance required"
end

Then('I see the maintenance request {string} under {string}') do |note, boat|
  within(".boat-roster-item", text: boat) do
    expect(page).to have_css(".boat-maintenance", text: note)
  end
end

When('I assign the maintenance duty for {string} to {string}') do |boat, captain|
  within(".boat-roster-item", text: boat) do
    assignee = User.captain.find_by!(name: captain)
    select "#{captain} (#{assignee.college.name})", from: "Assign maintenance to"
    click_button "Assign duty"
  end
end

When('I complete the maintenance duty for {string} with {string}') do |boat, note|
  open_menu_link "Boat status"
  within(".boat-roster-item", text: boat) do
    fill_in "Work done and boat condition", with: note
    click_button "Mark duty completed"
  end
end

When('I send the repair for {string} back with the note {string}') do |boat, note|
  within(".boat-roster-item", text: boat) do
    fill_in "Return note (optional)", with: note
    click_button "Send back for repair"
  end
end

When('I approve the repair for {string}') do |boat|
  within(".boat-roster-item", text: boat) { click_button "Approve repair" }
end

Given('{string} has submitted {string} for the repair of {string} assigned by {string}') do |captain, note, boat, coach|
  assignee = User.captain.find_by!(name: captain)
  report = BoatReport.submit(boat: Boat.find_by!(name: boat), reporter: assignee, note: "Loose seat")
  report.update!(captain: assignee, assigned_by: User.coach.find_by!(name: coach),
                 completion_note: note, completed_at: Time.current)
end

Then('the maintenance duty for {string} shows the returned record {string}') do |boat, note|
  within(".boat-roster-item", text: boat) do
    expect(page).to have_text("Repair returned for further work")
    expect(page).to have_text("Previous completion record: #{note}")
    expect(page).to have_field("Work done and boat condition")
  end
end

Given('{string} has reported {string} on {string}') do |reporter, note, boat|
  report = BoatReport.submit(boat: Boat.find_by!(name: boat), reporter: User.find_by!(name: reporter), note: note)
  expect(report).to be_persisted
end

When('I filter boats by {string}') do |status|
  select status, from: "Filter boats by status"
  click_button "Show boats"
end

Then('the status of {string} is {string}') do |boat, status|
  within(".boat-roster-item", text: boat) do
    expect(page).to have_css("p", exact_text: "Status: #{status}")
  end
end

Given('crew members {string} are on the Shaw College roster') do |names|
  college = College.find_by!(name: "Shaw College")
  names.split(", ").each { |name| User.create!(name: name, role: :crew, college: college) }
end
