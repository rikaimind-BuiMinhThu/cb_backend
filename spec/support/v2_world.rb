require "jsonwebtoken"

module ApiV2
  World = Struct.new(
    :client, :admin, :admin_client_user, :staff, :chatbot, :scenario, :user_chatbot,
    :message_group, :message_bag, :message, :instagram_user, :email, :push_message,
    :keyword_setting, :other_message_group,
    keyword_init: true
  )

  module WorldHelpers
    def v2_world!
      @v2_world ||= build_v2_world
    end

    def v2_auth_headers(user = v2_world!.admin)
      { "Authorization" => "Bearer #{JsonWebToken.encode(user_id: user.id)}" }
    end

    def v2_refresh_headers(user = v2_world!.admin)
      { "Authorization" => "Bearer #{JsonWebToken.encode_refresh(user_id: user.id)}" }
    end

    private

    def build_v2_world
      suffix = SecureRandom.hex(4)
      client = Client.create!(name: "Cov#{suffix}", status: :active)
      admin = User.create!(
        email: "deel-#{suffix}@example.com",
        password: "password123",
        password_confirmation: "password123",
        role: :admin_deel,
        client: client,
        full_name: "Admin Deel"
      )
      admin_client_user = User.create!(
        email: "client-admin-#{suffix}@example.com",
        password: "password123",
        password_confirmation: "password123",
        role: :admin_client,
        client: client,
        full_name: "Admin Client"
      )
      staff = User.create!(
        email: "staff-#{suffix}@example.com",
        password: "password123",
        password_confirmation: "password123",
        role: :client,
        client: client,
        full_name: "Staff"
      )
      chatbot = Chatbot.create!(
        user: admin,
        bot_name: "Bot#{suffix}",
        title: "Title",
        subtitle: "Subtitle",
        design_type: :pop,
        main_color: :pink,
        status: :on
      )
      user_chatbot = UserChatbot.create!(user: admin, chatbot: chatbot, role: :bot_admin)
      scenario = Scenario.create!(chatbot: chatbot, name: "Scenario#{suffix}", scenario_type: "faq")
      chatbot.update!(scenario_selected: scenario.id)
      InstagramAccount.create!(
        user: admin,
        ig_id: "ig-#{suffix}",
        page_id: "page-#{suffix}",
        page_access_token: "token"
      )
      admin.reload
      message_group = MessageGroup.create!(user: admin, group_name: "Group#{suffix}")
      other_message_group = MessageGroup.create!(user: admin, group_name: "Other#{suffix}")
      message_bag = MessageBag.create!(message_group: message_group, bag_name: "Bag#{suffix}")
      message = Message.create!(message_bag: message_bag, message_type: :msg, message_value: "hi", order_no: 1)
      instagram_user = InstagramUser.create!(
        instagram_id: "visitor-#{suffix}",
        instagram_account: admin.instagram_account,
        username: "visitor",
        start_chatbot_in: :dm
      )
      email = Email.create!(
        user: admin,
        chatbot: chatbot,
        to: admin.email,
        email_template_name: "tpl#{suffix}",
        subject: "s",
        content: "c"
      )
      push_message = PushMessage.create!(
        chatbot: chatbot,
        email: email,
        title: "Push#{suffix}",
        sending_method: :email,
        started_at: Time.current,
        last_message_datetime_since: 10
      )
      keyword_setting = KeywordSetting.create!(
        instagram_account: admin.instagram_account,
        message_bag: message_bag,
        keyword: "hello|hi",
        is_active: true,
        is_dm: true
      )
      ApiV2::World.new(
        client: client,
        admin: admin,
        admin_client_user: admin_client_user,
        staff: staff,
        chatbot: chatbot,
        scenario: scenario,
        user_chatbot: user_chatbot,
        message_group: message_group,
        message_bag: message_bag,
        message: message,
        instagram_user: instagram_user,
        email: email,
        push_message: push_message,
        keyword_setting: keyword_setting,
        other_message_group: other_message_group
      )
    end
  end
end
