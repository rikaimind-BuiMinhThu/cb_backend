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

    def stub_v2_auth!(admin_deel: false, admin_client: false, role: "staff", client_id: 1)
      user = instance_double(
        User,
        admin_deel?: admin_deel,
        admin_client?: admin_client,
        role: role,
        client_id: client_id,
        id: 1,
        client: nil,
        client?: false,
        instagram_account: nil
      )
      allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(user)
      allow_any_instance_of(ApplicationController).to receive(:authenticate_request!).and_return(true)
      allow_any_instance_of(ApplicationController).to receive(:permision).and_return(true)
      user
    end
  end
end
