# The admin role cannot be given from the app: it is set from the command line,
# by someone who has access to the server and the database.
#
#   bin/rails "xlegend:set_role[alice,admin]"
#   bin/rails "xlegend:set_role[alice,player]"
namespace :xlegend do
  desc "Set the role of a user (player or admin)"
  task :set_role, [:username, :role] => :environment do |task, args|
    username = args[:username].to_s.strip
    role = args[:role].to_s.strip

    if !User::ROLES.include?(role)
      abort "Unknown role \"#{role}\". Possible roles: #{User::ROLES.join(", ")}"
    end

    user = User.where(username: username).collation(locale: "en", strength: 2).first
    if user == nil
      abort "No user named \"#{username}\"."
    end

    user.update!(role: role)
    puts "#{user.username} is now #{role}."
  end
end
