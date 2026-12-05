require "rails_helper"

RSpec.describe Booking do
  let(:college) { College.create!(name: "College A") }
  let(:other_college) { College.create!(name: "College B") }
  let(:member) { User.create!(name: "Member", role: :crew, college: college) }
  let(:other_member) { User.create!(name: "Other member", role: :crew, college: other_college) }
  let(:coach) { User.create!(name: "Coach", role: :coach) }
  let(:boat) { Boat.create!(name: "Boat A") }
  let(:starts_at) { Time.zone.parse("2026-12-10 10:00") }

  def request_booking(requester: member, participants: [], selected_boat: boat, start: starts_at)
    Booking.request(boat: selected_boat, requester: requester, participants: participants,
                    starts_at: start, ends_at: start + 1.hour)
  end

  it "holds a pending slot across colleges and releases it when a coach rejects it" do
    request = request_booking
    expect(request).to be_pending
    expect(request_booking(requester: other_member)).not_to be_persisted
    expect(request.decide(coach: coach, decision: "rejected")).to be(true)
    expect(request_booking(requester: other_member)).to be_persisted
  end

  it "continues to hold an approved slot and permits a consecutive booking" do
    request = request_booking
    expect(request.decide(coach: coach, decision: "approved")).to be(true)
    expect(request_booking(requester: other_member)).not_to be_persisted
    expect(request_booking(start: starts_at + 1.hour)).to be_persisted
  end

  it "prevents the same participant from holding overlapping slots on different boats" do
    expect(request_booking).to be_persisted
    second_boat = Boat.create!(name: "Boat B")
    expect(request_booking(selected_boat: second_boat)).not_to be_persisted
  end

  it "rejects groups with members of different colleges" do
    expect(request_booking(participants: [other_member])).not_to be_persisted
  end

  it "prevents a crew member from deciding a request" do
    request = request_booking
    expect(request.decide(coach: member, decision: "approved")).to be(false)
    expect(request.reload).to be_pending
  end
end
