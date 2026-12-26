test_that("carto_style() appends api_key when supplied explicitly", {
  expect_no_warning(
    url <- carto_style("voyager", api_key = "test-carto-key")
  )
  expect_equal(
    url,
    "https://basemaps.cartocdn.com/gl/voyager-gl-style/style.json?key=test-carto-key"
  )

  expect_equal(
    carto_style("dark-matter-no-labels", api_key = "k2"),
    "https://basemaps.cartocdn.com/gl/dark-matter-nolabels-gl-style/style.json?key=k2"
  )
})

test_that("carto_style() falls back to CARTO_API_KEY environment variable", {
  withr::with_envvar(c(CARTO_API_KEY = "env-carto-key"), {
    expect_no_warning(url <- carto_style("positron"))
    expect_equal(
      url,
      "https://basemaps.cartocdn.com/gl/positron-gl-style/style.json?key=env-carto-key"
    )

    expect_equal(
      carto_style("positron", api_key = "explicit-key"),
      "https://basemaps.cartocdn.com/gl/positron-gl-style/style.json?key=explicit-key"
    )
  })
})

test_that("carto_style() warns and returns base URL when no API key is set", {
  withr::with_envvar(c(CARTO_API_KEY = ""), {
    expect_warning(
      url <- carto_style("dark-matter"),
      "CARTO_API_KEY"
    )
    expect_equal(
      url,
      "https://basemaps.cartocdn.com/gl/dark-matter-gl-style/style.json"
    )
  })
})

test_that("carto_style() validates style_name and api_key", {
  expect_error(carto_style("unknown"), "Invalid style name")
  expect_error(carto_style(""), "Invalid style name")
  expect_error(carto_style(NULL), "Invalid style name")
  expect_error(carto_style("voyager", api_key = 123), "single character string")
  expect_error(
    carto_style("voyager", api_key = c("a", "b")),
    "single character string"
  )
})

test_that("openfreemap_style() and maplibre defaults use OpenFreeMap", {
  expect_equal(
    openfreemap_style("bright"),
    "https://tiles.openfreemap.org/styles/bright"
  )
  expect_equal(
    openfreemap_style("positron"),
    "https://tiles.openfreemap.org/styles/positron"
  )
  m <- maplibre()
  expect_equal(m$x$style, "https://tiles.openfreemap.org/styles/bright")
})
