require "rails_helper"

RSpec.describe "Training plans", type: :request do
  include ActiveSupport::Testing::TimeHelpers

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
  it "shows unread assignments per athlete and lists upcoming sessions earliest first" do
    login(coach)
    later = attributes.merge(title: "Later session", starts_at: start + 1.day, ends_at: start + 25.hours)
    booking = request_boat(start + Booking::SLOT_LENGTH)
    expect(booking.decide(coach: coach, decision: "approved")).to be(true)
    [later, attributes.merge(instructions: "Steady pace")].each { |params| post training_plans_path, params: { training_plan: params } }
    login(captain)
    get root_path
    expect(response.body).to include("New training assignment")
    get training_plans_path
    expect(response.parsed_body.css("section h3").map(&:text)).to eq([start, start + 1.day].map { |day| day.strftime("%d-%b") })
    expect(response.parsed_body.css("section").map { |section| section.css("li.booking").size }).to eq([2, 1])
    expect(response.parsed_body.css("li.booking h4").map(&:text)).to eq(["Land training - Steady pace", "Shaw - Egret", "Later session"])
    expect(response.body).not_to include("New training assignment", "Save result")
    login(crew.first)
    get root_path
    expect(response.body).to include("New training assignment")
    login(crew.last)
    get root_path
    expect(response.body).not_to include("New training assignment")
  end

  it "accepts a personal split with optional feedback only once the session ends" do
    login(coach)
    post training_plans_path, params: { training_plan: attributes }
    assignment = TrainingAssignment.find_by!(user: captain)
    login(captain)
    submit = ->(split) { patch training_result_path(assignment), params: { training_assignment: { split_time: split } } }
    submit.call("1:52.4")
    expect(response).to have_http_status(:unprocessable_entity)
    travel_to(start + 1.hour) do
      get training_plans_path
      expect(response.parsed_body.at_css("main details:not([open]) summary").text).to eq("Split time and feedback")
      expect(response.parsed_body.at_css("details input[required]")).to be_present
      ["", "0:00", "1:72"].each do |invalid|
        submit.call(invalid)
        expect(response).to have_http_status(:unprocessable_entity)
      end
      submit.call("1:52.4")
      expect(assignment.reload.split_time).to eq("1:52.4")
      login(crew.first)
      own = TrainingAssignment.find_by!(user: crew.first)
      patch training_result_path(own), params: { training_assignment: { split_time: "2:01", feedback: "Steady pace" } }
      expect(own.reload.feedback).to eq("Steady pace")
      submit.call("2:11")
      expect(response).to have_http_status(:not_found)
      expect(assignment.reload.split_time).to eq("1:52.4")
    end
  end
end
