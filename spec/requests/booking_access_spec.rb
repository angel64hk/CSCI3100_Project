require "rails_helper"

RSpec.describe "Booking access", type: :request do
  include ActiveSupport::Testing::TimeHelpers
  around { |example| travel_to(Time.iso8601("2026-12-06T10:15:00+08:00")) { example.run } }

  let(:college) { College.create!(name: "Harbour") }
  let(:member) do
    User.create!(name: "Mina", role: :captain, college: college, email: "mina@example.test",
                 password: "practice-password")
  end
  let(:outsider) do
    User.create!(name: "Lee", role: :captain, college: College.create!(name: "Island"))
  end
  let(:boat) { Boat.create!(name: "Kingfisher") }
  def lineup(captain)
    rowers = %w[One Two Three Four].map { |name| User.find_or_create_by!(name: name, role: :crew, college: captain.college) }
    rowers + [User.find_or_create_by!(name: "Cox", role: :captain, college: captain.college)]
  end
  let(:slot) { { participant_ids: lineup(member).first(4).map(&:id), cox_id: lineup(member).last.id, boat_id: boat.id, date: "2026-12-10", slot: "10:00" } }

  it "disables earlier dates and shows only upcoming slots in Hong Kong time" do
    post sign_in_path, params: { email: member.email, password: "practice-password" }
    post booking_calendar_path, params: { booking: slot.merge(date: "2026-12-06") }
    page = Capybara.string(response.body)
    expect(page).to have_css("input[value='2026-12-05'][disabled]")
    expect(page).to have_no_css("input[value='10:00']")
    expect(page).to have_css("input[value='11:30']:not([disabled])")
    expect do
      post bookings_path, params: { booking: slot.merge(date: "2026-12-06") }
    end.not_to change(Booking, :count)
  end

  it "disables a coach-approved boat slot and leaves adjacent slots available" do
    start = Time.iso8601("2026-12-10T10:00:00+08:00")
    request = Booking.request(boat: boat, requester: outsider, participants: lineup(outsider).first(4), cox: lineup(outsider).last, starts_at: start, ends_at: start + 90.minutes)
    expect(request.decide(coach: User.create!(name: "Coach", role: :coach), decision: "approved")).to be(true)
    post sign_in_path, params: { email: member.email, password: "practice-password" }
    post booking_calendar_path, params: { booking: slot }
    page = Capybara.string(response.body)
    expect(page).to have_css("input[value='10:00'][disabled]")
    expect(page).to have_css("input[value='11:30']:not([disabled])")
  end

  it "offers only same-college captains as cox and checks submitted IDs" do
    boat
    rowers_and_cox = lineup(member)
    other_college_captain = outsider
    post sign_in_path, params: { email: member.email, password: "practice-password" }
    get new_booking_path
    choices = Capybara.string(response.body).all("#booking_cox_id option").map(&:value)
    expect(choices.reject(&:blank?)).to contain_exactly(member.id.to_s, rowers_and_cox.last.id.to_s)
    ineligible_crew = User.create!(name: "Reserve", role: :crew, college: member.college)
    [ineligible_crew, other_college_captain].each do |ineligible|
      expect { post bookings_path, params: { booking: slot.merge(cox_id: ineligible.id) } }.not_to change(Booking, :count)
      expect(response).to have_http_status(:unprocessable_entity)
    end
    post bookings_path, params: { booking: slot.merge(cox_id: member.id) }
    expect(Booking.sole.cox).to eq(member)
  end

  it "requires a valid password to reach the booking form" do
    get new_booking_path
    expect(response).to redirect_to(sign_in_path)
    post sign_in_path, params: { email: member.email, password: "incorrect" }
    expect(response).to have_http_status(:unprocessable_entity)
    expect { post bookings_path, params: { booking: slot } }.not_to change(Booking, :count)
    expect(response).to redirect_to(sign_in_path)
  end

  it "uses the signed-in requester and refuses participants outside the college" do
    post sign_in_path, params: { email: member.email.upcase, password: "practice-password" }
    expect do
      post bookings_path, params: { booking: slot.merge(participant_ids: [outsider.id]) }
    end.not_to change(Booking, :count)
    expect(response).to have_http_status(:unprocessable_entity)

    post bookings_path, params: { booking: slot.merge(requester_id: outsider.id, status: "approved") }
    expect(Booking.sole).to have_attributes(requester: member, status: "pending")
  end

  it "derives both timestamps from the selected Hong Kong date and preset" do
    post sign_in_path, params: { email: member.email, password: "practice-password" }
    custom = { starts_at: "2026-12-10T23:00", ends_at: "2026-12-11T01:00" }
    [slot.merge(slot: "07:15"), slot.merge(date: "2026-02-30"), custom.merge(boat_id: boat.id)].each do |invalid|
      expect { post bookings_path, params: { booking: invalid } }.not_to change(Booking, :count)
      expect(response).to have_http_status(:unprocessable_entity)
    end

    post bookings_path, params: { booking: slot.merge(custom).merge(slot: "17:30") }
    expect(Booking.sole).to have_attributes(starts_at: Time.iso8601("2026-12-10T17:30:00+08:00"),
                                            ends_at: Time.iso8601("2026-12-10T19:00:00+08:00"))
  end

  it "prevents crew and captains from deciding another member's booking" do
    booking = Booking.request(boat: boat, requester: outsider, participants: lineup(outsider).first(4), cox: lineup(outsider).last,
                              starts_at: Time.iso8601("2026-12-10T10:00:00+08:00"),
                              ends_at: Time.iso8601("2026-12-10T11:30:00+08:00"))
    post sign_in_path, params: { email: member.email, password: "practice-password" }
    %i[crew captain].each do |role|
      member.update!(role: role)
      patch review_booking_path(booking), params: { decision: "approved" }
      expect(response).to have_http_status(:forbidden)
      expect(booking.reload).to be_pending
    end
  end

  %w[approved rejected].each do |decision|
    it "shows pending work to the coach and the new #{decision} decision to the requester" do
      get root_path
      expect(response.parsed_body.at_css("a[href='/sign-in']")).to be_present
      post sign_in_path, params: { email: member.email, password: "practice-password" }
      post bookings_path, params: { booking: slot }
      booking = Booking.sole
      coach = User.create!(name: "Coach", role: :coach, email: "coach@example.test", password: "practice-password")
      post sign_in_path, params: { email: coach.email, password: "practice-password" }
      get root_path
      expect(response.parsed_body.at_css("nav [aria-label='Requests awaiting review']")).to be_present
      expect(response.parsed_body.at_css(".side-menu summary .notification-dot")).to be_present
      expect(response.parsed_body.at_css(".rowing-actions a[href='#{bookings_path}'] .notification-dot")).to be_present
      get bookings_path
      expect(response.parsed_body.at_css(".booking h2 [aria-label='Awaiting your review']")).to be_present
      patch review_booking_path(booking), params: { decision: decision }
      follow_redirect!
      expect(response.body).not_to include("Requests awaiting review")
      post sign_in_path, params: { email: member.email, password: "practice-password" }
      get root_path
      expect(response.parsed_body.at_css("nav [aria-label='New booking decision']")).to be_present
      get bookings_path
      expect(response.parsed_body.at_css(".booking-status--#{decision} + [aria-label='Updated booking status']")).to be_present
      get bookings_path
      expect(response.body).not_to include("New booking decision", "Updated booking status")
    end
  end

  it "prevents crew from forming groups or submitting requests" do
    member.update!(role: :crew)
    post sign_in_path, params: { email: member.email, password: "practice-password" }
    get new_booking_path
    expect(response).to redirect_to(bookings_path)
    expect { post bookings_path, params: { booking: slot } }.not_to change(Booking, :count)
  end

  it "refuses booking submissions from coaches" do
    coach = User.create!(name: "Coach", role: :coach, email: "coach@example.test", password: "practice-password")
    post sign_in_path, params: { email: coach.email, password: "practice-password" }
    expect { post bookings_path, params: { booking: slot } }.not_to change(Booking, :count)
    expect(response).to redirect_to(bookings_path)
  end
end
