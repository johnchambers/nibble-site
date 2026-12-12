module NibbleSite
  module Builders
    # Reads the business's locations, menus and pages from the Nibble API
    # when the site is built, in place of src/_data/nibble/locations.yml,
    # menus.yml and pages.yml.
    #
    #   NIBBLE_API_URL=https://nibble.ie        where Nibble is
    #   NIBBLE_BUSINESS=<slug>                  the business's slug in Nibble
    #                                           (default: business.yml `slug`)
    #
    # Without NIBBLE_API_URL the YAML files are used, sample data and all,
    # which is what a local build and a preview do until the business is set
    # up in Nibble. With it, a failed call stops the build, so a live site
    # never falls back to sample data; Hatchbox keeps the last good release.
    #
    # The API: nibble/app/controllers/api/v1/businesses_controller.rb.
    class Data < Bridgetown::Builder
      def build
        base = ENV.fetch("NIBBLE_API_URL", "").strip.delete_suffix("/")
        return if base.empty?

        hook :site, :post_read do |site|
          api = "#{base}/api/v1/businesses/#{NibbleSite::Builders::Data.slug(site)}"
          locations = fetch("#{api}/locations")["locations"]
          menus = fetch("#{api}/menus")["menus"]
          # Pages came later than locations and menus. A Nibble that does not
          # serve them yet answers 404, which means "no pages", not "the
          # build is broken"; anything else still stops the build.
          pages = fetch("#{api}/pages", allow_missing: true)&.fetch("pages", []) || []
          # The business itself came later still. Until it existed each site
          # kept its own copy of the name, the tagline, the phone and the
          # social links in business.yml, read off the merchant's old site
          # once: boscacapaill.com showed a phone number nobody had checked
          # in two months, and nothing in Nibble knew it was there.
          business = fetch(api, allow_missing: true)&.fetch("business", nil)
          site.data.nibble[:locations] = locations
          site.data.nibble[:menus] = menus
          site.data.nibble[:pages] = pages
          merge_business(site, business) if business
          Bridgetown.logger.info "Nibble:", "#{locations.size} locations, #{menus.size} menus and #{pages.size} pages from #{api}"
        end
      end

      # The business's slug in Nibble: NIBBLE_BUSINESS, or business.yml.
      def self.slug(site)
        slug = ENV.fetch("NIBBLE_BUSINESS", "").strip
        slug.empty? ? site.data.nibble.business.slug.to_s : slug
      end

      private

      # Nibble's answer over business.yml, key by key.
      #
      # **Only where Nibble has something to say**, and empty is not
      # something to say. A merchant who has not typed their areas yet
      # leaves Nibble sending `[]`, which means "I do not know", not
      # "there are none" — and taking it as the latter wiped "Wicklow,
      # Wexford and South Dublin" off a site that had them.
      #
      # So a site keeps anything Nibble has not been told: its own
      # `order_url`, the Google review figures it fetches live, and
      # anything a merchant has yet to fill in.
      #
      # Nested a level deep, because `contact` and `social` are, and
      # replacing the whole hash would drop a key Nibble has not learnt.
      def merge_business(site, business)
        current = site.data.nibble.business
        business.each do |key, value|
          if value.is_a?(Hash) && current[key].respond_to?(:each_pair)
            value.each { |inner, v| current[key][inner] = v unless nothing?(v) }
          elsif !nothing?(value)
            current[key] = value
          end
        end
      end

      # nil, "", [] and {} all mean Nibble has nothing to say here.
      # `false` and `0` do not — they are answers.
      def nothing?(value)
        value.nil? || (value.respond_to?(:empty?) && value.empty?)
      end

      # @param allow_missing [Boolean] treat a 404 as nothing there, rather
      #   than as a broken build. Only for parts of the API added after a
      #   site went live.
      def fetch(url, allow_missing: false)
        uri = URI(url)
        response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 10, read_timeout: 20) do |http|
          http.get(uri.request_uri, "Accept" => "application/json")
        end
        if allow_missing && response.is_a?(Net::HTTPNotFound)
          Bridgetown.logger.info "Nibble:", "#{url} is not there; carrying on without it"
          return nil
        end
        raise "Nibble API #{url} answered #{response.code}" unless response.is_a?(Net::HTTPSuccess)

        JSON.parse(response.body)
      end
    end
  end
end
