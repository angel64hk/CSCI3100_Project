require "rails_helper"

RSpec.describe Booking do
  include ActiveSupport::Testing::TimeHelpers
  around { |example| travel_to(Time.iso8601("2026-12-06T10:15:00+08:00")) { example.run } }

  let(:college) { College.create!(name: "College A") }
  let(:other_college) { College.create!(name: "College B") }
  let(:member) { User.create!(name: "Member", role: :captain, college: college) }
  let(:other_member) { User.create!(name: "Other member", role: :captain, college: other_college) }
  let(:coach) { User.create!(name: "Coach", role: :coach) }
  let(:boat) { Boat.create!(name: "Boat A") }
  let(:starts_at) { Time.find_zone!("Hong Kong").local(2026, 12, 10, 10) }

  def request_booking(requester: member, participants: [], selected_boat: boat, start: starts_at, duration: 90.minutes)
    team = %w[A B C D].map { |name| User.find_or_create_by!(name: name, college: requester.college, role: :crew) }
    Booking.request(boat: selected_boat, requester: requester, participants: team + participants, cox: requester,
                    starts_at: start, ends_at: start + duration)
  end

  describe ".slots_on and booking times" do
    it "offers eight consecutive 90-minute slots from 7 am to 7 pm Hong Kong time" do
      slots = Booking.slots_on(starts_at.to_date)
      expect(slots.map { |slot| slot.begin.strftime("%H:%M") }).to eq(%w[07:00 08:30 10:00 11:30 13:00 14:30 16:00 17:30])
      expect(slots.last.end.strftime("%H:%M")).to eq("19:00")
      slots.each { |slot| expect(request_booking(start: slot.begin.utc)).to be_persisted }
    end

    it "rejects off-grid times, incorrect durations and requests outside opening hours" do
      expect(request_booking(start: starts_at + 1.minute)).not_to be_persisted
      expect(request_booking(duration: 60.minutes)).not_to be_persisted
      expect(request_booking(start: starts_at - 4.hours - 30.minutes)).not_to be_persisted
      expect(request_booking(start: starts_at + 9.hours)).not_to be_persisted
    end

    it "rejects an end time earlier than the start even with the correct lineup" do
      booking = request_booking(duration: -1.hour)

      expect(booking).not_to be_persisted
      expect(booking.errors[:ends_at]).to include(/must be greater than/)
    end
  end

  describe "lineup eligibility" do
    it "rejects groups with members of different colleges" do
      expect(request_booking(participants: [other_member])).not_to be_persisted
    end

    it "requires a distinct cox and the exact rower count for each boat class" do
      team = Array.new(8) { |i| User.create!(name: "Athlete #{i}", role: :crew, college: college) }
      second_captain = User.create!(name: "Second captain", role: :captain, college: college)
      ["4+", "8+"].each do |klass|
        shell = Boat.create!(name: klass, boat_class: klass)
        seats = Boat::ROWERS.fetch(klass)
        submit = lambda do |rowers, cox, captain|
          Booking.request(boat: shell, requester: captain, participants: rowers, cox: cox,
                          starts_at: starts_at, ends_at: starts_at + 90.minutes)
        end
        expect(submit.call(team.first(seats), other_member, member)).not_to be_persisted
        expect(submit.call(team.first(seats), team.last, member)).not_to be_persisted
        expect(submit.call(team.first(seats - 1), second_captain, member)).not_to be_persisted
        expect(submit.call(team.first(seats), nil, member)).not_to be_persisted
        expect(submit.call(team.first(seats), team.first, member)).not_to be_persisted
        expect(submit.call(team.first(seats), team.last, team.first)).not_to be_persisted
        booking = submit.call(team.first(seats), second_captain, member)
        expect(booking).to be_persisted
        expect(booking.decide(coach: coach, decision: "rejected")).to be(true)
      end
    end
  end

  describe "overlapping boat and participant reservations" do
    it "holds a pending slot across colleges and releases it when a coach rejects it" do
      request = request_booking
      expect(request).to be_pending
      expect(request_booking(requester: other_member)).not_to be_persisted
      expect(request.decide(coach: coach, decision: "rejected")).to be(true)
      expect(request.reload).to have_attributes(reviewer: coach, reviewed_at: Time.current)
      expect(request.decide(coach: coach, decision: "approved")).to be(false)
      expect(request.reload).to be_rejected
      expect(request_booking(requester: other_member)).to be_persisted
    end

    it "continues to hold an approved slot and permits a consecutive booking" do
      request = request_booking
      expect(request.decide(coach: coach, decision: "approved")).to be(true)
      expect(request_booking(requester: other_member)).not_to be_persisted
      expect(request_booking(start: starts_at + 90.minutes)).to be_persisted
    end

    it "prevents the same participant from holding overlapping slots on different boats" do
      expect(request_booking).to be_persisted
      second_boat = Boat.create!(name: "Boat B")
      expect(request_booking(selected_boat: second_boat)).not_to be_persisted
    end
  end

  describe "coach review and expiration" do
    it "expires after the end time and blocks both late decisions" do
      booking = request_booking
      travel_to booking.ends_at
      expect(booking.current_status).to eq("pending")
      travel 1.second
      expect(booking.current_status).to eq("expired")
      expect(Booking.awaiting_review).not_to include(booking)
      expect(Booking.expired).to include(booking)
      %w[approved rejected].each do |decision|
        expect(booking.decide(coach: coach, decision: decision)).to be(false)
        expect(booking.errors[:base]).to include("This booking has expired.")
      end
      expect(booking.reload.reviewed_at).to be_nil
    end

    it "keeps an approved booking approved after its end time" do
      booking = request_booking
      expect(booking.decide(coach: coach, decision: "approved")).to be(true)
      travel_to booking.ends_at + 1.second
      expect(booking.current_status).to eq("approved")
      expect(Booking.expired).not_to include(booking)
      expect(booking.reload).to be_approved
      expect(booking.reviewer).to eq(coach)
    end

    it "prevents a crew member from deciding a request" do
      request = request_booking
      expect(request.decide(coach: member, decision: "approved")).to be(false)
      expect(request.reload).to be_pending
    end
  end
end
