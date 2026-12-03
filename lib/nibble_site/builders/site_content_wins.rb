module NibbleSite
  module Builders
    # The engine ships a default sitemap.xml, robots.txt and llms.txt, as
    # content, so a site gets them without writing any. A site that writes
    # its own should keep it: those files are often where a business says
    # something in its own words, and a bespoke site may well do better than
    # a generated default.
    #
    # Bridgetown does not pick for us -- both resources are published and the
    # engine's happened to win, which silently replaced a hand-written
    # llms.txt the first time a site moved onto the engine. This drops the
    # engine's copy wherever the site has one at the same address.
    class SiteContentWins < Bridgetown::Builder
      def build
        hook :site, :post_read do |site|
          resources = site.collections.pages.resources
          by_permalink = {}
          resources.each do |resource|
            path = resource.data.permalink.to_s
            next if path.empty?

            (by_permalink[path] ||= []) << resource
          end

          dropped = []
          by_permalink.each do |path, sharing|
            next if sharing.length < 2

            theirs = sharing.reject { |resource| from_engine?(resource) }
            next if theirs.empty?

            sharing.select { |resource| from_engine?(resource) }.each do |ours|
              resources.delete(ours)
              dropped << path
            end
          end
          Bridgetown.logger.info "Nibble:", "the site has its own #{dropped.join(", ")}, so the engine's is left out" if dropped.any?
        end
      end

      private

      # Where the file came from, which is the only thing that tells the
      # engine's llms.txt from a site's own: both report the same relative
      # path. Bridgetown gives the engine's a PluginOrigin and the site's a
      # RepoOrigin.
      def from_engine?(resource)
        resource.model.origin.is_a?(Bridgetown::Model::PluginOrigin)
      rescue NoMethodError
        false
      end
    end
  end
end
