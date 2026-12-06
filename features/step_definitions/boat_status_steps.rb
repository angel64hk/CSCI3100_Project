Given('a crew member named {string} and a captain named {string} from Shaw College') do |crew, captain|
  college = College.create!(name: "Shaw College")
  { crew => :crew, captain => :captain }.each do |name, role|
    User.create!(name: name, college: college, role: role, email: "#{name.downcase}@example.test",
                 password: "practice-password")
  end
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

When('I open the booking form') do
  click_link "Rowing Team Bookings"
  click_link "Request a boat"
end

When('I open the maintenance reports for {string}') do |boat|
  within("li.booking", text: boat) do
    summary = find("summary", text: "Maintenance reports")
    summary.click unless summary.find(:xpath, "..")[:open]
  end
end
