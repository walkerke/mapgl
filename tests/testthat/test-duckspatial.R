skip_if_not_installed("duckspatial", "1.2.0")

nc_sf <- function() {
  sf::st_read(system.file("shape/nc.shp", package = "sf"), quiet = TRUE)
}

nc_ddbs <- function(x = nc_sf()) {
  suppressMessages(duckspatial::as_duckspatial_df(x))
}

parse_fc <- function(geojson) {
  jsonlite::fromJSON(as.character(geojson), simplifyVector = FALSE)
}

test_that("add_source() with duckspatial_df matches the sf path", {
  nc <- nc_sf()
  m_sf <- add_source(maplibre(), "nc", nc)
  m_dd <- add_source(maplibre(), "nc", nc_ddbs(nc))

  fc_sf <- parse_fc(m_sf$x$sources[[1]]$data)
  fc_dd <- parse_fc(m_dd$x$sources[[1]]$data)

  expect_equal(fc_dd$type, "FeatureCollection")
  expect_length(fc_dd$features, nrow(nc))
  expect_setequal(
    vapply(fc_dd$features, function(f) f$properties$NAME, character(1)),
    nc$NAME
  )
  expect_true(m_dd$x$sources[[1]]$generateId)
})

test_that("duckspatial_df in a non-WGS84 CRS is reprojected to lon/lat", {
  m <- add_fill_layer(maplibre(), "nc", nc_ddbs(), fill_color = "red")
  fc <- parse_fc(m$x$layers[[1]]$source$data)
  coords <- unlist(fc$features[[1]]$geometry$coordinates)
  lng <- coords[c(TRUE, FALSE)]
  lat <- coords[c(FALSE, TRUE)]
  expect_true(all(lng > -85 & lng < -75))
  expect_true(all(lat > 33 & lat < 37))
})

test_that("duckspatial_df without CRS errors", {
  nc <- sf::st_set_crs(nc_sf(), NA)
  expect_error(add_source(maplibre(), "nc", nc_ddbs(nc)), "doesn't have a CRS")
})

test_that("CRS equivalent to EPSG:4326 is not transformed", {
  nc <- suppressWarnings(
    sf::st_set_crs(sf::st_transform(nc_sf(), 4326), "OGC:CRS84")
  )
  called <- FALSE
  local_mocked_bindings(
    ddbs_transform = function(...) {
      called <<- TRUE
      stop("should not be called")
    },
    .package = "duckspatial"
  )
  expect_no_error(add_source(maplibre(), "nc", nc_ddbs(nc)))
  expect_false(called)
})

test_that("bounds and fit_bounds() accept duckspatial_df", {
  nc <- nc_sf()
  dd <- nc_ddbs(nc)
  expected <- as.vector(sf::st_bbox(sf::st_transform(nc, 4326)))

  expect_equal(maplibre(bounds = dd)$x$additional_params$bounds, expected, tolerance = 1e-6)
  expect_equal(mapboxgl(bounds = dd)$x$additional_params$bounds, expected, tolerance = 1e-6)

  m <- fit_bounds(maplibre(), dd)
  expect_equal(m$x$fitBounds$bounds, expected, tolerance = 1e-6)
})

test_that("add_markers() accepts duckspatial_df points", {
  pts <- suppressWarnings(sf::st_centroid(sf::st_transform(nc_sf(), 4326)))[1:3, ]
  m <- add_markers(maplibre(), nc_ddbs(pts), popup = "NAME", marker_id = "NAME")
  expect_length(m$x$markers, 3)
  coords <- sf::st_coordinates(pts)
  expect_equal(
    vapply(m$x$markers, `[[`, numeric(1), "lng"),
    unname(coords[, 1]),
    tolerance = 1e-6
  )
  expect_setequal(
    vapply(m$x$markers, `[[`, character(1), "popup"),
    pts$NAME
  )
})

test_that("add_markers() with duckspatial_df polygons gives a clear error", {
  expect_error(add_markers(maplibre(), nc_ddbs()), "POINT object")
})

test_that("clustered circle layer accepts duckspatial_df", {
  pts <- suppressWarnings(sf::st_centroid(sf::st_transform(nc_sf(), 4326)))
  m <- add_circle_layer(
    maplibre(),
    "pts",
    nc_ddbs(pts),
    cluster_options = cluster_options()
  )
  src <- m$x$sources[[1]]
  expect_true(src$cluster)
  expect_length(parse_fc(src$data)$features, nrow(pts))
})

test_that("donut clusters accept duckspatial_df and validate columns", {
  pts <- suppressWarnings(sf::st_centroid(sf::st_transform(nc_sf(), 4326)))
  pts$grp <- ifelse(pts$BIR74 > 3000, "high", "low")
  dd <- nc_ddbs(pts)

  m <- add_circle_layer(
    maplibre(),
    "pts",
    dd,
    cluster_options = cluster_options(
      donut_column = "grp",
      donut_values = c("high", "low"),
      donut_colors = c("red", "blue")
    )
  )
  src <- m$x$sources[[1]]
  expect_true(src$cluster)
  expect_false(is.null(src$clusterProperties))

  expect_error(
    add_circle_layer(
      maplibre(),
      "pts",
      dd,
      cluster_options = cluster_options(
        donut_column = "not_a_column",
        donut_values = c("high", "low"),
        donut_colors = c("red", "blue")
      )
    ),
    "isn't a column"
  )
})
