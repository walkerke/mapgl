# Helper function to wrap a single value in "literal" if it's a vector
# Arrays in expressions must be wrapped as ["literal", [...]] to be interpreted correctly
wrap_in_literal <- function(x) {
  if (is.null(x)) {
    return(x)
  }

  # If it's already a list starting with "literal", return as-is
  if (is.list(x) && length(x) >= 1 && identical(x[[1]], "literal")) {
    return(x)
  }

  # If it's a vector with length > 1 (and not a list), wrap in literal
  if (!is.list(x) && length(x) > 1) {
    return(list("literal", x))
  }

  # Single values and other lists pass through unchanged
  x
}

normalize_color_ramps <- function(color_ramps, selected_ramp = NULL, n = NULL) {
  if (is.null(color_ramps)) {
    return(NULL)
  }

  if (!is.list(color_ramps) || length(color_ramps) == 0) {
    rlang::abort("color_ramps must be a non-empty list of color vectors.")
  }

  ramp_names <- names(color_ramps)
  generated_names <- paste("Ramp", seq_along(color_ramps))
  if (is.null(ramp_names)) {
    ramp_names <- generated_names
  } else {
    ramp_names[ramp_names == ""] <- generated_names[ramp_names == ""]
  }

  normalized <- lapply(color_ramps, function(ramp) {
    if (!is.character(ramp) || length(ramp) < 2) {
      rlang::abort("Each color ramp must be a character vector with at least two colors.")
    }
    ramp <- trim_hex_colors(ramp)
    if (!is.null(n) && length(ramp) != n) {
      ramp <- grDevices::colorRampPalette(ramp)(n)
    }
    ramp
  })

  names(normalized) <- ramp_names

  if (is.null(selected_ramp)) {
    selected_ramp <- names(normalized)[1]
  } else if (is.numeric(selected_ramp) && length(selected_ramp) == 1) {
    if (selected_ramp < 1 || selected_ramp > length(normalized) || selected_ramp != as.integer(selected_ramp)) {
      rlang::abort("selected_ramp must be a valid ramp name or index.")
    }
    selected_ramp <- names(normalized)[[selected_ramp]]
  } else if (!is.character(selected_ramp) || length(selected_ramp) != 1 || !selected_ramp %in% names(normalized)) {
    rlang::abort(paste0(
      "selected_ramp must be one of: ",
      paste(names(normalized), collapse = ", ")
    ))
  }

  attr(normalized, "selected_ramp") <- selected_ramp
  normalized
}

mapgl_validate_color_vector <- function(colors, arg = "`colors`") {
  if (!is.character(colors) || length(colors) < 2) {
    rlang::abort(paste0(
      arg,
      " must be a character vector with at least two CSS colors."
    ))
  }

  if (anyNA(colors) || any(!nzchar(trimws(colors)))) {
    rlang::abort(paste0(arg, " must not contain missing or empty values."))
  }

  valid <- vapply(colors, mapgl_is_css_color, logical(1))
  if (!all(valid)) {
    rlang::abort(paste0(
      arg,
      " contains invalid CSS color",
      if (sum(!valid) == 1) "" else "s",
      ": ",
      paste(utils::head(colors[!valid], 5), collapse = ", "),
      if (sum(!valid) > 5) ", ..." else ""
    ))
  }

  colors
}

mapgl_is_css_color <- function(color) {
  color <- trimws(color)

  if (grepl(
    "^#(?:[0-9A-Fa-f]{3}|[0-9A-Fa-f]{4}|[0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$",
    color,
    perl = TRUE
  )) {
    return(TRUE)
  }

  if (mapgl_is_rgb_css_color(color)) {
    return(TRUE)
  }

  !inherits(
    try(grDevices::col2rgb(color, alpha = TRUE), silent = TRUE),
    "try-error"
  )
}

mapgl_is_rgb_css_color <- function(color) {
  parsed <- mapgl_parse_rgb_css_color(color)
  !is.null(parsed)
}

mapgl_parse_rgb_css_color <- function(color) {
  match <- regexec(
    "^(rgba?)\\((.*)\\)$",
    trimws(color),
    ignore.case = TRUE,
    perl = TRUE
  )
  parts <- regmatches(trimws(color), match)[[1]]
  if (length(parts) != 3) {
    return(NULL)
  }

  fun <- tolower(parts[[2]])
  values <- trimws(strsplit(parts[[3]], ",", fixed = TRUE)[[1]])
  expected_length <- if (fun == "rgb") 3 else 4
  if (length(values) != expected_length) {
    return(NULL)
  }

  channels <- vapply(values[1:3], mapgl_parse_css_channel, numeric(1))
  if (anyNA(channels)) {
    return(NULL)
  }

  alpha <- 1
  if (fun == "rgba") {
    alpha <- mapgl_parse_css_alpha(values[[4]])
    if (is.na(alpha)) {
      return(NULL)
    }
  }

  c(channels, alpha)
}

mapgl_parse_css_channel <- function(value) {
  if (!grepl("^[-+]?(?:\\d+\\.?\\d*|\\.\\d+)%?$", value, perl = TRUE)) {
    return(NA_real_)
  }

  is_percent <- grepl("%$", value)
  parsed <- as.numeric(sub("%$", "", value))
  if (!is.finite(parsed)) {
    return(NA_real_)
  }

  if (is_percent) {
    if (parsed < 0 || parsed > 100) {
      return(NA_real_)
    }
    parsed * 255 / 100
  } else {
    if (parsed < 0 || parsed > 255) {
      return(NA_real_)
    }
    parsed
  }
}

mapgl_parse_css_alpha <- function(value) {
  if (!grepl("^[-+]?(?:\\d+\\.?\\d*|\\.\\d+)%?$", value, perl = TRUE)) {
    return(NA_real_)
  }

  is_percent <- grepl("%$", value)
  parsed <- as.numeric(sub("%$", "", value))
  if (!is.finite(parsed)) {
    return(NA_real_)
  }

  if (is_percent) {
    if (parsed < 0 || parsed > 100) {
      return(NA_real_)
    }
    parsed / 100
  } else {
    if (parsed < 0 || parsed > 1) {
      return(NA_real_)
    }
    parsed
  }
}

#' Create an interpolation expression
#'
#' This function generates an interpolation expression that can be used to style your data.
#'
#' @param column The name of the column to use for the interpolation. If specified, `property` should be NULL.
#' @param property The name of the property to use for the interpolation. If specified, `column` should be NULL.
#' @param type The interpolation type. Can be one of `"linear"`, `list("exponential", base)` where `base` specifies the rate at which the output increases, or `list("cubic-bezier", x1, y1, x2, y2)` where you define a cubic bezier curve with control points.
#' @param values A numeric vector of values at which stops occur.
#' @param stops A vector of corresponding stops (colors, sizes, etc.) for the interpolation.
#' @param na_color The color to use for missing values.  Mapbox GL JS defaults to black if this is not supplied.
#'
#' @return A list representing the interpolation expression.
#' @export
#'
#' @examples
#' interpolate(
#'     column = "estimate",
#'     type = "linear",
#'     values = c(1000, 200000),
#'     stops = c("#eff3ff", "#08519c")
#' )
interpolate <- function(
  column = NULL,
  property = NULL,
  type = "linear",
  values,
  stops,
  na_color = NULL
) {
  if (length(values) != length(stops)) {
    rlang::abort("`values` and `stops` must have the same length.")
  }

  stops <- trim_hex_colors(stops)

  if (!is.null(column)) {
    to_map <- list("get", column)
  } else if (!is.null(property)) {
    to_map <- list(property)
  } else {
    rlang::abort("You must specify a column or property, but not both.")
  }

  if (length(type) == 1 && !is.list(type)) {
    type <- list(type)
  }

  expr <- list("interpolate", type, to_map)
  for (i in seq_along(values)) {
    expr <- c(expr, list(values[i]), list(stops[i]))
  }

  if (!is.null(na_color)) {
    na_color <- trim_hex_colors(na_color)

    expr_with_na <- list("case", list("==", to_map, NULL), na_color, expr)

    expr_with_na
  } else {
    expr
  }
}

#' Create a match expression
#'
#' This function generates a match expression that can be used to style your data.
#'
#' @param column The name of the column to use for the match expression. If specified, `property` should be NULL.
#' @param property The name of the property to use for the match expression. If specified, `column` should be NULL.
#' @param values A vector of values to match against.
#' @param stops A vector of corresponding stops (colors, etc.) for the matched values.
#' @param default A default value to use if no matches are found.
#'
#' @return A list representing the match expression.
#' @export
#'
#' @examples
#' match_expr(
#'     column = "category",
#'     values = c("A", "B", "C"),
#'     stops = c("#ff0000", "#00ff00", "#0000ff"),
#'     default = "#cccccc"
#' )
match_expr <- function(
  column = NULL,
  property = NULL,
  values,
  stops,
  default = "#cccccc"
) {
  if (length(values) != length(stops)) {
    rlang::abort("`values` and `stops` must have the same length.")
  }

  # Factors would serialize as integer codes; GeoJSON has their labels.
  if (is.factor(values)) {
    values <- as.character(values)
  }

  # A missing value serializes as a null branch label, which makes the whole
  # expression invalid and the layer fail to render.
  missing <- is.na(values)
  if (any(missing)) {
    if (all(missing)) {
      rlang::abort("`values` must contain at least one non-missing value.")
    }
    values <- values[!missing]
    stops <- stops[!missing]
    rlang::inform(
      "Dropped `NA` from `values`; features with missing values use `default`."
    )
  }

  stops <- trim_hex_colors(stops)
  default <- trim_hex_colors(default)

  if (!is.null(column)) {
    to_map <- list("get", column)
  } else if (!is.null(property)) {
    to_map <- list(property)
  } else {
    rlang::abort("You must specify a column or property, but not both.")
  }

  # c() below strips the Date/POSIXct class, which would serialize dates as
  # numbers. geojsonsf writes them to GeoJSON with as.character(), so match
  # on the same strings.
  if (inherits(values, c("Date", "POSIXt"))) {
    values <- as.character(values)
  }

  expr <- list("match", to_map)
  for (i in seq_along(values)) {
    # Get stop value - use [[ for lists, [ for vectors
    stop_val <- if (is.list(stops)) stops[[i]] else stops[i]
    # Wrap vectors in "literal" for array values (e.g., offsets)
    stop_val <- wrap_in_literal(stop_val)
    # Use list() wrapper for list values to prevent flattening
    if (is.list(stop_val)) {
      expr <- c(expr, values[i], list(stop_val))
    } else {
      expr <- c(expr, values[i], stop_val)
    }
  }

  if (!is.null(default)) {
    default <- wrap_in_literal(default)
    # Use list() wrapper for list values to prevent flattening
    if (is.list(default)) {
      expr <- c(expr, list(default))
    } else {
      expr <- c(expr, default)
    }
  }

  expr
}

#' Create a step expression
#'
#' This function generates a step expression that can be used in your styles.
#'
#' @param column The name of the column to use for the step expression. If specified, `property` should be NULL.
#' @param property The name of the property to use for the step expression. If specified, `column` should be NULL.
#' @param base The base value to use for the step expression.
#' @param values A numeric vector of values at which steps occur.
#' @param stops A vector of corresponding stops (colors, sizes, etc.) for the steps.
#' @param na_color The color to use for missing values.  Mapbox GL JS defaults to black if this is not supplied.
#'
#' @return A list representing the step expression.
#' @export
#'
#' @examples
#' step_expr(
#'     column = "value",
#'     base = "#ffffff",
#'     values = c(1000, 5000, 10000),
#'     stops = c("#ff0000", "#00ff00", "#0000ff")
#' )
step_expr <- function(
  column = NULL,
  property = NULL,
  base,
  values,
  stops,
  na_color = NULL
) {
  if (length(values) != length(stops)) {
    rlang::abort("`values` and `stops` must have the same length.")
  }

  # Trim colors as needed
  base <- trim_hex_colors(base)
  stops <- trim_hex_colors(stops)

  if (!is.null(column)) {
    to_map <- list("get", column)
  } else if (!is.null(property)) {
    to_map <- list(property)
  } else {
    rlang::abort("You must specify a column or property, but not both.")
  }

  expr <- list("step", to_map)
  if (!is.null(base)) {
    base <- wrap_in_literal(base)
    # Use list() wrapper for list values to prevent flattening
    if (is.list(base)) {
      expr <- c(expr, list(base))
    } else {
      expr <- c(expr, base)
    }
  }
  for (i in seq_along(values)) {
    # Get stop value - use [[ for lists, [ for vectors
    stop_val <- if (is.list(stops)) stops[[i]] else stops[i]
    # Wrap vectors in "literal" for array values
    stop_val <- wrap_in_literal(stop_val)
    # Use list() wrapper for list values to prevent flattening
    if (is.list(stop_val)) {
      expr <- c(expr, values[i], list(stop_val))
    } else {
      expr <- c(expr, values[i], stop_val)
    }
  }

  if (!is.null(na_color)) {
    na_color <- trim_hex_colors(na_color)

    expr_with_na <- list("case", list("==", to_map, NULL), na_color, expr)

    expr_with_na
  } else {
    expr
  }
}

#' Set a configuration property for a Mapbox GL map
#'
#' @param map A map object created by the `mapboxgl` function or a proxy object defined with `mapboxgl_proxy()`.
#' @param import_id The name of the imported style to set the config for (e.g., 'basemap').
#' @param config_name The name of the configuration property from the style.
#' @param value The value to set for the configuration property.
#'
#' @return The updated map object with the configuration property set.
#' @export
set_config_property <- function(map, import_id, config_name, value) {
  config <- list(importId = import_id, configName = config_name, value = value)

  if (inherits(map, "mapboxgl_proxy")) {
    map$session$sendCustomMessage(
      "mapboxgl-proxy",
      list(
        id = map$id,
        message = list(
          type = "set_config_property",
          importId = import_id,
          configName = config_name,
          value = value
        )
      )
    )
  } else {
    if (is.null(map$x$config_properties)) {
      map$x$config_properties <- list()
    }
    map$x$config_properties <- append(map$x$config_properties, list(config))
  }

  return(map)
}

#' Get Mapbox Style URL
#'
#' @param style_name The name of the style (e.g., "standard", "streets", "outdoors", etc.).
#' @return The style URL corresponding to the given style name.
#' @export
mapbox_style <- function(style_name) {
  styles <- list(
    standard = "mapbox://styles/mapbox/standard",
    streets = "mapbox://styles/mapbox/streets-v12",
    outdoors = "mapbox://styles/mapbox/outdoors-v12",
    light = "mapbox://styles/mapbox/light-v11",
    dark = "mapbox://styles/mapbox/dark-v11",
    satellite = "mapbox://styles/mapbox/satellite-v9",
    `satellite-streets` = "mapbox://styles/mapbox/satellite-streets-v12",
    `navigation-day` = "mapbox://styles/mapbox/navigation-day-v1",
    `navigation-night` = "mapbox://styles/mapbox/navigation-night-v1",
    `standard-satellite` = "mapbox://styles/mapbox/standard-satellite"
  )

  style_url <- styles[[style_name]]

  if (is.null(style_url)) {
    stop(
      "Invalid style name. Please choose from: standard, streets, outdoors, light, dark, satellite, satellite-streets, navigation-day, navigation-night, standard-satellite."
    )
  }

  return(style_url)
}

#' Get MapTiler Style URL
#'
#' @param style_name The name of the style (e.g., "basic", "streets", "toner", etc.).
#' @param variant The color variant of the style. Options are "dark", "light", or "pastel". Default is NULL (standard variant). Not all styles support all variants.
#' @param api_key Your MapTiler API key (required)
#' @return The style URL corresponding to the given style name and variant.
#' @export
maptiler_style <- function(style_name, variant = NULL, api_key = NULL) {
  if (is.null(api_key)) {
    if (Sys.getenv("MAPTILER_API_KEY") == "") {
      rlang::abort(
        "A MapTiler API key is required. Get one at https://www.maptiler.com and supply it here, or set it in your .Renviron file with 'MAPTILER_API_KEY'='YOUR_KEY_HERE'."
      )
    } else {
      api_key <- Sys.getenv("MAPTILER_API_KEY")
    }
  }

  # Define which variants are available for each style
  variant_support <- list(
    backdrop = c("dark", "light"),
    basic = c("dark", "light"),
    bright = c("dark", "pastel"),
    dataviz = c("dark", "light"),
    hybrid = character(0),
    landscape = character(0),
    ocean = character(0),
    openstreetmap = character(0),
    outdoor = c("dark"),
    satellite = character(0),
    streets = c("dark", "light", "pastel"),
    toner = c("light"),
    topo = c("dark", "pastel"),
    winter = c("dark")
  )

  styles <- list(
    backdrop = "https://api.maptiler.com/maps/backdrop/style.json",
    basic = "https://api.maptiler.com/maps/basic-v2/style.json",
    bright = "https://api.maptiler.com/maps/bright-v2/style.json",
    dataviz = "https://api.maptiler.com/maps/dataviz/style.json",
    hybrid = "https://api.maptiler.com/maps/hybrid/style.json",
    landscape = "https://api.maptiler.com/maps/landscape/style.json",
    ocean = "https://api.maptiler.com/maps/ocean/style.json",
    openstreetmap = "https://api.maptiler.com/maps/openstreetmap/style.json",
    outdoor = "https://api.maptiler.com/maps/outdoor-v2/style.json",
    satellite = "https://api.maptiler.com/maps/satellite/style.json",
    streets = "https://api.maptiler.com/maps/streets-v2/style.json",
    toner = "https://api.maptiler.com/maps/toner-v2/style.json",
    topo = "https://api.maptiler.com/maps/topo-v2/style.json",
    winter = "https://api.maptiler.com/maps/winter-v2/style.json"
  )

  style_url <- styles[[style_name]]

  if (is.null(style_url)) {
    stop(
      "Invalid style name. Please choose from: backdrop, basic, bright, dataviz, hybrid, landscape, ocean, openstreetmap, outdoor, satellite, streets, toner, topo, and winter."
    )
  }

  # Check if variant is requested and supported
  if (!is.null(variant)) {
    if (!variant %in% c("dark", "light", "pastel")) {
      stop("Invalid variant. Please choose from: dark, light, or pastel.")
    }

    supported_variants <- variant_support[[style_name]]
    if (!variant %in% supported_variants) {
      if (length(supported_variants) == 0) {
        stop(paste0(
          "Style '",
          style_name,
          "' does not support any color variants."
        ))
      } else {
        stop(paste0(
          "Style '",
          style_name,
          "' does not support the '",
          variant,
          "' variant. Available variants: ",
          paste(supported_variants, collapse = ", ")
        ))
      }
    }

    # Modify URL to include variant
    style_url <- gsub(
      "/style\\.json$",
      paste0("-", variant, "/style.json"),
      style_url
    )
  }

  style_url_with_key <- paste0(style_url, "?key=", api_key)

  return(style_url_with_key)
}

#' Create an interpolation expression with automatic palette and break calculation
#'
#' This function creates an interpolation expression by automatically calculating
#' break points using different methods and applying a color palette. It handles
#' the values/stops matching automatically and supports the same classification
#' methods as the step functions.
#'
#' @param data A data frame or sf object containing the data. If provided, data_values
#'   will be extracted from `data[[column]]`. Either data or data_values must be provided.
#' @param column The name of the column to use for the interpolation.
#' @param data_values A numeric vector of the actual data values used to calculate breaks.
#'   If NULL and data is provided, will be extracted from `data[[column]]`.
#' @param method The method for calculating breaks. Options are "equal" (equal intervals),
#'   "quantile" (quantile breaks), or "jenks" (Jenks natural breaks). Defaults to "equal".
#' @param n The number of break points to create. Defaults to 5.
#' @param palette A function that takes n and returns a character vector of colors.
#'   If NULL and colors is also NULL, defaults to \code{viridisLite::viridis}.
#' @param colors A character vector of colors to use. If provided, these colors
#'   will be interpolated to match the number of breaks if needed. Either palette
#'   or colors should be provided, but not both.
#' @param na_color The color to use for missing values. Defaults to "grey".
#' @param color_ramps Optional list of color vectors for downstream legend
#'   color-ramp pickers. Ramps are interpolated to the calculated breaks.
#'   Named lists use the names as picker labels; unnamed lists get generated
#'   labels.
#' @param selected_ramp Optional name or index of the initially selected ramp.
#'
#' @return A list of class "mapgl_continuous_scale" containing the interpolation expression and metadata.
#' @export
#'
#' @examples
#' \dontrun{
#' # Create continuous color scale - using palette function
#' my_data <- data.frame(value = c(10, 25, 30, 45, 60, 75, 90))
#' scale1 <- interpolate_palette(data = my_data, column = "value",
#'                              method = "equal", n = 5, palette = viridisLite::plasma)
#'
#' # Using specific colors (will interpolate to 5 if needed)
#' scale2 <- interpolate_palette(data = my_data, column = "value",
#'                              method = "equal", n = 5, colors = c("red", "yellow", "blue"))
#'
#' # Or with piping
#' scale3 <- my_data |> interpolate_palette("value", method = "equal", n = 5)
#'
#' # Use in a layer
#' add_fill_layer(map, fill_color = scale1$expression)
#'
#' # Extract legend information
#' labels <- get_legend_labels(scale1, format = "currency")
#' colors <- scale1$colors
#'
#' }
interpolate_palette <- function(
  data = NULL,
  column,
  data_values = NULL,
  method = "equal",
  n = 5,
  palette = NULL,
  colors = NULL,
  na_color = "grey",
  color_ramps = NULL,
  selected_ramp = NULL
) {
  # Handle new data + column interface
  if (!is.null(data) && is.null(data_values)) {
    if (!column %in% names(data)) {
      rlang::abort(paste0("Column '", column, "' not found in data"))
    }
    data_values <- data[[column]]
  } else if (is.null(data_values)) {
    rlang::abort("Either 'data' or 'data_values' must be provided")
  }

  if (!is.numeric(data_values)) {
    rlang::abort("data_values must be numeric")
  }

  if (n < 2) {
    rlang::abort("n must be at least 2")
  }

  # Remove missing values for break calculation
  clean_values <- data_values[!is.na(data_values)]

  if (length(clean_values) == 0) {
    rlang::abort("No non-missing values found in data_values")
  }

  # Calculate breaks based on method
  if (method == "equal") {
    min_val <- min(clean_values)
    max_val <- max(clean_values)
    if (min_val == max_val) {
      rlang::warn("All values are identical, cannot create intervals")
      breaks <- c(min_val, min_val)
      n <- 2
    } else {
      breaks <- seq(min_val, max_val, length.out = n)
    }
  } else if (method == "quantile") {
    breaks <- quantile(
      clean_values,
      probs = seq(0, 1, length.out = n),
      na.rm = TRUE
    )
    breaks <- unique(breaks) # Remove duplicates
    n_actual <- length(breaks)
    if (n_actual < n) {
      rlang::warn(paste0(
        "Only ",
        n_actual,
        " unique quantiles possible due to repeated values"
      ))
      n <- n_actual
    }
  } else if (method == "jenks") {
    n_unique <- length(unique(clean_values))
    if (n_unique < n) {
      rlang::warn(paste0(
        "Only ",
        n_unique,
        " unique values available, reducing breaks to ",
        n_unique
      ))
      n <- n_unique
    }

    if (n == 1) {
      breaks <- c(min(clean_values), max(clean_values))
    } else {
      class_intervals <- classInt::classIntervals(
        clean_values,
        n = n,
        style = "jenks"
      )
      breaks <- class_intervals$brks
    }
  } else {
    rlang::abort("method must be one of 'equal', 'quantile', or 'jenks'")
  }

  color_ramps <- normalize_color_ramps(color_ramps, selected_ramp, length(breaks))

  if (!is.null(color_ramps)) {
    if (!is.null(palette) || !is.null(colors)) {
      rlang::abort("Please specify only one of 'palette', 'colors', or 'color_ramps'.")
    }
    selected_ramp <- attr(color_ramps, "selected_ramp", exact = TRUE)
    colors <- color_ramps[[selected_ramp]]
  }

  # Handle palette vs colors parameter
  if (!is.null(palette) && !is.null(colors)) {
    rlang::abort("Please specify either 'palette' or 'colors', not both")
  }

  if (!is.null(colors)) {
    # Use provided colors, interpolating if needed
    if (length(colors) != length(breaks)) {
      rlang::inform(paste0(
        "Interpolating to ",
        length(breaks),
        " colors from ",
        length(colors),
        " provided colors"
      ))
      color_func <- grDevices::colorRampPalette(colors)
      colors <- color_func(length(breaks))
    }
  } else {
    # Use palette function (default to viridis if not specified)
    if (is.null(palette)) {
      palette <- viridisLite::viridis
    }
    colors <- palette(length(breaks))
  }

  # Create interpolate expression
  expr <- interpolate(
    column = column,
    values = breaks,
    stops = colors,
    na_color = na_color
  )

  # Return continuous scale object
  result <- list(
    expression = expr,
    breaks = breaks,
    colors = colors,
    column = column,
    na_color = na_color,
    color_ramps = color_ramps,
    selected_ramp = selected_ramp,
    method = paste0("interpolate_", method),
    n_breaks = length(breaks)
  )

  class(result) <- "mapgl_continuous_scale"
  result
}

bivariate_palette_matrix <- function(colors) {
  matrix(colors, nrow = 3, byrow = TRUE)
}

#' Bivariate color palettes
#'
#' @param palette Optional palette name. If NULL, returns all palettes.
#'
#' @return A named list of 3 by 3 color matrices, or one matrix if `palette` is provided.
#' @export
bivariate_palettes <- function(palette = NULL) {
  palettes <- bivariate_builtin_palettes()
  if (is.null(palette)) {
    return(palettes)
  }
  selected <- palettes[[palette]]
  if (is.null(selected)) {
    rlang::abort(paste0(
      "Unknown bivariate palette. Available palettes: ",
      paste(names(palettes), collapse = ", ")
    ))
  }
  selected
}

bivariate_builtin_palettes <- function() {
  list(
    blue_pink = bivariate_palette_matrix(c(
        "#e8e8e8", "#ace4e4", "#5ac8c8",
        "#dfb0d6", "#a5add3", "#5698b9",
        "#be64ac", "#8c62aa", "#3b4994"
    )),
    blue_red = bivariate_palette_matrix(c(
      "#e8e8e8", "#e4acac", "#c85a5a",
      "#b0d5df", "#ad9ea5", "#985356",
      "#64acbe", "#627f8c", "#574249"
    )),
    green_blue = bivariate_palette_matrix(c(
      "#e8e8e8", "#b5c0da", "#6c83b5",
      "#b8d6be", "#90b2b3", "#567994",
      "#73ae80", "#5a9178", "#2a5a5b"
    )),
    purple_orange = bivariate_palette_matrix(c(
      "#f2f2f2", "#fddbc7", "#f4a582",
      "#d1e5f0", "#b3a2c7", "#b35806",
      "#67a9cf", "#8073ac", "#542788"
    )),
    brown_green = bivariate_palette_matrix(c(
      "#f5f5f5", "#c7eae5", "#80cdc1",
      "#dfc27d", "#a6b88f", "#35978f",
      "#bf812d", "#8c6d31", "#01665e"
    ))
  )
}

normalize_bivariate_colors <- function(colors = NULL, palette = "blue_pink") {
  if (is.null(colors)) {
    colors <- bivariate_palettes(palette)
  }

  if (is.matrix(colors)) {
    if (!all(dim(colors) == c(3, 3))) {
      rlang::abort("Bivariate color matrices must be 3 by 3.")
    }
    return(apply(colors, 2, trim_hex_colors))
  }

  if (is.character(colors) && length(colors) == 9) {
    return(matrix(trim_hex_colors(colors), nrow = 3, byrow = TRUE))
  }

  rlang::abort("colors must be a 3 by 3 matrix or a 9-color character vector.")
}

quantile_bivariate_breaks <- function(values, label) {
  if (!is.numeric(values)) {
    rlang::abort(paste0(label, " values must be numeric."))
  }
  clean_values <- values[!is.na(values)]
  if (length(clean_values) == 0) {
    rlang::abort(paste0("No non-missing ", label, " values found."))
  }
  breaks <- unique(stats::quantile(clean_values, probs = seq(0, 1, length.out = 4), na.rm = TRUE))
  if (length(breaks) != 4) {
    rlang::abort(paste0(
      "Bivariate mapping requires four unique ", label,
      " quantile breaks for a 3-class scale."
    ))
  }
  as.numeric(breaks)
}

validate_bivariate_breaks <- function(breaks, label) {
  if (!is.numeric(breaks) || length(breaks) != 4 || any(is.na(breaks)) || any(!is.finite(breaks))) {
    rlang::abort(paste0(label, "_breaks must be a numeric vector of four finite values."))
  }
  if (any(diff(breaks) <= 0)) {
    rlang::abort(paste0(label, "_breaks must be strictly increasing."))
  }
  as.numeric(breaks)
}

bivariate_condition <- function(column, breaks, idx) {
  min_val <- breaks[idx]
  max_val <- breaks[idx + 1]
  column_value <- list("to-number", list("get", column), NULL)
  if (idx == 1) {
    lower <- list(">=", column_value, min_val)
  } else {
    lower <- list(">=", column_value, min_val)
  }
  upper_op <- if (idx == 3) "<=" else "<"
  upper <- list(upper_op, column_value, max_val)
  list("all", lower, upper)
}

bivariate_missing_condition <- function(x, y) {
  list(
    "any",
    list("!", list("has", x)),
    list("!", list("has", y)),
    list("==", list("get", x), NULL),
    list("==", list("get", y), NULL)
  )
}

#' Create a bivariate color scale
#'
#' @param data A data frame or sf object containing the variables.
#' @param x The name of the first numeric column.
#' @param y The name of the second numeric column.
#' @param x_values Optional numeric vector for the first variable.
#' @param y_values Optional numeric vector for the second variable.
#' @param x_breaks Optional numeric vector of four increasing break values for
#'   the x variable. If NULL, breaks are computed from `x_values`.
#' @param y_breaks Optional numeric vector of four increasing break values for
#'   the y variable. If NULL, breaks are computed from `y_values`.
#' @param method Classification method. The MVP supports `"quantile"`.
#' @param colors A 3 by 3 matrix or 9-color vector. If NULL, a built-in palette is used.
#' @param palette Built-in palette name. Defaults to `"blue_pink"`. Use
#'   `bivariate_palettes()` to inspect available palettes.
#' @param na_color Color for missing values. Defaults to `"lightgrey"`.
#'
#' @return A `mapgl_bivariate_scale` object.
#' @export
bivariate_scale <- function(
  data = NULL,
  x,
  y,
  x_values = NULL,
  y_values = NULL,
  x_breaks = NULL,
  y_breaks = NULL,
  method = "quantile",
  colors = NULL,
  palette = "blue_pink",
  na_color = "lightgrey"
) {
  if (method != "quantile") {
    rlang::abort("The bivariate MVP currently supports method = 'quantile' only.")
  }

  if (!is.null(data)) {
    if (is.null(x_values)) {
      if (!x %in% names(data)) rlang::abort(paste0("Column '", x, "' not found in data."))
      x_values <- data[[x]]
    }
    if (is.null(y_values)) {
      if (!y %in% names(data)) rlang::abort(paste0("Column '", y, "' not found in data."))
      y_values <- data[[y]]
    }
  }

  if (is.null(x_values) || is.null(y_values)) {
    rlang::abort("Either 'data' or both 'x_values' and 'y_values' must be provided.")
  }
  if (length(x_values) != length(y_values)) {
    rlang::abort("x_values and y_values must have the same length.")
  }

  colors <- normalize_bivariate_colors(colors, palette)
  custom_breaks <- !is.null(x_breaks) || !is.null(y_breaks)
  x_breaks <- if (is.null(x_breaks)) {
    quantile_bivariate_breaks(x_values, "x")
  } else {
    validate_bivariate_breaks(x_breaks, "x")
  }
  y_breaks <- if (is.null(y_breaks)) {
    quantile_bivariate_breaks(y_values, "y")
  } else {
    validate_bivariate_breaks(y_breaks, "y")
  }

  na_color <- trim_hex_colors(na_color)

  expr <- list("case", bivariate_missing_condition(x, y), na_color)
  for (y_idx in seq_len(3)) {
    for (x_idx in seq_len(3)) {
      expr <- c(
        expr,
        list(list(
          "all",
          bivariate_condition(x, x_breaks, x_idx),
          bivariate_condition(y, y_breaks, y_idx)
        )),
        list(colors[y_idx, x_idx])
      )
    }
  }
  expr <- c(expr, list(na_color))

  labels <- list(
    x = c("Low", "Medium", "High"),
    y = c("Low", "Medium", "High")
  )

  result <- list(
    expression = expr,
    x = x,
    y = y,
    x_breaks = x_breaks,
    y_breaks = y_breaks,
    colors = colors,
    labels = labels,
    method = if (custom_breaks) "custom" else method,
    palette = palette,
    na_color = na_color,
    n = 3
  )
  class(result) <- "mapgl_bivariate_scale"
  result
}


#' Get CARTO Style URL
#'
#' @param style_name The name of the style (e.g., "voyager", "positron", "dark-matter").
#' @param api_key Your CARTO API key. If `NULL` (default), the function checks
#'   the `CARTO_API_KEY` environment variable. Get an API key at
#'   \url{https://carto.com/basemaps/apikey/}.
#' @return The style URL corresponding to the given style name.
#' @export
carto_style <- function(style_name, api_key = NULL) {
  styles <- list(
    voyager = "https://basemaps.cartocdn.com/gl/voyager-gl-style/style.json",
    positron = "https://basemaps.cartocdn.com/gl/positron-gl-style/style.json",
    `dark-matter` = "https://basemaps.cartocdn.com/gl/dark-matter-gl-style/style.json",
    `voyager-no-labels` = "https://basemaps.cartocdn.com/gl/voyager-nolabels-gl-style/style.json",
    `positron-no-labels` = "https://basemaps.cartocdn.com/gl/positron-nolabels-gl-style/style.json",
    `dark-matter-no-labels` = "https://basemaps.cartocdn.com/gl/dark-matter-nolabels-gl-style/style.json"
  )

  style_url <- if (
    is.character(style_name) &&
      length(style_name) == 1 &&
      !is.na(style_name) &&
      nzchar(style_name)
  ) {
    styles[[style_name]]
  } else {
    NULL
  }

  if (is.null(style_url)) {
    stop(
      "Invalid style name. Please choose from: voyager, positron, dark-matter, voyager-no-labels, positron-no-labels, or dark-matter-no-labels"
    )
  }

  if (!is.null(api_key)) {
    if (identical(api_key, NA) || identical(api_key, NA_character_)) {
      api_key <- NULL
    } else if (!is.character(api_key) || length(api_key) != 1) {
      rlang::abort("`api_key` must be a single character string or `NULL`.")
    }
  }

  if (is.null(api_key) || !nzchar(api_key)) {
    api_key <- Sys.getenv("CARTO_API_KEY")
  }

  if (!nzchar(api_key)) {
    rlang::warn(
      "No CARTO API key provided. CARTO basemaps require an API key from https://carto.com/basemaps/apikey/; supply `api_key` or set `CARTO_API_KEY` in your .Renviron file."
    )
    return(style_url)
  }

  paste0(style_url, "?key=", api_key)
}

#' Get Esri ArcGIS Basemap Style URL
#'
#' Generates a style URL for the ArcGIS Basemap Styles Service (v2). These styles
#' use authoritative Esri data sources (TomTom, Garmin, USGS, etc.). An ArcGIS
#' access token is required.
#'
#' @param style_name The name of the style. Available styles: "navigation",
#'   "navigation-night", "streets", "streets-night", "streets-relief",
#'   "community", "outdoor", "topographic", "terrain", "imagery",
#'   "light-gray", "dark-gray", "oceans", "hillshade", "human-geography",
#'   "human-geography-dark", "charted-territory", "colored-pencil", "nova",
#'   "modern-antique", "midcentury", "newspaper".
#' @param variant An optional variant for the style. Not all styles support
#'   variants. Use the style table in Details to see which variants are
#'   available.
#' @param token An ArcGIS access token (character) or an \code{httr2_token}
#'   object as returned by \code{arcgisutils::auth_user()} and similar
#'   functions. If not provided, the function will attempt to use the
#'   \code{ARCGIS_API_KEY} environment variable.
#' @param language An optional language code for map labels (e.g., "fr",
#'   "zh-CN").
#' @param worldview An optional worldview for boundary representation.
#' @param places An optional POI visibility setting: "all", "attributed", or
#'   "none".
#'
#' @details
#' The following styles and variant options are available:
#'
#' \tabular{ll}{
#'   \strong{Style} \tab \strong{Variants} \cr
#'   navigation \tab (none) \cr
#'   navigation-night \tab (none) \cr
#'   streets \tab (none) \cr
#'   streets-night \tab (none) \cr
#'   streets-relief \tab base \cr
#'   community \tab (none) \cr
#'   outdoor \tab (none) \cr
#'   topographic \tab base \cr
#'   terrain \tab base, detail \cr
#'   imagery \tab standard, labels \cr
#'   light-gray \tab base, labels \cr
#'   dark-gray \tab base, labels \cr
#'   oceans \tab base, labels \cr
#'   hillshade \tab light, dark \cr
#'   human-geography \tab base, detail, labels \cr
#'   human-geography-dark \tab base, detail, labels \cr
#'   charted-territory \tab base \cr
#'   colored-pencil \tab (none) \cr
#'   nova \tab (none) \cr
#'   modern-antique \tab base \cr
#'   midcentury \tab (none) \cr
#'   newspaper \tab (none) \cr
#' }
#'
#' @return A style URL string for use with \code{\link{maplibre}}.
#' @export
#'
#' @examples
#' \dontrun{
#' # Basic usage
#' maplibre(style = esri_style("streets"))
#'
#' # With a variant
#' maplibre(style = esri_style("topographic", variant = "base"))
#'
#' # With language and places
#' maplibre(style = esri_style("navigation", language = "fr", places = "all"))
#' }
esri_style <- function(
  style_name,
  variant = NULL,
  token = NULL,
  language = NULL,
  worldview = NULL,
  places = NULL
) {
  if (inherits(token, "httr2_token")) {
    token <- token$access_token
  }

  if (is.null(token) || !nzchar(token) || identical(token, NA) || identical(token, NA_character_)) {
    token <- Sys.getenv("ARCGIS_API_KEY")
    if (!nzchar(token)) {
      rlang::abort(
        "An ArcGIS access token is required. Supply it here or set it in your .Renviron file with 'ARCGIS_API_KEY'='YOUR_KEY_HERE'."
      )
    }
  }

  variant_support <- list(
    "navigation" = character(0),
    "navigation-night" = character(0),
    "streets" = character(0),
    "streets-night" = character(0),
    "streets-relief" = "base",
    "community" = character(0),
    "outdoor" = character(0),
    "topographic" = "base",
    "terrain" = c("base", "detail"),
    "imagery" = c("standard", "labels"),
    "light-gray" = c("base", "labels"),
    "dark-gray" = c("base", "labels"),
    "oceans" = c("base", "labels"),
    "hillshade" = c("light", "dark"),
    "human-geography" = c("base", "detail", "labels"),
    "human-geography-dark" = c("base", "detail", "labels"),
    "charted-territory" = "base",
    "colored-pencil" = character(0),
    "nova" = character(0),
    "modern-antique" = "base",
    "midcentury" = character(0),
    "newspaper" = character(0)
  )

  available_styles <- names(variant_support)

  if (!style_name %in% available_styles) {
    rlang::abort(paste0(
      "Invalid style name '",
      style_name,
      "'. Available styles: ",
      paste(available_styles, collapse = ", ")
    ))
  }

  if (!is.null(variant)) {
    supported_variants <- variant_support[[style_name]]
    if (length(supported_variants) == 0) {
      rlang::abort(paste0(
        "Style '",
        style_name,
        "' does not support any variants."
      ))
    }
    if (!variant %in% supported_variants) {
      rlang::abort(paste0(
        "Style '",
        style_name,
        "' does not support the '",
        variant,
        "' variant. Available variants: ",
        paste(supported_variants, collapse = ", ")
      ))
    }
  }

  base_url <- "https://basemapstyles-api.arcgis.com/arcgis/rest/services/styles/v2/styles/arcgis/"
  style_url <- paste0(base_url, style_name)

  if (!is.null(variant)) {
    style_url <- paste0(style_url, "/", variant)
  }

  params <- list(token = token)
  if (!is.null(language)) params$language <- language
  if (!is.null(worldview)) params$worldview <- worldview
  if (!is.null(places)) params$places <- places

  query_string <- paste(
    names(params),
    params,
    sep = "=",
    collapse = "&"
  )

  paste0(style_url, "?", query_string)
}

#' Get Esri Open Basemap Style URL
#'
#' Generates a style URL for the ArcGIS Open Basemap Styles. These styles use
#' open data from Overture Maps and OpenStreetMap. An ArcGIS access token is
#' required.
#'
#' @param style_name The name of the style. Available styles: "osm-style",
#'   "osm-style-relief", "navigation", "navigation-dark", "streets",
#'   "streets-relief", "streets-night", "hybrid", "light-gray", "dark-gray",
#'   "blueprint".
#' @param variant An optional variant for the style. Not all styles support
#'   variants. Use the style table in Details to see which variants are
#'   available.
#' @param token An ArcGIS access token (character) or an \code{httr2_token}
#'   object as returned by \code{arcgisutils::auth_user()} and similar
#'   functions. If not provided, the function will attempt to use the
#'   \code{ARCGIS_API_KEY} environment variable.
#' @param language An optional language code for map labels (e.g., "fr",
#'   "zh-CN").
#' @param worldview An optional worldview for boundary representation.
#' @param places An optional POI visibility setting: "all", "attributed", or
#'   "none".
#'
#' @details
#' The following styles and variant options are available:
#'
#' \tabular{ll}{
#'   \strong{Style} \tab \strong{Variants} \cr
#'   osm-style \tab (none) \cr
#'   osm-style-relief \tab base \cr
#'   navigation \tab (none) \cr
#'   navigation-dark \tab (none) \cr
#'   streets \tab (none) \cr
#'   streets-relief \tab base \cr
#'   streets-night \tab (none) \cr
#'   hybrid \tab detail \cr
#'   light-gray \tab base, labels \cr
#'   dark-gray \tab base, labels \cr
#'   blueprint \tab (none) \cr
#' }
#'
#' @return A style URL string for use with \code{\link{maplibre}}.
#' @export
#'
#' @examples
#' \dontrun{
#' # Basic usage
#' maplibre(style = esri_open_style("streets"))
#'
#' # With a variant
#' maplibre(style = esri_open_style("light-gray", variant = "labels"))
#'
#' # Dark navigation style
#' maplibre(style = esri_open_style("navigation-dark"))
#' }
esri_open_style <- function(
  style_name,
  variant = NULL,
  token = NULL,
  language = NULL,
  worldview = NULL,
  places = NULL
) {
  if (inherits(token, "httr2_token")) {
    token <- token$access_token
  }

  if (is.null(token) || !nzchar(token) || identical(token, NA) || identical(token, NA_character_)) {
    token <- Sys.getenv("ARCGIS_API_KEY")
    if (!nzchar(token)) {
      rlang::abort(
        "An ArcGIS access token is required. Supply it here or set it in your .Renviron file with 'ARCGIS_API_KEY'='YOUR_KEY_HERE'."
      )
    }
  }

  variant_support <- list(
    "osm-style" = character(0),
    "osm-style-relief" = "base",
    "navigation" = character(0),
    "navigation-dark" = character(0),
    "streets" = character(0),
    "streets-relief" = "base",
    "streets-night" = character(0),
    "hybrid" = "detail",
    "light-gray" = c("base", "labels"),
    "dark-gray" = c("base", "labels"),
    "blueprint" = character(0)
  )

  available_styles <- names(variant_support)

  if (!style_name %in% available_styles) {
    rlang::abort(paste0(
      "Invalid style name '",
      style_name,
      "'. Available styles: ",
      paste(available_styles, collapse = ", ")
    ))
  }

  if (!is.null(variant)) {
    supported_variants <- variant_support[[style_name]]
    if (length(supported_variants) == 0) {
      rlang::abort(paste0(
        "Style '",
        style_name,
        "' does not support any variants."
      ))
    }
    if (!variant %in% supported_variants) {
      rlang::abort(paste0(
        "Style '",
        style_name,
        "' does not support the '",
        variant,
        "' variant. Available variants: ",
        paste(supported_variants, collapse = ", ")
      ))
    }
  }

  base_url <- "https://basemapstyles-api.arcgis.com/arcgis/rest/services/styles/v2/styles/open/"
  style_url <- paste0(base_url, style_name)

  if (!is.null(variant)) {
    style_url <- paste0(style_url, "/", variant)
  }

  params <- list(token = token)
  if (!is.null(language)) params$language <- language
  if (!is.null(worldview)) params$worldview <- worldview
  if (!is.null(places)) params$places <- places

  query_string <- paste(
    names(params),
    params,
    sep = "=",
    collapse = "&"
  )

  paste0(style_url, "?", query_string)
}

#' Get OpenFreeMap Style URL
#'
#' @param style_name The name of the style (e.g., "bright", "positron", "liberty", "dark", or "fiord").
#' @return The style URL corresponding to the given style name.
#' @export
openfreemap_style <- function(style_name) {
  styles <- list(
    bright = "https://tiles.openfreemap.org/styles/bright",
    positron = "https://tiles.openfreemap.org/styles/positron",
    liberty = "https://tiles.openfreemap.org/styles/liberty",
    dark = "https://tiles.openfreemap.org/styles/dark",
    fiord = "https://tiles.openfreemap.org/styles/fiord"
  )

  style_url <- styles[[style_name]]

  if (is.null(style_url)) {
    stop(
      "Invalid style name. Please choose from: bright, positron, liberty, dark, or fiord."
    )
  }

  return(style_url)
}

#' Get column or property for use in mapping
#'
#' This function returns a an expression to get a specified column from a dataset (or a property from a layer).
#'
#' @param column The name of the column or property to get.
#'
#' @return A list representing the expression to get the column.
#' @export
get_column <- function(column) {
  list("get", column)
}

#' Create a concatenation expression
#'
#' This function creates a concatenation expression that combines multiple values or expressions into a single string.
#' Useful for creating dynamic tooltips or labels.
#'
#' @param ... Values or expressions to concatenate. Can be strings, numbers, or other expressions like `get_column()`.
#'
#' @return A list representing the concatenation expression.
#' @export
#' @examples
#' # Create a dynamic tooltip
#' concat("<strong>Name:</strong> ", get_column("name"), "<br>Value: ", get_column("value"))
concat <- function(...) {
  c(list("concat"), list(...))
}

#' Create a number formatting expression
#'
#' This function creates a number formatting expression that formats numeric values
#' according to locale-specific conventions. It can be used in tooltips, popups,
#' and text fields for symbol layers.
#'
#' @param column The name of the column containing the numeric value to format.
#'   Can also be an expression that evaluates to a number.
#' @param locale A string specifying the locale to use for formatting (e.g., "en-US",
#'   "de-DE", "fr-FR"). Defaults to "en-US".
#' @param style The formatting style to use. Options include:
#'   - "decimal" (default): Plain number formatting
#'   - "currency": Currency formatting (requires `currency` parameter)
#'   - "percent": Percentage formatting (multiplies by 100 and adds %)
#'   - "unit": Unit formatting (requires `unit` parameter)
#' @param currency For style = "currency", the ISO 4217 currency code (e.g., "USD", "EUR", "GBP").
#' @param unit For style = "unit", the unit to use (e.g., "kilometer", "mile", "liter").
#' @param minimum_fraction_digits The minimum number of fraction digits to display.
#' @param maximum_fraction_digits The maximum number of fraction digits to display.
#' @param minimum_integer_digits The minimum number of integer digits to display.
#' @param use_grouping Whether to use grouping separators (e.g., thousands separators).
#'   Defaults to TRUE.
#' @param notation The formatting notation. Options include:
#'   - "standard" (default): Regular notation
#'   - "scientific": Scientific notation
#'   - "engineering": Engineering notation
#'   - "compact": Compact notation (e.g., "1.2K", "3.4M")
#' @param compact_display For notation = "compact", whether to use "short" (default)
#'   or "long" form.
#'
#' @return A list representing the number-format expression.
#' @export
#' @examples
#' # Basic number formatting with thousands separators
#' number_format("population")
#'
#' # Currency formatting
#' number_format("income", style = "currency", currency = "USD")
#'
#' # Percentage with 1 decimal place
#' number_format("rate", style = "percent", maximum_fraction_digits = 1)
#'
#' # Compact notation for large numbers
#' number_format("population", notation = "compact")
#'
#' # Using within a tooltip
#' concat("Population: ", number_format("population", notation = "compact"))
#'
#' # Using with get_column()
#' number_format(get_column("value"), style = "currency", currency = "EUR")
number_format <- function(
  column,
  locale = "en-US",
  style = "decimal",
  currency = NULL,
  unit = NULL,
  minimum_fraction_digits = NULL,
  maximum_fraction_digits = NULL,
  minimum_integer_digits = NULL,
  use_grouping = NULL,
  notation = NULL,
  compact_display = NULL
) {
  # Handle column input - can be a string or an expression
  if (is.character(column) && length(column) == 1) {
    column_expr <- get_column(column)
  } else {
    column_expr <- column
  }

  # Build options list
  options <- list(locale = locale)

  # Add style options
  if (!is.null(style)) options$style <- style
  if (!is.null(currency)) options$currency <- currency
  if (!is.null(unit)) options$unit <- unit

  # Add digit options (using hyphenated names for JS compatibility)
  if (!is.null(minimum_fraction_digits))
    options$`min-fraction-digits` <- minimum_fraction_digits
  if (!is.null(maximum_fraction_digits))
    options$`max-fraction-digits` <- maximum_fraction_digits
  if (!is.null(minimum_integer_digits))
    options$`min-integer-digits` <- minimum_integer_digits

  # Add other options
  if (!is.null(use_grouping)) options$useGrouping <- use_grouping
  if (!is.null(notation)) options$notation <- notation
  if (!is.null(compact_display)) options$compactDisplay <- compact_display

  # Return the expression
  list("number-format", column_expr, options)
}

#' Conditional expressions for popups, tooltips, and styling
#'
#' These helpers build GL-style conditional expressions for use anywhere mapgl
#' accepts an expression - most usefully as popup or tooltip content, where
#' they are evaluated against each feature's properties at render time in the
#' browser. That makes display logic possible without precomputing columns,
#' which matters for remote sources (PMTiles, vector tiles) whose attributes
#' cannot be modified from R. They compose with \code{\link{concat}()},
#' \code{\link{get_column}()}, \code{\link{number_format}()},
#' \code{\link{match_expr}()}, and \code{\link{step_expr}()};
#' \code{\link{interpolate}()} also works in popup/tooltip content, but only
#' with numeric outputs (color stops render as an empty string with a console
#' warning - interpolate colors in layer styling, not popups).
#'
#' @param condition For \code{if_else_expr()}, an expression that evaluates to
#'   \code{TRUE} or \code{FALSE} for a feature - e.g. \code{is_blank()},
#'   \code{has_column()}, or a raw comparison like
#'   \code{list(">=", get_column("value"), 100)}.
#' @param yes,no The results when \code{condition} is true / false. Strings,
#'   numbers, or expressions.
#' @param ... For \code{case_expr()}, condition/output pairs (condition 1,
#'   output 1, condition 2, output 2, ...): the output for the first true
#'   condition is used. For \code{coalesce_expr()}, values or expressions;
#'   the first that evaluates to a non-null value is used (\code{0},
#'   \code{FALSE}, and \code{""} count as present).
#' @param default For \code{case_expr()}, the result when no condition
#'   matches. Required (may be \code{NULL}).
#' @param column The name of the feature property to test.
#' @param expression For \code{html_escape_expr()}, the expression whose
#'   result should be HTML-escaped.
#'
#' @details
#' Conditional branches are evaluated lazily: only the branch selected for a
#' feature is computed, so e.g. a \code{number_format()} in one branch is not
#' evaluated for features that take the other branch.
#'
#' Popup/tooltip expressions follow the GL expression type system: conditions
#' must evaluate to booleans, math operators require numeric operands (a
#' numeric string from tile data must be converted explicitly, e.g.
#' \code{list("to-number", get_column("value"))}), and ordered comparisons
#' require two numbers or two strings. A type error, malformed expression, or
#' non-finite arithmetic result renders as an empty string with a one-time
#' console warning rather than breaking the popup.
#'
#' \code{is_blank(column)} is true when the property is missing, null, or an
#' empty string (\code{""}). It does not detect whitespace-only strings or
#' sentinel values like \code{0} - test those explicitly with a comparison
#' condition.
#'
#' Note that unlike \code{"{column}"} brace templates, expression results are
#' inserted into popups and tooltips as raw HTML (that is what makes
#' \code{concat("<strong>", ...)} work). Use these with trusted feature data,
#' or wrap untrusted values in \code{html_escape_expr()}, which escapes its
#' result at render time. \code{html_escape_expr()} is a mapgl extension for
#' popup/tooltip content only - it is not part of the GL style specification,
#' so don't use it in layer styling or filters.
#'
#' @return A list representing the expression.
#' @name conditional_expressions
#' @rdname conditional_expressions
#'
#' @examples
#' # Show a fallback when a property is missing or empty (e.g. parcels from
#' # PMTiles where some counties don't report addresses or values)
#' popup_content <- concat(
#'   "<strong>", get_column("owner_names"), "</strong><br>",
#'   if_else_expr(
#'     is_blank("situs_addr"),
#'     "Address not available",
#'     get_column("situs_addr")
#'   ),
#'   "<br>",
#'   case_expr(
#'     list("==", get_column("county"), "HUDSPETH"), "Value not reported",
#'     default = concat("Total value: $", number_format("total_value"))
#'   )
#' )
#'
#' # First non-missing value
#' coalesce_expr(get_column("preferred_name"), get_column("name"), "Unnamed")
NULL

#' @rdname conditional_expressions
#' @export
if_else_expr <- function(condition, yes, no = "") {
  list("case", condition, yes, no)
}

#' @rdname conditional_expressions
#' @export
case_expr <- function(..., default) {
  branches <- unname(list(...))
  if (length(branches) == 0 || length(branches) %% 2 != 0) {
    rlang::abort(c(
      "`...` must be condition/output pairs.",
      i = "Supply pairs like case_expr(cond1, out1, cond2, out2, default = \"...\")."
    ))
  }
  if (missing(default)) {
    rlang::abort(
      "`default` is required: the result when no condition matches (it may be NULL)."
    )
  }
  c(list("case"), branches, list(default))
}

#' @rdname conditional_expressions
#' @export
coalesce_expr <- function(...) {
  args <- unname(list(...))
  if (length(args) == 0) {
    rlang::abort("`coalesce_expr()` requires at least one argument.")
  }
  c(list("coalesce"), args)
}

#' @rdname conditional_expressions
#' @export
has_column <- function(column) {
  list("has", column)
}

#' @rdname conditional_expressions
#' @export
is_blank <- function(column) {
  list(
    "any",
    list("!", list("has", column)),
    list("==", list("get", column), NULL),
    list("==", list("get", column), "")
  )
}

#' @rdname conditional_expressions
#' @export
html_escape_expr <- function(expression) {
  list("mapgl-html-escape", expression)
}

# Trim the alpha channel from 8-digit hex colors (so packages like
# viridisLite can be used). Only values that are actually 8-digit hex colors
# are touched: stops may also be text (popup/tooltip outputs) or nested
# expression lists, which must pass through untouched.
trim_hex_colors <- function(colors) {
  if (is.null(colors)) {
    return(NULL)
  }
  if (is.list(colors)) {
    return(lapply(colors, function(x) {
      if (is.character(x) && length(x) == 1) trim_hex_colors(x) else x
    }))
  }
  if (!is.character(colors)) {
    return(colors)
  }
  ifelse(
    grepl("^#[0-9A-Fa-f]{8}$", colors),
    substr(colors, 1, 7),
    colors
  )
}

#' Step expressions with automatic classification
#'
#' These functions create step expressions using different classification methods,
#' similar to choropleth mapping in GIS software. They automatically calculate
#' break points and generate appropriate step expressions for styling map layers.
#'
#' @param data A data frame or sf object containing the data. If provided, data_values
#'   will be extracted from `data[[column]]`. Either data or data_values must be provided.
#' @param column The name of the column to use for the step expression.
#' @param data_values A numeric vector of the actual data values used to calculate breaks.
#'   If NULL and data is provided, will be extracted from `data[[column]]`.
#' @param n The number of classes/intervals to create. Defaults to 5.
#' @param palette A function that takes n and returns a character vector of colors.
#'   If NULL and colors is also NULL, defaults to \code{viridisLite::viridis}.
#' @param colors A character vector of colors to use. Must have exactly n colors
#'   for step classification functions. Either palette or colors should be provided, but not both.
#' @param na_color The color to use for missing values. Defaults to "grey".
#'
#' @return A list of class "mapgl_classification" containing the step expression and metadata.
#'
#' @details
#' \describe{
#'   \item{step_equal_interval()}{Creates equal interval breaks by dividing the data range into equal parts}
#'   \item{step_quantile()}{Creates quantile breaks ensuring approximately equal numbers of observations in each class}
#'   \item{step_jenks()}{Creates Jenks natural breaks using Fisher-Jenks optimization to minimize within-class variance}
#' }
#'
#' @examples
#' \dontrun{
#' # Texas county income data
#' library(tidycensus)
#' tx <- get_acs(geography = "county", variables = "B19013_001",
#'               state = "TX", geometry = TRUE)
#'
#' # Using palette function (recommended)
#' eq_class <- step_equal_interval(data = tx, column = "estimate", n = 5,
#'                                 palette = viridisLite::plasma)
#' # Or with piping
#' eq_class <- tx |> step_equal_interval("estimate", n = 5)
#'
#' # Using specific colors
#' qt_class <- step_quantile(data = tx, column = "estimate", n = 3,
#'                          colors = c("red", "yellow", "blue"))
#'
#' # Jenks natural breaks with default viridis
#' jk_class <- step_jenks(data = tx, column = "estimate", n = 5)
#'
#' # Use in a map with formatted legend
#' maplibre() |>
#'   add_fill_layer(source = tx, fill_color = eq_class$expression) |>
#'   add_legend(
#'     legend_title = "Median Income",
#'     values = get_legend_labels(eq_class, format = "currency"),
#'     colors = get_legend_colors(eq_class),
#'     type = "categorical"
#'   )
#'
#' # Compare different methods
#' print(eq_class, format = "currency")
#' print(qt_class, format = "compact", prefix = "$")
#' }
#'
#' @seealso [interpolate_palette()] for continuous color scales
#' @name step_classification
NULL

#' @rdname step_classification
#' @export
step_equal_interval <- function(
  data = NULL,
  column,
  data_values = NULL,
  n = 5,
  palette = NULL,
  colors = NULL,
  na_color = "grey"
) {
  # Handle new data + column interface
  if (!is.null(data) && is.null(data_values)) {
    if (!column %in% names(data)) {
      rlang::abort(paste0("Column '", column, "' not found in data"))
    }
    data_values <- data[[column]]
  } else if (is.null(data_values)) {
    rlang::abort("Either 'data' or 'data_values' must be provided")
  }

  if (!is.numeric(data_values)) {
    rlang::abort("data_values must be numeric")
  }

  if (n < 2) {
    rlang::abort("n must be at least 2")
  }

  # Remove missing values for break calculation
  clean_values <- data_values[!is.na(data_values)]

  if (length(clean_values) == 0) {
    rlang::abort("No non-missing values found in data_values")
  }

  # Calculate equal interval breaks
  min_val <- min(clean_values, na.rm = TRUE)
  max_val <- max(clean_values, na.rm = TRUE)

  if (min_val == max_val) {
    rlang::warn("All values are identical, cannot create intervals")
    breaks <- c(min_val, min_val)
    n <- 1
  } else {
    breaks <- seq(min_val, max_val, length.out = n + 1)
  }

  # Handle palette vs colors parameter
  if (!is.null(palette) && !is.null(colors)) {
    rlang::abort("Please specify either 'palette' or 'colors', not both")
  }

  if (!is.null(colors)) {
    # Use provided colors, checking length for step functions
    if (length(colors) != n) {
      rlang::abort(paste0(
        "For step classification, colors must have length ",
        n,
        " to match number of classes. Provided: ",
        length(colors)
      ))
    }
  } else {
    # Use palette function (default to viridis if not specified)
    if (is.null(palette)) {
      palette <- viridisLite::viridis
    }
    colors <- palette(n)
  }

  # Create step expression
  if (n == 1) {
    # Special case for single class
    expr <- step_expr(
      column = column,
      base = colors[1],
      values = numeric(0),
      stops = character(0),
      na_color = na_color
    )
    labels <- paste0(round(min_val, 2), " - ", round(max_val, 2))
  } else {
    # Normal case with multiple classes
    threshold_values <- breaks[2:n]
    stop_colors <- colors[2:n]

    expr <- step_expr(
      column = column,
      base = colors[1],
      values = threshold_values,
      stops = stop_colors,
      na_color = na_color
    )

    # Create legend labels
    labels <- c(
      paste0("< ", round(breaks[2], 2)),
      if (n > 2) {
        sapply(2:(n - 1), function(i) {
          paste0(round(breaks[i], 2), " - ", round(breaks[i + 1], 2))
        })
      },
      if (n > 1) paste0(round(breaks[n], 2), "+")
    )
  }

  # Return classification object
  result <- list(
    expression = expr,
    breaks = breaks,
    colors = colors,
    labels = labels,
    method = "equal_interval",
    n_classes = n
  )

  class(result) <- "mapgl_classification"
  result
}

#' @rdname step_classification
#' @export
step_quantile <- function(
  data = NULL,
  column,
  data_values = NULL,
  n = 5,
  palette = NULL,
  colors = NULL,
  na_color = "grey"
) {
  # Handle new data + column interface
  if (!is.null(data) && is.null(data_values)) {
    if (!column %in% names(data)) {
      rlang::abort(paste0("Column '", column, "' not found in data"))
    }
    data_values <- data[[column]]
  } else if (is.null(data_values)) {
    rlang::abort("Either 'data' or 'data_values' must be provided")
  }

  if (!is.numeric(data_values)) {
    rlang::abort("data_values must be numeric")
  }

  if (n < 2) {
    rlang::abort("n must be at least 2")
  }

  # Remove missing values for break calculation
  clean_values <- data_values[!is.na(data_values)]

  if (length(clean_values) == 0) {
    rlang::abort("No non-missing values found in data_values")
  }

  # Calculate quantile breaks
  breaks <- quantile(
    clean_values,
    probs = seq(0, 1, length.out = n + 1),
    na.rm = TRUE
  )

  # Remove duplicate breaks (can happen with repeated values)
  breaks <- unique(breaks)
  n_actual <- length(breaks) - 1

  if (n_actual < n) {
    rlang::warn(paste0(
      "Only ",
      n_actual,
      " unique quantiles possible due to repeated values"
    ))
    n <- n_actual
  }

  # Handle palette vs colors parameter
  if (!is.null(palette) && !is.null(colors)) {
    rlang::abort("Please specify either 'palette' or 'colors', not both")
  }

  if (!is.null(colors)) {
    # Use provided colors, checking length for step functions
    if (length(colors) != n) {
      rlang::abort(paste0(
        "For step classification, colors must have length ",
        n,
        " to match number of classes. Provided: ",
        length(colors)
      ))
    }
  } else {
    # Use palette function (default to viridis if not specified)
    if (is.null(palette)) {
      palette <- viridisLite::viridis
    }
    colors <- palette(n)
  }

  # Create step expression
  if (n == 1) {
    # Special case for single class
    expr <- step_expr(
      column = column,
      base = colors[1],
      values = numeric(0),
      stops = character(0),
      na_color = na_color
    )
    labels <- paste0(round(breaks[1], 2), " - ", round(breaks[2], 2))
  } else {
    # Normal case with multiple classes
    threshold_values <- breaks[2:n]
    stop_colors <- colors[2:n]

    expr <- step_expr(
      column = column,
      base = colors[1],
      values = threshold_values,
      stops = stop_colors,
      na_color = na_color
    )

    # Create legend labels
    labels <- c(
      paste0("< ", round(breaks[2], 2)),
      if (n > 2) {
        sapply(2:(n - 1), function(i) {
          paste0(round(breaks[i], 2), " - ", round(breaks[i + 1], 2))
        })
      },
      if (n > 1) paste0(round(breaks[n], 2), "+")
    )
  }

  # Return classification object
  result <- list(
    expression = expr,
    breaks = breaks,
    colors = colors,
    labels = labels,
    method = "quantile",
    n_classes = n
  )

  class(result) <- "mapgl_classification"
  result
}

#' @rdname step_classification
#' @export
step_jenks <- function(
  data = NULL,
  column,
  data_values = NULL,
  n = 5,
  palette = NULL,
  colors = NULL,
  na_color = "grey"
) {
  # Handle new data + column interface
  if (!is.null(data) && is.null(data_values)) {
    if (!column %in% names(data)) {
      rlang::abort(paste0("Column '", column, "' not found in data"))
    }
    data_values <- data[[column]]
  } else if (is.null(data_values)) {
    rlang::abort("Either 'data' or 'data_values' must be provided")
  }

  if (!is.numeric(data_values)) {
    rlang::abort("data_values must be numeric")
  }

  if (n < 2) {
    rlang::abort("n must be at least 2")
  }

  # Remove missing values for break calculation
  clean_values <- data_values[!is.na(data_values)]

  if (length(clean_values) == 0) {
    rlang::abort("No non-missing values found in data_values")
  }

  # Check if we have enough unique values for the requested number of classes
  n_unique <- length(unique(clean_values))
  if (n_unique < n) {
    rlang::warn(paste0(
      "Only ",
      n_unique,
      " unique values available, reducing classes to ",
      n_unique
    ))
    n <- n_unique
  }

  # Calculate Jenks natural breaks using classInt
  if (n == 1) {
    # Special case for single class
    breaks <- c(min(clean_values), max(clean_values))
  } else {
    class_intervals <- classInt::classIntervals(
      clean_values,
      n = n,
      style = "jenks"
    )
    breaks <- class_intervals$brks
  }

  # Handle palette vs colors parameter
  if (!is.null(palette) && !is.null(colors)) {
    rlang::abort("Please specify either 'palette' or 'colors', not both")
  }

  if (!is.null(colors)) {
    # Use provided colors, checking length for step functions
    if (length(colors) != n) {
      rlang::abort(paste0(
        "For step classification, colors must have length ",
        n,
        " to match number of classes. Provided: ",
        length(colors)
      ))
    }
  } else {
    # Use palette function (default to viridis if not specified)
    if (is.null(palette)) {
      palette <- viridisLite::viridis
    }
    colors <- palette(n)
  }

  # Create step expression
  if (n == 1) {
    # Special case for single class
    expr <- step_expr(
      column = column,
      base = colors[1],
      values = numeric(0),
      stops = character(0),
      na_color = na_color
    )
    labels <- paste0(round(breaks[1], 2), " - ", round(breaks[2], 2))
  } else {
    # Normal case with multiple classes
    threshold_values <- breaks[2:n]
    stop_colors <- colors[2:n]

    expr <- step_expr(
      column = column,
      base = colors[1],
      values = threshold_values,
      stops = stop_colors,
      na_color = na_color
    )

    # Create legend labels
    labels <- c(
      paste0("< ", round(breaks[2], 2)),
      if (n > 2) {
        sapply(2:(n - 1), function(i) {
          paste0(round(breaks[i], 2), " - ", round(breaks[i + 1], 2))
        })
      },
      if (n > 1) paste0(round(breaks[n], 2), "+")
    )
  }

  # Return classification object
  result <- list(
    expression = expr,
    breaks = breaks,
    colors = colors,
    labels = labels,
    method = "jenks",
    n_classes = n
  )

  class(result) <- "mapgl_classification"
  result
}

#' Extract information from classification and continuous scale objects
#'
#' These functions extract different components from mapgl_classification objects
#' (created by `step_equal_interval()`, `step_quantile()`, `step_jenks()`) and
#' mapgl_continuous_scale objects (created by `interpolate_palette()`).
#'
#' @param scale A mapgl_classification or mapgl_continuous_scale object.
#' @param format A character string specifying the format type for labels. Options include:
#'   - "none" (default): No special formatting
#'   - "currency": Format as currency (e.g., "$1,234")
#'   - "percent": Format as percentage (e.g., "12.3%")
#'   - "scientific": Format in scientific notation (e.g., "1.2e+03")
#'   - "compact": Format with abbreviated units (e.g., "1.2K", "3.4M")
#' @param currency_symbol The currency symbol to use when format = "currency". Defaults to "$".
#' @param digits The number of decimal places to display. Defaults to 2.
#' @param big_mark The character to use as thousands separator. Defaults to ",".
#' @param suffix An optional suffix to add to all values (e.g., "km", "mph").
#' @param prefix An optional prefix to add to all values (useful for compact currency like "$1.2K").
#' @param x A mapgl_classification or mapgl_continuous_scale object to print.
#' @param ... Additional arguments passed to formatting functions.
#'
#' @return
#' \describe{
#'   \item{get_legend_labels()}{A character vector of formatted legend labels}
#'   \item{get_legend_colors()}{A character vector of colors}
#'   \item{get_breaks()}{A numeric vector of break values}
#' }
#'
#' @examples
#' \dontrun{
#' # Texas county income data
#' library(tidycensus)
#' tx <- get_acs(geography = "county", variables = "B19013_001",
#'               state = "TX", geometry = TRUE)
#'
#' # Classification examples
#' eq_class <- step_equal_interval("estimate", tx$estimate, n = 4)
#' labels <- get_legend_labels(eq_class, format = "currency")
#' colors <- get_legend_colors(eq_class)
#' breaks <- get_breaks(eq_class)
#'
#' # Continuous scale examples
#' scale <- interpolate_palette("estimate", tx$estimate, method = "quantile", n = 5)
#' labels <- get_legend_labels(scale, format = "compact", prefix = "$")
#' colors <- get_legend_colors(scale)
#' }
#'
#' @name classification_helpers
NULL

#' @rdname classification_helpers
#' @export
get_legend_labels <- function(
  scale,
  format = "none",
  currency_symbol = "$",
  digits = 2,
  big_mark = ",",
  suffix = "",
  prefix = ""
) {
  if (inherits(scale, "mapgl_classification")) {
    # Handle step/categorical classification
    # If no formatting requested, return original labels
    if (format == "none" && suffix == "" && prefix == "") {
      return(scale$labels)
    }

    # Get the breaks and format them
    breaks <- scale$breaks
    formatted_breaks <- format_numbers(
      breaks,
      format,
      currency_symbol,
      digits,
      big_mark,
      suffix,
      prefix
    )

    # Reconstruct labels with formatted numbers
    n <- length(breaks) - 1

    if (n == 1) {
      # Single class case
      labels <- paste0(formatted_breaks[1], " - ", formatted_breaks[2])
    } else {
      # Multiple classes
      labels <- c(
        paste0("< ", formatted_breaks[2]),
        if (n > 2) {
          sapply(2:(n - 1), function(i) {
            paste0(formatted_breaks[i], " - ", formatted_breaks[i + 1])
          })
        },
        if (n > 1) paste0(formatted_breaks[n], "+")
      )
    }

    labels
  } else if (inherits(scale, "mapgl_continuous_scale")) {
    # Handle continuous/interpolation scale - return formatted break values
    breaks <- scale$breaks
    formatted_breaks <- format_numbers(
      breaks,
      format,
      currency_symbol,
      digits,
      big_mark,
      suffix,
      prefix
    )

    # For continuous scales, return the actual break values as labels
    formatted_breaks
  } else {
    rlang::abort(
      "scale must be a mapgl_classification or mapgl_continuous_scale object"
    )
  }
}

#' Format numbers for legend labels
#'
#' Internal helper function to format numeric values for display in legends.
#'
#' @param x Numeric vector to format.
#' @param format Format type.
#' @param currency_symbol Currency symbol for currency formatting.
#' @param digits Number of decimal places.
#' @param big_mark Thousands separator.
#' @param suffix Suffix to append.
#' @param prefix Prefix to prepend.
#'
#' @return Character vector of formatted numbers.
#' @keywords internal
format_numbers <- function(
  x,
  format,
  currency_symbol,
  digits,
  big_mark,
  suffix,
  prefix
) {
  if (format == "currency") {
    # Currency formatting: $1,234.56
    formatted <- paste0(
      currency_symbol,
      formatC(x, format = "f", digits = digits, big.mark = big_mark)
    )
  } else if (format == "percent") {
    # Percentage formatting: 12.34%
    formatted <- paste0(
      formatC(x * 100, format = "f", digits = digits, big.mark = big_mark),
      "%"
    )
  } else if (format == "scientific") {
    # Scientific notation: 1.23e+04
    formatted <- formatC(x, format = "e", digits = digits)
  } else if (format == "compact") {
    # Compact notation: 1.2K, 3.4M, etc.
    formatted <- sapply(x, function(val) {
      if (abs(val) >= 1e9) {
        paste0(round(val / 1e9, digits), "B")
      } else if (abs(val) >= 1e6) {
        paste0(round(val / 1e6, digits), "M")
      } else if (abs(val) >= 1e3) {
        paste0(round(val / 1e3, digits), "K")
      } else {
        formatC(val, format = "f", digits = digits, big.mark = big_mark)
      }
    })
  } else {
    # Default formatting with thousands separator
    formatted <- formatC(x, format = "f", digits = digits, big.mark = big_mark)
  }

  # Add prefix and suffix
  paste0(prefix, formatted, suffix)
}

#' @rdname classification_helpers
#' @export
get_legend_colors <- function(scale) {
  if (
    inherits(scale, "mapgl_classification") ||
      inherits(scale, "mapgl_continuous_scale")
  ) {
    return(scale$colors)
  } else {
    rlang::abort(
      "scale must be a mapgl_classification or mapgl_continuous_scale object"
    )
  }
}

#' @rdname classification_helpers
#' @export
get_breaks <- function(scale) {
  if (
    inherits(scale, "mapgl_classification") ||
      inherits(scale, "mapgl_continuous_scale")
  ) {
    return(scale$breaks)
  } else {
    rlang::abort(
      "scale must be a mapgl_classification or mapgl_continuous_scale object"
    )
  }
}

#' @rdname classification_helpers
#' @export
print.mapgl_classification <- function(x, format = "none", ...) {
  cat("mapgl classification (", x$method, ")\n", sep = "")
  cat("Classes:", x$n_classes, "\n")
  cat("Breaks:", paste(round(x$breaks, 2), collapse = ", "), "\n")
  cat("Colors:", length(x$colors), "colors\n")

  # Get formatted labels if requested
  if (format != "none" || length(list(...)) > 0) {
    labels <- get_legend_labels(x, format = format, ...)
  } else {
    labels <- x$labels
  }

  cat("Labels:\n")
  for (i in seq_along(labels)) {
    cat("  ", i, ": ", labels[i], " (", x$colors[i], ")\n", sep = "")
  }
  invisible(x)
}

#' @rdname classification_helpers
#' @export
print.mapgl_continuous_scale <- function(x, format = "none", ...) {
  cat("mapgl continuous scale (", x$method, ")\n", sep = "")
  cat("Break points:", x$n_breaks, "\n")
  cat("Range:", round(min(x$breaks), 2), "to", round(max(x$breaks), 2), "\n")
  cat("Colors:", length(x$colors), "colors\n")

  # Get formatted labels if requested
  if (format != "none" || length(list(...)) > 0) {
    labels <- get_legend_labels(x, format = format, ...)
  } else {
    labels <- round(x$breaks, 2)
  }

  cat("Break values:\n")
  for (i in seq_along(labels)) {
    cat("  ", labels[i], " (", x$colors[i], ")\n", sep = "")
  }
  invisible(x)
}

#' Set Projection for a Mapbox/Maplibre Map
#'
#' This function sets the projection dynamically after map initialization.
#'
#' @param map A map object created by mapboxgl() or maplibre() functions, or their respective proxy objects
#' @param projection A string representing the projection name (e.g., "mercator", "globe", "albers", "equalEarth", etc.)
#' @return The modified map object
#' @export
set_projection <- function(map, projection) {
  if (any(inherits(map, "mapboxgl_proxy"), inherits(map, "maplibre_proxy"))) {
    proxy_class <- if (inherits(map, "mapboxgl_proxy")) "mapboxgl-proxy" else
      "maplibre-proxy"
    map$session$sendCustomMessage(
      proxy_class,
      list(
        id = map$id,
        message = list(type = "set_projection", projection = projection)
      )
    )
  } else {
    if (is.null(map$x$setProjection)) map$x$setProjection <- list()
    map$x$setProjection[[length(map$x$setProjection) + 1]] <- list(
      projection = projection
    )
  }
  return(map)
}
