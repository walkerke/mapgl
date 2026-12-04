test_that("a click popup keeps its popup_style() after the pointer or map moves", {
  skip_on_cran()
  skip_if_not_installed("chromote")
  skip_if_not_installed("sf")
  skip_if_not_installed("httpuv")

  blank_style <- list(
    version = 8,
    sources = structure(list(), names = character(0)),
    layers = list(
      list(
        id = "bg",
        type = "background",
        paint = list(`background-color` = "#dddddd")
      )
    )
  )
  pts <- sf::st_as_sf(
    data.frame(x = -95.5, y = 32, name = "Here"),
    coords = c("x", "y"),
    crs = 4326
  )
  build <- function(engine) {
    engine(style = blank_style, center = c(-95.5, 32), zoom = 5) |>
      add_circle_layer(
        "pts",
        source = pts,
        circle_radius = 30,
        circle_color = "red",
        popup = "name",
        popup_style = popup_style(font_size = 21)
      )
  }

  b <- tryCatch(chromote::ChromoteSession$new(), error = function(e) NULL)
  if (is.null(b)) {
    skip("chromote could not start a browser")
  }
  on.exit(b$close(), add = TRUE)
  js <- function(expr) {
    b$Runtime$evaluate(
      expr,
      returnByValue = TRUE,
      awaitPromise = TRUE
    )$result$value
  }
  mouse <- function(type, x, y) {
    b$Input$dispatchMouseEvent(
      type = type,
      x = x,
      y = y,
      button = "left",
      clickCount = 1
    )
  }
  # the open popup's font size, or "none" when no popup is open
  font <- paste0(
    "(function() {",
    "var c = document.querySelector(",
    "'.mapboxgl-popup-content, .maplibregl-popup-content');",
    "return c ? getComputedStyle(c).fontSize : 'none'; })()"
  )

  check_engine <- function(engine, label, prefix) {
    dir <- tempfile("mapgl-popup-style-")
    dir.create(dir)
    on.exit(unlink(dir, recursive = TRUE), add = TRUE)
    html_file <- file.path(dir, "map.html")
    htmlwidgets::saveWidget(build(engine), html_file, selfcontained = FALSE)
    # served over http: Mapbox GL does not load a map from a file:// page
    port <- httpuv::randomPort()
    srv <- httpuv::startServer(
      "127.0.0.1",
      port,
      list(staticPaths = list("/" = dir))
    )
    on.exit(httpuv::stopServer(srv), add = TRUE)
    b$Page$navigate(sprintf(
      "http://127.0.0.1:%d/map.html",
      port
    ))
    ready <- FALSE
    deadline <- Sys.time() + 30
    while (!ready && Sys.time() < deadline) {
      Sys.sleep(0.25)
      ready <- isTRUE(tryCatch(
        js(sprintf(
          "(function() { var el = document.querySelector('.%s');
             var m = el && el.map;
             return !!(m && m.loaded() && m.getLayer('pts') &&
               m.queryRenderedFeatures({layers: ['pts']}).length); })()",
          prefix
        )),
        error = function(e) FALSE
      ))
    }
    if (!ready) {
      skip(paste(label, "did not finish loading in the browser"))
    }
    xy <- js(sprintf(
      "(function() { var m = document.querySelector('.%s').map;
         var p = m.project([-95.5, 32]); return [p.x, p.y]; })()",
      prefix
    ))
    x <- xy[[1]]
    y <- xy[[2]]
    mouse("mouseMoved", x, y)
    mouse("mousePressed", x, y)
    mouse("mouseReleased", x, y)
    Sys.sleep(0.5)
    expect_equal(js(font), "21px", label = paste(label, "on open"))

    mouse("mouseMoved", x + 15, y + 10)
    Sys.sleep(0.5)
    expect_equal(js(font), "21px", label = paste(label, "after a pointer move"))

    js(sprintf(
      "new Promise(function(r) { var m = document.querySelector('.%s').map;
         m.panBy([5, 0], {duration: 0}); setTimeout(function() { r(1); }, 400);
       })",
      prefix
    ))
    expect_equal(js(font), "21px", label = paste(label, "after a map move"))
  }

  check_engine(maplibre, "MapLibre", "maplibregl")

  token <- Sys.getenv("MAPBOX_PUBLIC_TOKEN")
  if (!nzchar(token)) {
    skip("no Mapbox token for the Mapbox GL check")
  }
  check_engine(
    function(...) mapboxgl(..., access_token = token),
    "Mapbox GL",
    "mapboxgl"
  )
})
