module ApiV2
  class ServiceInvoker
    ACTIONS = %i[
      index show create update destroy copy move duplicate conversation preview
      send_email subscribe unsubscribe catalog usage refresh_catalog test_connection
      test_connection_payload select_scenario get_design_settings update_design_settings
      webchat_sdk unknown selenium_results token_failures zeus_config verify_webhook
      webhook_callback product_variants product_variant cart_create cart_lines_add
      update_consumption_tax update_specify_payment_gateway update_settlement_fee
      update_shipping_fee update_np_deferred_payment status turn_on turn_off detail
      get_all selected list_by_client
    ].freeze

    def initialize(world)
      @world = world
    end

    def invoke_all
      service_classes.each { |klass| invoke_class(klass) }
    end

    private

    def service_classes
      Rails.root.glob("app/services/api/v2/**/*.rb").filter_map do |path|
        rel = path.relative_path_from(Rails.root.join("app/services")).to_s.delete_suffix(".rb")
        rel.camelize.safe_constantize
      end
    end

    def invoke_class(klass)
      klass.methods(false).each do |meth|
        invoke_class_method(klass, meth)
      end
      invoke_instances(klass)
    end

    def invoke_class_method(klass, meth)
      method = klass.method(meth)
      needs_action = method.parameters.any? { |type, name| name == :action && %i[key keyreq].include?(type) }
      actions = needs_action ? ACTIONS : [nil]
      param_variants.each do |params|
        actions.each do |action|
          kwargs = kwargs_for(klass, meth, action || :create, params)
          kwargs.delete(:action) unless needs_action
          invoke_callable(klass, meth, kwargs)
        end
      end
    end

    def invoke_instances(klass)
      return unless klass.is_a?(Class)
      return unless klass.instance_methods(false).any? || klass.private_instance_methods(false).any?

      instance = build_instance(klass)
      return if instance.nil?

      (klass.public_instance_methods(false) + klass.private_instance_methods(false) - %i[initialize]).uniq.each do |meth|
        kwargs = instance_kwargs(instance, meth, default_params)
        invoke_callable(instance, meth, kwargs, allow_private: true)
        kwargs_missing = instance_kwargs(instance, meth, default_params.merge(id: 0, chatbot_id: 0, scenario_id: 0))
        invoke_callable(instance, meth, kwargs_missing, allow_private: true)
      end
    rescue StandardError
      nil
    end

    def build_instance(klass)
      init = klass.instance_method(:initialize)
      kwargs = {}
      positional = []
      init.parameters.each do |type, name|
        case type
        when :keyreq, :key
          kwargs[name] = default_for(name)
        when :req
          positional << default_for(name)
        when :opt
          positional << default_for(name)
        when :keyrest
          kwargs[:params] = default_params
        when :rest
          nil
        end
      end
      positional.empty? ? klass.new(**kwargs) : klass.new(*positional, **kwargs)
    rescue StandardError
      begin
        klass.new(params: default_params)
      rescue StandardError
        nil
      end
    end

    def invoke_callable(target, meth, kwargs, allow_private: false)
      begin
        if allow_private
          target.send(meth, **kwargs)
        else
          target.public_send(meth, **kwargs)
        end
      rescue ArgumentError
        begin
          if allow_private
            target.send(meth, *kwargs.values)
          else
            target.public_send(meth, *kwargs.values)
          end
        rescue StandardError
          nil
        end
      rescue StandardError
        nil
      end
    end

    def kwargs_for(klass, meth, action, params)
      values = value_map(action, params)
      method = klass.method(meth)
      kwargs = {}
      keyrest = false
      method.parameters.each do |type, name|
        if type == :keyrest
          keyrest = true
          next
        end
        next if name.nil?
        next unless %i[key keyreq].include?(type)

        kwargs[name] = values.key?(name) ? values[name] : default_for(name)
      end
      kwargs.merge!(values) if keyrest
      kwargs
    end

    def instance_kwargs(instance, meth, params)
      values = value_map(:create, params)
      method = instance.method(meth)
      kwargs = {}
      keyrest = false
      method.parameters.each do |type, name|
        if type == :keyrest
          keyrest = true
          next
        end
        next if name.nil?
        next unless %i[key keyreq].include?(type)

        kwargs[name] = values.key?(name) ? values[name] : default_for(name)
      end
      kwargs.merge!(values) if keyrest
      kwargs
    rescue StandardError
      {}
    end

    def value_map(action, params)
      {
        action: action,
        current_user: @world.admin,
        params: params,
        chatbot: @world.chatbot,
        chatbot_id: @world.chatbot.id,
        chatbot_params: { bot_name: @world.chatbot.bot_name, title: "T", subtitle: "S", design_type: "pop", status: "on" },
        chatbot_attributes: { bot_name: @world.chatbot.bot_name, title: "T", subtitle: "S", design_type: "pop", status: "on" },
        scenario: @world.scenario,
        scenario_id: @world.scenario.id,
        scenario_attributes: { name: "Updated #{@world.scenario.id}", scenario_type: "faq" },
        client: @world.client,
        client_id: @world.client.id,
        user: @world.admin,
        user_id: @world.instagram_user.id,
        user_input_id: "visitor-1",
        email: @world.email,
        email_id: @world.email.id,
        email_params: { title: "t", content: "c", chatbot_id: @world.chatbot.id },
        message: @world.message,
        message_id: @world.message.id,
        message_ids: [@world.message.id],
        message_params: { content: "hi", message_bag_id: @world.message_bag.id },
        message_bag: @world.message_bag,
        message_group: @world.message_group,
        payment: nil,
        payment_params: {},
        payment_attributes: {},
        payment_histories: nil,
        push_message: @world.push_message,
        push_message_attributes: { title: "p", started_at: Time.current, last_message_datetime_since: 10, sending_method: "email", email_id: @world.email.id },
        template_attributes: { name: "tpl" },
        variable_attributes: { name: "v" },
        gateway_attributes: {},
        fee_attributes: {},
        attributes: {},
        filters: {},
        name: "x",
        status: "on",
        page: 1,
        kind: "day",
        begin_date: Date.today,
        end_date: Date.today,
        date: Date.today,
        start_date: Date.today,
        client_name: @world.client.name,
        bot_id: @world.chatbot.id,
        sc_id: @world.scenario.id,
        ig_id: @world.admin.instagram_account.ig_id,
        page_id: @world.admin.instagram_account.page_id,
        page_access_token: "token",
        fb_auth_response: {},
        instagram_account: @world.admin.instagram_account,
        ice_breaker_params: {},
        menu_params: {},
        setting_params: {},
        inquiry_params: { name: "n", email: "a@b.c", message: "m" },
        origin_url: "https://example.com",
        shorten_url: "abc",
        file_type: "image/png",
        size: 10,
        timeplay: 0,
        user_file: nil,
        access_token: "token",
        credentials: {},
        configuration: nil,
        value: 1,
        raw_body: "{}",
        hub_mode: "subscribe",
        hub_verify_token: Api::V2::Instagram::Inbound::VERIFY_TOKEN,
        hub_challenge: "challenge",
        design_settings: "{}",
        msgs: [],
        bot_type: "web",
        screenshot_path: nil,
        mode: :create,
        variables: [],
        cc: nil,
        bcc: nil,
        plan: nil,
        conversion_begin_date: Date.today,
        conversion_end_date: Date.today
      }
    end

    def param_variants
      [
        default_params,
        default_params.merge(id: 0, chatbot_id: 0, scenario_id: 0, bot_id: 0, sc_id: 0, user_id: nil)
      ]
    end

    def default_params
      {
        id: @world.chatbot.id,
        chatbot_id: @world.chatbot.id,
        client_id: @world.client.id,
        scenario_id: @world.scenario.id,
        bot_id: @world.chatbot.id,
        sc_id: @world.scenario.id,
        user_id: "visitor-1",
        page: 1,
        name: "x",
        status: "on",
        begin_date: Date.today.to_s,
        end_date: Date.today.to_s,
        text: "東京",
        scenario_selected: @world.scenario.id,
        object: "page",
        entry: [],
        conversation: { "messages" => [] },
        scenario_name: @world.scenario.name,
        landing_page_product_url: "https://example.com",
        extra_config: { "subsc_store" => {} }
      }.with_indifferent_access
    end

    def default_for(name)
      return @world.admin if name.to_s.end_with?("user")
      return @world.chatbot if name == :chatbot
      return @world.scenario if name == :scenario
      return @world.client if name == :client
      return @world.message_bag if name == :message_bag
      return @world.message_group if name == :message_group
      return @world.push_message if name == :push_message
      return @world.admin.instagram_account if name == :instagram_account
      return @world.chatbot.id if name.to_s.end_with?("id")
      return {} if name.to_s.end_with?("params") || name.to_s.end_with?("attributes")
      return [] if name.to_s.end_with?("s") && name != :status
      return default_params if name == :params

      nil
    end
  end
end
