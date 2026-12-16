# frozen_string_literal: true

module StaxPayments
  class StaxError < StandardError
    attr_reader :code, :message, :response

    # @param response [Typhoeus::Response, String, nil] The failed HTTP response, or a plain
    #   error message (used by the client's own parameter validation).
    def initialize(response = nil)
      if response.is_a?(String)
        @response = nil
        @message = response
      else
        @response = response
        @message = parse_error_message
      end
      @code = @response&.code
      super(@message)
    end

    private

    def parse_error_message
      return 'Unknown error' if @response.nil?
      return "HTTP Status: #{@response.code}" if @response.body.nil? || @response.body.empty?

      message_from(JSON.parse(@response.body, symbolize_names: true))
    rescue JSON::ParserError
      # If we can't parse the JSON, just return the body
      @response.body
    end

    def message_from(error_data)
      return error_data.to_s unless error_data.is_a?(Hash)
      return error_data[:error][:message] if error_data[:error].is_a?(Hash) && error_data[:error][:message]
      return error_data[:message] if error_data[:message]
      # Validation errors come back as { field: ["message", ...] }
      return error_data.values.flatten.join(' ') if field_errors?(error_data)

      error_data.to_s
    end

    def field_errors?(error_data)
      !error_data.empty? && error_data.values.all? { |value| value.is_a?(Array) }
    end
  end
end
