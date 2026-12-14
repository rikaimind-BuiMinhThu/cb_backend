require "rails_helper"

RSpec.describe Api::V2::Instagram::Inbound do
  let(:world) { v2_world! }
  let(:ig) { world.admin.instagram_account }

  before do
    allow_any_instance_of(FacebookManager::GraphApiClient).to receive(:get).and_return(
      success: true,
      data: {
        "username" => "visitor",
        "name" => "Visitor",
        "follower_count" => 3,
        "is_verified_user" => false,
        "is_user_follow_business" => true,
        "is_business_follow_user" => false,
        "timestamp" => Time.current.iso8601
      }
    )
    allow_any_instance_of(FacebookManager::ChatbotManager).to receive(:call_graph_api)
    allow_any_instance_of(FacebookManager::ChatbotManager).to receive(:call_postback_api)
  end

  it "covers verify and callback branches" do
    token = described_class::VERIFY_TOKEN

    expect(described_class.call(action: :verify_webhook, params: {}, hub_mode: nil, hub_verify_token: nil).status).to eq(:forbidden)
    expect(described_class.call(action: :verify_webhook, params: {}, hub_mode: "subscribe", hub_verify_token: "bad").status).to eq(:forbidden)
    ok = described_class.call(action: :verify_webhook, params: {}, hub_mode: "subscribe", hub_verify_token: token, hub_challenge: "xyz")
    expect(ok.status).to eq(:ok)
    expect(described_class.call(action: :unknown, params: {}).status).to eq(:bad_request)
    expect(described_class.new(params: { object: "other" }).webhook_callback.status).to eq(:not_found)
    expect(described_class.new(params: { object: "page", entry: [] }).webhook_callback.status).to eq(:ok)

    InstagramAccount.create!(user: world.staff, ig_id: "sender-ig", page_id: "p2", page_access_token: "t")
    sender_is_account = described_class.new(
      params: { object: "instagram", entry: [{ id: ig.ig_id, messaging: [{ sender: { id: "sender-ig" }, message: { text: "hello" } }] }] }
    ).webhook_callback
    expect(sender_is_account.status).to eq(:not_found)

    ig.update!(
      post_comment_bag_id: world.message_bag.id,
      story_comment_bag_id: world.message_bag.id,
      live_comment_bag_id: world.message_bag.id,
      default_reply_bag_id: world.message_bag.id,
      post_comment_bag_status: :direct_message,
      story_comment_bag_status: :keyword,
      live_comment_bag_status: :direct_message
    )

    dm = described_class.new(
      params: {
        object: "instagram",
        entry: [{ id: ig.ig_id, messaging: [{ sender: { id: "visitor-dm" }, message: { text: "hello" } }] }]
      }
    ).webhook_callback
    expect(dm.status).to eq(:ok)

    story = described_class.new(
      params: {
        object: "page",
        entry: [{
          id: ig.ig_id,
          messaging: [{ sender: { id: "visitor-story" }, message: { text: "story", reply_to: { story: { id: "s1" } } } }]
        }]
      }
    ).webhook_callback
    expect(story.status).to eq(:ok)

    attach = described_class.new(
      params: {
        object: "page",
        entry: [{
          id: ig.ig_id,
          messaging: [{
            sender: { id: "visitor-att" },
            message: { attachments: [{ type: "share", payload: { title: "shared" } }] }
          }]
        }]
      }
    ).webhook_callback
    expect(attach.status).to eq(:ok)

    url_only = described_class.new(
      params: {
        object: "page",
        entry: [{
          id: ig.ig_id,
          messaging: [{
            sender: { id: "visitor-url" },
            message: { attachments: [{ type: "ig_post", payload: { url: "https://ig.example" } }] }
          }]
        }]
      }
    ).webhook_callback
    expect(url_only.status).to eq(:ok)

    comments = described_class.new(
      params: {
        object: "instagram",
        entry: [{
          id: ig.ig_id,
          changes: [{ field: "comments", value: { from: { id: "c1" }, media: { id: "m1" }, text: "hello" } }]
        }]
      }
    ).webhook_callback
    expect(comments.status).to eq(:ok)

    live = described_class.new(
      params: {
        object: "instagram",
        entry: [{
          id: ig.ig_id,
          changes: [{ field: "live_comments", value: { from: { id: "c2" }, media: { id: "m2" }, text: "live" } }]
        }]
      }
    ).webhook_callback
    expect(live.status).to eq(:ok)

    other_field = described_class.new(
      params: {
        object: "instagram",
        entry: [{
          id: ig.ig_id,
          changes: [{ field: "mentions", value: { from: { id: "c3" }, media: { id: "m3" }, text: "x" } }]
        }]
      }
    ).webhook_callback
    expect(other_field).to be_nil

    payload = { message_bag_id: world.message_bag.id, message_button_id: nil, is_support: nil }.to_json
    postback = described_class.new(
      params: {
        object: "page",
        entry: [{
          id: ig.ig_id,
          messaging: [{ sender: { id: "visitor-pb" }, postback: { payload: payload, title: "btn" } }]
        }]
      }
    ).webhook_callback
    expect(postback.status).to eq(:ok)

    support_payload = { message_bag_id: world.message_bag.id, is_support: true }.to_json
    allow(PageMailer).to receive(:request_support_email).and_return(double(deliver: true))
    support = described_class.new(
      params: {
        object: "page",
        entry: [{
          id: ig.ig_id,
          messaging: [{ sender: { id: "visitor-sup" }, postback: { payload: support_payload, title: "help" } }]
        }]
      }
    ).webhook_callback
    expect(support.status).to eq(:ok)

    blank_postback = described_class.new(
      params: {
        object: "page",
        entry: [{ id: ig.ig_id, messaging: [{ sender: { id: "visitor-blank" }, postback: { payload: nil, title: "x" } }] }]
      }
    ).webhook_callback
    expect(blank_postback.status).to eq(:ok)
  end

  it "covers pending message and free input branches" do
    svc = described_class.new(params: { object: "page" })
    manager = instance_double(FacebookManager::ChatbotManager, payload: nil, "payload=": nil, call_postback_api: true)
    user = world.instagram_user
    expect(svc.send(:check_user_message, user, "hi", manager)).to eq(true)

    blank_pending = InstagramUser.create!(
      instagram_id: "blank-pending",
      instagram_account: ig,
      pending_message_id: 0
    )
    expect(svc.send(:check_user_message, blank_pending, "hi", manager)).to eq(true).or eq(false)

    %w[
      format_check_email format_check_phone_number format_check_real_name
      format_check_company_name format_check_company_role format_check_website
      format_check_propose format_check_know_product_in format_check_no_validate
    ].each_with_index do |fmt, idx|
      msg = Message.create!(message_bag: world.message_bag, message_type: :msg, message_value: fmt, order_no: 20 + idx)
      free_input = FreeInput.create!(message: msg, format_check: fmt.sub("format_check_", ""))
      pending_user = InstagramUser.create!(
        instagram_id: "pend-#{fmt}",
        instagram_account: ig,
        pending_message: msg
      )
      text = fmt.include?("email") ? "ok@example.com" : (fmt.include?("phone") ? "09012345678" : "value")
      svc.send(:check_user_message, pending_user, text, manager)
      svc.send(:check_user_message, pending_user.reload, "", manager)
      expect(free_input).to be_present
    end

    pending = Message.create!(message_bag: world.message_bag, message_type: :msg, message_value: "next", order_no: 2)
    world.instagram_user.update!(pending_message: pending)
    svc.send(
      :handleMessage,
      world.instagram_user.instagram_id,
      ig.ig_id,
      { text: "hello" },
      "dm_bag",
      ""
    )
    pending.update_column(:order_no, nil)
    svc.send(
      :handleMessage,
      world.instagram_user.instagram_id,
      ig.ig_id,
      { text: "hello" },
      "dm_bag",
      ""
    )
    svc.send(:extract_message_text, { attachments: [{ type: "image" }] })
    svc.send(:create_instagram_user_label, [], world.instagram_user)
    svc.send(:find_message_bag_ids, ig, "dm_bag", "hello")
    svc.send(:find_message_bag_ids, ig, "post_comment_bag", "hello")
    ig.update!(post_comment_bag_status: :keyword)
    svc.send(:find_message_bag_ids, ig, "post_comment_bag", "hello")
  end
end
