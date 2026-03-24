# frozen_string_literal: true

if defined?(Rails::Railtie)
  class RcaAuth::Railtie < Rails::Railtie
    config.after_initialize do
      RcaAuth.validate_configuration!
    end
  end
end
