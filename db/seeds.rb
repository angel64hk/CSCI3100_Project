# Opt in to the example roster by supplying a local password when seeding.
if Rails.env.development? && ENV["ROWING_DEMO_PASSWORD"].present?
  User.transaction do
    college = College.find_or_create_by!(name: "Harbour College")
    member = User.find_or_initialize_by(email: "crew@example.test")
    member.assign_attributes(name: "Mina", role: :crew, college: college) if member.new_record?
    member.password = ENV.fetch("ROWING_DEMO_PASSWORD")
    member.save!
    User.find_or_create_by!(name: "Kai", role: :crew, college: college)
    Boat.find_or_create_by!(name: "Kingfisher")
  end
end
