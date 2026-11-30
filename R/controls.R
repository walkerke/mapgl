#' Add a fullscreen control to a map
#'
#' @param map A map object created by the `mapboxgl` or `maplibre` functions.
#' @param position A string specifying the position of the fullscreen control.
#'        One of "top-right", "top-left", "bottom-right", or "bottom-left".
#'
#' @return The modified map object with the fullscreen control added.
#' @export
#'
#' @examples
#' \dontrun{
#' library(mapgl)
#'
#' maplibre(
#'     style = maptiler_style("streets"),
#'     center = c(11.255, 43.77),
#'     zoom = 13
#' ) |>
#'     add_fullscreen_control(position = "top-right")
#' }
add_fullscreen_control <- function(map, position = "top-right") {
  map$x$fullscreen_control <- list(
    enabled = TRUE,
    position = position
  )

  if (inherits(map, "mapboxgl_proxy") || inherits(map, "maplibre_proxy")) {
    if (
      inherits(map, "mapboxgl_compare_proxy") ||
        inherits(map, "maplibre_compare_proxy")
    ) {
      # For compare proxies
      proxy_class <- if (inherits(map, "mapboxgl_compare_proxy"))
        "mapboxgl-compare-proxy" else "maplibre-compare-proxy"
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_fullscreen_control",
            position = position,
            map = map$map_side
          )
        )
      )
    } else {
      # For regular proxies
      proxy_class <- if (inherits(map, "mapboxgl_proxy")) "mapboxgl-proxy" else
        "maplibre-proxy"
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_fullscreen_control",
            position = position
          )
        )
      )
    }
  }

  map
}

#' Add a navigation control to a map
#'
#' @param map A map object created by the `mapboxgl` or `maplibre` functions.
#' @param show_compass Whether to show the compass button.
#' @param show_zoom Whether to show the zoom-in and zoom-out buttons.
#' @param visualize_pitch Whether to visualize the pitch by rotating the X-axis of the compass.
#' @param position The position on the map where the control will be added. Possible values are "top-left", "top-right", "bottom-left", and "bottom-right".
#' @param orientation The orientation of the navigation control. Can be "vertical" (default) or "horizontal".
#'
#' @return The updated map object with the navigation control added.
#' @export
#' @examples
#' \dontrun{
#' library(mapgl)
#'
#' mapboxgl() |>
#'     add_navigation_control(visualize_pitch = TRUE)
#' }
add_navigation_control <- function(
  map,
  show_compass = TRUE,
  show_zoom = TRUE,
  visualize_pitch = FALSE,
  position = "top-right",
  orientation = "vertical"
) {
  nav_control <- list(
    show_compass = show_compass,
    show_zoom = show_zoom,
    visualize_pitch = visualize_pitch,
    position = position,
    orientation = orientation
  )

  if (
    any(
      inherits(map, "mapboxgl_proxy"),
      inherits(map, "maplibre_proxy")
    )
  ) {
    if (
      inherits(map, "mapboxgl_compare_proxy") ||
        inherits(map, "maplibre_compare_proxy")
    ) {
      # For compare proxies
      proxy_class <- if (inherits(map, "mapboxgl_compare_proxy"))
        "mapboxgl-compare-proxy" else "maplibre-compare-proxy"
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_navigation_control",
            options = nav_control,
            position = position,
            orientation = orientation,
            map = map$map_side
          )
        )
      )
    } else {
      # For regular proxies
      proxy_class <- if (inherits(map, "mapboxgl_proxy")) {
        "mapboxgl-proxy"
      } else {
        "maplibre-proxy"
      }

      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_navigation_control",
            options = nav_control,
            position = position,
            orientation = orientation
          )
        )
      )
    }
  } else {
    if (is.null(map$x$navigation_control)) {
      map$x$navigation_control <- list()
    }
    map$x$navigation_control <- nav_control
  }

  return(map)
}


#' Add a layers control to the map
#'
#' The layers control is a native map control: it stacks alongside other
#' controls (navigation, fullscreen, etc.) in its corner rather than
#' overlapping them, following the order in which controls are added to the
#' map. Its default appearance matches the other map controls (white
#' background, dark monochrome items). To restore the blue active style from
#' earlier versions of mapgl, set `active_color = "#4a90e2"` and
#' `active_text_color = "#ffffff"`.
#'
#' @param map A map object.
#' @param position The position of the control on the map (one of "top-left", "top-right", "bottom-left", "bottom-right").
#' @param layers Either a character vector of layer IDs to include in the control,
#'   a named list/vector where names are labels and values are layer IDs,
#'   or a named list where values can be vectors to group multiple layers together.
#'   If NULL, all layers will be included.
#' @param collapsible Whether the control should be collapsible.
#' @param use_icon Whether to use a stacked layers icon instead of the "Layers" text when collapsed. Only applies when collapsible = TRUE.
#' @param background_color The background color for the layers control; this will be the
#'        color used for inactive layer items.
#' @param active_color The background color for active layer items.
#' @param hover_color The background color for layer items when hovered.
#' @param active_text_color The text color for active layer items.
#' @param inactive_text_color The text color for inactive layer items.
#' @param margin_top Optional top margin in pixels, applied to the control
#'        within the native control stack. Rarely needed now that the control
#'        no longer overlaps other controls; NULL (the default) uses standard
#'        control spacing.
#' @param margin_right Optional right margin in pixels. Default is NULL.
#' @param margin_bottom Optional bottom margin in pixels. Default is NULL.
#' @param margin_left Optional left margin in pixels. Default is NULL.
#' @param mode How many entries can be visible at once. In `"multiple"` mode
#'        (the default), entries toggle independently. In `"single"` mode,
#'        activating an entry turns the others off — useful for flipping
#'        through alternative analytical layers or raster imagery where only
#'        one should show at a time. Clicking the active entry does nothing.
#'        When the control is created in `"single"` mode with several entries
#'        visible, the first visible entry stays on and the rest are turned
#'        off. To combine both behaviors on one map, add two controls: one
#'        `"single"`-mode control for the alternatives and one
#'        `"multiple"`-mode control for independent overlays.
#'
#' @return The modified map object with the layers control added.
#' @export
#' @examples \dontrun{
#' library(tigris)
#' options(tigris_use_cache = TRUE)
#'
#' rds <- roads("TX", "Tarrant")
#' tr <- tracts("TX", "Tarrant", cb = TRUE)
#' cty <- counties("TX", cb = TRUE)
#'
#' maplibre() |>
#'     fit_bounds(rds) |>
#'     add_fill_layer(
#'         id = "Census tracts",
#'         source = tr,
#'         fill_color = "purple",
#'         fill_opacity = 0.6
#'     ) |>
#'     add_line_layer(
#'         "Local roads",
#'         source = rds,
#'         line_color = "pink"
#'     ) |>
#'     add_layers_control(
#'         position = "top-left",
#'         background_color = "#ffffff",
#'         active_color = "#4a90e2"
#'     )
#'
#' # With custom labels
#' maplibre() |>
#'     add_fill_layer(id = "tract-fill", source = tr) |>
#'     add_line_layer(id = "tract-line", source = tr) |>
#'     add_layers_control(
#'         layers = list(
#'             "Census Tracts" = "tract-fill",
#'             "Tract Borders" = "tract-line"
#'         )
#'     )
#'
#' # Group multiple layers together
#' maplibre(bounds = cty) |>
#'     add_fill_layer(id = "county-fill", source = cty, fill_opacity = 0.3) |>
#'     add_line_layer(
#'         id = "county-outline",
#'         source = cty,
#'         line_color = "yellow",
#'         line_width = 3
#'     ) |>
#'     add_line_layer(
#'         id = "roads-layer",
#'         source = rds,
#'         line_color = "blue"
#'     ) |>
#'     add_layers_control(
#'         layers = list(
#'             "Counties" = c("county-fill", "county-outline"),
#'             "Roads" = "roads-layer"
#'         )
#'     )
#' }
add_layers_control <- function(
  map,
  position = "top-left",
  layers = NULL,
  collapsible = TRUE,
  use_icon = TRUE,
  background_color = NULL,
  active_color = NULL,
  hover_color = NULL,
  active_text_color = NULL,
  inactive_text_color = NULL,
  margin_top = NULL,
  margin_right = NULL,
  margin_bottom = NULL,
  margin_left = NULL,
  mode = c("multiple", "single")
) {
  mode <- match.arg(mode)

  control_id <- paste0("layers-control-", as.hexmode(sample(1:1000000, 1)))

  # Process layers parameter
  layers_config <- NULL
  if (is.null(layers)) {
    # If layers is NULL, get the layers added by the user
    layers <- unlist(lapply(map$x$layers, function(y) {
      y$id
    }))
  } else if (is.list(layers) && !is.null(names(layers))) {
    # Named list: process labels and groups
    layers_config <- list()
    for (label in names(layers)) {
      layer_ids <- layers[[label]]
      if (length(layer_ids) > 1) {
        # Multiple IDs - this is a group
        layers_config[[length(layers_config) + 1]] <- list(
          label = label,
          ids = as.character(layer_ids),
          type = "group"
        )
      } else {
        # Single ID - regular layer with label
        layers_config[[length(layers_config) + 1]] <- list(
          label = label,
          ids = as.character(layer_ids),
          type = "single"
        )
      }
    }
  } else if (!is.null(names(layers))) {
    # Named vector: just labels, no groups
    layers_config <- list()
    for (i in seq_along(layers)) {
      layers_config[[i]] <- list(
        label = names(layers)[i],
        ids = as.character(layers[i]),
        type = "single"
      )
    }
  }

  # Create custom colors object if any color options were specified
  custom_colors <- NULL
  if (
    !is.null(background_color) ||
      !is.null(active_color) ||
      !is.null(hover_color) ||
      !is.null(inactive_text_color) ||
      !is.null(active_text_color)
  ) {
    custom_colors <- list()
    if (!is.null(background_color)) custom_colors$background <- background_color
    if (!is.null(active_color)) custom_colors$active <- active_color
    if (!is.null(hover_color)) custom_colors$hover <- hover_color
    if (!is.null(inactive_text_color)) custom_colors$text <- inactive_text_color
    if (!is.null(active_text_color))
      custom_colors$activeText <- active_text_color
  }

  # Add control to map
  if (
    inherits(map, "mapboxgl_proxy") ||
      inherits(map, "maplibre_proxy")
  ) {
    if (
      inherits(map, "mapboxgl_compare_proxy") ||
        inherits(map, "maplibre_compare_proxy")
    ) {
      # For compare proxies
      proxy_class <- if (inherits(map, "mapboxgl_compare_proxy"))
        "mapboxgl-compare-proxy" else "maplibre-compare-proxy"
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_layers_control",
            control_id = control_id,
            position = position,
            layers = layers,
            layers_config = layers_config,
            collapsible = collapsible,
            use_icon = use_icon,
            mode = mode,
            custom_colors = custom_colors,
            margin_top = margin_top,
            margin_right = margin_right,
            margin_bottom = margin_bottom,
            margin_left = margin_left,
            map = map$map_side
          )
        )
      )
    } else {
      # For regular proxies
      proxy_class <- if (inherits(map, "mapboxgl_proxy")) {
        "mapboxgl-proxy"
      } else {
        "maplibre-proxy"
      }
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_layers_control",
            control_id = control_id,
            position = position,
            layers = layers,
            layers_config = layers_config,
            collapsible = collapsible,
            use_icon = use_icon,
            mode = mode,
            custom_colors = custom_colors,
            margin_top = margin_top,
            margin_right = margin_right,
            margin_bottom = margin_bottom,
            margin_left = margin_left
          )
        )
      )
    }
  } else {
    map$x$layers_control <- list(
      control_id = control_id,
      position = position,
      layers = layers,
      layers_config = layers_config,
      collapsible = collapsible,
      use_icon = use_icon,
      mode = mode,
      custom_colors = custom_colors,
      margin_top = margin_top,
      margin_right = margin_right,
      margin_bottom = margin_bottom,
      margin_left = margin_left
    )
  }

  return(map)
}

#' Clear controls from a Mapbox GL or Maplibre GL map in a Shiny app
#'
#' This function allows you to remove specific controls or all controls from a map.
#' You can target controls by their type names, which correspond to the function
#' names used to add them (e.g., "navigation" for controls added with `add_navigation_control`).
#'
#' @param map A map object created by the `mapboxgl` or `maplibre` function.
#' @param controls A character vector of control types to remove, or NULL to remove all controls.
#'   Control types include: "navigation", "draw", "fullscreen", "scale", "geolocate",
#'   "geocoder", "layers", "reset", "globe_minimap", or custom control IDs.
#'   If NULL (default), all controls will be removed.
#'
#' @return The modified map object with specified controls removed.
#' @export
#'
#' @examples
#' \dontrun{
#' library(shiny)
#' library(mapgl)
#'
#' # Clear all controls
#' maplibre_proxy("map") |>
#'   clear_controls()
#'
#' # Clear specific controls
#' maplibre_proxy("map") |>
#'   clear_controls("navigation")
#'
#' # Clear multiple controls
#' maplibre_proxy("map") |>
#'   clear_controls(c("draw", "navigation"))
#'
#' # Clear a custom control by ID
#' maplibre_proxy("map") |>
#'   clear_controls("my_custom_control")
#' }
clear_controls <- function(map, controls = NULL) {
  if (
    inherits(map, "mapboxgl_proxy") ||
      inherits(map, "maplibre_proxy")
  ) {
    if (
      inherits(map, "mapboxgl_compare_proxy") ||
        inherits(map, "maplibre_compare_proxy")
    ) {
      # For compare proxies
      proxy_class <- if (inherits(map, "mapboxgl_compare_proxy"))
        "mapboxgl-compare-proxy" else "maplibre-compare-proxy"
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "clear_controls",
            controls = controls,
            map = map$map_side
          )
        )
      )
    } else {
      # For regular proxies
      proxy_class <- if (inherits(map, "mapboxgl_proxy")) {
        "mapboxgl-proxy"
      } else {
        "maplibre-proxy"
      }
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "clear_controls",
            controls = controls
          )
        )
      )
    }
  }
  return(map)
}

#' Add a scale control to a map
#'
#' This function adds a scale control to a Mapbox GL or Maplibre GL map.
#'
#' @param map A map object created by the `mapboxgl` or `maplibre` functions.
#' @param position The position of the control. Can be one of "top-left", "top-right", "bottom-left", or "bottom-right". Default is "bottom-left".
#' @param unit The unit of the scale. Can be either "imperial", "metric", or "nautical". Default is "metric".
#' @param max_width The maximum length of the scale control in pixels. Default is 100.
#'
#' @return The modified map object with the scale control added.
#' @export
#'
#' @examples
#' \dontrun{
#' library(mapgl)
#'
#' mapboxgl() |>
#'     add_scale_control(position = "bottom-right", unit = "imperial")
#' }
add_scale_control <- function(
  map,
  position = "bottom-left",
  unit = "metric",
  max_width = 100
) {
  scale_control <- list(
    position = position,
    unit = unit,
    maxWidth = max_width
  )

  if (
    inherits(map, "mapboxgl_proxy") ||
      inherits(map, "maplibre_proxy")
  ) {
    if (
      inherits(map, "mapboxgl_compare_proxy") ||
        inherits(map, "maplibre_compare_proxy")
    ) {
      # For compare proxies
      proxy_class <- if (inherits(map, "mapboxgl_compare_proxy"))
        "mapboxgl-compare-proxy" else "maplibre-compare-proxy"
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_scale_control",
            options = scale_control,
            map = map$map_side
          )
        )
      )
    } else {
      # For regular proxies
      proxy_class <- if (inherits(map, "mapboxgl_proxy")) {
        "mapboxgl-proxy"
      } else {
        "maplibre-proxy"
      }
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(type = "add_scale_control", options = scale_control)
        )
      )
    }
  } else {
    if (is.null(map$x$scale_control)) {
      map$x$scale_control <- list()
    }
    map$x$scale_control <- scale_control
  }

  return(map)
}

#' Add a coordinates control to a map
#'
#' This function adds a compact control that displays the cursor position as
#' longitude and latitude in WGS84 coordinates.
#'
#' @param map A map object created by the `mapboxgl` or `maplibre` functions.
#' @param position The position of the control. Can be one of "top-left",
#'   "top-right", "bottom-left", or "bottom-right". Default is "bottom-right".
#' @param format Coordinate display format. One of `"decimal"` for decimal
#'   degrees or `"dms"` for degrees, minutes, and seconds.
#' @param precision Number of decimal places to display. If `NULL`, defaults to
#'   5 for decimal degrees and 1 for DMS seconds. For `format = "dms"`, this
#'   controls decimal places for seconds.
#' @param label Optional label shown above the coordinates. Default is `NULL`.
#' @param empty_text Text shown before the cursor enters the map, and after it
#'   leaves the map.
#' @param wrap Logical. If `TRUE`, longitudes are wrapped to the standard
#'   `[-180, 180]` range. Default is `TRUE`.
#'
#' @return The modified map object with the coordinates control added.
#' @export
#'
#' @examples
#' \dontrun{
#' library(mapgl)
#'
#' maplibre() |>
#'   add_coordinates_control()
#'
#' mapboxgl() |>
#'   add_coordinates_control(
#'     position = "bottom-left",
#'     format = "dms",
#'     precision = 2,
#'     label = "Longitude, latitude"
#'   )
#' }
add_coordinates_control <- function(
  map,
  position = "bottom-right",
  format = c("decimal", "dms"),
  precision = NULL,
  label = NULL,
  empty_text = "Move cursor over map",
  wrap = TRUE
) {
  format <- match.arg(format)

  if (is.null(precision)) {
    precision <- if (format == "dms") 1 else 5
  }

  if (
    !is.numeric(precision) ||
      length(precision) != 1 ||
      !is.finite(precision) ||
      precision < 0 ||
      precision > 20
  ) {
    rlang::abort("`precision` must be a single number between 0 and 20.")
  }

  coordinates_control <- list(
    position = position,
    format = format,
    precision = as.integer(precision),
    label = label,
    empty_text = empty_text,
    wrap = isTRUE(wrap)
  )

  if (
    inherits(map, "mapboxgl_proxy") ||
      inherits(map, "maplibre_proxy")
  ) {
    if (
      inherits(map, "mapboxgl_compare_proxy") ||
        inherits(map, "maplibre_compare_proxy")
    ) {
      proxy_class <- if (inherits(map, "mapboxgl_compare_proxy")) {
        "mapboxgl-compare-proxy"
      } else {
        "maplibre-compare-proxy"
      }
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_coordinates_control",
            options = coordinates_control,
            map = map$map_side
          )
        )
      )
    } else {
      proxy_class <- if (inherits(map, "mapboxgl_proxy")) {
        "mapboxgl-proxy"
      } else {
        "maplibre-proxy"
      }
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_coordinates_control",
            options = coordinates_control
          )
        )
      )
    }
  } else {
    map$x$coordinates_control <- coordinates_control
  }

  return(map)
}

#' Add a draw control to a map
#'
#' @param map A map object created by the `mapboxgl` or `maplibre` functions.
#' @param position A string specifying the position of the draw control.
#'        One of "top-right", "top-left", "bottom-right", or "bottom-left".
#' @param freehand Logical, whether to enable freehand drawing mode. Default is FALSE.
#' @param simplify_freehand Logical, whether to apply simplification to freehand drawings. Default is FALSE.
#' @param rectangle Logical, whether to enable rectangle drawing mode. Default is FALSE.
#' @param radius Logical, whether to enable radius/circle drawing mode. Default is FALSE.
#' @param bezier Logical, whether to enable Bezier curve drawing mode. Default is FALSE.
#' @param bezier_polygon Logical, whether to enable Bezier polygon drawing mode. Default is FALSE.
#' @param orientation A string specifying the orientation of the draw control.
#'        Either "vertical" (default) or "horizontal".
#' @param source A character string specifying a source ID to add to the draw control.
#'        Default is NULL.
#' @param attributes Optional named list defining editable feature attributes.
#'   Use [draw_attribute()] to define fields.
#' @param point_color Color for point features. Default is "#3bb2d0" (light blue).
#' @param line_color Color for line features. Default is "#3bb2d0" (light blue).
#' @param fill_color Fill color for polygon features. Default is "#3bb2d0" (light blue).
#' @param fill_opacity Fill opacity for polygon features. Default is 0.1.
#' @param active_color Color for active (selected) features. Default is "#fbb03b" (orange).
#' @param vertex_radius Radius of vertex points in pixels. Default is 5.
#' @param line_width Width of lines in pixels. Default is 2.
#' @param download_button Logical, whether to add a download button to export drawn features as GeoJSON. Default is FALSE.
#' @param download_filename Base filename for downloaded GeoJSON (without extension). Default is "drawn-features".
#' @param show_measurements Logical, whether to show live measurements while drawing. Default is FALSE.
#' @param measurement_units Units for measurements. Either "metric", "imperial", or "both". Default is "both".
#' @param provider The drawing engine to use: `"mapbox-gl-draw"` (the default,
#'   current behavior) or `"terra-draw"` to use the
#'   \href{https://github.com/JamesLMilner/terra-draw}{Terra Draw} library.
#'   Terra Draw works identically on Mapbox and MapLibre maps and offers
#'   additional drawing modes plus a richer select/edit mode.
#' @param modes For `provider = "terra-draw"`, a character vector of drawing
#'   modes to expose as toolbar buttons. Valid modes are `"point"`,
#'   `"linestring"`, `"polygon"`, `"rectangle"`, `"circle"`, `"freehand"`,
#'   `"freehand-linestring"`, `"angled-rectangle"`, `"sector"`, `"sensor"`,
#'   `"curve"`, `"curve-linestring"`, and `"select"`. When `NULL` (the
#'   default), the mode set is derived from the legacy `freehand`,
#'   `rectangle`, and `radius` arguments plus `"point"`, `"linestring"`,
#'   `"polygon"`, and `"select"`. For `provider = "mapbox-gl-draw"`, a
#'   supplied `modes` value is forwarded to the MapboxDraw constructor
#'   unchanged (equivalent to passing it via `...`).
#' @param options For `provider = "terra-draw"`, an object created by
#'   [terradraw_options()] with advanced Terra Draw settings (snapping,
#'   select-mode editing flags, per-mode overrides).
#' @param ... Additional named arguments for the default
#'   `"mapbox-gl-draw"` provider. See \url{https://github.com/mapbox/mapbox-gl-draw/blob/main/docs/API.md#options} for a list of options.
#'   Not supported with `provider = "terra-draw"`; use `options` there instead.
#'
#' @return The modified map object with the draw control added.
#'
#' @details
#' ## The terra-draw provider
#'
#' With `provider = "terra-draw"`, mapgl renders its own toolbar (Terra Draw is
#' a headless library) with one button per requested mode, a trash button, and
#' an optional download button. [add_terradraw_control()] is an equivalent
#' convenience wrapper whose signature contains only the arguments that apply
#' to this provider. Behavioral notes:
#'
#' * The trash button deletes the currently selected feature and does nothing
#'   when no feature is selected; use [clear_drawn_features()] to remove
#'   everything.
#' * When the mode set includes `"select"`, finishing a shape returns to the
#'   select tool with the new feature selected (set
#'   `terradraw_options(keep_mode_active = TRUE)` to keep drawing instead).
#' * Colors are coerced to 6-digit hex (Terra Draw requires hex), so R color
#'   names work but alpha channels are ignored; use `fill_opacity` for
#'   transparency.
#' * Features loaded via `source` or [add_features_to_draw()] are adapted to
#'   Terra Draw's constraints: Multi* geometries are split into single-part
#'   features, coordinates are rounded to 9 decimal places (Terra Draw's
#'   precision limit, about 0.1 mm), and polygon interior rings (holes) are
#'   removed.
#' * Changing the map style preserves drawn features, but discards an
#'   unfinished drawing and clears the current selection and undo history.
#' * The `"curve"` and `"curve-linestring"` modes draw shapes that mix
#'   straight and curved (cubic Bezier) edges, pen-tool style: click places a
#'   corner point; click-and-drag places an anchor and pulls out symmetric
#'   curve handles (drag distance sets the curvature); moving the mouse
#'   previews the pending segment; click the first point (the last point for
#'   lines) or press Enter to finish; Escape cancels; Backspace removes the
#'   last point. The stored feature uses the rendered curved coordinates, so
#'   measurements, the download button, and [get_drawn_features()] work
#'   unchanged, and the curve's control points are preserved in a
#'   `curveNodes` JSON-string property. In select mode curve features can be
#'   moved as a whole (their control points move with them) but vertex
#'   editing, rotate, and scale are disabled for them, and self-crossing
#'   curve outlines cannot be finished as polygons. While a curve tool is
#'   active, left-drag places curved anchors, so map panning is suspended
#'   until you switch tools.
#' * `bezier`, `bezier_polygon`, and `simplify_freehand` are specific to
#'   mapbox-gl-draw and error under terra-draw. `attributes` and
#'   `show_measurements` work with both providers on standalone widgets (as
#'   with the default provider, neither is available in compare views).
#'
#' ## Bezier modes (mapbox-gl-draw provider only)
#'
#' Bezier drawing modes are supported when the draw control is added to the
#' original map widget or later through a regular Shiny map proxy. Compare
#' widgets and compare proxies are not yet supported for Bezier modes.
#'
#' To draw Bezier curves, click the Bezier button, then use **Alt + left-drag**
#' to create nodes with handles. A plain left-click creates nodes without
#' handles. Press Enter, or click the last node, to finish the curve. In direct
#' select mode, select a node and drag its handles to edit the curve; use
#' **Alt + drag** on a handle to break handle symmetry.
#'
#' Retrieved Bezier features are returned to R as standard sf geometries using
#' the rendered curved coordinates: Bezier curves become LineString features and
#' Bezier polygons become Polygon features. The Bezier control metadata is also
#' preserved in feature-property columns so the browser widget can continue to
#' edit those features as Bezier objects.
#'
#' When `attributes` is supplied, selecting exactly one drawn feature opens a
#' small attribute editor. Click Save to write values to the feature properties;
#' `get_drawn_features()` returns those properties as sf columns. The editor
#' works for newly drawn features and features loaded into the draw control with
#' `source` or `add_features_to_draw()`. Compare widgets are not yet supported
#' for attribute editing.
#'
#' @export
#'
#' @examples
#' \dontrun{
#' library(mapgl)
#'
#' mapboxgl(
#'     style = mapbox_style("streets"),
#'     center = c(-74.50, 40),
#'     zoom = 9
#' ) |>
#'     add_draw_control()
#'
#' # With initial features from a source
#' library(tigris)
#' tx <- counties(state = "TX", cb = TRUE)
#' mapboxgl(bounds = tx) |>
#'     add_source(id = "tx", data = tx) |>
#'     add_draw_control(source = "tx")
#'
#' # With custom styling
#' mapboxgl() |>
#'     add_draw_control(
#'         point_color = "#ff0000",
#'         line_color = "#00ff00",
#'         fill_color = "#0000ff",
#'         fill_opacity = 0.3,
#'         active_color = "#ff00ff",
#'         vertex_radius = 7,
#'         line_width = 3
#'     )
#'
#' # Enable rectangle drawing mode
#' mapboxgl() |>
#'     add_draw_control(rectangle = TRUE)
#'
#' # Enable radius/circle drawing mode
#' mapboxgl() |>
#'     add_draw_control(radius = TRUE)
#'
#' # Enable Bezier curve drawing mode
#' mapboxgl() |>
#'     add_draw_control(bezier = TRUE)
#'
#' # Add an attribute editor for classification workflows
#' mapboxgl() |>
#'     add_draw_control(
#'         attributes = list(
#'             class = draw_attribute(
#'                 "select",
#'                 choices = c("forest", "water", "urban"),
#'                 required = TRUE
#'             ),
#'             notes = draw_attribute("textarea"),
#'             confidence = draw_attribute(
#'                 "numeric",
#'                 min = 0,
#'                 max = 1,
#'                 step = 0.1,
#'                 default = 1
#'             )
#'         )
#'     )
#'
#' # Enable multiple drawing modes
#' mapboxgl() |>
#'     add_draw_control(
#'         freehand = TRUE,
#'         rectangle = TRUE,
#'         radius = TRUE,
#'         bezier = TRUE
#'     )
#'
#' # Use the Terra Draw engine (works on Mapbox and MapLibre maps)
#' maplibre() |>
#'     add_draw_control(
#'         provider = "terra-draw",
#'         modes = c("point", "polygon", "rectangle", "circle", "select"),
#'         options = terradraw_options(snap_to_coordinates = TRUE)
#'     )
#' }
add_draw_control <- function(
  map,
  position = "top-left",
  freehand = FALSE,
  simplify_freehand = FALSE,
  rectangle = FALSE,
  radius = FALSE,
  bezier = FALSE,
  bezier_polygon = FALSE,
  orientation = "vertical",
  source = NULL,
  attributes = NULL,
  point_color = "#3bb2d0",
  line_color = "#3bb2d0",
  fill_color = "#3bb2d0",
  fill_opacity = 0.1,
  active_color = "#fbb03b",
  vertex_radius = 5,
  line_width = 2,
  download_button = FALSE,
  download_filename = "drawn-features",
  show_measurements = FALSE,
  measurement_units = "both",
  provider = c("mapbox-gl-draw", "terra-draw"),
  modes = NULL,
  options = NULL,
  ...
) {
  provider <- match.arg(provider)
  mapbox_options <- list(...)
  attributes <- .mapgl_normalize_draw_attributes(attributes)

  if (provider == "terra-draw") {
    modes <- .mapgl_validate_terradraw_call(
      modes = modes,
      options = options,
      mapbox_options = mapbox_options,
      attributes = attributes,
      freehand = freehand,
      simplify_freehand = simplify_freehand,
      rectangle = rectangle,
      radius = radius,
      bezier = bezier,
      bezier_polygon = bezier_polygon
    )
    mapbox_options <- list()
    # Terra Draw requires 6-digit hex colors; R color names are converted
    # here so the payload is engine-ready (mapbox payloads stay untouched)
    point_color <- .mapgl_col2hex(point_color)
    line_color <- .mapgl_col2hex(line_color)
    fill_color <- .mapgl_col2hex(fill_color)
    active_color <- .mapgl_col2hex(active_color)
  } else {
    if (!is.null(options)) {
      rlang::abort(
        "`options` is only supported with `provider = \"terra-draw\"`. Pass mapbox-gl-draw options through `...` instead."
      )
    }
    if (!is.null(modes)) {
      # `modes` is a valid MapboxDraw constructor option that users could
      # already pass through `...`; keep that contract intact
      mapbox_options$modes <- modes
      modes <- NULL
    }
  }

  is_proxy <- inherits(map, "mapboxgl_proxy") ||
    inherits(map, "maplibre_proxy")

  if (
    (inherits(map, "mapboxgl_compare") ||
      inherits(map, "maplibregl_compare") ||
      inherits(map, "mapboxgl_compare_proxy") ||
      inherits(map, "maplibre_compare_proxy")) &&
      (bezier || bezier_polygon)
  ) {
    rlang::abort(
      "Bezier drawing modes are not yet supported for compare widgets or compare widget proxies."
    )
  }

  if (
    (inherits(map, "mapboxgl_compare") ||
      inherits(map, "maplibregl_compare") ||
      inherits(map, "mapboxgl_compare_proxy") ||
      inherits(map, "maplibre_compare_proxy")) &&
      !is.null(attributes)
  ) {
    rlang::abort(
      "Draw attribute editing is not yet supported for compare widgets or compare widget proxies."
    )
  }

  if (!is_proxy) {
    map$x$mapgl_id <- map$x$mapgl_id %||% .mapgl_new_id()

    if (
      !shiny::isRunning() &&
        is.null(shiny::getDefaultReactiveDomain()) &&
        interactive()
    ) {
      map$x$sync_url <- .mapgl_draw_sync_url(map$x$mapgl_id)
    }
  }

  # Handle source if provided
  draw_source <- NULL
  if (!is.null(source)) {
    if (is.character(source) && length(source) == 1) {
      # It's a source ID to reference
      draw_source <- source
    } else {
      rlang::abort("source must be a character string referencing a source ID")
    }
  }

  map$x$draw_control <- list(
    enabled = TRUE,
    provider = provider,
    modes = modes,
    terradraw = .mapgl_serialize_terradraw_options(options),
    position = position,
    freehand = freehand,
    simplify_freehand = simplify_freehand,
    rectangle = rectangle,
    radius = radius,
    bezier = bezier,
    bezier_polygon = bezier_polygon,
    orientation = orientation,
    options = mapbox_options,
    source = draw_source,
    attributes = attributes,
    download_button = download_button,
    download_filename = download_filename,
    show_measurements = show_measurements,
    measurement_units = measurement_units,
    styling = list(
      point_color = point_color,
      line_color = line_color,
      fill_color = fill_color,
      fill_opacity = fill_opacity,
      active_color = active_color,
      vertex_radius = vertex_radius,
      line_width = line_width
    )
  )

  if (is_proxy) {
    if (
      inherits(map, "mapboxgl_compare_proxy") ||
        inherits(map, "maplibre_compare_proxy")
    ) {
      # For compare proxies
      proxy_class <- if (inherits(map, "mapboxgl_compare_proxy"))
        "mapboxgl-compare-proxy" else "maplibre-compare-proxy"
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_draw_control",
            provider = provider,
            modes = modes,
            terradraw = .mapgl_serialize_terradraw_options(options),
            position = position,
            options = mapbox_options,
            freehand = freehand,
            simplify_freehand = simplify_freehand,
            rectangle = rectangle,
            radius = radius,
            bezier = bezier,
            bezier_polygon = bezier_polygon,
            orientation = orientation,
            source = draw_source,
            attributes = attributes,
            download_button = download_button,
            download_filename = download_filename,
            show_measurements = show_measurements,
            measurement_units = measurement_units,
            styling = list(
              point_color = point_color,
              line_color = line_color,
              fill_color = fill_color,
              fill_opacity = fill_opacity,
              active_color = active_color,
              vertex_radius = vertex_radius,
              line_width = line_width
            ),
            map = map$map_side
          )
        )
      )
    } else {
      # For regular proxies
      proxy_class <- if (inherits(map, "mapboxgl_proxy")) {
        "mapboxgl-proxy"
      } else {
        "maplibre-proxy"
      }
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_draw_control",
            provider = provider,
            modes = modes,
            terradraw = .mapgl_serialize_terradraw_options(options),
            position = position,
            options = mapbox_options,
            freehand = freehand,
            simplify_freehand = simplify_freehand,
            rectangle = rectangle,
            radius = radius,
            bezier = bezier,
            bezier_polygon = bezier_polygon,
            orientation = orientation,
            source = draw_source,
            attributes = attributes,
            download_button = download_button,
            download_filename = download_filename,
            show_measurements = show_measurements,
            measurement_units = measurement_units,
            styling = list(
              point_color = point_color,
              line_color = line_color,
              fill_color = fill_color,
              fill_opacity = fill_opacity,
              active_color = active_color,
              vertex_radius = vertex_radius,
              line_width = line_width
            )
          )
        )
      )
    }
  }

  map
}

#' Add a Terra Draw control to a map
#'
#' A convenience wrapper around [add_draw_control()] with
#' `provider = "terra-draw"`, exposing only the arguments that apply to the
#' Terra Draw engine. The two forms are equivalent; see [add_draw_control()]
#' for full details of the terra-draw provider's behavior, and
#' [terradraw_options()] for advanced configuration.
#'
#' @inheritParams add_draw_control
#' @param modes A character vector of drawing modes to expose as toolbar
#'   buttons: any of `"point"`, `"linestring"`, `"polygon"`, `"rectangle"`,
#'   `"circle"`, `"freehand"`, `"freehand-linestring"`, `"angled-rectangle"`,
#'   `"sector"`, `"sensor"`, `"curve"`, `"curve-linestring"`, and
#'   `"select"`. When `NULL` (the default), the control shows `"point"`,
#'   `"linestring"`, `"polygon"`, and `"select"`.
#' @param options An object created by [terradraw_options()] with advanced
#'   Terra Draw settings (snapping, select-mode editing flags, per-mode
#'   overrides).
#'
#' @return The modified map object with the draw control added.
#'
#' @export
#'
#' @examples
#' \dontrun{
#' library(mapgl)
#'
#' maplibre() |>
#'     add_terradraw_control()
#'
#' maplibre() |>
#'     add_terradraw_control(
#'         modes = c("polygon", "rectangle", "circle", "freehand", "select"),
#'         options = terradraw_options(snap_to_coordinates = TRUE),
#'         download_button = TRUE
#'     )
#' }
add_terradraw_control <- function(
  map,
  position = "top-left",
  modes = NULL,
  options = NULL,
  source = NULL,
  attributes = NULL,
  point_color = "#3bb2d0",
  line_color = "#3bb2d0",
  fill_color = "#3bb2d0",
  fill_opacity = 0.1,
  active_color = "#fbb03b",
  vertex_radius = 5,
  line_width = 2,
  download_button = FALSE,
  download_filename = "drawn-features",
  show_measurements = FALSE,
  measurement_units = "both",
  orientation = "vertical"
) {
  add_draw_control(
    map,
    position = position,
    provider = "terra-draw",
    modes = modes,
    options = options,
    source = source,
    attributes = attributes,
    point_color = point_color,
    line_color = line_color,
    fill_color = fill_color,
    fill_opacity = fill_opacity,
    active_color = active_color,
    vertex_radius = vertex_radius,
    line_width = line_width,
    download_button = download_button,
    download_filename = download_filename,
    show_measurements = show_measurements,
    measurement_units = measurement_units,
    orientation = orientation
  )
}

#' Define an editable draw attribute
#'
#' This helper creates one field definition for the `attributes` argument in
#' [add_draw_control()]. The field name comes from the name used in the
#' `attributes` list.
#'
#' @param type Input type for the editor. Supported values are `"text"`,
#'   `"textarea"`, `"select"`, `"number"`, and `"checkbox"`. `"numeric"` is an
#'   alias for `"number"`; `"logical"`, `"bool"`, and `"boolean"` are aliases
#'   for `"checkbox"`. If `NULL`, the type is inferred from `choices` or
#'   `default`.
#' @param label Optional label shown in the editor. Defaults to the field name.
#' @param choices Values for `"select"` fields. Names, if present, are used as
#'   labels and values are written to feature properties.
#' @param default Optional default value. Defaults are applied to newly drawn
#'   features only; existing feature properties are preserved.
#' @param required Logical; whether the browser should require a value before
#'   saving.
#' @param placeholder Optional placeholder for text, textarea, and number
#'   inputs.
#' @param min,max,step Optional numeric input constraints for `"number"` fields.
#'
#' @return A list suitable for one entry in `add_draw_control(attributes = )`.
#' @export
#'
#' @examples
#' draw_attribute("select", choices = c("candidate", "active", "rejected"))
#' draw_attribute("textarea", label = "Notes")
#' draw_attribute("numeric", min = 0, max = 1, step = 0.1, default = 1)
#'
#' \dontrun{
#' mapboxgl() |>
#'   add_draw_control(
#'     attributes = list(
#'       status = draw_attribute(
#'         "select",
#'         choices = c(Candidate = "candidate", Active = "active")
#'       ),
#'       notes = draw_attribute("textarea"),
#'       value = draw_attribute("numeric")
#'     )
#'   )
#' }
draw_attribute <- function(
  type = NULL,
  label = NULL,
  choices = NULL,
  default = NULL,
  required = FALSE,
  placeholder = NULL,
  min = NULL,
  max = NULL,
  step = NULL
) {
  list(
    type = type,
    label = label,
    choices = choices,
    default = default,
    required = required,
    placeholder = placeholder,
    min = min,
    max = max,
    step = step
  )
}

.mapgl_normalize_draw_attributes <- function(attributes) {
  if (is.null(attributes)) {
    return(NULL)
  }

  if (
    !is.list(attributes) ||
      length(attributes) == 0 ||
      is.null(names(attributes)) ||
      any(!nzchar(names(attributes)))
  ) {
    rlang::abort("`attributes` must be a named list of field definitions.")
  }

  lapply(names(attributes), function(field_name) {
    spec <- attributes[[field_name]]
    if (!is.list(spec) || is.data.frame(spec)) {
      spec <- if (length(spec) > 1) {
        list(type = "select", choices = spec)
      } else {
        list(type = spec)
      }
    }

    type <- spec$type %||% NULL
    if (is.null(type)) {
      type <- if (!is.null(spec$choices)) {
        "select"
      } else if (is.logical(spec$default %||% NULL)) {
        "checkbox"
      } else if (is.numeric(spec$default %||% NULL)) {
        "number"
      } else {
        "text"
      }
    }

    if (!is.character(type) || length(type) != 1) {
      rlang::abort(sprintf(
        "Attribute `%s` must have a single `type` value.",
        field_name
      ))
    }

    type <- tolower(type)
    type <- switch(
      type,
      numeric = "number",
      logical = "checkbox",
      bool = "checkbox",
      boolean = "checkbox",
      type
    )

    if (!type %in% c("text", "textarea", "select", "number", "checkbox")) {
      rlang::abort(sprintf(
        "Attribute `%s` has unsupported type `%s`.",
        field_name,
        type
      ))
    }

    choices <- spec$choices %||% NULL
    if (type == "select") {
      if (is.null(choices) || length(choices) == 0) {
        rlang::abort(sprintf(
          "Select attribute `%s` must define `choices`.",
          field_name
        ))
      }
      choice_names <- names(choices)
      choices <- lapply(seq_along(choices), function(i) {
        value <- choices[[i]]
        if (length(value) != 1 || is.list(value)) {
          rlang::abort(sprintf(
            "Choices for attribute `%s` must be scalar values.",
            field_name
          ))
        }
        label <- if (!is.null(choice_names) && nzchar(choice_names[[i]])) {
          choice_names[[i]]
        } else {
          as.character(value)
        }
        list(value = value, label = label)
      })
    } else {
      choices <- NULL
    }

    field <- list(
      name = field_name,
      type = type,
      label = spec$label %||% field_name,
      default = spec$default %||% NULL,
      choices = choices,
      required = isTRUE(spec$required),
      placeholder = spec$placeholder %||% NULL,
      min = spec$min %||% NULL,
      max = spec$max %||% NULL,
      step = spec$step %||% NULL
    )

    field[!vapply(field, is.null, logical(1))]
  })
}

# Valid Terra Draw toolbar modes (marker is excluded until its icon can be
# vendored or configured; Terra Draw's default marker image is remote)
.mapgl_terradraw_modes <- c(
  "point",
  "linestring",
  "polygon",
  "rectangle",
  "circle",
  "freehand",
  "freehand-linestring",
  "angled-rectangle",
  "sector",
  "sensor",
  "curve",
  "curve-linestring",
  "select"
)

# Property names Terra Draw reserves on drawn features; user attributes must
# not collide with them (updateFeatureProperties rejects reserved names)
.mapgl_terradraw_reserved_props <- c(
  "mode",
  "selected",
  "currentlyDrawing",
  "edited",
  "midPoint",
  "selectionPoint",
  "selectionPointFeatureId",
  "coordinatePoint",
  "snappingPoint",
  "closingPoint",
  "coordinatePointFeatureId",
  "coordinatePointIds",
  "provisionalCoordinateCount",
  "committedCoordinateCount",
  "marker",
  "radiusKilometers",
  "curveNodes",
  "curveGuidance",
  "curveGuidanceType"
)

# Validate the terra-draw provider call in add_draw_control() and return the
# resolved mode vector
.mapgl_validate_terradraw_call <- function(
  modes,
  options,
  mapbox_options,
  attributes,
  freehand,
  simplify_freehand,
  rectangle,
  radius,
  bezier,
  bezier_polygon
) {
  if (bezier || bezier_polygon) {
    rlang::abort(
      "Bezier drawing modes are not supported with `provider = \"terra-draw\"`."
    )
  }
  if (simplify_freehand) {
    rlang::abort(
      "`simplify_freehand` is not supported with `provider = \"terra-draw\"`."
    )
  }
  if (length(mapbox_options) > 0) {
    rlang::abort(
      c(
        "Additional arguments in `...` are mapbox-gl-draw options and are not supported with `provider = \"terra-draw\"`.",
        i = "Use `options = terradraw_options(...)` instead."
      )
    )
  }
  if (!is.null(options) && !inherits(options, "mapgl_terradraw_options")) {
    rlang::abort(
      "`options` must be created with `terradraw_options()` when `provider = \"terra-draw\"`."
    )
  }
  if (!is.null(attributes)) {
    reserved <- intersect(
      vapply(attributes, function(field) field$name, character(1)),
      .mapgl_terradraw_reserved_props
    )
    if (length(reserved) > 0) {
      rlang::abort(
        paste0(
          "Attribute name(s) reserved by Terra Draw: ",
          paste0("`", reserved, "`", collapse = ", "),
          ". Please rename these attributes."
        )
      )
    }
  }

  if (is.null(modes)) {
    return(c(
      "point",
      "linestring",
      "polygon",
      if (rectangle) "rectangle",
      if (radius) "circle",
      if (freehand) "freehand",
      "select"
    ))
  }

  if (freehand || rectangle || radius) {
    rlang::abort(
      "Supply either `modes` or the legacy `freehand`/`rectangle`/`radius` arguments, not both."
    )
  }
  if (!is.character(modes) || length(modes) == 0) {
    rlang::abort(
      "`modes` must be a character vector of Terra Draw mode names."
    )
  }
  invalid <- setdiff(modes, .mapgl_terradraw_modes)
  if (length(invalid) > 0) {
    rlang::abort(
      paste0(
        "Invalid Terra Draw mode(s): ",
        paste0("`", invalid, "`", collapse = ", "),
        ". Valid modes are: ",
        paste0("`", .mapgl_terradraw_modes, "`", collapse = ", "),
        "."
      )
    )
  }
  unique(modes)
}

# Drop NULL entries so the payload serializes cleanly; the class attribute is
# irrelevant to the JS side
.mapgl_serialize_terradraw_options <- function(options) {
  if (is.null(options)) {
    return(NULL)
  }
  out <- unclass(options)
  out[!vapply(out, is.null, logical(1))]
}

#' Configure the Terra Draw provider for the draw control
#'
#' This helper builds the `options` argument for
#' [add_draw_control()] with `provider = "terra-draw"`. All arguments are
#' optional; the defaults give a fully editable select mode without snapping.
#'
#' @param drag_features Logical, whether selected features can be moved by
#'   dragging. Default is `TRUE`.
#' @param rotate_features Logical, whether selected features can be rotated by
#'   holding Control+R while dragging the feature in select mode. This uses the
#'   Control key on macOS as well as Windows and Linux. Default is `FALSE`.
#' @param scale_features Logical, whether selected features can be scaled by
#'   holding Control+S while dragging the feature in select mode. This uses the
#'   Control key on macOS as well as Windows and Linux. Default is `FALSE`.
#' @param drag_vertices Logical, whether individual vertices of a selected
#'   feature can be dragged. Default is `TRUE`.
#' @param delete_vertices Logical, whether individual vertices of a selected
#'   feature can be deleted. Default is `TRUE`.
#' @param midpoints Logical, whether midpoints are shown between vertices so
#'   new vertices can be inserted. Default is `TRUE`. Ignored (treated as
#'   `FALSE`) when `resize` is set, as Terra Draw does not support both.
#' @param resize How selected features may be resized by dragging their
#'   selection points: one of `"center"`, `"opposite"`, `"center-fixed"`, or
#'   `"opposite-fixed"`. Default `NULL` disables resizing.
#' @param snap_to_coordinates Logical, whether drawing and editing snap to
#'   existing feature coordinates. Default is `FALSE`.
#' @param snap_to_lines Logical, whether drawing and editing snap to existing
#'   feature lines. Default is `FALSE`.
#' @param editable_while_drawing Logical, whether features can be edited
#'   (vertices dragged) while still being drawn, for the point, linestring,
#'   and polygon modes. Default is `FALSE`.
#' @param show_coordinate_points Logical, whether coordinate points are
#'   displayed on linestring and polygon features while drawing. Default is
#'   `FALSE`.
#' @param drag_interaction How rectangle and circle drawing works: one of
#'   `"click-move"` (click, move, click), `"click-drag"`, or
#'   `"click-move-or-drag"`. Default `NULL` uses the Terra Draw default.
#' @param pointer_distance Pointer tolerance in pixels for drawing
#'   interactions. Default `NULL` uses the Terra Draw default.
#' @param keep_mode_active Logical. By default (`FALSE`) the toolbar returns
#'   to the select tool after a shape is finished, matching the
#'   mapbox-gl-draw workflow; set to `TRUE` to stay in the active drawing
#'   mode instead.
#' @param modes Advanced escape hatch: a named list keyed by mode name whose
#'   entries are raw Terra Draw mode constructor options (in Terra Draw's own
#'   camelCase naming, e.g. `list(polygon = list(pointerDistance = 30))`).
#'   These are merged over what mapgl generates, with `styles` entries merged
#'   key by key. `modeName` overrides are not allowed.
#'
#' @details
#' Rotation and scaling use keyboard-modified feature dragging rather than
#' visible handles. First select a feature and ensure the map has keyboard
#' focus. Hold Control+R while dragging to rotate, or Control+S while dragging
#' to scale. Release the pointer to finish the transformation. The `resize`
#' option is separate and provides visible selection points that can be dragged
#' to resize a feature.
#'
#' @return A list of class `"mapgl_terradraw_options"` for use as the
#'   `options` argument of [add_draw_control()].
#'
#' @export
#'
#' @examples
#' \dontrun{
#' library(mapgl)
#'
#' maplibre() |>
#'     add_draw_control(
#'         provider = "terra-draw",
#'         options = terradraw_options(
#'             snap_to_coordinates = TRUE,
#'             rotate_features = TRUE,
#'             scale_features = TRUE
#'         )
#'     )
#' # In select mode, select a feature and hold Control+R or Control+S while
#' # dragging it to rotate or scale, respectively.
#' }
terradraw_options <- function(
  drag_features = TRUE,
  rotate_features = FALSE,
  scale_features = FALSE,
  drag_vertices = TRUE,
  delete_vertices = TRUE,
  midpoints = TRUE,
  resize = NULL,
  snap_to_coordinates = FALSE,
  snap_to_lines = FALSE,
  editable_while_drawing = FALSE,
  show_coordinate_points = FALSE,
  drag_interaction = NULL,
  pointer_distance = NULL,
  keep_mode_active = FALSE,
  modes = NULL
) {
  check_flag <- function(value, name) {
    if (!is.logical(value) || length(value) != 1 || is.na(value)) {
      rlang::abort(paste0("`", name, "` must be TRUE or FALSE."))
    }
  }
  check_flag(drag_features, "drag_features")
  check_flag(rotate_features, "rotate_features")
  check_flag(scale_features, "scale_features")
  check_flag(drag_vertices, "drag_vertices")
  check_flag(delete_vertices, "delete_vertices")
  check_flag(midpoints, "midpoints")
  check_flag(snap_to_coordinates, "snap_to_coordinates")
  check_flag(snap_to_lines, "snap_to_lines")
  check_flag(editable_while_drawing, "editable_while_drawing")
  check_flag(show_coordinate_points, "show_coordinate_points")
  check_flag(keep_mode_active, "keep_mode_active")

  if (!is.null(resize)) {
    resize <- match.arg(
      resize,
      c("center", "opposite", "center-fixed", "opposite-fixed")
    )
  }
  if (!is.null(drag_interaction)) {
    drag_interaction <- match.arg(
      drag_interaction,
      c("click-move", "click-drag", "click-move-or-drag")
    )
  }
  if (!is.null(pointer_distance)) {
    if (
      !is.numeric(pointer_distance) ||
        length(pointer_distance) != 1 ||
        is.na(pointer_distance) ||
        pointer_distance <= 0
    ) {
      rlang::abort("`pointer_distance` must be a single positive number.")
    }
  }
  if (!is.null(modes)) {
    if (
      !is.list(modes) ||
        is.null(names(modes)) ||
        any(names(modes) == "")
    ) {
      rlang::abort(
        "`modes` must be a named list keyed by Terra Draw mode name."
      )
    }
    invalid <- setdiff(names(modes), .mapgl_terradraw_modes)
    if (length(invalid) > 0) {
      rlang::abort(
        paste0(
          "Unknown Terra Draw mode(s) in `modes`: ",
          paste0("`", invalid, "`", collapse = ", "),
          "."
        )
      )
    }
    for (mode_name in names(modes)) {
      entry <- modes[[mode_name]]
      if (!is.list(entry)) {
        rlang::abort(
          paste0("`modes$", mode_name, "` must be a list of mode options.")
        )
      }
      if ("modeName" %in% names(entry)) {
        rlang::abort(
          "Overriding `modeName` is not allowed; it would break the toolbar's mode tracking."
        )
      }
    }
  }

  structure(
    list(
      drag_features = drag_features,
      rotate_features = rotate_features,
      scale_features = scale_features,
      drag_vertices = drag_vertices,
      delete_vertices = delete_vertices,
      midpoints = midpoints,
      resize = resize,
      snap_to_coordinates = snap_to_coordinates,
      snap_to_lines = snap_to_lines,
      editable_while_drawing = editable_while_drawing,
      show_coordinate_points = show_coordinate_points,
      drag_interaction = drag_interaction,
      pointer_distance = pointer_distance,
      keep_mode_active = keep_mode_active,
      modes = modes
    ),
    class = "mapgl_terradraw_options"
  )
}

#' Get drawn features from the map
#'
#' @param map A map object created by the `mapboxgl` or `maplibre` function, or
#'   a map proxy.
#'
#' @return An sf object containing the drawn features. Feature properties are
#'   preserved as columns and the CRS is EPSG:4326. If the drawn features do not
#'   include an `id` property, an integer `id` column is added. If no features are
#'   available, a 0-row sf object with an `id` column is returned.
#'
#' @details
#' In non-Shiny sessions, retrieval requires a map that was built by piping the
#' original widget object through `add_draw_control()`. Non-Shiny proxy updates
#' and compare widgets are not yet supported.
#'
#' With `add_draw_control(provider = "terra-draw")`, features include a `mode`
#' column recording which drawing tool created each feature (e.g. `"polygon"`,
#' `"circle"`, `"freehand"`).
#'
#' @export
#'
#' @examples
#' \dontrun{
#' # In a Shiny application
#' library(shiny)
#' library(mapgl)
#'
#' ui <- fluidPage(
#'     mapboxglOutput("map"),
#'     actionButton("get_features", "Get Drawn Features"),
#'     verbatimTextOutput("feature_output")
#' )
#'
#' server <- function(input, output, session) {
#'     output$map <- renderMapboxgl({
#'         mapboxgl(
#'             style = mapbox_style("streets"),
#'             center = c(-74.50, 40),
#'             zoom = 9
#'         ) |>
#'             add_draw_control()
#'     })
#'
#'     observeEvent(input$get_features, {
#'         drawn_features <- get_drawn_features(mapboxgl_proxy("map"))
#'         output$feature_output <- renderPrint({
#'             print(drawn_features)
#'         })
#'     })
#' }
#'
#' shinyApp(ui, server)
#' }
get_drawn_features <- function(map) {
  if (
    !shiny::is.reactive(map) &&
      !inherits(
        map,
        c("mapboxgl", "mapboxgl_proxy", "maplibregl", "maplibre_proxy")
      )
  ) {
    stop(
      "Invalid map object. Expected mapboxgl, mapboxgl_proxy, maplibre or maplibre_proxy object within a Shiny context."
    )
  }

  # If map is reactive (e.g., output$map in Shiny), evaluate it
  if (shiny::is.reactive(map)) {
    map <- map()
  }

  # Determine if we're in a Shiny session
  session <- shiny::getDefaultReactiveDomain()
  in_shiny <- shiny::isRunning() || !is.null(session)

  if (!in_shiny) {
    mapgl_id <- map$x$mapgl_id
    if (is.null(mapgl_id)) {
      rlang::abort(
        "Non-Shiny retrieval requires a map built with add_draw_control()."
      )
    }

    return(.mapgl_coerce_drawn_features(.mapgl_draw_sync_get(mapgl_id)))
  }

  # Get the session object
  if (is.null(session)) {
    rlang::abort("get_drawn_features() must be called from a Shiny session.")
  }

  if (inherits(map, "mapboxgl") || inherits(map, "maplibregl")) {
    # Initial map object in Shiny
    map_id <- map$elementId
    if (is.null(map_id)) {
      rlang::abort(
        "Use a map proxy, such as mapboxgl_proxy(), when retrieving drawn features from a Shiny output."
      )
    }
  } else if (
    inherits(map, "mapboxgl_proxy") || inherits(map, "maplibre_proxy")
  ) {
    # Proxy object
    map_id <- map$id
  } else {
    stop("Unexpected map object type.")
  }

  # Trim any module namespacing off to index the session proxy inputs
  map_drawn_id <- sub(
    pattern = session$ns(""),
    replacement = "",
    x = paste0(map_id, "_drawn_features")
  )

  .mapgl_coerce_drawn_features(
    .mapgl_shiny_input_value(session, map_drawn_id)
  )
}

#' Add features to an existing draw control
#'
#' This function adds features from an existing source to a draw control on a map.
#'
#' @param map A map object with a draw control already added
#' @param source Character string specifying a source ID to get features from
#' @param clear_existing Logical, whether to clear existing drawn features before adding new ones. Default is FALSE.
#'
#' @return The modified map object
#' @export
#'
#' @examples
#' \dontrun{
#' library(mapgl)
#' library(tigris)
#'
#' # Add features from an existing source
#' tx <- counties(state = "TX", cb = TRUE)
#' mapboxgl(bounds = tx) |>
#'   add_source(id = "tx", data = tx) |>
#'   add_draw_control() |>
#'   add_features_to_draw(source = "tx")
#'
#' # In a Shiny app
#' observeEvent(input$load_data, {
#'   mapboxgl_proxy("map") |>
#'     add_features_to_draw(
#'       source = "dynamic_data",
#'       clear_existing = TRUE
#'     )
#' })
#' }
add_features_to_draw <- function(map, source, clear_existing = FALSE) {
  # Validate source
  if (!is.character(source) || length(source) != 1) {
    rlang::abort("source must be a character string referencing a source ID")
  }

  # Prepare the data
  draw_data <- list(
    source = source,
    clear_existing = clear_existing
  )

  # Handle proxy vs initial map
  if (inherits(map, "mapboxgl_proxy") || inherits(map, "maplibre_proxy")) {
    if (
      inherits(map, "mapboxgl_compare_proxy") ||
        inherits(map, "maplibre_compare_proxy")
    ) {
      # For compare proxies
      proxy_class <- if (inherits(map, "mapboxgl_compare_proxy"))
        "mapboxgl-compare-proxy" else "maplibre-compare-proxy"
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_features_to_draw",
            data = draw_data,
            map = map$map_side
          )
        )
      )
    } else {
      # For regular proxies
      proxy_class <- if (inherits(map, "mapboxgl_proxy")) "mapboxgl-proxy" else
        "maplibre-proxy"
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_features_to_draw",
            data = draw_data
          )
        )
      )
    }
  } else {
    # For initial map, store in a queue
    if (is.null(map$x$draw_features_queue)) {
      map$x$draw_features_queue <- list()
    }
    map$x$draw_features_queue <- append(
      map$x$draw_features_queue,
      list(draw_data)
    )
  }

  return(map)
}

#' Clear all drawn features from a map
#'
#' This function removes all features that have been drawn using the draw control
#' on a Mapbox GL or MapLibre GL map in a Shiny application.
#'
#' @param map A proxy object created by the `mapboxgl_proxy` or `maplibre_proxy` functions.
#'
#' @return The modified map object with all drawn features cleared.
#' @export
#'
#' @examples
#' \dontrun{
#' # In a Shiny application
#' library(shiny)
#' library(mapgl)
#'
#' ui <- fluidPage(
#'     mapboxglOutput("map"),
#'     actionButton("clear_btn", "Clear Drawn Features")
#' )
#'
#' server <- function(input, output, session) {
#'     output$map <- renderMapboxgl({
#'         mapboxgl(
#'             style = mapbox_style("streets"),
#'             center = c(-74.50, 40),
#'             zoom = 9
#'         ) |>
#'             add_draw_control()
#'     })
#'
#'     observeEvent(input$clear_btn, {
#'         mapboxgl_proxy("map") |>
#'             clear_drawn_features()
#'     })
#' }
#'
#' shinyApp(ui, server)
#' }
clear_drawn_features <- function(map) {
  if (
    !any(
      inherits(map, "mapboxgl_proxy"),
      inherits(map, "maplibre_proxy")
    )
  ) {
    stop(
      "clear_drawn_features() can only be used with mapboxgl_proxy() or maplibre_proxy()"
    )
  }

  if (
    inherits(map, "mapboxgl_compare_proxy") ||
      inherits(map, "maplibre_compare_proxy")
  ) {
    # For compare proxies
    proxy_class <- if (inherits(map, "mapboxgl_compare_proxy"))
      "mapboxgl-compare-proxy" else "maplibre-compare-proxy"
    map$session$sendCustomMessage(
      proxy_class,
      list(
        id = map$id,
        message = list(
          type = "clear_drawn_features",
          map = map$map_side
        )
      )
    )
  } else {
    # For regular proxies
    proxy_class <- if (inherits(map, "mapboxgl_proxy")) "mapboxgl-proxy" else
      "maplibre-proxy"
    map$session$sendCustomMessage(
      proxy_class,
      list(
        id = map$id,
        message = list(type = "clear_drawn_features")
      )
    )
  }

  return(map)
}

#' Add a geocoder control to a map
#'
#' This function adds a search bar to a Mapbox GL or MapLibre GL map. By
#' default, the map flies to the selected location and a marker is added
#' there.
#'
#' On Mapbox maps, the control uses the Mapbox geocoder (Geocoding v5 API) by
#' default. Set `provider = "search_box"` for the
#' [Mapbox Search Box](https://docs.mapbox.com/mapbox-search-js/), which finds
#' points of interest (parks, landmarks, businesses) as well as addresses and
#' places. Search Box requests are billed per search session (typing until a
#' result is chosen).
#'
#' In a Shiny session, the chosen result is available at
#' `input$MAPID_geocoder`, where `MAPID` is the name of your map. It holds
#' `name`, `full_address`, `feature_type`, `longitude` and `latitude`, along
#' with the full GeoJSON feature in `result`.
#'
#' @param map A map object created by the `mapboxgl` or `maplibre` function.
#' @param position The position of the control. Can be one of "top-left", "top-right", "bottom-left", or "bottom-right". Default is "top-right".
#' @param placeholder A string to use as placeholder text for the search bar. Default is "Search".
#' @param collapsed Whether the control should be collapsed until hovered or clicked. Default is FALSE. Not available with the Mapbox Search Box.
#' @param provider The search provider. For Mapbox maps, either "mapbox" (the default) for the Mapbox geocoder or "search_box" for the Mapbox Search Box. For MapLibre maps, either "osm" for OpenStreetMap/Nominatim or "maptiler" for MapTiler geocoding; if NULL, MapLibre maps use "osm".
#' @param maptiler_api_key Your MapTiler API key (required when provider is "maptiler" for MapLibre maps). Can also be set with `MAPTILER_API_KEY` environment variable. Mapbox maps will always use the Mapbox API key set at the map level.
#' @param country For Mapbox maps, a character vector of ISO 3166 alpha-2 country codes to limit results to, e.g. `"us"`.
#' @param types For Mapbox maps, a character vector of feature types to return, e.g. `c("poi", "place", "locality", "address")`. If NULL (default), all types are returned.
#' @param proximity For Mapbox maps, where to bias results toward. `"map"` (default) favors results near the center of the current map view, `"ip"` favors results near the user's IP location, and a numeric `c(longitude, latitude)` or `list(longitude = , latitude = )` favors a fixed point. `NULL` or `FALSE` turns off the bias toward the map view; the Search Box API then biases toward the user's IP location on its own. With `provider = "mapbox"`, `"map"` follows the map view only when zoomed in past zoom 9.
#' @param marker For Mapbox maps, whether to add a marker at the selected result: TRUE (default), FALSE, or a list of marker options such as `list(color = "#d00")`.
#' @param fly_to For Mapbox maps, whether the map flies to the selected result. Default is TRUE.
#' @param ... Additional parameters to pass to the geocoder. With the Mapbox Search Box these are Search Box API options such as `language`, `limit`, `bbox` and `poi_category`.
#'
#' @details
#' On MapLibre maps, `country`, `types`, `proximity`, `marker` and `fly_to`
#' are passed to the geocoder as given, without the Mapbox handling.
#'
#' @return The modified map object with the geocoder control added.
#' @export
#'
#' @examples
#' \dontrun{
#' library(mapgl)
#'
#' mapboxgl() |>
#'     add_geocoder_control(position = "top-left", placeholder = "Enter an address")
#'
#' # Points of interest and towns in the US near the map view, without a marker
#' mapboxgl(center = c(-79.67, 41.63), zoom = 9) |>
#'     add_geocoder_control(
#'         provider = "search_box",
#'         country = "us",
#'         types = c("poi", "place", "locality"),
#'         marker = FALSE
#'     )
#'
#' maplibre() |>
#'     add_geocoder_control(position = "top-right", placeholder = "Search location")
#'
#' # Using MapTiler geocoder
#' maplibre() |>
#'     add_geocoder_control(provider = "maptiler", maptiler_api_key = "YOUR_API_KEY")
#' }
add_geocoder_control <- function(
  map,
  position = "top-right",
  placeholder = "Search",
  collapsed = FALSE,
  provider = NULL,
  maptiler_api_key = NULL,
  country = NULL,
  types = NULL,
  proximity = "map",
  marker = TRUE,
  fly_to = TRUE,
  ...
) {
  is_mapbox <- inherits(
    map,
    c("mapboxgl", "mapboxgl_proxy", "mapboxgl_compare_proxy")
  )

  if (is_mapbox) {
    if (is.null(provider)) {
      provider <- "mapbox"
    }
    if (!provider %in% c("search_box", "mapbox")) {
      rlang::abort(
        "For Mapbox maps, `provider` must be either 'search_box' or 'mapbox'. 'osm' and 'maptiler' are for MapLibre maps."
      )
    }
    if (isTRUE(collapsed) && provider == "search_box") {
      rlang::warn(
        "The Mapbox Search Box has no collapsed mode, so `collapsed` is ignored."
      )
    }

    geocoder_options <- list(
      position = position,
      placeholder = placeholder,
      collapsed = collapsed,
      provider = provider,
      country = .geocoder_comma_list(country, "country", lower = TRUE),
      types = .geocoder_comma_list(types, "types"),
      proximity = .geocoder_proximity(proximity),
      marker = .geocoder_marker(marker),
      fly_to = .geocoder_flag(fly_to, "fly_to"),
      ...
    )
  } else {
    # Set default provider for MapLibre if NULL
    if (
      is.null(provider) &&
        (inherits(map, "maplibre") ||
          inherits(map, "maplibre_proxy") ||
          inherits(map, "maplibre_compare_proxy"))
    ) {
      provider <- "osm"
    }

    # Validate provider parameter for MapLibre
    if (!is.null(provider) && !provider %in% c("osm", "maptiler")) {
      rlang::abort(
        "For MapLibre maps, `provider` must be either 'osm' or 'maptiler'. 'search_box' and 'mapbox' are for Mapbox maps."
      )
    }

    # Handle MapTiler API key
    if (!is.null(provider) && provider == "maptiler") {
      if (is.null(maptiler_api_key)) {
        if (Sys.getenv("MAPTILER_API_KEY") == "") {
          rlang::abort(
            "A MapTiler API key is required for the MapTiler geocoder. Get one at https://www.maptiler.com, then supply it here or set it in your .Renviron file with 'MAPTILER_API_KEY'='YOUR_KEY_HERE'."
          )
        }
        maptiler_api_key <- Sys.getenv("MAPTILER_API_KEY")
      }
    }

    # The MapLibre geocoders take some of the same option names, which users
    # have passed through `...`; keep passing any that are given, unchanged
    supplied <- list()
    if (!missing(country)) supplied$country <- country
    if (!missing(types)) supplied$types <- types
    if (!missing(proximity)) supplied$proximity <- proximity
    if (!missing(marker)) supplied$marker <- marker
    if (!missing(fly_to)) supplied$fly_to <- fly_to

    geocoder_options <- c(
      list(
        position = position,
        placeholder = placeholder,
        collapsed = collapsed,
        provider = provider,
        api_key = maptiler_api_key
      ),
      supplied,
      list(...)
    )
  }

  if (
    inherits(map, "mapboxgl_proxy") ||
      inherits(map, "maplibre_proxy")
  ) {
    if (
      inherits(map, "mapboxgl_compare_proxy") ||
        inherits(map, "maplibre_compare_proxy")
    ) {
      # For compare proxies
      proxy_class <- if (inherits(map, "mapboxgl_compare_proxy"))
        "mapboxgl-compare-proxy" else "maplibre-compare-proxy"
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_geocoder_control",
            options = geocoder_options,
            map = map$map_side
          )
        )
      )
    } else {
      # For regular proxies
      proxy_class <- if (inherits(map, "mapboxgl_proxy")) {
        "mapboxgl-proxy"
      } else {
        "maplibre-proxy"
      }
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_geocoder_control",
            options = geocoder_options
          )
        )
      )
    }
  } else {
    map$x$geocoder_control <- geocoder_options
  }

  return(map)
}

# Collapse a character vector to the comma-separated form the Mapbox search
# APIs take; NULL stays NULL
.geocoder_comma_list <- function(x, arg, lower = FALSE) {
  if (is.null(x)) {
    return(NULL)
  }
  if (!is.character(x) || length(x) == 0 || anyNA(x)) {
    rlang::abort(paste0("`", arg, "` must be a character vector."))
  }
  x <- trimws(unlist(strsplit(x, ",", fixed = TRUE)))
  x <- x[nzchar(x)]
  if (lower) {
    x <- tolower(x)
  }
  paste(x, collapse = ",")
}

# "map" and "ip" pass through, a fixed point becomes c(lng, lat), and NULL or
# FALSE become "none" so the browser can tell it apart from the default
.geocoder_proximity <- function(proximity) {
  if (is.null(proximity) || isFALSE(proximity)) {
    return("none")
  }
  # the mapbox-gl-geocoder form, which users have passed through `...`
  if (
    is.list(proximity) && all(c("longitude", "latitude") %in% names(proximity))
  ) {
    proximity <- suppressWarnings(as.numeric(c(
      proximity$longitude,
      proximity$latitude
    )))
  }
  if (is.character(proximity) && length(proximity) == 1) {
    if (proximity %in% c("map", "ip")) {
      return(proximity)
    }
  } else if (
    is.numeric(proximity) &&
      length(proximity) == 2 &&
      all(is.finite(proximity)) &&
      abs(proximity[1]) <= 180 &&
      abs(proximity[2]) <= 90
  ) {
    return(as.numeric(proximity))
  }
  rlang::abort(
    "`proximity` must be \"map\", \"ip\", a numeric c(longitude, latitude), list(longitude = , latitude = ), or NULL."
  )
}

# TRUE, FALSE, or a named list of marker options such as list(color = "#d00")
.geocoder_marker <- function(marker) {
  if (is.list(marker) && (length(marker) == 0 || !is.null(names(marker)))) {
    return(marker)
  }
  if (!is.logical(marker) || length(marker) != 1 || is.na(marker)) {
    rlang::abort(
      "`marker` must be TRUE, FALSE, or a list of marker options."
    )
  }
  marker
}

.geocoder_flag <- function(x, arg) {
  if (!is.logical(x) || length(x) != 1 || is.na(x)) {
    rlang::abort(paste0("`", arg, "` must be TRUE or FALSE."))
  }
  x
}

#' Add a reset control to a map
#'
#' This function adds a reset control to a Mapbox GL or MapLibre GL map.
#' The reset control allows users to return to the original zoom level and center.
#'
#' @param map A map object created by the `mapboxgl` or `maplibre` functions.
#' @param position The position of the control. Can be one of "top-left", "top-right", "bottom-left", or "bottom-right". Default is "top-right".
#' @param animate Whether or not to animate the transition to the original map view; defaults to `TRUE`.  If `FALSE`, the view will "jump" to the original view with no transition.
#' @param duration The length of the transition from the current view to the original view, specified in milliseconds.  This argument only works with `animate` is `TRUE`.
#'
#' @return The modified map object with the reset control added.
#' @export
#'
#' @examples
#' \dontrun{
#' library(mapgl)
#'
#' mapboxgl() |>
#'     add_reset_control(position = "top-left")
#' }
add_reset_control <- function(
  map,
  position = "top-right",
  animate = TRUE,
  duration = NULL
) {
  reset_control <- list(position = position, animate = animate)

  if (!is.null(duration)) {
    if (!animate) {
      rlang::warn("duration is ignored when `animate` is `FALSE`.")
    }
    reset_control$duration <- duration
  }

  if (
    inherits(map, "mapboxgl_proxy") ||
      inherits(map, "maplibre_proxy")
  ) {
    if (
      inherits(map, "mapboxgl_compare_proxy") ||
        inherits(map, "maplibre_compare_proxy")
    ) {
      # For compare proxies
      proxy_class <- if (inherits(map, "mapboxgl_compare_proxy"))
        "mapboxgl-compare-proxy" else "maplibre-compare-proxy"
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_reset_control",
            options = reset_control,
            map = map$map_side
          )
        )
      )
    } else {
      # For regular proxies
      proxy_class <- if (inherits(map, "mapboxgl_proxy")) {
        "mapboxgl-proxy"
      } else {
        "maplibre-proxy"
      }
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(type = "add_reset_control", options = reset_control)
        )
      )
    }
  } else {
    map$x$reset_control <- reset_control
  }

  return(map)
}

#' Add a geolocate control to a map
#'
#' This function adds a Geolocate control to a Mapbox GL or MapLibre GL map.
#' The geolocate control allows users to track their current location on the map.
#'
#' @param map A map object created by the `mapboxgl` or `maplibre` functions.
#' @param position The position of the control. Can be one of "top-left", "top-right",
#'   "bottom-left", or "bottom-right". Default is "top-right".
#' @param track_user Whether to actively track the user's location. If TRUE, the map will
#'   continuously update as the user moves. Default is FALSE.
#' @param show_accuracy_circle Whether to show a circle indicating the accuracy of the
#'   location. Default is TRUE.
#' @param show_user_location Whether to show a dot at the user's location. Default is TRUE.
#' @param show_user_heading Whether to show an arrow indicating the device's heading when
#'   tracking location. Only works when track_user is TRUE. Default is FALSE.
#' @param fit_bounds_options A list of options for fitting bounds when panning to the
#'   user's location. Default maxZoom is 15.
#' @param position_options A list of Geolocation API position options. Default has
#'   enableHighAccuracy=FALSE and timeout=6000.
#'
#' @return The modified map object with the geolocate control added.
#' @export
#'
#' @examples
#' \dontrun{
#' library(mapgl)
#'
#' mapboxgl() |>
#'     add_geolocate_control(
#'         position = "top-right",
#'         track_user = TRUE,
#'         show_user_heading = TRUE
#'     )
#' }
add_geolocate_control <- function(
  map,
  position = "top-right",
  track_user = FALSE,
  show_accuracy_circle = TRUE,
  show_user_location = TRUE,
  show_user_heading = FALSE,
  fit_bounds_options = list(maxZoom = 15),
  position_options = list(
    enableHighAccuracy = FALSE,
    timeout = 6000
  )
) {
  geolocate_control <- list(
    position = position,
    trackUserLocation = track_user,
    showAccuracyCircle = show_accuracy_circle,
    showUserLocation = show_user_location,
    showUserHeading = show_user_heading,
    fitBoundsOptions = fit_bounds_options,
    positionOptions = position_options
  )

  if (
    inherits(map, "mapboxgl_proxy") ||
      inherits(map, "maplibre_proxy")
  ) {
    if (
      inherits(map, "mapboxgl_compare_proxy") ||
        inherits(map, "maplibre_compare_proxy")
    ) {
      # For compare proxies
      proxy_class <- if (inherits(map, "mapboxgl_compare_proxy"))
        "mapboxgl-compare-proxy" else "maplibre-compare-proxy"
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_geolocate_control",
            options = geolocate_control,
            map = map$map_side
          )
        )
      )
    } else {
      # For regular proxies
      proxy_class <- if (inherits(map, "mapboxgl_proxy")) {
        "mapboxgl-proxy"
      } else {
        "maplibre-proxy"
      }
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_geolocate_control",
            options = geolocate_control
          )
        )
      )
    }
  } else {
    if (is.null(map$x$geolocate_control)) {
      map$x$geolocate_control <- list()
    }
    map$x$geolocate_control <- geolocate_control
  }

  return(map)
}

#' Add a globe control to a map
#'
#' This function adds a globe control to a MapLibre GL map that allows toggling
#' between "mercator" and "globe" projections with a single click.
#'
#' @param map A map object created by the `maplibre` function.
#' @param position The position of the control. Can be one of "top-left", "top-right",
#'   "bottom-left", or "bottom-right". Default is "top-right".
#'
#' @return The modified map object with the globe control added.
#' @export
#'
#' @examples
#' \dontrun{
#' library(mapgl)
#'
#' maplibre() |>
#'     add_globe_control(position = "top-right")
#' }
add_globe_control <- function(map, position = "top-right") {
  globe_control <- list(
    position = position
  )

  if (inherits(map, "mapboxgl") || inherits(map, "mapboxgl_proxy")) {
    warning(
      "The globe control is only available for MapLibre maps, not Mapbox GL maps."
    )
    return(map)
  }

  if (inherits(map, "maplibre_proxy")) {
    if (inherits(map, "maplibre_compare_proxy")) {
      # For compare proxies
      map$session$sendCustomMessage(
        "maplibre-compare-proxy",
        list(
          id = map$id,
          message = list(
            type = "add_globe_control",
            position = position,
            map = map$map_side
          )
        )
      )
    } else {
      # For regular proxies
      map$session$sendCustomMessage(
        "maplibre-proxy",
        list(
          id = map$id,
          message = list(
            type = "add_globe_control",
            position = position
          )
        )
      )
    }
  } else {
    if (is.null(map$x$globe_control)) {
      map$x$globe_control <- list()
    }
    map$x$globe_control <- globe_control
  }

  return(map)
}

#' Add a custom control to a map
#'
#' This function adds a custom control to a Mapbox GL or MapLibre GL map.
#' It allows you to create custom HTML element controls and add them to the map.
#'
#' @param map A map object created by the `mapboxgl` or `maplibre` functions.
#' @param html Character string containing the HTML content for the control.
#' @param position The position of the control. Can be one of "top-left", "top-right",
#'   "bottom-left", or "bottom-right". Default is "top-right".
#' @param className Optional CSS class name for the control container.
#' @param id Optional unique identifier for the control. If not provided, defaults to "custom".
#'   This ID can be used with `clear_controls()` to selectively remove this specific control.
#' @param ... Additional arguments passed to the JavaScript side.
#'
#' @return The modified map object with the custom control added.
#' @export
#'
#' @examples
#' \dontrun{
#' library(mapgl)
#'
#' # Basic custom control
#' maplibre() |>
#'   add_control(
#'     html = "<div style='background-color: white; padding: 5px;'>
#'              <p>Custom HTML</p>
#'              <img src='path/to/image.png' alt='image'/>
#'             </div>",
#'     position = "top-left"
#'   )
#'
#' # Custom control with specific ID for selective removal
#' maplibre() |>
#'   add_control(
#'     html = "<div style='background: blue; color: white; padding: 10px;'>
#'              My Control
#'             </div>",
#'     position = "top-right",
#'     id = "my_custom_control"
#'   )
#'
#' # Later, remove only this specific control
#' maplibre_proxy("map") |>
#'   clear_controls("my_custom_control")
#' }
add_control <- function(
  map,
  html,
  position = "top-right",
  className = NULL,
  id = NULL,
  ...
) {
  # Set control ID - user-provided or default to "custom"
  control_id <- if (!is.null(id)) {
    id
  } else {
    "custom"
  }

  # Create options list
  control_options <- list(
    html = html,
    position = position
  )

  # Add className if provided
  if (!is.null(className)) {
    control_options$className <- className
  }

  # Add any additional parameters
  control_options <- c(control_options, list(...))

  if (inherits(map, "mapboxgl_proxy") || inherits(map, "maplibre_proxy")) {
    if (
      inherits(map, "mapboxgl_compare_proxy") ||
        inherits(map, "maplibre_compare_proxy")
    ) {
      # For compare proxies
      proxy_class <- if (inherits(map, "mapboxgl_compare_proxy"))
        "mapboxgl-compare-proxy" else "maplibre-compare-proxy"
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_custom_control",
            control_id = control_id,
            options = control_options,
            map = map$map_side
          )
        )
      )
    } else {
      # For regular proxies
      proxy_class <- if (inherits(map, "mapboxgl_proxy")) {
        "mapboxgl-proxy"
      } else {
        "maplibre-proxy"
      }
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_custom_control",
            control_id = control_id,
            options = control_options
          )
        )
      )
    }
  } else {
    # For initial map creation
    if (is.null(map$x$custom_controls)) {
      map$x$custom_controls <- list()
    }

    map$x$custom_controls[[control_id]] <- control_options
  }

  return(map)
}

#' Add a screenshot control to a map
#'
#' This function adds a screenshot control to a Mapbox GL or MapLibre GL map.
#' The screenshot control allows users to capture the map along with legends
#' and attribution as a PNG image download.
#'
#' @param map A map object created by the `mapboxgl` or `maplibre` functions.
#' @param position The position of the control. Can be one of "top-left",
#'   "top-right", "bottom-left", or "bottom-right". Default is "top-right".
#' @param filename The base filename for the downloaded image (without extension).
#'   Default is "map-screenshot".
#' @param include_legend Logical, whether to include legends in the screenshot.
#'   Default is TRUE.
#' @param hide_controls Logical, whether to hide interactive controls (navigation,
#'   fullscreen, etc.) during screenshot capture. Default is TRUE.
#' @param include_scale_bar Logical, whether to keep the scale bar visible in
#'   the screenshot when `hide_controls = TRUE`. Default is TRUE. The scale
#'   bar is the only interactive control that renders correctly and provides
#'   useful context in static images.
#' @param basemap_color Character string or `NULL`. If specified, basemap tiles
#'   are removed from the screenshot and replaced with this background color
#'   (e.g., `"white"`, `"lightgrey"`, `"#f0f0f0"`). Use `"transparent"` for
#'   no background. Default `NULL` (keep basemap).
#' @param image_scale Numeric, the scale factor for the output image resolution.
#'   Default is 1. Higher values (2 or 3) produce sharper text and legend
#'   elements but increase file size. Scale 2 produces 4x larger files,
#'   scale 3 produces 9x larger files.
#' @param button_title The tooltip title for the button.
#'   Default is "Capture screenshot".
#'
#' @return The modified map object with the screenshot control added.
#' @export
#'
#' @details
#' The screenshot is captured using html2canvas, which renders the map container
#' including legends and attribution. Attribution is always included in screenshots
#' to comply with map provider terms of service.
#'
#' Most interactive controls (navigation, fullscreen, etc.) do not render correctly
#' in screenshots due to SVG rendering limitations and will appear as blank boxes.
#' The scale bar is an exception and renders correctly, which is why it is
#' preserved by default via `include_scale_bar = TRUE`.
#'
#' @examples
#' \dontrun{
#' library(mapgl)
#'
#' # Basic usage
#' maplibre(style = carto_style("positron")) |>
#'   add_screenshot_control()
#'
#' # With scale control (recommended for screenshots)
#' maplibre() |>
#'   add_scale_control(position = "bottom-left") |>
#'   add_screenshot_control()
#'
#' # With custom filename
#' maplibre() |>
#'   add_fill_layer(
#'     id = "counties",
#'     source = list(type = "geojson", data = counties_sf)
#'   ) |>
#'   add_legend("Median Income", values = c("Low", "High")) |>
#'   add_screenshot_control(
#'     filename = "county-map",
#'     position = "top-left"
#'   )
#'
#' # Exclude legend from screenshot
#' maplibre() |>
#'   add_screenshot_control(include_legend = FALSE)
#' }
add_screenshot_control <- function(
  map,
  position = "top-right",
  filename = "map-screenshot",
  include_legend = TRUE,
  hide_controls = TRUE,
  include_scale_bar = TRUE,
  basemap_color = NULL,
  image_scale = 1,
  button_title = "Capture screenshot"
) {
  screenshot_control <- list(
    position = position,
    filename = filename,
    include_legend = include_legend,
    hide_controls = hide_controls,
    include_scale_bar = include_scale_bar,
    image_scale = image_scale,
    button_title = button_title
  )
  if (!is.null(basemap_color)) {
    screenshot_control$basemap_color <- basemap_color
  }

  if (
    inherits(map, "mapboxgl_proxy") ||
      inherits(map, "maplibre_proxy")
  ) {
    if (
      inherits(map, "mapboxgl_compare_proxy") ||
        inherits(map, "maplibre_compare_proxy")
    ) {
      proxy_class <- if (inherits(map, "mapboxgl_compare_proxy")) {
        "mapboxgl-compare-proxy"
      } else {
        "maplibre-compare-proxy"
      }
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_screenshot_control",
            options = screenshot_control,
            map = map$map_side
          )
        )
      )
    } else {
      proxy_class <- if (inherits(map, "mapboxgl_proxy")) {
        "mapboxgl-proxy"
      } else {
        "maplibre-proxy"
      }
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = list(
            type = "add_screenshot_control",
            options = screenshot_control
          )
        )
      )
    }
  } else {
    map$x$screenshot_control <- screenshot_control
  }

  return(map)
}
