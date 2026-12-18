# frozen_string_literal: true

require "pathname"
require "socket"
require "uri"

module Allure
  # Variouse helper methods
  module ResultUtils
    ISSUE_LINK_TYPE = "issue"
    TMS_LINK_TYPE = "tms"

    ALLURE_ID_LABEL_NAME = "AS_ID"
    SUITE_LABEL_NAME = "suite"
    PARENT_SUITE_LABEL_NAME = "parentSuite"
    SUB_SUITE_LABEL_NAME = "subSuite"
    EPIC_LABEL_NAME = "epic"
    FEATURE_LABEL_NAME = "feature"
    STORY_LABEL_NAME = "story"
    SEVERITY_LABEL_NAME = "severity"
    TAG_LABEL_NAME = "tag"
    OWNER_LABEL_NAME = "owner"
    LEAD_LABEL_NAME = "lead"
    HOST_LABEL_NAME = "host"
    THREAD_LABEL_NAME = "thread"
    TEST_METHOD_LABEL_NAME = "testMethod"
    TEST_CLASS_LABEL_NAME = "testClass"
    PACKAGE_LABEL_NAME = "package"
    FRAMEWORK_LABEL_NAME = "framework"
    LANGUAGE_LABEL_NAME = "language"

    class << self
      # Stable test case identity independent of source line and parameter values
      # @param [String] file_path
      # @param [String] full_name
      # @return [String]
      def full_name(file_path, full_name)
        relative_path = Pathname.new(File.expand_path(file_path)).relative_path_from(Pathname.pwd).to_s

        "#{relative_path}##{full_name}"
      end

      # @param [Time] time
      # @return [Number]
      def timestamp(time = nil)
        ((time || Time.now).to_f * 1000).to_i
      end

      # Current thread label
      # @return [Allure::Label]
      def thread_label
        Label.new(THREAD_LABEL_NAME, Thread.current.object_id)
      end

      # Host label
      # @return [Allure::Label]
      def host_label
        Label.new(HOST_LABEL_NAME, Socket.gethostname)
      end

      # Language label
      # @return [Allure::Label]
      def language_label
        Label.new(LANGUAGE_LABEL_NAME, "ruby")
      end

      # Framework label
      # @param [String] value
      # @return [Allure::Label]
      def framework_label(value)
        Label.new(FRAMEWORK_LABEL_NAME, value)
      end

      # Epic label
      # @param [String] value
      # @return [Allure::Label]
      def epic_label(value)
        Label.new(EPIC_LABEL_NAME, value)
      end

      # Feature label
      # @param [String] value
      # @return [Allure::Label]
      def feature_label(value)
        Label.new(FEATURE_LABEL_NAME, value)
      end

      # Story label
      # @param [String] value
      # @return [Allure::Label]
      def story_label(value)
        Label.new(STORY_LABEL_NAME, value)
      end

      # Package label
      # @param [String] value
      # @return [Allure::Label]
      def package_label(value)
        Label.new(PACKAGE_LABEL_NAME, value)
      end

      # Suite label
      # @param [String] value
      # @return [Allure::Label]
      def suite_label(value)
        Label.new(SUITE_LABEL_NAME, value)
      end

      # Parent suite label
      # @param [String] value
      # @return [Allure::Label]
      def parent_suite_label(value)
        Label.new(PARENT_SUITE_LABEL_NAME, value)
      end

      # Parent suite label
      # @param [String] value
      # @return [Allure::Label]
      def sub_suite_label(value)
        Label.new(SUB_SUITE_LABEL_NAME, value)
      end

      # Test case label
      # @param [String] value
      # @return [Allure::Label]
      def test_class_label(value)
        Label.new(TEST_CLASS_LABEL_NAME, value)
      end

      # Tag label
      # @param [String] value
      # @return [Allure::Label]
      def tag_label(value)
        Label.new(TAG_LABEL_NAME, value)
      end

      # Severity label
      # @param [String] value
      # @return [Allure::Label]
      def severity_label(value)
        Label.new(SEVERITY_LABEL_NAME, value)
      end

      # TMS link
      # @param [String] value
      # @param [String] link_pattern
      # @return [Allure::Link]
      def tms_link(name, value, link_pattern)
        link_name = url?(value) ? name : value
        Link.new(TMS_LINK_TYPE, link_name, url(value, link_pattern))
      end

      # Issue link
      # @param [String] value
      # @param [String] link_pattern
      # @return [Allure::Link]
      def issue_link(name, value, link_pattern)
        link_name = url?(value) ? name : value
        Link.new(ISSUE_LINK_TYPE, link_name, url(value, link_pattern))
      end

      # Get status based on exception type
      # @param [Exception] exception
      # @return [Symbol]
      def status(exception)
        exception.is_a?(Allure.configuration.failure_exception) ? Status::FAILED : Status::BROKEN
      end

      # Get exception status detail
      # @param [Exception] exception
      # @param [Hash] options
      # @option options [Boolean] :known
      # @option options [Boolean] :muted
      # @option options [Boolean] :flaky
      # @return [Allure::StatusDetails]
      def status_details(exception, **options)
        StatusDetails.new(message: exception&.message, trace: exception&.backtrace&.join("\n"), **options)
      end

      # Allure attachment object
      # @param [String] name
      # @param [String] type
      # @return [Allure::Attachment]
      def prepare_attachment(name, type)
        extension = ContentType.to_extension(type) || return
        file_name = "#{SecureRandom.uuid}-attachment.#{extension}"
        Attachment.new(name: name, source: file_name, type: type)
      end

      # Allure global attachment object
      # @param [String] name
      # @param [String] type
      # @param [Number] timestamp
      # @return [Allure::GlobalAttachment]
      def prepare_global_attachment(name, type, timestamp: self.timestamp)
        attachment = prepare_attachment(name, type) || return

        GlobalAttachment.new(
          name: attachment.name,
          source: attachment.source,
          type: attachment.type,
          timestamp: timestamp
        )
      end

      # Allure global error object
      # @param [Number] timestamp
      # @param [StandardError] :exception
      # @param [Hash] options
      # @option options [Boolean] :known
      # @option options [Boolean] :muted
      # @option options [Boolean] :flaky
      # @return [Allure::GlobalError]
      def prepare_global_error(timestamp: self.timestamp, exception: nil, **options)
        GlobalError.new(
          timestamp: timestamp,
          status: status(exception),
          **status_details(exception, **options).to_hash.transform_keys(&:to_sym)
        )
      end

      private

      # Check if value is full url
      #
      # @param [String] value
      # @return [Boolean]
      def url?(value)
        URI.parse(value.to_s).scheme
      end

      # Construct url from pattern
      #
      # Every `{}` placeholder in the pattern is replaced with the value.
      #
      # @param [String] value
      # @param [String] link_pattern
      # @return [String]
      def url(value, link_pattern)
        link_pattern.gsub("{}") { value }
      end
    end
  end
end
