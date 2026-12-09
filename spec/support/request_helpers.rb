module ApiV2
  module RequestHelpers
    def json_body
      JSON.parse(response.body)
    rescue JSON::ParserError
      {}
    end

    def expect_no_code_key!
      expect(json_body).not_to have_key("code")
    end
  end
end
