When('I open training plans') do
  click_link "Training plans"
end

When('I assign {string} during the booking to {string} and {string}') do |title, first, second|
  booking = Booking.sole
  click_link "Training plans"
  click_link "Assign training"
  fill_in "Title", with: title
  fill_in "Start (Hong Kong time)", with: booking.starts_at.in_time_zone("Hong Kong").strftime("%Y-%m-%dT%H:%M")
  fill_in "End (Hong Kong time)", with: booking.ends_at.in_time_zone("Hong Kong").strftime("%Y-%m-%dT%H:%M")
  check first
  check second
  click_button "Assign training"
end
