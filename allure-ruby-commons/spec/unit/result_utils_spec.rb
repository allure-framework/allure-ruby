# frozen_string_literal: true

describe Allure::ResultUtils do
  let(:rspec_error) { RSpec::Expectations::ExpectationNotMetError.new("Not met") }
  let(:error) { StandardError.new("Error") }
  let(:utils) { Allure::ResultUtils }

  def raise_multi_error
    aggregate_failures do
      expect(1).to eq(2)
      expect("1").to eq("2")
    end
  end

  it "returns framework label" do
    expect(utils.framework_label("rspec")).to eq(Allure::Label.new("framework", "rspec"))
  end

  it "returns epic label" do
    expect(utils.epic_label("epic")).to eq(Allure::Label.new("epic", "epic"))
  end

  it "returns feature label" do
    expect(utils.feature_label("feature")).to eq(Allure::Label.new("feature", "feature"))
  end

  it "returns story label" do
    expect(utils.story_label("story")).to eq(Allure::Label.new("story", "story"))
  end

  it "returns package label" do
    expect(utils.package_label("package")).to eq(Allure::Label.new("package", "package"))
  end

  it "returns test class label label" do
    expect(utils.test_class_label("testClass")).to eq(Allure::Label.new("testClass", "testClass"))
  end

  it "returns parent suite label" do
    expect(utils.parent_suite_label("parentSuite")).to eq(Allure::Label.new("parentSuite", "parentSuite"))
  end

  it "returns sub suite label" do
    expect(utils.sub_suite_label("subSuite")).to eq(Allure::Label.new("subSuite", "subSuite"))
  end

  it "returns tag label" do
    expect(utils.tag_label("tag")).to eq(Allure::Label.new("tag", "tag"))
  end

  it "returns tms link" do
    expect(utils.tms_link("tms", "123", "http://jira.com/{}")).to eq(Allure::Link.new("tms", "123", "http://jira.com/123"))
  end

  it "returns tms link with value as full url" do
    expect(utils.tms_link("tms", "http://jira.com/123", "{}")).to eq(Allure::Link.new("tms", "tms", "http://jira.com/123"))
  end

  it "returns issue link" do
    expect(utils.issue_link("issue", "123", "http://jira.com/{}")).to eq(Allure::Link.new("issue", "123", "http://jira.com/123"))
  end

  it "returns issue link with value as full url" do
    expect(utils.issue_link("issue", "http://jira.com/123", "{}")).to eq(Allure::Link.new("issue", "issue", "http://jira.com/123"))
  end

  it "returns tms link with every placeholder replaced" do
    pattern = "http://jira.com/browse/{}?selected={}"
    expect(utils.tms_link("tms", "QA-123", pattern)).to eq(Allure::Link.new("tms", "QA-123", "http://jira.com/browse/QA-123?selected=QA-123"))
  end

  it "returns issue link with every placeholder replaced" do
    pattern = "http://jira.com/browse/{}?selected={}"
    expect(utils.issue_link("issue", "BUG-123", pattern)).to eq(Allure::Link.new("issue", "BUG-123", "http://jira.com/browse/BUG-123?selected=BUG-123"))
  end

  it "returns link with no placeholders unchanged" do
    expect(utils.tms_link("tms", "123", "http://jira.com/browse")).to eq(Allure::Link.new("tms", "123", "http://jira.com/browse"))
  end

  describe ".full_name" do
    it "combines the normalized relative file and test name" do
      paths = [
        "spec/test_spec.rb",
        "./spec/test_spec.rb",
        "spec/nested/../test_spec.rb",
        File.expand_path("spec/test_spec.rb")
      ]
      expected = "spec/test_spec.rb#Suite example"

      full_names = paths.map { |path| utils.full_name(path, "Suite example") }

      expect(full_names).to all(eq(expected))
    end

    it "distinguishes directories and test names" do
      inputs = [
        ["spec/api/test_spec.rb", "Suite example"],
        ["spec/ui/test_spec.rb", "Suite example"],
        ["spec/api/test_spec.rb", "Suite another example"]
      ]

      expected = [
        "spec/api/test_spec.rb#Suite example",
        "spec/ui/test_spec.rb#Suite example",
        "spec/api/test_spec.rb#Suite another example"
      ]

      full_names = inputs.map { |file, name| utils.full_name(file, name) }

      expect(full_names).to eq(expected)
    end
  end

  describe ".prepare_global_error" do
    it "builds a broken global error from an exception" do
      error.set_backtrace(["first trace line", "second trace line"])

      global_error = utils.prepare_global_error(exception: error, timestamp: 123)

      expect(global_error.to_hash).to eq(
        "known" => false,
        "muted" => false,
        "flaky" => false,
        "message" => "Error",
        "trace" => "first trace line\nsecond trace line",
        "status" => :broken,
        "timestamp" => 123
      )
    end

    it "classifies an expectation error as failed without a backtrace" do
      global_error = utils.prepare_global_error(exception: rspec_error, timestamp: 123)

      expect(global_error.to_hash).to eq(
        "known" => false,
        "muted" => false,
        "flaky" => false,
        "message" => "Not met",
        "status" => :failed,
        "timestamp" => 123
      )
    end

    it "builds a broken global error without an exception" do
      global_error = utils.prepare_global_error(timestamp: 123)

      expect(global_error.to_hash).to eq(
        "known" => false,
        "muted" => false,
        "flaky" => false,
        "status" => :broken,
        "timestamp" => 123
      )
    end

    it "preserves supplied status detail flags" do
      global_error = utils.prepare_global_error(
        exception: error,
        timestamp: 123,
        known: true,
        muted: true,
        flaky: true
      )

      expect(global_error.to_hash).to include("known" => true, "muted" => true, "flaky" => true)
    end

    it "uses the current time when no timestamp is supplied" do
      allow(Time).to receive(:now).and_return(Time.at(123))

      global_error = utils.prepare_global_error(exception: error)

      expect(global_error.timestamp).to eq(123_000)
    end
  end

  it "returns correct status for expectation error" do
    expect(Allure::ResultUtils.status(rspec_error)).to eq(Allure::Status::FAILED)
  end

  it "returns correct status for aggregated error" do
    raise_multi_error
  rescue RSpec::Expectations::MultipleExpectationsNotMetError => e
    expect(Allure::ResultUtils.status(e)).to eq(Allure::Status::FAILED)
  end

  it "returns correct status for error" do
    expect(Allure::ResultUtils.status(error)).to eq(Allure::Status::BROKEN)
  end

  it "returns status details for simple error" do
    raise error
  rescue StandardError => e
    status_details = Allure::ResultUtils.status_details(e)
    expect(status_details.message).to eq("Error")
    expect(status_details.trace).not_to be_empty
  end

  it "returns status details for aggregated error" do
    raise_multi_error
  rescue RSpec::Expectations::MultipleExpectationsNotMetError => e
    status_details = Allure::ResultUtils.status_details(e)
    expect(status_details.message).to include("Got 2 failures from failure aggregation block")
    expect(status_details.trace).not_to be_empty
  end
end
