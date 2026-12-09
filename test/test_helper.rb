ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Chaque worker utilise sa propre base pour éviter les interférences
    parallelize_setup do |worker|
      Mongoid.override_database("xlegend_test_#{worker}")
    end

    # Pas de fixtures avec Mongoid : on vide la base après chaque test
    teardown do
      Mongoid.purge!
    end

    # Add more helper methods to be used by all tests here...
  end
end
