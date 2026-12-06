# Fictional athletes and boats for the local course demonstration.
if Rails.env.development?
  colleges = ["Chung Chi College", "New Asia College", "United College", "Shaw College",
              "Morningside College", "S.H. Ho College", "CW Chu College", "Wu Yee Sun College",
              "Lee Woo Sing College"]
  surnames = %w[Chan Wong Lam Lau Ng Ho Tang Leung Cheng]
  User.transaction do
    colleges.each_with_index do |name, index|
      college = College.find_or_create_by!(name: name)
      college_login = index.zero? ? "captain" : "captain.#{college.name.delete_suffix(" College").parameterize}"
      { "Alex" => college_login, "Blair" => "#{college_login}.blair" }.each do |first, login|
        captain = User.find_or_create_by!(college: college, role: :captain, name: "#{first} #{surnames[index]}")
        if ENV["ROWING_CAPTAIN_PASSWORD"].present?
          captain.update!(email: "#{login}@example.test", password: ENV.fetch("ROWING_CAPTAIN_PASSWORD"))
        end
      end
      %w[Casey Erin Finn Iris Jamie Jordan Morgan Robin Taylor].each_with_index do |first, seat|
        surname = surnames[(index + seat) % surnames.size]
        User.find_or_create_by!(college: college, role: :crew, name: "#{first} #{surname}")
      end
    end
    { "4+" => ["Kingfisher", "Jade Heron", "Silver Egret", "Sandpiper"],
      "8+" => ["Tolo Dawn", "Harbour Swift", "Dragon Tide", "Pearl Current"] }.each do |boat_class, names|
      names.each { |name| Boat.find_or_create_by!(name: name) { |boat| boat.boat_class = boat_class } }
    end
  end
end

# Opt in to the example roster by supplying a local password when seeding.
if Rails.env.development? && ENV["ROWING_DEMO_PASSWORD"].present?
  User.transaction do
    college = College.find_by!(name: "Chung Chi College")
    member = User.find_or_initialize_by(email: "crew@example.test")
    member.assign_attributes(name: "Mina", role: :crew, college: college) if member.new_record?
    member.password = ENV.fetch("ROWING_DEMO_PASSWORD")
    member.save!
  end
end

if Rails.env.development? && ENV["ROWING_COACH_PASSWORD"].present?
  coach = User.find_or_initialize_by(email: "coach@example.test")
  if coach.new_record?
    coach.assign_attributes(name: "Demo Coach", role: :coach)
  elsif !coach.coach?
    raise "coach@example.test is already assigned to another role."
  end
  coach.update!(password: ENV.fetch("ROWING_COACH_PASSWORD"))
end
