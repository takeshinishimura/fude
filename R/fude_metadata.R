validate_fude <- function(
  data
) {
  if (is.data.frame(data)) {
    if (!("polygon_uuid" %in% names(data))) {
      stop("The data frame must contain a `polygon_uuid` column.")
    }
    return(invisible(TRUE))
  }

  if (is.list(data)) {
    if (length(data) == 0) {
      stop("The list must not be empty.")
    }

    ok <- vapply(
      data,
      \(x) is.data.frame(x) && ("polygon_uuid" %in% names(x)),
      logical(1)
    )

    if (!all(ok)) {
      stop("All data frames in the list must contain a `polygon_uuid` column.")
    }

    return(invisible(TRUE))
  }

  stop("Input must be a Fude Polygon data.")
}

normalize_fude_layers <- function(
  data,
  archive_year = NA_integer_
) {
  layers <- if (is.data.frame(data)) list(data) else data
  layer_names <- names(layers)
  layer_pattern <- "^([0-9]{4})_([0-9]{6})$"

  for (i in seq_along(layers)) {
    layer <- layers[[i]]
    layer_match <- character()
    if (!is.null(layer_names) && !is.na(layer_names[i])) {
      layer_match <- regmatches(
        layer_names[i],
        regexec(layer_pattern, layer_names[i])
      )[[1L]]
    }

    inferred_year <- if (length(layer_match)) as.integer(layer_match[2L]) else archive_year
    recorded_year <- layer[["issue_year"]]
    if (is.null(recorded_year)) {
      recorded_year <- rep(NA_integer_, nrow(layer))
    }
    if (!is.integer(recorded_year)) {
      recorded_year <- as.integer(as.character(recorded_year))
    }
    recorded_year[is.na(recorded_year)] <- inferred_year
    layer$issue_year <- recorded_year

    codes <- layer[["local_government_cd"]]
    if (is.null(codes)) {
      codes <- rep(NA_character_, nrow(layer))
    }
    codes <- as.character(codes)

    missing_code <- which(is.na(codes) | codes == "")
    key_column <- match("key", tolower(names(layer)))
    if (length(missing_code) && !is.na(key_column)) {
      keys <- layer[[key_column]]
      valid_key <- missing_code[grepl("^[0-9]{10}$", keys[missing_code])]
      if (length(valid_key)) {
        codes[valid_key] <- modulus11(keys[valid_key])
      }
    }

    if (length(layer_match)) {
      codes[is.na(codes) | codes == ""] <- layer_match[3L]
    }
    layer$local_government_cd <- codes
    layers[[i]] <- layer
  }

  layers
}

fude_by_issue_year <- function(
  data,
  year
) {
  layers <- normalize_fude_layers(data)

  if (!is.null(year)) {
    layers <- lapply(
      layers,
      \(d) d[!is.na(d$issue_year) & d$issue_year %in% year, , drop = FALSE]
    )
    matching <- vapply(layers, nrow, integer(1)) > 0L
    layers <- if (any(matching)) layers[matching] else layers[1L]
  }

  dplyr::bind_rows(layers)
}

transform_fude_crs <- function(
  data,
  crs
) {
  if (is.null(crs)) {
    return(data)
  }

  source <- sf::st_crs(data)
  target <- sf::st_crs(crs)
  if (is.na(source) || is.na(target)) {
    stop("Both source and target CRS must be defined.", call. = FALSE)
  }
  if (source != target) {
    data <- sf::st_transform(data, crs = target)
  }

  data
}
