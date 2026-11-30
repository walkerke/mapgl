recording_session <- function(env) {
  list(sendCustomMessage = function(type, message) {
    env$sent[[length(env$sent) + 1]] <- list(type = type, message = message)
  })
}

make_proxy <- function(env, classes, map_side = NULL) {
  structure(
    list(id = "map", session = recording_session(env), map_side = map_side),
    class = classes
  )
}

# Behavior that predates the Search Box ----------------------------------------

test_that("MapLibre geocoder defaults to OSM with the given options", {
  m <- maplibre() |>
    add_geocoder_control(
      position = "top-left",
      placeholder = "Find",
      collapsed = TRUE
    )
  gc <- m$x$geocoder_control
  # the widget class is "maplibregl", so R leaves provider unset and the JS
  # binding falls back to OSM
  expect_null(gc$provider)
  expect_equal(gc$position, "top-left")
  expect_equal(gc$placeholder, "Find")
  expect_true(gc$collapsed)
})

test_that("MapLibre MapTiler geocoder needs a key", {
  withr::local_envvar(MAPTILER_API_KEY = "")
  expect_error(
    maplibre() |> add_geocoder_control(provider = "maptiler"),
    "MapTiler API key"
  )
  m <- maplibre() |>
    add_geocoder_control(provider = "maptiler", maptiler_api_key = "abc")
  expect_equal(m$x$geocoder_control$provider, "maptiler")
  expect_equal(m$x$geocoder_control$api_key, "abc")
})

test_that("an unknown provider aborts", {
  expect_error(maplibre() |> add_geocoder_control(provider = "google"))
  expect_error(mapboxgl() |> add_geocoder_control(provider = "google"))
})

test_that("extra arguments pass through to the geocoder options", {
  m <- maplibre() |> add_geocoder_control(limit = 3)
  expect_equal(m$x$geocoder_control$limit, 3)

  m <- mapboxgl() |>
    add_geocoder_control(
      position = "top-left",
      placeholder = "x",
      collapsed = TRUE,
      foo = 1
    )
  gc <- m$x$geocoder_control
  expect_equal(gc$position, "top-left")
  expect_equal(gc$placeholder, "x")
  expect_true(gc$collapsed)
  expect_equal(gc$foo, 1)
})

test_that("proxies send the geocoder to the right channel", {
  env <- new.env()
  env$sent <- list()

  add_geocoder_control(make_proxy(env, "mapboxgl_proxy"), position = "top-left")
  add_geocoder_control(make_proxy(env, "maplibre_proxy"), position = "top-left")
  add_geocoder_control(
    make_proxy(
      env,
      c("mapboxgl_compare_proxy", "mapboxgl_proxy"),
      map_side = "after"
    )
  )
  add_geocoder_control(
    make_proxy(
      env,
      c("maplibre_compare_proxy", "maplibre_proxy"),
      map_side = "before"
    )
  )

  types <- vapply(env$sent, `[[`, character(1), "type")
  expect_equal(
    types,
    c(
      "mapboxgl-proxy",
      "maplibre-proxy",
      "mapboxgl-compare-proxy",
      "maplibre-compare-proxy"
    )
  )
  for (s in env$sent) {
    expect_equal(s$message$message$type, "add_geocoder_control")
  }
  expect_equal(env$sent[[1]]$message$message$options$position, "top-left")
  expect_equal(env$sent[[2]]$message$message$options$position, "top-left")
  expect_equal(env$sent[[3]]$message$message$map, "after")
  expect_equal(env$sent[[4]]$message$message$map, "before")
})

test_that("clear_controls() routes the geocoder type", {
  env <- new.env()
  env$sent <- list()
  clear_controls(make_proxy(env, "mapboxgl_proxy"), "geocoder")
  clear_controls(
    make_proxy(
      env,
      c("mapboxgl_compare_proxy", "mapboxgl_proxy"),
      map_side = "after"
    ),
    "geocoder"
  )
  expect_equal(env$sent[[1]]$type, "mapboxgl-proxy")
  expect_equal(env$sent[[1]]$message$message$controls, "geocoder")
  expect_equal(env$sent[[2]]$type, "mapboxgl-compare-proxy")
  expect_equal(env$sent[[2]]$message$message$map, "after")
})

test_that("MapLibre geocoder options named like the Mapbox ones still pass through", {
  m <- maplibre() |>
    add_geocoder_control(
      marker = FALSE,
      types = "poi",
      proximity = list(longitude = -79.7, latitude = 41.6),
      country = "us",
      flyTo = FALSE
    )
  gc <- m$x$geocoder_control
  expect_false(gc$marker)
  expect_equal(gc$types, "poi")
  expect_equal(gc$proximity, list(longitude = -79.7, latitude = 41.6))
  expect_equal(gc$country, "us")
  expect_false(gc$flyTo)
  expect_null(gc$fly_to)
})

test_that("Mapbox geocoder keeps its marker and proximity option forms", {
  gc <- (mapboxgl() |>
    add_geocoder_control(
      marker = list(color = "#d00"),
      proximity = list(longitude = -80, latitude = 40)
    ))$x$geocoder_control
  expect_equal(gc$marker, list(color = "#d00"))
  expect_equal(gc$proximity, c(-80, 40))

  gc <- (mapboxgl() |>
    add_geocoder_control(provider = "search_box", marker = list(color = "#d00")))$x$geocoder_control
  expect_equal(gc$marker, list(color = "#d00"))
})

# Mapbox Search Box -----------------------------------------------------------

test_that("Mapbox maps keep the previous geocoder by default", {
  gc <- (mapboxgl() |> add_geocoder_control())$x$geocoder_control
  expect_equal(gc$provider, "mapbox")
  expect_equal(gc$proximity, "map")
  expect_true(gc$marker)
  expect_true(gc$fly_to)
  expect_null(gc$country)
  expect_null(gc$types)
  expect_null(gc$api_key)
})

test_that("providers from the other library abort", {
  expect_error(mapboxgl() |> add_geocoder_control(provider = "osm"), "Mapbox maps")
  expect_error(
    maplibre() |> add_geocoder_control(provider = "search_box"),
    "MapLibre maps"
  )
  expect_error(
    maplibre_proxy("map", session = list()) |>
      add_geocoder_control(provider = "mapbox"),
    "MapLibre maps"
  )
})

test_that("country and types are collapsed to comma lists", {
  gc <- (mapboxgl() |>
    add_geocoder_control(
      country = c("US", "ca"),
      types = c("poi", "locality, place")
    ))$x$geocoder_control
  expect_equal(gc$country, "us,ca")
  expect_equal(gc$types, "poi,locality,place")
  expect_error(mapboxgl() |> add_geocoder_control(types = 1), "character")
})

test_that("proximity accepts map, ip, a point, or nothing", {
  prox <- function(p) {
    (mapboxgl() |> add_geocoder_control(proximity = p))$x$geocoder_control$proximity
  }
  expect_equal(prox("map"), "map")
  expect_equal(prox("ip"), "ip")
  expect_equal(prox(c(-79.67, 41.63)), c(-79.67, 41.63))
  expect_equal(prox(NULL), "none")
  expect_equal(prox(FALSE), "none")
  expect_error(prox("center"), "proximity")
  expect_error(prox(c(200, 41)), "proximity")
  expect_error(prox(c(-79, NA)), "proximity")
  expect_error(prox(list(longitude = "x", latitude = 41)), "proximity")
})

test_that("marker and fly_to must be single logicals", {
  gc <- (mapboxgl() |>
    add_geocoder_control(marker = FALSE, fly_to = FALSE))$x$geocoder_control
  expect_false(gc$marker)
  expect_false(gc$fly_to)
  expect_error(mapboxgl() |> add_geocoder_control(marker = "no"), "marker")
  expect_error(mapboxgl() |> add_geocoder_control(marker = list(1)), "marker")
  expect_error(mapboxgl() |> add_geocoder_control(fly_to = NA), "fly_to")
})

test_that("collapsed warns only for the Search Box", {
  expect_warning(
    mapboxgl() |> add_geocoder_control(provider = "search_box", collapsed = TRUE),
    "no collapsed mode"
  )
  expect_no_warning(mapboxgl() |> add_geocoder_control(collapsed = TRUE))
})

test_that("Search Box options reach proxies with position inside", {
  env <- new.env()
  env$sent <- list()
  add_geocoder_control(
    make_proxy(env, "mapboxgl_proxy"),
    provider = "search_box",
    position = "top-left",
    country = "us",
    marker = FALSE
  )
  add_geocoder_control(
    make_proxy(
      env,
      c("mapboxgl_compare_proxy", "mapboxgl_proxy"),
      map_side = "after"
    ),
    position = "bottom-left"
  )
  opts <- env$sent[[1]]$message$message$options
  expect_equal(opts$provider, "search_box")
  expect_equal(opts$position, "top-left")
  expect_equal(opts$country, "us")
  expect_false(opts$marker)
  expect_equal(env$sent[[2]]$message$message$options$position, "bottom-left")
  expect_equal(env$sent[[2]]$message$message$map, "after")
})

test_that("compare views carry each side's geocoder", {
  m1 <- mapboxgl() |> add_geocoder_control(country = "us")
  cmp <- compare(m1, mapboxgl())
  expect_equal(cmp$x$map1$geocoder_control$country, "us")
})
