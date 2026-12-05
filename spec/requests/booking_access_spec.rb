require "rails_helper"

RSpec.describe "Booking access", type: :request do
  let(:college) { College.create!(name: "Harbour") }
  let(:member) do
    User.create!(name: "Mina", role: :crew, college: college, email: "mina@example.test",
                 password: "practice-password")
  end
  let(:outsider) do
    User.create!(name: "Lee", role: :crew, college: College.create!(name: "Island"))
  end
  let(:boat) { Boat.create!(name: "Kingfisher") }
  let(:slot) { { boat_id: boat.id, starts_at: "2026-12-10T10:00", ends_at: "2026-12-10T11:00" } }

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

  it "refuses booking submissions from coaches" do
    coach = User.create!(name: "Coach", role: :coach, email: "coach@example.test", password: "practice-password")
    post sign_in_path, params: { email: coach.email, password: "practice-password" }
    expect { post bookings_path, params: { booking: slot } }.not_to change(Booking, :count)
    expect(response).to redirect_to(bookings_path)
  end
end
