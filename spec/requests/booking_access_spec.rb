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

  describe "access to booking requests" do
    it "requires a valid password to reach the booking form" do
      get new_booking_path
      expect(response).to redirect_to(sign_in_path)
      post sign_in_path, params: { email: member.email, password: "incorrect" }
      expect(response).to have_http_status(:unprocessable_entity)
      expect { post bookings_path, params: { booking: slot } }.not_to change(Booking, :count)
      expect(response).to redirect_to(sign_in_path)
    end

    it "prevents crew from forming groups or submitting requests" do
      member.update!(role: :crew)
      post sign_in_path, params: { email: member.email, password: "practice-password" }
      get root_path
      expect(response.parsed_body.css("a[href='#{bookings_path}']")).to be_empty
      get bookings_path
      expect(response).to redirect_to(training_plans_path)
      get new_booking_path
      expect(response).to redirect_to(training_plans_path)
      expect { post bookings_path, params: { booking: slot } }.not_to change(Booking, :count)
    end

    it "refuses booking submissions from coaches" do
      coach = User.create!(name: "Coach", role: :coach, email: "coach@example.test", password: "practice-password")
      post sign_in_path, params: { email: coach.email, password: "practice-password" }
      expect { post bookings_path, params: { booking: slot } }.not_to change(Booking, :count)
      expect(response).to redirect_to(bookings_path)
    end
  end

  describe "the Hong Kong booking calendar" do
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

    it "allows only slots starting within the next week" do
      post sign_in_path, params: { email: member.email, password: "practice-password" }
      last_day = slot.merge(date: "2026-12-13")
      post booking_calendar_path, params: { booking: last_day }
      page = Capybara.string(response.body)
      expect(page).to have_css("input[value='2026-12-14'][disabled]")
      expect(page).to have_css("input[value='10:00']:not([disabled])")
      expect(page).to have_no_css("input[value='11:30']")

      too_late = Time.iso8601("2026-12-13T11:30:00+08:00")
      booking = Booking.request(boat: boat, requester: member, cox: lineup(member).last,
                                participants: lineup(member).first(4), starts_at: too_late,
                                ends_at: too_late + Booking::SLOT_LENGTH)
      expect(booking.errors[:starts_at]).to include("must be within the next week")
      expect { post bookings_path, params: { booking: last_day.merge(slot: "11:30") } }
        .not_to change(Booking, :count)
      expect(response).to have_http_status(:unprocessable_entity)

      expect { post bookings_path, params: { booking: last_day } }.to change(Booking, :count).by(1)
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
  end

  describe "required booking details" do
    {
      boat_id: "Boat must be selected",
      date: "Choose a date on the calendar.",
      slot: "Choose one of the listed time slots.",
      cox_id: "Cox must be a captain from your college"
    }.each do |field, message|
      it "rejects a missing #{field.to_s.delete_suffix('_id')}" do
        post sign_in_path, params: { email: member.email, password: "practice-password" }

        expect { post bookings_path, params: { booking: slot.except(field) } }.not_to change(Booking, :count)
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.parsed_body.at_css('[role="alert"]').text).to include(message)
      end
    end
  end

  describe "boat and lineup availability" do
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

    it "filters the lineup for the chosen time across boats, approved bookings and coach training" do
      rowers = lineup(member).first(4)
      booked_captain = lineup(member).last
      busy_boat = Boat.create!(name: "Osprey")
      coach = User.create!(name: "Coach", role: :coach)
      start = Time.iso8601("2026-12-10T10:00:00+08:00")
      booked = Booking.request(boat: busy_boat, requester: booked_captain, cox: booked_captain,
                               participants: rowers, starts_at: start, ends_at: start + Booking::SLOT_LENGTH)
      expect(booked.decide(coach: coach, decision: "approved")).to be(true)

      trainee = User.create!(name: "Trainee", role: :crew, college: college)
      available = User.create!(name: "Available", role: :crew, college: college)
      training_boat = Boat.create!(name: "Kestrel")
      training_cox = User.create!(name: "Training cox", role: :captain, college: college)
      reserves = %w[Reserve Spare].map { |name| User.create!(name: name, role: :crew, college: college) }
      training = TrainingPlan.new(coach: coach, title: "Practice", boat: training_boat, cox: training_cox,
                                 starts_at: start, ends_at: start + Booking::SLOT_LENGTH)
      expect(training.assign([member.id, trainee.id, *reserves.map(&:id)])).to be(true)

      post sign_in_path, params: { email: member.email, password: "practice-password" }
      post booking_calendar_path, params: { booking: slot }
      page = Capybara.string(response.body)
      expect(page).to have_css("input[value='10:00'][checked]:not([disabled])")
      [rowers.first, trainee].each do |person|
        expect(page).to have_field(person.name, disabled: true, unchecked: true)
      end
      expect(page).to have_field(available.name, disabled: false)
      [member, booked_captain].each do |captain|
        expect(page).to have_css("#booking_cox_id option[value='#{captain.id}'][disabled]")
      end

      expect { post bookings_path, params: { booking: slot } }.not_to change(Booking, :count)
      expect(response).to have_http_status(:unprocessable_entity)

      post booking_calendar_path, params: { booking: slot.merge(slot: "11:30") }
      page = Capybara.string(response.body)
      expect(page).to have_field(rowers.first.name, disabled: false)
      expect(page).to have_field(trainee.name, disabled: false)
      expect(page).to have_css("#booking_cox_id option[value='#{booked_captain.id}']:not([disabled])")
    end
  end

  describe "the captain's college lineup" do
    it "offers only same-college rowers and captains in the booking lineup" do
      boat
      rowers_and_cox = lineup(member)
      User.create!(name: "Visiting rower", role: :crew, college: outsider.college)
      post sign_in_path, params: { email: member.email, password: "practice-password" }
      get new_booking_path
      expect(response).to have_http_status(:ok)

      form = response.parsed_body.at_css("[data-booking-lineup]")
      cox_ids = form.css("#booking_cox_id option").map { |option| option["value"] }.reject(&:blank?)
      rower_ids = form.css('input[type="checkbox"]').map { |input| input["value"] }
      expect(cox_ids).to contain_exactly(member.id.to_s, rowers_and_cox.last.id.to_s)
      expect(rower_ids).to match_array([member, *rowers_and_cox].map { |user| user.id.to_s })
    end

    it "rejects submitted cox IDs for crew and captains from another college" do
      ineligible_crew = User.create!(name: "Reserve", role: :crew, college: member.college)
      post sign_in_path, params: { email: member.email, password: "practice-password" }
      [ineligible_crew, outsider].each do |ineligible|
        expect { post bookings_path, params: { booking: slot.merge(cox_id: ineligible.id) } }.not_to change(Booking, :count)
        expect(response).to have_http_status(:unprocessable_entity)
      end
      post bookings_path, params: { booking: slot.merge(cox_id: member.id) }
      expect(Booking.sole.cox).to eq(member)
    end

    it "rejects a complete lineup containing a rower from another college" do
      visiting_rower = User.create!(name: "Visiting rower", role: :crew, college: outsider.college)
      rower_ids = slot.fetch(:participant_ids).first(3) + [visiting_rower.id]
      post sign_in_path, params: { email: member.email, password: "practice-password" }

      expect do
        post bookings_path, params: { booking: slot.merge(participant_ids: rower_ids) }
      end.not_to change(Booking, :count)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body.at_css('[role="alert"]').text).to include("must be teammates from your college")
    end

    it "uses the signed-in captain and creates the request as pending" do
      post sign_in_path, params: { email: member.email.upcase, password: "practice-password" }
      post bookings_path, params: { booking: slot.merge(requester_id: outsider.id, status: "approved") }
      expect(Booking.sole).to have_attributes(requester: member, status: "pending")
    end
  end

  describe "filtering the captain's booking requests" do
    it "filters only the captain's own requests by their displayed status" do
      starts_at = Time.iso8601("2026-12-10T10:00:00+08:00")
      coach = User.create!(name: "Coach", role: :coach)
      create_booking = lambda do |requester, selected_boat, start|
        *rowers, cox = lineup(requester)
        Booking.request(boat: selected_boat, requester: requester, participants: rowers, cox: cox,
                        starts_at: start, ends_at: start + Booking::SLOT_LENGTH)
      end

      expired = create_booking.call(member, boat, starts_at - 3.days)
      pending = create_booking.call(member, boat, starts_at)
      approved = create_booking.call(member, boat, starts_at + Booking::SLOT_LENGTH)
      declined = create_booking.call(member, boat, starts_at + 2 * Booking::SLOT_LENGTH)
      cancelled = create_booking.call(member, boat, starts_at + 3 * Booking::SLOT_LENGTH)
      other = create_booking.call(outsider, Boat.create!(name: "Other college boat"), starts_at)
      expect([expired, pending, approved, declined, cancelled, other]).to all(be_persisted)
      expect(approved.decide(coach: coach, decision: "approved")).to be(true)
      expect(declined.decide(coach: coach, decision: "rejected")).to be(true)
      expect(cancelled.cancel).to be(true)
      travel_to(starts_at - 2.days)

      post sign_in_path, params: { email: member.email, password: "practice-password" }
      get bookings_path, params: { view: "pending" }
      expect(response.parsed_body.css('select[name="view"] option').map(&:text))
        .to eq(["All requests", "Approved", "Declined", "Pending"])
      expect(response.parsed_body.css("li.booking .booking-status").map(&:text)).to eq(["Pending"])
      expect(response.parsed_body.text).not_to include("Other college boat")
      expect(approved.reload).to be_decision_unread
      expect(declined.reload).to be_decision_unread

      { "approved" => "Approved", "rejected" => "Declined" }.each do |view, label|
        get bookings_path, params: { view: view }
        expect(response.parsed_body.css("li.booking .booking-status").map(&:text)).to eq([label])
        expect(response.parsed_body.at_css('select[name="view"] option[selected]').text).to eq(label)
      end

      get bookings_path
      expect(response.parsed_body.css("li.booking .booking-status").map(&:text))
        .to contain_exactly("Pending", "Approved", "Declined", "Cancelled", "Expired")
    end
  end

  describe "coach review of pending requests" do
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
  end

  describe "cancelling a booking" do
    it "lets only the requesting captain cancel an upcoming booking and releases the slot" do
      post sign_in_path, params: { email: member.email, password: "practice-password" }
      post bookings_path, params: { booking: slot }
      booking = Booking.sole
      coach = User.create!(name: "Coach", role: :coach, email: "coach@example.test", password: "practice-password")
      expect(booking.decide(coach: coach, decision: "approved")).to be(true)

      rower = lineup(member).first
      rower.update!(email: "rower@example.test", password: "practice-password")
      post sign_in_path, params: { email: rower.email, password: "practice-password" }
      patch cancel_booking_path(booking)
      expect(response).to have_http_status(:forbidden)
      expect(booking.reload.current_status).to eq("approved")

      [lineup(member).last, outsider].each do |other_captain|
        other_captain.update!(email: "#{other_captain.name.downcase}@example.test", password: "practice-password")
        post sign_in_path, params: { email: other_captain.email, password: "practice-password" }
        get bookings_path
        expect(response.parsed_body.css("form[action='#{cancel_booking_path(booking)}']")).to be_empty
        patch cancel_booking_path(booking)
        expect(response).to have_http_status(:not_found)
        expect(booking.reload.current_status).to eq("approved")
      end

      post sign_in_path, params: { email: member.email, password: "practice-password" }
      get bookings_path
      expect(response.body).to include("Cancel booking")
      patch cancel_booking_path(booking)
      expect(response).to redirect_to(bookings_path)
      expect(booking.reload.current_status).to eq("cancelled")
      follow_redirect!
      expect(response.parsed_body.text).to include("Cancelled by: Mina")

      expect { post bookings_path, params: { booking: slot } }.to change(Booking, :count).by(1)
    end

    it "rejects cancellation once an approved booking has started" do
      post sign_in_path, params: { email: member.email, password: "practice-password" }
      post bookings_path, params: { booking: slot }
      booking = Booking.sole
      coach = User.create!(name: "Coach", role: :coach)
      expect(booking.decide(coach: coach, decision: "approved")).to be(true)
      travel_to(booking.starts_at)

      get bookings_path
      expect(response.parsed_body.css("button").map(&:text)).not_to include("Cancel booking")
      patch cancel_booking_path(booking)

      expect(response).to redirect_to(bookings_path)
      expect(booking.reload).to have_attributes(status: "approved", cancelled_at: nil, reviewer: coach)
      expect(Booking.holding_slot).to include(booking)
      follow_redirect!
      expect(response.parsed_body.at_css('[role="alert"]').text).to include("Only upcoming pending or approved bookings")
    end
  end
end
