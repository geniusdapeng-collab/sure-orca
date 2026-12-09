require "test_helper"

class CashFlowPreviewTest < ActionDispatch::IntegrationTest
  setup do
    sign_in @user = users(:family_admin)
    Rails.configuration.x.posthog.stubs(:development_enabled).returns(false)
  end

  test "preview opt-in adds the web chart below identical legacy chart data" do
    @user.update!(preferences: @user.preferences.merge("preview_features_enabled" => false))
    get root_path
    assert_response :success
    assert_select "#cashflow-preview", count: 0
    assert_select "[data-controller='cash-flow']", count: 0
    legacy = css_select("[data-controller='sankey-chart']").map { |chart| chart["data-sankey-chart-data-value"] }
    assert_equal 2, legacy.length

    # Preview features alone no longer render the comparison chart: it takes the
    # explicit per-user opt-in on top of them.
    @user.update!(preferences: @user.preferences.merge("preview_features_enabled" => true))
    get root_path
    assert_response :success
    assert_select "#cashflow-preview", count: 0

    enable_preview_chart

    get root_path
    assert_response :success
    assert_select "#cashflow-sankey-chart + form[action='#{dashboard_preferences_path}'] + #cashflow-preview", count: 1
    assert_select "#cashflow-preview[data-sankey-preview-sure-version-value=?]", Sure.version.to_s
    assert_select "#cashflow-preview [data-controller='preview-sankey-chart']", count: 2
    assert_select "#cashflow-preview [data-cash-flow-url-value*='/dashboard/cash_flow?']", count: 1
    assert_equal legacy, css_select("[data-controller='sankey-chart']").map { |chart| chart["data-sankey-chart-data-value"] }
  end

  test "a family member's preview opt-in does not expose the preview to this user" do
    @user.update!(preferences: @user.preferences.merge("preview_features_enabled" => false))
    enable_preview_chart(@user.family.users.where.not(id: @user.id).first)

    get root_path

    assert_response :success
    assert_select "#cashflow-preview", count: 0
  end

  test "self-hosted production preview works without sending feedback to a bundled project" do
    enable_preview_chart
    config = Rails.configuration.x.posthog
    config.stubs(:api_key).returns(nil)
    stub_self_hosted_feedback(nil, nil)
    Rails.env.stubs(:production?).returns(true)

    with_self_hosting do
      get root_path
      assert_select "#cashflow-preview[data-sankey-preview-self-hosted-value='true'][data-sankey-preview-feedback-key-value=''][data-sankey-preview-survey-id-value='']"

      config.stubs(:api_key).returns("operator-analytics-project")
      stub_managed_survey("managed-survey")
      get root_path
      assert_select "#cashflow-preview[data-sankey-preview-feedback-key-value=''][data-sankey-preview-survey-id-value='']"

      stub_self_hosted_feedback("operator-feedback-project", "installation-survey")
      get root_path
      assert_select "#cashflow-preview[data-sankey-preview-feedback-key-value='operator-feedback-project'][data-sankey-preview-survey-id-value='installation-survey']"

      config.stubs(:feedback_enabled).returns(false)
      get root_path
      assert_select "#cashflow-preview[data-sankey-preview-feedback-key-value=''][data-sankey-preview-survey-id-value='']"
    end
  end

  test "self-hosted development only renders configured feedback after explicit analytics testing opt-in" do
    enable_preview_chart
    config = Rails.configuration.x.posthog
    config.stubs(:api_key).returns(nil)
    stub_self_hosted_feedback("operator-feedback-project", "installation-survey")
    Rails.env.stubs(:development?).returns(true)

    with_self_hosting do
      get root_path
      assert_select "#cashflow-preview[data-sankey-preview-feedback-key-value=''][data-sankey-preview-survey-id-value='']"
      config.stubs(:development_enabled).returns(true)
      get root_path
      assert_select "#cashflow-preview[data-sankey-preview-feedback-key-value='operator-feedback-project'][data-sankey-preview-survey-id-value='installation-survey']"
      assert_select "script", text: /window.posthog=e/

      stub_self_hosted_feedback("operator-feedback-project", nil)
      get root_path
      assert_select "#cashflow-preview[data-sankey-preview-feedback-key-value=''][data-sankey-preview-survey-id-value='']"
    end
  end

  test "development loads configured popup surveys only with testing override" do
    Rails.env.stubs(:development?).returns(true)
    Rails.configuration.x.posthog.stubs(:api_key).returns("configured-test-project")
    get root_path
    assert_select "head script", text: /posthog.init\('configured-test-project'/, count: 0
    Rails.configuration.x.posthog.stubs(:development_enabled).returns(true)
    get root_path
    assert_select "head script", text: /posthog.init\('configured-test-project'/
    assert_select "head script", text: /client.register\(\{ sure_version: #{Regexp.escape(Sure.version.to_s.to_json)}/
  end

  test "managed app and demo use the configured environment survey without the shared feedback client" do
    enable_preview_chart
    Rails.configuration.stubs(:app_mode).returns("managed".inquiry)
    Rails.env.stubs(:production?).returns(true)
    [ "app-survey", "demo-survey" ].each do |survey_id|
      stub_managed_survey(survey_id)
      get root_path
      assert_select "#cashflow-preview[data-sankey-preview-self-hosted-value='false'][data-sankey-preview-feedback-key-value=''][data-sankey-preview-survey-id-value='#{survey_id}']"
    end
  end

  private
    # The experimental Sankey comparison chart is opt-in on top of preview
    # features, so it renders only when the user has both enabled.
    def enable_preview_chart(user = @user)
      user.update!(preferences: (user.preferences || {}).merge(
        "preview_features_enabled" => true,
        "cashflow_preview_enabled" => true
      ))
    end

    def stub_self_hosted_feedback(key, survey_id)
      config = Rails.configuration.x.posthog
      surveys = config.feedback_surveys
      config.stubs(:feedback_enabled).returns(key.present?)
      config.stubs(:self_hosted_feedback_project).returns({ api_key: key, host: "https://feedback.example.test" })
      config.stubs(:feedback_surveys).returns(surveys.merge(sankey: surveys.fetch(:sankey).merge(self_hosted: survey_id)))
    end

    def stub_managed_survey(survey_id)
      config = Rails.configuration.x.posthog
      surveys = config.feedback_surveys
      config.stubs(:feedback_surveys).returns(surveys.merge(sankey: surveys.fetch(:sankey).merge(managed: survey_id)))
    end
end
