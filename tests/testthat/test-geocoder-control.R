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

  # the previous Mapbox geocoder is now opt-in
  m <- mapboxgl() |>
    add_geocoder_control(
      provider = "mapbox",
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
