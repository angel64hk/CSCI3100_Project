require "rails_helper"

RSpec.describe "Training plans", type: :request do
  let(:college) { College.create!(name: "Shaw") }
  let(:coach) { account(:coach, "Sam") }
  let(:captain) { account(:captain, "Kai") }
  let(:crew) { %w[A B C D].map { |name| account(:crew, name) } }
  let(:boat) { Boat.create!(name: "Egret") }
  let(:start) { Booking.slots_on(Date.tomorrow + 1.day).first.begin }
  let(:attributes) do
    { title: "Land training", starts_at: start.strftime("%FT%R"), ends_at: (start + 1.hour).strftime("%FT%R"),
      athlete_ids: [crew.first.id, captain.id] }
  end

  def account(role, name)
    User.create!(role: role, name: name, college: college, email: "#{name}@example.test", password: "test-password")
  end

  def login(user)
    post sign_in_path, params: { email: user.email, password: "test-password" }
  end

  def request_boat(time)
    Booking.request(boat: boat, requester: captain, cox: captain, participants: crew,
                    starts_at: time, ends_at: time + Booking::SLOT_LENGTH)
  end

  it "preserves the approval history, releases the boat, and blocks overlapping training for the same lineup" do
    booking = request_boat(start)
    expect(booking.decide(coach: coach, decision: "approved")).to be(true)
    adjacent = request_boat(start + Booking::SLOT_LENGTH)
    login(coach)
    post training_plans_path, params: { training_plan: attributes }
    expect(TrainingPlan.sole.starts_at).to eq(start)
    expect(booking.reload.current_status).to eq("cancelled")
    expect(booking.reviewer).to eq(coach)
    expect(Booking.holding_slot).to contain_exactly(adjacent)
    expect(request_boat(start).errors[:participants]).to include("include someone assigned to training during this time")
    expect { post training_plans_path, params: { training_plan: attributes } }.not_to change(TrainingPlan, :count)
    login(crew.last)
    get training_plans_path
    expect(response.body).not_to include("Land training")
  end

  it "only allows coaches to assign training and rejects an ineligible or missing assignee" do
    login(captain)
    post training_plans_path, params: { training_plan: attributes }
    expect(response).to have_http_status(:forbidden)
    login(coach)
    [[], [captain.id, coach.id]].each do |ids|
      expect { post training_plans_path, params: { training_plan: attributes.merge(athlete_ids: ids) } }
        .not_to change(TrainingPlan, :count)
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
