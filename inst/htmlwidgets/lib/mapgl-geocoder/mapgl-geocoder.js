// Search control for Mapbox GL maps, shared by the init and proxy paths of
// mapboxgl.js and mapboxgl_compare.js.
//
// provider "mapbox" (default) uses the mapbox-gl-geocoder plugin; provider
// "search_box" uses the Mapbox Search Box from search-js, which finds points
// of interest as well as addresses and places. Both send the chosen
// result to Shiny as `<inputId>_geocoder` with the same flat fields.
(function () {
  // Options add_geocoder_control() sets itself; anything else came from `...`
  // and goes to the underlying control as given
  const MAPGL_KEYS = [
    "position",
    "placeholder",
    "collapsed",
    "provider",
    "api_key",
    "country",
    "types",
    "proximity",
    "marker",
    "fly_to",
  ];

  function splitOptions(opts) {
    const passthrough = {};
    Object.keys(opts).forEach(function (key) {
      if (MAPGL_KEYS.indexOf(key) === -1) passthrough[key] = opts[key];
    });
    return passthrough;
  }

  // true, false, or an object of marker options; both controls take all three
  function markerOption(marker) {
    if (marker === false) return false;
    if (marker && typeof marker === "object") return marker;
    return true;
  }

  // The label the previous geocoder gave as place_name: the feature's name
  // followed by where it is
  function displayName(props) {
    const name = props.name || "";
    const where = props.full_address || props.place_formatted || "";
    if (!name) return where || null;
    if (!where || where.indexOf(name) === 0) return where || name;
    return name + ", " + where;
  }

  function sendToShiny(inputId, value) {
    if (
      !inputId ||
      typeof HTMLWidgets === "undefined" ||
      !HTMLWidgets.shinyMode ||
      typeof Shiny === "undefined"
    ) {
      return;
    }
    value.time = new Date();
    Shiny.setInputValue(inputId + "_geocoder", value);
  }

  function searchBoxPayload(feature) {
    const props = feature.properties || {};
    const coords = props.coordinates || {};
    const geom = (feature.geometry && feature.geometry.coordinates) || [];
    const lng = coords.longitude != null ? coords.longitude : geom[0];
    const lat = coords.latitude != null ? coords.latitude : geom[1];
    const fullAddress = props.full_address || props.place_formatted || null;
    // Keep the fields apps read from the previous geocoder's result
    const result = Object.assign({}, feature, {
      place_name: displayName(props),
      text: props.name || null,
      center: [lng, lat],
      place_type: props.feature_type ? [props.feature_type] : [],
    });
    return {
      result: result,
      name: props.name || null,
      full_address: fullAddress,
      feature_type: props.feature_type || null,
      mapbox_id: props.mapbox_id || null,
      longitude: lng,
      latitude: lat,
      provider: "search_box",
    };
  }

  function legacyPayload(result) {
    const center = result.center || [];
    return {
      result: result,
      name: result.text || null,
      full_address: result.place_name || null,
      feature_type: (result.place_type && result.place_type[0]) || null,
      mapbox_id: result.id || null,
      longitude: center[0],
      latitude: center[1],
      provider: "mapbox",
    };
  }

  function addSearchBox(map, opts, inputId) {
    const sb = new mapboxsearch.MapboxSearchBox();
    sb.accessToken = mapboxgl.accessToken;
    sb.mapboxgl = mapboxgl;
    sb.marker = markerOption(opts.marker);
    sb.placeholder = opts.placeholder || "Search";
    sb.componentOptions = { flyTo: opts.fly_to !== false };

    const searchOptions = splitOptions(opts);
    if (opts.country) searchOptions.country = opts.country;
    if (opts.types) searchOptions.types = opts.types;
    sb.options = searchOptions;

    map.addControl(sb, opts.position || "top-right");

    // search-js biases toward the map center on moveend, but only above zoom
    // 9 and only after the first move. This handler is registered after
    // search-js's own (added in onAdd), so it runs last and sets the bias the
    // user asked for.
    const proximity = opts.proximity == null ? "map" : opts.proximity;
    const applyProximity = function () {
      const next = Object.assign({}, sb.options);
      if (proximity === "map") {
        // a map panned across the antimeridian reports longitudes past 180,
        // which the API rejects
        const center = map.getCenter().wrap();
        next.proximity = [center.lng, center.lat];
      } else if (proximity === "none") {
        delete next.proximity;
      } else {
        next.proximity = proximity;
      }
      sb.options = next;
    };
    applyProximity();
    map.on("moveend", applyProximity);

    // search-js removes its element on onRemove but leaves the wrapper div
    // onAdd made, so take that out too
    const wrapper = sb.parentNode;
    const onRemove = sb.onRemove.bind(sb);
    sb.onRemove = function (m) {
      map.off("moveend", applyProximity);
      const out = onRemove(m);
      if (wrapper && wrapper.parentNode) {
        wrapper.parentNode.removeChild(wrapper);
      }
      return out;
    };

    sb.addEventListener("retrieve", function (e) {
      const features = e.detail && e.detail.features;
      if (!features || !features.length) return;
      sendToShiny(inputId, searchBoxPayload(features[0]));
    });

    return sb;
  }

  function addLegacyGeocoder(map, opts, inputId) {
    const geocoderOptions = {
      accessToken: mapboxgl.accessToken,
      mapboxgl: mapboxgl,
      placeholder: opts.placeholder || "Search",
      collapsed: !!opts.collapsed,
      marker: markerOption(opts.marker),
      flyTo: opts.fly_to !== false,
    };
    if (opts.country) geocoderOptions.countries = opts.country;
    if (opts.types) geocoderOptions.types = opts.types;

    const proximity = opts.proximity == null ? "map" : opts.proximity;
    if (proximity === "none") {
      geocoderOptions.trackProximity = false;
    } else if (Array.isArray(proximity)) {
      geocoderOptions.trackProximity = false;
      geocoderOptions.proximity = {
        longitude: proximity[0],
        latitude: proximity[1],
      };
    } else if (proximity === "ip") {
      geocoderOptions.trackProximity = false;
      geocoderOptions.proximity = "ip";
    }

    // Explicit `...` options win, as they always have
    Object.assign(geocoderOptions, splitOptions(opts));

    const geocoder = new MapboxGeocoder(geocoderOptions);
    map.addControl(geocoder, opts.position || "top-right");

    geocoder.on("result", function (e) {
      if (e && e.result) sendToShiny(inputId, legacyPayload(e.result));
    });

    return geocoder;
  }

  // Returns the { type, control } entry the bindings keep in map.controls,
  // so clear_controls("geocoder") can find and remove it
  window.mapglAddMapboxGeocoder = function (map, opts, inputId) {
    opts = Object.assign({}, opts || {});
    const control =
      opts.provider === "search_box"
        ? addSearchBox(map, opts, inputId)
        : addLegacyGeocoder(map, opts, inputId);
    return { type: "geocoder", control: control };
  };
})();
