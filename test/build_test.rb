require "test_helper"

# Builds the example site, as a preview, as the live site and against a
# stand-in Nibble API, and checks what comes out.
class BuildTest < Minitest::Test
  include SiteBuild

  def preview
    @@preview ||= build_example
  end

  def live
    @@live ||= build_example("SITE_LIVE" => "1")
  end

  def test_builds
    assert preview[2], preview[1]
    assert live[2], live[1]
  end

  def test_location_pages
    dir = preview[0]
    assert File.exist?(File.join(dir, "locations/bray-seafront/index.html"))
    page = read(dir, "locations/bray-seafront/index.html")
    assert_includes page, "<title>Pizza at Bray Seafront | Example Pizza</title>"
    assert_includes page, %(<p class="place">Bray, Co. Wicklow</p>)
    assert_includes page, "https://nibble.ie/example-pizza/at/bray-seafront"
    assert_equal %w[FoodEstablishment BreadcrumbList FoodEstablishment], schema_types(page)
  end

  # Pages the merchant writes in Nibble, at /<slug>/
  # (nibble/plans/features/vendor-websites.md, "Self-service", step 2).
  def test_pages_written_in_nibble
    dir = preview[0]
    assert File.exist?(File.join(dir, "about/index.html")), "a page written in Nibble should be built"
    page = read(dir, "about/index.html")
    # The heading on the page is the merchant's own, not what Google is told.
    assert_includes page, "<h1>Small, personal, built around people</h1>"
    assert_includes page, %(<title>About us | Example Pizza</title>)
    assert_includes page, %(<p class="eyebrow">Who we are</p>)
    # Each kind of part, rendered as the site chooses.
    assert_includes page, "<p>We started in a field.</p>"
    assert_includes page, "<li>Dough proved for two days</li>"
    assert_includes page, "<summary>Do you travel?</summary>"
    assert_includes page, %(<a href="/contact/">Make an enquiry</a>)
  end

  # Nibble may grow a kind of part before every site is updated for it, so a
  # kind a site does not render has to be skipped rather than break the page.
  def test_a_kind_of_part_the_site_does_not_know_is_skipped
    page = read(preview[0], "about/index.html")
    assert_includes page, "<h1>Small, personal, built around people</h1>"
    refute_includes page, "one.jpg"
  end

  def test_a_pages_title_for_google_is_the_merchants_own
    page = read(preview[0], "catering/index.html")
    assert_includes page, "<title>Catering for events | Example Pizza</title>"
    assert_includes page, "We bring the oven to you, anywhere you like."
  end

  # "page" is a common name for a site's own simple pages, so the engine
  # must not insist on it. The example site keeps its own `page` layout for
  # terms, and points the engine at `nibble_page`.
  def test_the_page_layout_can_be_named_by_the_site
    assert_includes read(preview[0], "about/index.html"), "<h1>Small, personal, built around people</h1>"
    terms = read(preview[0], "terms/index.html")
    assert_includes terms, "The site's own terms page, on its own page layout."
  end

  def test_a_page_the_site_writes_itself_wins
    # Two resources at one address is a broken build, and the designer's
    # version is the one that was meant.
    page = read(preview[0], "contact/index.html")
    assert_includes page, "Contact the site's own way"
    refute_includes page, "This one must not win."
  end

  # The engine ships a default sitemap.xml, robots.txt and llms.txt. A site
  # that wrote its own keeps it: these files are where a business says
  # something in its own words, and the engine's copy silently replacing one
  # is how a hand-written llms.txt was lost the first time a site moved onto
  # the engine. The example keeps the engine's llms.txt (tested below) and
  # overrides robots.txt, so both halves are covered.
  def test_a_site_that_writes_its_own_robots_txt_keeps_it
    dir, log, ok = build_example_with("robots.txt.erb",
      "---\npermalink: /robots.txt\n---\nThe site's own robots.txt.\n")
    assert ok, log
    assert_includes read(dir, "robots.txt"), "The site's own robots.txt."
    refute_includes read(dir, "robots.txt"), "Disallow:"
    # And the engine's other defaults are untouched by that.
    assert_includes read(dir, "llms.txt"), "# Example Pizza"
  end

  # A site on the engine used to get no 404 page at all unless it wrote
  # one, so a visitor at a wrong address met the web server's bare default.
  def test_there_is_a_404_page
    page = read(preview[0], "404.html")
    assert_includes page, "Page not found"
    # It wears the site's own layout, so it arrives looking like the site.
    assert_includes page, "<nav>"
    refute_includes read(preview[0], "sitemap.xml"), "404"
  end

  def test_a_site_can_write_its_own_404
    dir, log, ok = build_example_with("404.html",
      "---\nlayout: default\npermalink: /404.html\n---\nThe site's own 404.\n")
    assert ok, log
    assert_includes read(dir, "404.html"), "The site's own 404."
    refute_includes read(dir, "404.html"), "That page doesn't exist"
  end

  def test_pages_are_in_the_sitemap
    assert_includes read(preview[0], "sitemap.xml"), "/about/"
  end

  def test_locations_with_nowhere_to_find_them_are_left_off
    refute File.exist?(File.join(preview[0], "locations/events-truck/index.html"))
    refute_includes read(preview[0], "index.html"), "Events Truck"
  end

  def test_samples_show_on_the_preview_only
    assert File.exist?(File.join(preview[0], "locations/greystones-harbour/index.html"))
    refute File.exist?(File.join(live[0], "locations/greystones-harbour/index.html"))
    refute_includes read(live[0], "sitemap.xml"), "greystones"
    refute_includes read(live[0], "festivals/index.html"), "Made-up Fest"
    refute_includes read(live[0], "llms.txt"), "Greystones"
  end

  def test_preview_is_hidden_from_search
    assert_includes read(preview[0], "index.html"), %(<meta name="robots" content="noindex">)
    assert_includes read(preview[0], "robots.txt"), "Disallow: /"
    refute_includes read(live[0], "index.html"), "noindex"
    assert_includes read(live[0], "robots.txt"), "Sitemap: https://www.examplepizza.ie/sitemap.xml"
  end

  def test_structured_data_by_page
    dir = live[0]
    assert_equal %w[FoodEstablishment WebSite], schema_types(read(dir, "index.html"))
    assert_equal %w[FoodEstablishment BreadcrumbList Service FAQPage], schema_types(read(dir, "weddings/index.html"))
    assert_equal %w[FoodEstablishment BreadcrumbList Menu], schema_types(read(dir, "menu/index.html"))
    assert_equal %w[FoodEstablishment BreadcrumbList Event], schema_types(read(dir, "festivals/index.html"))
    menu = read(dir, "menu/index.html")
    refute_includes menu, "Sold out special"
  end

  def test_llms_txt
    text = read(live[0], "llms.txt")
    assert_includes text, "# Example Pizza"
    assert_includes text, "- Wedding Pizza Party: from €950, for up to 80 guests."
    assert_includes text, "- [Home](https://www.examplepizza.ie/)"
    refute_includes text, "&amp;"
  end

  def test_reads_locations_and_menus_from_nibble
    location = {slug: "harbour", name: "The Harbour", description: "From Nibble", address: {line1: "Pier", city: "Howth", county: "CO DUBLIN", country: "IE"},
                opening_hours: {saturday: {open: "1", from: "12:00", to: "18:00"}}, special_hours: {}, menus: [7], order_ahead: true,
                order_url: "https://nibble.ie/real-pizza/at/harbour", photo_url: "https://nibble.ie/photo.jpg"}
    menu = {id: 7, name: "Nibble menu", categories: [{name: "Pizzas", items: [{name: "Nduja", price_cents: 1600}]}]}
    api = FakeNibble.new("/api/v1/businesses/real-pizza/locations" => JSON.generate(locations: [location]),
      "/api/v1/businesses/real-pizza/menus" => JSON.generate(currency: "EUR", menus: [menu]))
    dir, log, ok = build_example("NIBBLE_API_URL" => api.url, "NIBBLE_BUSINESS" => "real-pizza")
    assert ok, log
    page = read(dir, "locations/harbour/index.html")
    assert_includes page, "Howth, Co. Dublin"
    assert_includes page, "Nduja €16"
    assert_includes page, %(<meta property="og:image" content="https://nibble.ie/photo.jpg">)
    refute File.exist?(File.join(dir, "locations/bray-seafront/index.html"))
  ensure
    api&.stop
  end

  # Until this, each site kept its own copy of the name, the tagline, the
  # phone and the social links in business.yml — read off the merchant's
  # old site once and never updated. One of them showed a phone number
  # nobody had checked in two months.
  def test_reads_the_business_itself_from_nibble
    business = {name: "Real Pizza", tagline: "From Nibble, not the file",
                contact: {phone: "0858792040", email: "hello@realpizza.ie"},
                social: {instagram: "https://www.instagram.com/realpizza/"}}
    api = FakeNibble.new(
      "/api/v1/businesses/real-pizza" => JSON.generate(business: business),
      "/api/v1/businesses/real-pizza/locations" => JSON.generate(locations: []),
      "/api/v1/businesses/real-pizza/menus" => JSON.generate(currency: "EUR", menus: [])
    )
    dir, log, ok = build_example("NIBBLE_API_URL" => api.url, "NIBBLE_BUSINESS" => "real-pizza")
    assert ok, log

    llms = read(dir, "llms.txt")
    assert_includes llms, "0858792040"
    assert_includes llms, "hello@realpizza.ie"
    assert_includes llms, "https://www.instagram.com/realpizza/"
    refute_includes llms, "+353 1 555 0100", "the file's own number should have been replaced"
  ensure
    api&.stop
  end

  # A Nibble that does not serve the business endpoint yet is not a broken
  # build: the site carries on with what business.yml says, exactly as it
  # did before this existed.
  def test_an_older_nibble_leaves_the_file_alone
    api = FakeNibble.new("/api/v1/businesses/real-pizza/locations" => JSON.generate(locations: []),
      "/api/v1/businesses/real-pizza/menus" => JSON.generate(currency: "EUR", menus: []))
    dir, log, ok = build_example("NIBBLE_API_URL" => api.url, "NIBBLE_BUSINESS" => "real-pizza")
    assert ok, log

    assert_includes read(dir, "llms.txt"), "+353 1 555 0100"
  ensure
    api&.stop
  end

  # Nibble does not hold everything a site puts in business.yml. What it
  # has nothing to say about is left as it was rather than blanked.
  def test_what_nibble_does_not_know_is_kept
    business = {name: "Real Pizza", contact: {phone: "0858792040"}}
    api = FakeNibble.new(
      "/api/v1/businesses/real-pizza" => JSON.generate(business: business),
      "/api/v1/businesses/real-pizza/locations" => JSON.generate(locations: []),
      "/api/v1/businesses/real-pizza/menus" => JSON.generate(currency: "EUR", menus: [])
    )
    dir, log, ok = build_example("NIBBLE_API_URL" => api.url, "NIBBLE_BUSINESS" => "real-pizza")
    assert ok, log

    llms = read(dir, "llms.txt")
    assert_includes llms, "0858792040"
    assert_includes llms, "https://www.instagram.com/examplepizza/",
      "the link business.yml set should survive a business Nibble sent no social for"
  ensure
    api&.stop
  end

  # A merchant who has not filled something in yet leaves Nibble sending
  # `[]` or `{}`, which means "I do not know", not "there are none".
  # Reading it as the latter wiped the areas off a site that had them.
  def test_nothing_from_nibble_does_not_wipe_the_file
    business = {name: "Real Pizza", legal_name: nil, areas_served: [], social: {},
                contact: {phone: "0858792040", email: nil}}
    api = FakeNibble.new(
      "/api/v1/businesses/real-pizza" => JSON.generate(business: business),
      "/api/v1/businesses/real-pizza/locations" => JSON.generate(locations: []),
      "/api/v1/businesses/real-pizza/menus" => JSON.generate(currency: "EUR", menus: [])
    )
    dir, log, ok = build_example("NIBBLE_API_URL" => api.url, "NIBBLE_BUSINESS" => "real-pizza")
    assert ok, log

    llms = read(dir, "llms.txt")
    assert_includes llms, "0858792040", "what Nibble does know still wins"
    assert_includes llms, "Wicklow", "the areas the file set should survive"
    assert_includes llms, "https://www.instagram.com/examplepizza/"
  ensure
    api&.stop
  end

  def test_a_failed_nibble_call_stops_the_build
    api = FakeNibble.new({})
    _dir, _log, ok = build_example("NIBBLE_API_URL" => api.url, "NIBBLE_BUSINESS" => "missing")
    refute ok
  ensure
    api&.stop
  end

  # The enquiry form on a site posts straight to Nibble from the browser, so
  # the address has to be in the built HTML. Getting it wrong is silent: the
  # form looks fine and the enquiry goes nowhere, which is exactly what the
  # stub it replaces did.
  def test_enquiry_post_url
    dir, log, ok = build_example_with("enquiry-url.erb",
      "---\npermalink: /enquiry-url/\n---\n<p><%= enquiry_post_url %></p>")

    assert ok, log
    assert_includes read(dir, "enquiry-url/index.html"),
      "https://nibble.ie/api/v1/businesses/example-pizza/enquiries"
  end

  def test_enquiry_post_url_follows_nibble_api_url
    # A preview reads a stand-in Nibble, and its form must post to the same
    # one: a preview that sent a real enquiry to the live Nibble would put a
    # made-up wedding in a merchant's inbox.
    api = FakeNibble.new("/api/v1/businesses/real-pizza/locations" => JSON.generate(locations: []),
      "/api/v1/businesses/real-pizza/menus" => JSON.generate(currency: "EUR", menus: []))
    dir, log, ok = build_example_with("enquiry-url-preview.erb",
      "---\npermalink: /enquiry-url-preview/\n---\n<p><%= enquiry_post_url %></p>",
      "NIBBLE_API_URL" => api.url, "NIBBLE_BUSINESS" => "real-pizza")

    assert ok, log
    assert_includes read(dir, "enquiry-url-preview/index.html"),
      "#{api.url}/api/v1/businesses/real-pizza/enquiries"
  ensure
    api&.stop
  end
end
