test_that("Reset sits beside the last entry of a categorical legend, at any position", {
  skip_on_cran()
  skip_if_not_installed("chromote")
  skip_if_not_installed("sf")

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
  vals <- c("a", "b", "c", "d")
  cols <- c("red", "blue", "green", "orange")
  pts <- sf::st_as_sf(
    data.frame(x = c(-97, -96, -95, -94), y = 32, cat = vals, num = 1:4),
    coords = c("x", "y"),
    crs = 4326
  )
  wide <- "Share of household income spent on energy"
  # One layer per legend, so that clicking one legend filters only its own
  # layer.
  legend_at <- function(map, id, position, title, only = FALSE) {
    map |>
      add_circle_layer(
        paste0("pts-", id),
        source = pts,
        circle_color = match_expr("cat", values = vals, stops = cols)
      ) |>
      add_categorical_legend(
        legend_title = title,
        values = c("A", "B", "C", "No estimate shown"),
        colors = cols,
        interactive = TRUE,
        layer_id = paste0("pts-", id),
        filter_column = "cat",
        filter_values = vals,
        unique_id = id,
        position = position,
        width = "auto",
        only_button = only,
        collapsible = TRUE,
        add = TRUE
      )
  }
  m <- maplibre(style = blank_style, center = c(-95.5, 32), zoom = 5) |>
    legend_at("leg-bl", "bottom-left", wide) |>
    legend_at("leg-tl", "top-left", "Cat") |>
    legend_at("leg-tr", "top-right", "Cat", only = TRUE) |>
    legend_at("leg-br", "bottom-right", wide) |>
    add_continuous_legend(
      legend_title = "Num",
      values = c(1, 4),
      colors = c("white", "black"),
      position = "bottom-left",
      unique_id = "leg-cont",
      layer_id = "pts-leg-bl",
      interactive = TRUE,
      filter_column = "num",
      margin_bottom = 300,
      add = TRUE
    )

  dir <- tempfile("mapgl-legend-reset-")
  dir.create(dir)
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  html_file <- file.path(dir, "map.html")
  htmlwidgets::saveWidget(m, html_file, selfcontained = FALSE)

  b <- tryCatch(chromote::ChromoteSession$new(), error = function(e) NULL)
  if (is.null(b)) {
    skip("chromote could not start a browser")
  }
  on.exit(b$close(), add = TRUE)

  js_value <- function(expr) {
    out <- b$Runtime$evaluate(
      paste0("JSON.stringify((function() {", expr, "})())"),
      returnByValue = TRUE
    )
    value <- out$result$value
    if (is.null(value) || identical(value, "null")) {
      return(NULL)
    }
    jsonlite::fromJSON(value, simplifyVector = TRUE)
  }
  wait_for <- function(expr, timeout = 30) {
    deadline <- Sys.time() + timeout
    repeat {
      if (isTRUE(tryCatch(js_value(expr), error = function(e) NULL))) {
        return(TRUE)
      }
      if (Sys.time() > deadline) {
        return(FALSE)
      }
      Sys.sleep(0.25)
    }
  }

  b$Page$navigate(paste0("file://", html_file))
  ready <- wait_for(
    "var el = document.querySelector('.maplibregl');
     var ids = ['leg-bl', 'leg-tl', 'leg-tr', 'leg-br', 'leg-cont'];
     return !!(el && el.map && el.map.loaded() &&
       ids.every(function(id) {
         return document.querySelector('#' + id + ' .legend-reset-btn');
       }));"
  )
  if (!ready) {
    skip("the map did not finish loading in the browser")
  }

  # The legend box, the top of each entry, the last label's full width and
  # whether it is cut off, the Reset button, and the last entry's own box.
  state <- function(id) {
    js_value(sprintf(
      "var leg = document.getElementById('%s');
       var box = leg.getBoundingClientRect();
       var items = leg.querySelectorAll('.legend-item');
       var last = items[items.length - 1];
       var text = last.querySelector('.legend-text');
       var range = document.createRange();
       range.selectNodeContents(text);
       var btn = leg.querySelector('.legend-reset-btn');
       var b = btn.getBoundingClientRect();
       var row = last.getBoundingClientRect();
       return {
         left: box.left, right: box.right, width: box.width,
         height: box.height,
         tops: Array.prototype.map.call(items, function(i) {
           return Math.round(i.getBoundingClientRect().top);
         }),
         label_right: range.getBoundingClientRect().right,
         label_clipped: text.scrollWidth > text.clientWidth,
         row_right: row.right, row_top: row.top, row_bottom: row.bottom,
         display: getComputedStyle(btn).display,
         btn_left: b.left, btn_right: b.right, btn_top: b.top,
         btn_bottom: b.bottom
       };",
      id
    ))
  }
  click <- function(selector) {
    js_value(sprintf(
      "document.querySelector('%s').click(); return true;",
      selector
    ))
  }
  cat_ids <- c("leg-bl", "leg-tl", "leg-tr", "leg-br")
  before <- lapply(setNames(cat_ids, cat_ids), state)

  for (id in cat_ids) {
    expect_equal(before[[id]]$display, "none")
    expect_false(before[[id]]$label_clipped)
    click(sprintf("#%s .legend-item", id))
  }
  expect_true(wait_for(
    "return ['leg-bl', 'leg-tl', 'leg-tr', 'leg-br'].every(function(id) {
       var btn = document.querySelector('#' + id + ' .legend-reset-btn');
       return btn.classList.contains('visible');
     });",
    timeout = 5
  ))
  after <- lapply(setNames(cat_ids, cat_ids), state)

  for (id in cat_ids) {
    a <- after[[id]]
    o <- before[[id]]
    # The legend is no taller and no entry has moved up or down.
    expect_equal(a$height, o$height, tolerance = 0.5)
    expect_equal(a$tops, o$tops)
    # The button is beside the last entry, inside the legend, clear of the
    # label and of the entry's own box (where an "only" button would sit).
    expect_true(a$btn_top >= a$row_top - 6)
    expect_true(a$btn_bottom <= a$row_bottom + 6)
    expect_true(a$btn_left >= a$label_right)
    expect_true(a$btn_left >= a$row_right)
    expect_true(a$btn_right <= a$right)
    expect_false(a$label_clipped)
  }
  # The wide legends had room; the narrow ones widened for the button.
  expect_equal(after[["leg-bl"]]$width, before[["leg-bl"]]$width)
  expect_equal(after[["leg-br"]]$width, before[["leg-br"]]$width)
  expect_true(after[["leg-tl"]]$width > before[["leg-tl"]]$width)
  expect_true(after[["leg-tr"]]$width > before[["leg-tr"]]$width)
  # A left-anchored legend widens to the right, a right-anchored one to the
  # left.
  expect_equal(after[["leg-tl"]]$left, before[["leg-tl"]]$left)
  expect_equal(after[["leg-tr"]]$right, before[["leg-tr"]]$right)

  # Collapsed while filtered, the legend gives back the width it took on.
  click("#leg-tl .mapgl-legend-collapse-btn")
  collapsed <- js_value(
    "return document.getElementById('leg-tl').getBoundingClientRect().width;"
  )
  expect_true(collapsed <= before[["leg-tl"]]$width)
  click("#leg-tl .mapgl-legend-collapse-btn")

  # Reset returns each legend to its first size.
  for (id in cat_ids) {
    click(sprintf("#%s .legend-reset-btn", id))
  }
  reset <- lapply(setNames(cat_ids, cat_ids), state)
  for (id in cat_ids) {
    expect_equal(reset[[id]]$display, "none")
    expect_equal(reset[[id]]$width, before[[id]]$width, tolerance = 0.5)
  }

  # A page that sets border-box sizing on every element does not cut off
  # the labels.
  js_value(
    "var s = document.createElement('style');
     s.textContent = '*, *::before, *::after { box-sizing: border-box; }';
     document.head.appendChild(s);
     return true;"
  )
  for (id in cat_ids) {
    expect_false(state(id)$label_clipped)
  }

  # A continuous legend anchored to the bottom still keeps the button's space,
  # hidden, so the gradient does not move when it appears.
  cont <- js_value(
    "var cs = getComputedStyle(
       document.querySelector('#leg-cont .legend-reset-btn'));
     return {display: cs.display, visibility: cs.visibility};"
  )
  expect_equal(cont$display, "block")
  expect_equal(cont$visibility, "hidden")
})
