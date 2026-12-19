.onLoad <- function(libname, pkgname) {
  utils::globalVariables(c(".data"))
  NULL
}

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
  archive_name = NULL,
  rcom_reference_year = NULL
) {
  layers <- if (is.data.frame(data)) list(data) else data
  layer_names <- names(layers)
  layer_pattern <- "^([0-9]{4})_([0-9]{6})$"
  archive_years <- fude_mb_years(archive_name)

  for (i in seq_along(layers)) {
    layer <- layers[[i]]
    layer_name <- layer_names[i]
    layer_match <- character()
    if (length(layer_name) && !is.na(layer_name)) {
      layer_match <- regmatches(
        layer_name,
        regexec(layer_pattern, layer_name)
      )[[1L]]
    }

    member_years <- fude_mb_years(layer_name)
    issue_years <- c(
      as.integer(layer_match[2L]), member_years[["issue_year"]], archive_years[["issue_year"]]
    )
    reference_years <- c(rcom_reference_year, member_years[["rcom_reference_year"]], archive_years[["rcom_reference_year"]])

    recorded_issue <- layer[["issue_year"]]
    recorded_reference <- layer[["rcom_reference_year"]]
    if (!is.null(archive_name) && !is.na(member_years[["issue_year"]])) {
      warn_fude_year_conflict("issue_year", c(as.character(unique(recorded_issue)), issue_years), layer_name)
      warn_fude_year_conflict("rcom_reference_year", c(as.character(unique(recorded_reference)), reference_years), layer_name)
    }

    layer$issue_year <- fill_missing_fude_year(recorded_issue, issue_years, nrow(layer))
    if (!is.null(archive_name) || any(!is.na(reference_years))) {
      layer$rcom_reference_year <- fill_missing_fude_year(recorded_reference, reference_years, nrow(layer))
    }

    codes <- rep_len(fude_to_lg_code(layer), nrow(layer))
    codes <- trimws(codes, whitespace = "[\\h\\v]")

    missing_code <- which(is.na(codes) | codes == "")
    key_column <- match("key", tolower(names(layer)))
    if (length(missing_code) && !is.na(key_column)) {
      keys <- layer[[key_column]]
      valid_key <- missing_code[is_fude_key(keys[missing_code])]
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

fude_mb_years <- function(
  name
) {
  if (!length(name) || is.na(name)) {
    return(c(issue_year = NA_integer_, rcom_reference_year = NA_integer_))
  }
  pattern <- "^MB0001_([0-9]{4})_([0-9]{4})_[0-9]{2}$"
  parts <- regmatches(name, regexec(pattern, name, ignore.case = TRUE))[[1L]]
  c(issue_year = as.integer(parts[2L]), rcom_reference_year = as.integer(parts[3L]))
}

fill_missing_fude_year <- function(recorded, candidates, n) {
  fallback <- candidates[!is.na(candidates)][1L]
  if (is.null(recorded)) {
    return(rep(fallback, n))
  }
  if (!is.integer(recorded) || is.factor(recorded)) {
    recorded <- as.integer(as.character(recorded))
  }
  recorded[is.na(recorded)] <- fallback
  recorded
}

warn_fude_year_conflict <- function(
  column,
  values,
  layer_name
) {
  values <- trimws(values)
  known <- unique(values[!is.na(values) & nzchar(values)])
  if (length(known) > 1L) {
    warning(
      "Conflicting `", column, "` values for layer ", layer_name,
      " (", paste(known, collapse = ", "), "). Using recorded values where available.",
      call. = FALSE
    )
  }
}

fude_by_issue_year <- function(
  data,
  issue_year
) {
  layers <- normalize_fude_layers(data)

  if (!is.null(issue_year)) {
    layers <- lapply(
      layers,
      \(d) d[!is.na(d$issue_year) & d$issue_year %in% issue_year, , drop = FALSE]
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

fude_polygon_area <- function(
  geometry
) {
  sf::st_area(sf::st_transform(geometry, 6933L))
}
