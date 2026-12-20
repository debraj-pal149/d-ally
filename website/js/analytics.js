(function () {
  "use strict";

  var tokens = window.DALLY_MIXPANEL_TOKENS || {};
  var isDevelopment = ["localhost", "127.0.0.1", "::1"].includes(window.location.hostname);
  var environment = isDevelopment ? "development" : "production";
  var token = tokens[environment];

  if (!token || !window.mixpanel) {
    console.warn("d·ally analytics is disabled: Mixpanel is not configured.");
    return;
  }

  mixpanel.init(token, {
    api_host: "https://api.mixpanel.com",
    debug: isDevelopment,
    ignore_dnt: false,
    persistence: "localStorage",
    track_pageview: false,
  });

  var params = new URLSearchParams(window.location.search);
  var common = {
    event_source: "website",
    environment: environment,
    page_path: window.location.pathname,
    page_title: document.title,
    referrer_host: document.referrer ? new URL(document.referrer).hostname : "direct",
    device_category: window.matchMedia("(max-width: 767px)").matches ? "mobile" : "desktop",
    utm_source: params.get("utm_source") || "",
    utm_medium: params.get("utm_medium") || "",
    utm_campaign: params.get("utm_campaign") || "",
    utm_content: params.get("utm_content") || "",
  };

  mixpanel.register(common);
  mixpanel.track("web_page_view");

  document.querySelectorAll("a.store-button").forEach(function (link, index) {
    link.addEventListener("click", function () {
      mixpanel.track("web_app_store_clicked", {
        cta_location: link.dataset.ctaLocation || (index === 0 ? "hero" : "footer"),
        destination_url: link.href,
      });
    });
  });

  document.querySelectorAll("a[href]").forEach(function (link) {
    var url;
    try {
      url = new URL(link.href, window.location.href);
    } catch (_) {
      return;
    }
    if (url.origin === window.location.origin || url.protocol === "mailto:" || link.classList.contains("store-button")) {
      return;
    }
    link.addEventListener("click", function () {
      mixpanel.track("web_outbound_link_clicked", {
        destination_host: url.hostname,
        link_text: (link.textContent || "").trim().slice(0, 100),
      });
    });
  });

  var observedSections = new Set();
  if ("IntersectionObserver" in window) {
    var sectionObserver = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        var section = entry.target.id || entry.target.classList[0] || "unnamed";
        if (entry.isIntersecting && !observedSections.has(section)) {
          observedSections.add(section);
          mixpanel.track("web_section_viewed", { section: section });
        }
      });
    }, { threshold: 0.5 });
    document.querySelectorAll("main > section").forEach(function (section) {
      sectionObserver.observe(section);
    });
  }

  var scrollThresholds = [25, 50, 75, 100];
  var reachedScrollDepths = new Set();
  function trackScrollDepth() {
    var scrollable = document.documentElement.scrollHeight - window.innerHeight;
    var percent = scrollable <= 0 ? 100 : Math.round((window.scrollY / scrollable) * 100);
    scrollThresholds.forEach(function (threshold) {
      if (percent >= threshold && !reachedScrollDepths.has(threshold)) {
        reachedScrollDepths.add(threshold);
        mixpanel.track("web_scroll_depth", { percent: threshold });
      }
    });
  }
  window.addEventListener("scroll", trackScrollDepth, { passive: true });
  trackScrollDepth();

  // Emit visible, focused time in small chunks so navigation/unload does not lose the session total.
  var engagedSeconds = 0;
  window.setInterval(function () {
    if (document.visibilityState === "visible" && document.hasFocus()) {
      engagedSeconds += 15;
      mixpanel.track("web_engaged_time", {
        seconds: 15,
        session_engaged_seconds: engagedSeconds,
      });
    }
  }, 15000);
})();
