# frozen_string_literal: true

if defined?(Rails::Railtie)
  class RcaAuth::Railtie < Rails::Railtie
    initializer "rca_auth.validate_configuration" do
      RcaAuth.validate_configuration!
    end
  end
end
