# Writes the active provisioning profile with the given name to a file, using the
# App Store Connect API key the upload step already has. A profile regenerated in
# the Developer portal is picked up by the next build, with no secret to update.
#
#   ruby fetch-profile.rb "<profile name>" <output path>
require 'openssl'
require 'json'
require 'base64'
require 'net/http'
require 'uri'

name, out = ARGV
abort 'usage: fetch-profile.rb <name> <output>' unless name && out

def b64(data) = Base64.urlsafe_encode64(data, padding: false)

key = OpenSSL::PKey.read(Base64.decode64(ENV.fetch('APP_STORE_CONNECT_API_KEY_P8')))
now = Time.now.to_i
head = b64(JSON.generate(alg: 'ES256', kid: ENV.fetch('APP_STORE_CONNECT_KEY_ID'), typ: 'JWT'))
body = b64(JSON.generate(iss: ENV.fetch('APP_STORE_CONNECT_ISSUER_ID'), iat: now, exp: now + 600,
                         aud: 'appstoreconnect-v1'))
der = key.sign(OpenSSL::Digest.new('SHA256'), "#{head}.#{body}")
# JWT wants the raw r||s pair, OpenSSL returns it DER encoded.
sig = OpenSSL::ASN1.decode(der).value.map { |n| n.value.to_s(2).rjust(32, "\x00".b) }.join

uri = URI('https://api.appstoreconnect.apple.com/v1/profiles')
uri.query = URI.encode_www_form('filter[name]' => name, 'limit' => 50)
res = Net::HTTP.get_response(uri, 'Authorization' => "Bearer #{head}.#{body}.#{b64(sig)}")
abort "App Store Connect answered #{res.code}: #{res.body}" unless res.code == '200'

found = JSON.parse(res.body)['data'].map { |d| d['attributes'] }
profile = found.find { |a| a['name'] == name && a['profileState'] == 'ACTIVE' }
abort "No active profile named '#{name}' (found: #{found.map { |a| "#{a['name']} #{a['profileState']}" }})" unless profile

File.binwrite(out, Base64.decode64(profile['profileContent']))
puts "Fetched profile '#{name}'"
