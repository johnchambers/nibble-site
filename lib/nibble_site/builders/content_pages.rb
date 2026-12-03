module NibbleSite
  module Builders
    # A page for each one the merchant wrote in Nibble, at /<slug>/, laid out
    # by the site's src/_layouts/page.erb (which finds its page by
    # `page_slug`). Published in Nibble, on the site at the next build;
    # unpublished, gone.
    #
    # "page" is a common name for a site's own simple pages -- terms, privacy,
    # cookies -- and a site that already uses it would render these through a
    # layout that yields the file's own (empty) content, giving a blank page.
    # Such a site sets `page_layout:` to something else rather than giving the
    # name up.
    #
    # Its title and description are the merchant's own: what they typed for
    # Google if they typed anything, and otherwise the page's heading and
    # summary. Nothing here is per-business, so there is no option.
    #
    # A page whose address a hand-built page of the site already occupies is
    # left out. The site's own version wins: it was written on purpose, and
    # two resources at one address is a broken build rather than a choice.
    class ContentPages < Bridgetown::Builder
      def build
        generator do
          taken = existing_permalinks
          Array(site.data.nibble.pages).each do |page|
            slug = page["slug"].to_s
            next if slug.empty?

            path = "/#{slug}/"
            if taken.include?(path)
              Bridgetown.logger.warn "Nibble:", "the site already has #{path}, so the page written in Nibble is left out"
              next
            end

            add_resource :pages, "nibble-pages/#{slug}.erb" do
              layout NibbleSite.options.page_layout
              permalink path
              page_slug slug
              title page["meta_title"].to_s
              description page["meta_description"].to_s.slice(0, 160)
              share_url page["hero_url"]
              content ""
            end
          end
        end
      end

      private

      # What the site already publishes, so a page written in Nibble never
      # lands on top of one the designer wrote.
      def existing_permalinks
        site.collections.pages.resources.map { |resource| resource.relative_url.to_s }.to_set
      rescue NoMethodError
        Set.new
      end
    end
  end
end
