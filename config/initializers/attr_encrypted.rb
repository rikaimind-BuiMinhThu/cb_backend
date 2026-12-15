# frozen_string_literal: true

# Load after ActiveRecord so the gem's ActiveSupport.on_load(:active_record)
# adapter attaches. Bundler.require runs early; requiring here avoids a race
# where attr_encrypted is skipped and SubscStoreApiConfiguration fails to load.
require "attr_encrypted"
