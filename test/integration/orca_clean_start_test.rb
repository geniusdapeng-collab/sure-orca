require "test_helper"

class OrcaCleanStartTest < ActionDispatch::IntegrationTest
  test "a deployment does not expose the old demo sign-in or run the demo refresh" do
    config = Rails.application.config.x.orca
    previous = config.demo_fixtures
    config.demo_fixtures = false

    host! "demo.sure.am"
    get new_session_path
    assert_response :success
    assert_select "input[name=email][value='user@example.com']", count: 0
    assert_select "input[name=password][value]", count: 0

    assert_no_difference [ "Family.count", "User.count", "Account.count", "Entry.count" ] do
      DemoFamilyRefreshJob.perform_now
    end
  ensure
    config.demo_fixtures = previous
  end
end
