# Be sure to restart your server when you modify this file.

# The only origins the browser may load from, besides this app:
#   cdn.jsdelivr.net  pdf.js, its worker, and the cMaps/fonts it fetches for Japanese PDFs
#   esm.sh            Dexie (config/importmap.rb)
# Inline scripts need the per-response nonce: javascript_importmap_tags adds it by itself,
# and the pdf.js loader in the layout uses javascript_tag nonce: true.
# Styles allow inline because the views set bar widths with style attributes and pdf.js
# positions its text layer the same way; style-src has no nonce, which would cancel that.

Rails.application.configure do
  config.content_security_policy do |policy|
    cdn = "https://cdn.jsdelivr.net"

    policy.default_src :self
    policy.script_src  :self, cdn, "https://esm.sh"
    policy.worker_src  :self, :blob, cdn # pdf.js wraps its cross-origin worker in a blob
    policy.connect_src :self, cdn
    policy.style_src   :self, :unsafe_inline
    policy.img_src     :self, :data, :blob
    policy.font_src    :self, :data, :blob, cdn # pdf.js fallback fonts
    policy.object_src  :none
    policy.base_uri    :self
    policy.form_action :self
    policy.frame_ancestors :none
  end

  # A fresh nonce per response. (The generator Rails suggests, the session id, is blank for a
  # visitor who has no session yet, which would block every inline script on their first page.)
  config.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[script-src]
end
