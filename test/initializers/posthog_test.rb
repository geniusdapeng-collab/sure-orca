require "test_helper"

class PosthogTest < ActiveSupport::TestCase
  FEEDBACK_PROJECT = { api_key: "feedback-test-key", host: "https://feedback.example.test" }.freeze

  setup do
    @previous_config = Rails.configuration.x.posthog
    @previous_normal_client = $posthog
    @previous_feedback_client = $posthog_feedback
    $posthog = $posthog_feedback = nil
    Rails.env.stubs(:production?).returns(false)
    Rails.env.stubs(:development?).returns(false)
  end

  teardown do
    Rails.configuration.x.posthog = @previous_config
    $posthog = @previous_normal_client
    $posthog_feedback = @previous_feedback_client
  end

  test "production feedback uses a separately configured project independently of analytics" do
    Rails.env.stubs(:production?).returns(true)
    normal_client = mock("normal analytics")
    feedback_client = mock("shared feedback")
    PostHog::Client.expects(:new).with(has_entries(api_key: "operator-test-key", host: "https://analytics.example.test")).returns(normal_client)
    PostHog::Client.expects(:new).with(has_entries(FEEDBACK_PROJECT)).returns(feedback_client)

    load_initializer(POSTHOG_KEY: "operator-test-key", POSTHOG_HOST: "https://analytics.example.test",
      POSTHOG_FEEDBACK_ENABLED: "true", POSTHOG_FEEDBACK_KEY: FEEDBACK_PROJECT[:api_key], POSTHOG_FEEDBACK_HOST: FEEDBACK_PROJECT[:host])

    assert_same normal_client, $posthog
    assert_same feedback_client, $posthog_feedback
  end

  test "production defaults to no feedback without an operator-supplied project" do
    Rails.env.stubs(:production?).returns(true)
    PostHog::Client.expects(:new).never

    load_initializer

    assert_nil $posthog_feedback
  end

  test "development requires explicit opt-in" do
    Rails.env.stubs(:development?).returns(true)
    PostHog::Client.expects(:new).never

    load_initializer

    assert_nil $posthog_feedback
  end

  test "development opt-in uses an explicit feedback project" do
    Rails.env.stubs(:development?).returns(true)
    feedback_client = mock("shared feedback")
    PostHog::Client.expects(:new).with(has_entries(FEEDBACK_PROJECT)).returns(feedback_client)

    load_initializer(POSTHOG_DEVELOPMENT_ENABLED: "true", POSTHOG_FEEDBACK_ENABLED: "true",
      POSTHOG_FEEDBACK_KEY: FEEDBACK_PROJECT[:api_key], POSTHOG_FEEDBACK_HOST: FEEDBACK_PROJECT[:host])

    assert_same feedback_client, $posthog_feedback
    assert_nil $posthog
  end

  test "development opt-in does not initialize feedback in automated tests" do
    PostHog::Client.expects(:new).never

    load_initializer(POSTHOG_DEVELOPMENT_ENABLED: "true")

    assert_nil $posthog_feedback
  end

  private
    def load_initializer(**overrides)
      with_env_overrides({ POSTHOG_KEY: nil, POSTHOG_HOST: nil, POSTHOG_FEEDBACK_ENABLED: nil,
                          POSTHOG_FEEDBACK_KEY: nil, POSTHOG_FEEDBACK_HOST: nil,
                          POSTHOG_DEVELOPMENT_ENABLED: "false" }.merge(overrides)) do
        load Rails.root.join("config/initializers/00_posthog.rb")
      end
    end
end
